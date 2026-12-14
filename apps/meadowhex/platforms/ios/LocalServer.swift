import Foundation
import Network

@MainActor
final class LocalServer {
    static let origin = URL(string: "http://127.0.0.1:41739/")!
    private let queue = DispatchQueue(label: "meadowhex.loopback")
    private var listener: NWListener?
    func start(ready: @escaping @MainActor @Sendable () -> Void) throws {
        guard let root = Bundle.main.resourceURL?.appendingPathComponent("ios", isDirectory:true),
              FileManager.default.fileExists(atPath:root.appendingPathComponent("index.html").path) else {
            throw CocoaError(.fileNoSuchFile)
        }
        let config = NWParameters.tcp
        config.allowLocalEndpointReuse = true
        config.requiredLocalEndpoint = .hostPort(host: "127.0.0.1", port: 41739)
        let server = try NWListener(using: config)
        listener = server
        server.stateUpdateHandler = { state in
            if case .ready = state { Task { @MainActor in ready() } }
        }
        let connectionQueue = queue
        server.newConnectionHandler = { connection in
            connection.start(queue: connectionQueue)
            Self.receive(connection, Data(), root:root)
        }
        server.start(queue: queue)
    }

    nonisolated private static func receive(_ connection: NWConnection, _ buffer: Data, root: URL) {
        connection.receive(minimumIncompleteLength: 1, maximumLength: 8192) { data, _, done, error in
            guard let data, error == nil, buffer.count < 16384 else { connection.cancel(); return }
            let request = buffer + data
            let text = String(decoding: request, as: UTF8.self)
            if !text.contains("\r\n\r\n") {
                if done { connection.cancel() } else { Self.receive(connection, request, root:root) }
                return
            }
            let parts = text.prefix(while: { !$0.isNewline }).split(separator: " ")
            guard parts.count == 3, parts[0] == "GET", parts[1].first == "/",
                  text.lowercased().contains("\r\nhost: 127.0.0.1:41739\r\n") else {
                connection.cancel(); return
            }
            let path = parts[1] == "/" ? "index.html" : String(parts[1].dropFirst())
            let mime = ["html":"text/html","js":"text/javascript","css":"text/css","json":"application/json"]
            let url = root.appendingPathComponent(path)
            let safe = !path.contains("..") && !path.contains("%") && mime[url.pathExtension] != nil
            let body = safe ? (try? Data(contentsOf: url)) : nil
            let status = body == nil ? "404 Not Found" : "200 OK"
            let type = mime[url.pathExtension] ?? "text/plain"
            let header = "HTTP/1.1 \(status)\r\nContent-Type: \(type); charset=utf-8\r\nContent-Length: \(body?.count ?? 0)\r\nCache-Control: no-store\r\nConnection: close\r\n\r\n"
            connection.send(content: Data(header.utf8) + (body ?? Data()), completion: .contentProcessed { _ in connection.cancel() })
        }
    }
    func stop() {
        listener?.cancel()
        listener = nil
    }
}
