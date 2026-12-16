import Foundation
import Network

final class LocalServer {
    static let origin = URL(string: "http://127.0.0.1:48723/")!
    private static let mimeTypes = [
        "html": "text/html", "js": "text/javascript", "css": "text/css",
        "txt": "text/plain", "json": "application/json", "png": "image/png",
        "svg": "image/svg+xml"
    ]
    private let queue = DispatchQueue(label: "com.laura.pegburst.local")
    // Listener state, connection tracking and disk reads all use this serial queue.
    private var listener: NWListener?
    private var clients: [ObjectIdentifier: NWConnection] = [:]

    func start(_ status: @escaping (Result<Void, Error>) -> Void) {
        queue.async { [weak self] in
            guard let self else { return }
            self.shutdown()
            guard let root = Bundle.main.resourceURL?.appendingPathComponent("web", isDirectory: true)
                .resolvingSymlinksInPath().standardizedFileURL,
                  FileManager.default.isReadableFile(atPath: root.appendingPathComponent("index.html").path)
            else {
                status(.failure(CocoaError(.fileReadNoSuchFile)))
                return
            }
            let config = NWParameters.tcp
            config.requiredLocalEndpoint = .hostPort(host: "127.0.0.1", port: 48723)
            config.allowLocalEndpointReuse = true
            do {
                let server = try NWListener(using: config)
                self.listener = server
                server.stateUpdateHandler = { [weak self, weak server] state in
                    guard let self, let server, self.listener === server else { return }
                    switch state {
                    case .ready: status(.success(()))
                    case .failed(let error):
                        self.shutdown()
                        status(.failure(error))
                    default: break
                    }
                }
                server.newConnectionHandler = { [weak self, weak server] connection in
                    guard let self, let server, self.listener === server else {
                        connection.cancel()
                        return
                    }
                    self.accept(connection, root: root)
                }
                server.start(queue: self.queue)
            } catch {
                status(.failure(error))
            }
        }
    }

    func stop() {
        queue.async { self.shutdown() }
    }

    private func shutdown() {
        listener?.cancel()
        listener = nil
        for client in clients.values { client.cancel() }
        clients.removeAll()
    }

    private func accept(_ connection: NWConnection, root: URL) {
        let id = ObjectIdentifier(connection)
        clients[id] = connection
        connection.stateUpdateHandler = { [weak self] state in
            switch state {
            case .failed, .cancelled: self?.clients.removeValue(forKey: id)
            default: break
            }
        }
        connection.start(queue: queue)
        queue.asyncAfter(deadline: .now() + 10) { [weak connection] in connection?.cancel() }
        read(connection, root: root, buffer: Data())
    }

    private func read(_ connection: NWConnection, root: URL, buffer: Data) {
        connection.receive(minimumIncompleteLength: 1, maximumLength: 8192) { [weak self] data, _, done, error in
            guard let self, error == nil, let data else { connection.cancel(); return }
            let request = buffer + data
            guard request.count <= 16384 else { self.respond(connection, "431 Headers Too Large"); return }
            guard let separator = request.range(of: Data("\r\n\r\n".utf8)) else {
                if done { connection.cancel() }
                else { self.read(connection, root: root, buffer: request) }
                return
            }
            let text = String(decoding: request[..<separator.lowerBound], as: UTF8.self)
            guard let file = Self.resource(for: text, root: root),
                  let mime = Self.mimeTypes[file.pathExtension],
                  let payload = try? Data(contentsOf: file) else {
                self.respond(connection, "404 Not Found")
                return
            }
            self.respond(connection, "200 OK", mime: mime, body: payload)
        }
    }

    static func resource(for text: String, root: URL) -> URL? {
        let parts = text.prefix(while: { !$0.isNewline }).split(separator: " ")
        guard parts.count == 3, parts[0] == "GET", parts[2].hasPrefix("HTTP/1.") else { return nil }
        let hosts = text.components(separatedBy: "\r\n").dropFirst().compactMap { line -> String? in
            let pair = line.split(separator: ":", maxSplits: 1, omittingEmptySubsequences: false)
            guard pair.count == 2, pair[0].lowercased() == "host" else { return nil }
            return String(pair[1]).trimmingCharacters(in: .whitespaces)
        }
        guard hosts == ["127.0.0.1:48723"] else { return nil }
        let path = parts[1].prefix(while: { $0 != "?" })
        guard path.hasPrefix("/"), !path.hasPrefix("//"), !path.contains(".."),
              !path.contains("%"), !path.contains("\\"), !path.contains("\0") else { return nil }
        let name = path == "/" ? "index.html" : String(path.dropFirst())
        let directory = root.resolvingSymlinksInPath().standardizedFileURL
        let file = directory.appendingPathComponent(name).resolvingSymlinksInPath().standardizedFileURL
        guard file.path.hasPrefix(directory.path + "/"), mimeTypes[file.pathExtension] != nil else { return nil }
        return file
    }

    private func respond(_ connection: NWConnection, _ status: String,
                         mime: String = "text/plain", body: Data = Data()) {
        let type = mime.hasPrefix("image/") ? mime : mime + "; charset=utf-8"
        let headers = [
            "HTTP/1.1 \(status)", "Content-Type: \(type)", "Content-Length: \(body.count)",
            "Cache-Control: no-store", "X-Content-Type-Options: nosniff", "Connection: close", "", ""
        ].joined(separator: "\r\n")
        connection.send(content: Data(headers.utf8) + body, completion: .contentProcessed { _ in
            connection.cancel()
        })
    }
}
