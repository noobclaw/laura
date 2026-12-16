import Foundation
import WebKit

@MainActor enum LaunchLog {
    static func record(_ message: String) {
        let line = String(message.prefix(2048))
        NSLog("PegBurst %@", line)
        #if targetEnvironment(simulator)
        let files = FileManager.default
        do {
            let cache = try files.url(for: .cachesDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
            let log = cache.appendingPathComponent("pegburst-diag.log")
            let data = Data("\(Date()) [\(ProcessInfo.processInfo.processIdentifier)] \(line)\n".utf8)
            if !files.fileExists(atPath: log.path) {
                try data.write(to: log)
            } else {
                let file = try FileHandle(forWritingTo: log)
                defer { try? file.close() }
                try file.seekToEnd()
                try file.write(contentsOf: data)
            }
        } catch {
            NSLog("PegBurst diagnostic write failed: %@", String(describing: error))
        }
        #endif
    }
}

@MainActor final class WebAssets: NSObject, WKURLSchemeHandler {
    private let mimeTypes = [
        "html": "text/html; charset=utf-8", "js": "text/javascript; charset=utf-8",
        "css": "text/css; charset=utf-8", "txt": "text/plain; charset=utf-8",
        "json": "application/json", "png": "image/png", "svg": "image/svg+xml"
    ]
    private let root: URL? = {
        let directory = Bundle.main.url(forResource: "web", withExtension: nil)
            ?? Bundle.main.resourceURL?.appendingPathComponent("web", isDirectory: true)
        return directory?.resolvingSymlinksInPath().standardizedFileURL
    }()
    private var active = Set<ObjectIdentifier>()

    private func resource(_ url: URL) throws -> URL {
        guard url.scheme == "pegburst", url.host == "app", url.port == nil,
              url.user == nil, url.password == nil,
              let path = URLComponents(url: url, resolvingAgainstBaseURL: false)?.percentEncodedPath,
              !path.contains(".."), !path.contains("%"), !path.contains("\\"),
              !path.hasPrefix("//") else { throw URLError(.badURL) }
        guard let root else { throw URLError(.fileDoesNotExist) }
        let name = path.isEmpty || path == "/" ? "index.html" : String(path.dropFirst())
        let file = root.appendingPathComponent(name).resolvingSymlinksInPath().standardizedFileURL
        guard file.path.hasPrefix(root.path + "/") else { throw URLError(.noPermissionsToReadFile) }
        return file
    }

    func webView(_ webView: WKWebView, start task: WKURLSchemeTask) {
        let id = ObjectIdentifier(task as AnyObject)
        active.insert(id)
        defer { active.remove(id) }
        let path = task.request.url?.path ?? "<missing URL>"
        LaunchLog.record("scheme start \(path)")
        do {
            guard let url = task.request.url, task.request.httpMethod == "GET" else {
                throw URLError(.badURL)
            }
            let file = try resource(url)
            guard let mime = mimeTypes[file.pathExtension] else { throw URLError(.unsupportedURL) }
            let data = try Data(contentsOf: file)
            guard let response = HTTPURLResponse(url: url, statusCode: 200, httpVersion: "HTTP/1.1",
                headerFields: ["Content-Type": mime, "Content-Length": String(data.count),
                               "Cache-Control": "no-store", "Access-Control-Allow-Origin": "*"]) else {
                throw URLError(.badServerResponse)
            }
            // All five resources are local. Stay on WebKit's main actor and check for
            // reentrant cancellation between callbacks, including the final finish.
            guard active.contains(id) else { return }
            task.didReceive(response)
            guard active.contains(id) else { return }
            task.didReceive(data)
            guard active.remove(id) != nil else { return }
            task.didFinish()
            LaunchLog.record("scheme 200 \(path) \(data.count) bytes")
        } catch {
            guard active.remove(id) != nil else { return }
            LaunchLog.record("scheme failed \(path): \(error)")
            task.didFailWithError(error)
        }
    }

    func webView(_ webView: WKWebView, stop task: WKURLSchemeTask) {
        active.remove(ObjectIdentifier(task as AnyObject))
        LaunchLog.record("scheme stopped")
    }
}
