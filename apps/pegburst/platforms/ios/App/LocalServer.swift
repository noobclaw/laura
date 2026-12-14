import Foundation
import Network

final class LocalServer {
    private var listener: NWListener?
    private let queue = DispatchQueue(label: "com.laura.pegburst.local")
    static let origin = URL(string:"http://127.0.0.1:48723/")!

    func start(ready: @escaping (Bool) -> Void) throws {
        let config = NWParameters.tcp
        config.requiredLocalEndpoint = .hostPort(host: "127.0.0.1", port: 48723)
        config.allowLocalEndpointReuse = true
        let server = try NWListener(using: config)
        listener = server
        server.stateUpdateHandler = { state in
            switch state {
            case .ready: ready(true)
            case .failed: ready(false)
            default: break
            }
        }
        server.newConnectionHandler = { [weak self] connection in
            guard let self else { return }
            connection.start(queue: self.queue)
            self.read(connection, Data())
        }
        server.start(queue: queue)
    }
    private func read(_ conn: NWConnection, _ buffer: Data) {
        conn.receive(minimumIncompleteLength: 1, maximumLength: 8192) { [weak self] data, _, done, error in
            guard let self, let data, error == nil else { conn.cancel(); return }
            let request = buffer + data
            let text = String(decoding: request, as: UTF8.self)
            if !text.contains("\r\n\r\n") && !done && request.count < 16384 {
                self.read(conn, request)
                return
            }
            let parts = text.split(separator:" ")
            guard parts.count > 2, parts[0] == "GET",
                  let root = Bundle.main.url(forResource:"web", withExtension:nil)
            else { conn.cancel(); return }
            let name = parts[1] == "/" ? "index.html" : String(parts[1].dropFirst())
            let file = root.appendingPathComponent(name).standardizedFileURL
            let types = ["html":"text/html","css":"text/css","js":"text/javascript","txt":"text/plain"]
            let valid = file.path.hasPrefix(root.path + "/") && types[file.pathExtension] != nil
            let payload = valid ? (try? Data(contentsOf: file)) : nil
            let code = payload == nil ? "404 Not Found" : "200 OK"
            let mime = types[file.pathExtension] ?? "text/plain"
            let header = "HTTP/1.1 \(code)\r\nContent-Type: \(mime); charset=utf-8\r\nContent-Length: \(payload?.count ?? 0)\r\nCache-Control: no-store\r\nConnection: close\r\n\r\n"
            conn.send(content: Data(header.utf8) + (payload ?? Data()), completion:.contentProcessed { _ in conn.cancel() })
        }
    }
    deinit { listener?.cancel() }
}
