import Foundation
import Network
import Combine

/// Real, self-contained WebDAV server on the device's Wi-Fi interface.
/// Implemented directly on `Network.framework` (no external dependencies).
///
/// Supported methods: OPTIONS, PROPFIND (Depth 0/1), GET, HEAD, PUT,
/// MKCOL, DELETE, COPY, MOVE, PROPPATCH (empty 200). Optional HTTP Basic auth.
///
/// The served root defaults to the app Documents directory. On TrollStore /
/// jailbreak builds the root setting can point at a broader readable path.
final class WebDAVServer: ObservableObject {
    static let shared = WebDAVServer()

    @Published var running = false
    @Published var statusLine = "Stopped"
    @Published var addressLines: [String] = []
    @Published var servedRoot: URL?

    private var listener: NWListener?
    private var connections: [NWConnection] = []
    private let queue = DispatchQueue(label: "filedeck.webdav", qos: .userInitiated)

    private init() {}

    // MARK: Lifecycle

    func start(root: URL, port: Int, user: String, password: String, useAuth: Bool) throws {
        stopInternal()
        let params = NWParameters.tcp
        params.allowLocalEndpointReuse = true
        guard (1024...65535).contains(port), let portValue = NWEndpoint.Port(rawValue: UInt16(port)) else {
            throw WebDAVError.invalidPort(port)
        }
        HotdogAccessManager.shared.grantForMutation(url: root)

        let listener = try NWListener(using: params, on: portValue)
        self.listener = listener
        self.servedRoot = root

        listener.newConnectionHandler = { [weak self] conn in
            guard let self else { conn.cancel(); return }
            self.queue.async { self.handle(connection: conn, root: root, user: user,
                                            password: password, useAuth: useAuth) }
        }
        listener.stateUpdateHandler = { [weak self] state in
            Task { @MainActor in
                switch state {
                case .ready:
                    self?.running = true
                    let ips = self?.currentIPAddresses() ?? []
                    self?.addressLines = ips.map { "http://\($0):\(port)" }
                    self?.statusLine = "Serving \(root.path)"
                case .failed(let err):
                    self?.running = false
                    self?.statusLine = "Failed: \(err.localizedDescription)"
                case .cancelled:
                    self?.running = false
                    self?.statusLine = "Stopped"
                default: break
                }
            }
        }
        listener.start(queue: queue)
    }

    func stop() {
        stopInternal()
        Task { @MainActor in
            self.running = false
            self.statusLine = "Stopped"
            self.addressLines = []
        }
    }

    private func stopInternal() {
        listener?.cancel()
        listener = nil
        connections.forEach { $0.cancel() }
        connections.removeAll()
    }

    // MARK: Network info

    func currentIPAddresses() -> [String] {
        var addresses: [String] = []
        var ifaddrs: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&ifaddrs) == 0, let first = ifaddrs else { return [] }
        var ptr: UnsafeMutablePointer<ifaddrs>? = first
        while let ifa = ptr {
            let flags = ifa.pointee.ifa_flags
            if (flags & UInt32(IFF_UP)) != 0 && (flags & UInt32(IFF_LOOPBACK)) == 0,
               let addr = ifa.pointee.ifa_addr, addr.pointee.sa_family == UInt8(AF_INET) {
                let host = addr.withMemoryRebound(to: sockaddr_in.self, capacity: 1) { sin in
                    var buffer = [CChar](repeating: 0, count: Int(NI_MAXHOST))
                    sin.withMemoryRebound(to: sockaddr.self, capacity: 1) { sa in
                        _ = getnameinfo(sa, socklen_t(MemoryLayout<sockaddr_in>.size),
                                        &buffer, socklen_t(NI_MAXHOST), nil, 0, NI_NUMERICHOST)
                    }
                    return String(cString: buffer)
                }
                let name = String(cString: ifa.pointee.ifa_name)
                if !addresses.contains(host) { addresses.append(host + (name == "en0" ? "  (Wi-Fi)" : "")) }
            }
            ptr = ifa.pointee.ifa_next
        }
        freeifaddrs(ifaddrs)
        return addresses
    }

    // MARK: Connection handling

    private func handle(connection: NWConnection, root: URL, user: String,
                        password: String, useAuth: Bool) {
        connections.append(connection)
        connection.start(queue: queue)
        receiveHeaders(connection: connection, buffer: Data(),
                       root: root, user: user, password: password, useAuth: useAuth)
    }

    private func receiveHeaders(connection: NWConnection, buffer: Data, root: URL,
                                user: String, password: String, useAuth: Bool) {
        connection.receive(minimumIncompleteLength: 1, maximumLength: 1 << 20) { [weak self] data, _, _, err in
            guard let self else { connection.cancel(); return }
            var accumulated = buffer
            if let data { accumulated.append(data) }
            if accumulated.count > 1 << 20 { connection.cancel(); return } // header cap
            guard let headerRange = accumulated.range(of: Data("\r\n\r\n".utf8)) else {
                if err != nil { connection.cancel(); return }
                self.receiveHeaders(connection: connection, buffer: accumulated,
                                    root: root, user: user, password: password, useAuth: useAuth)
                return
            }
            let headerData = accumulated.subdata(in: 0..<headerRange.lowerBound)
            let bodyStart = headerRange.upperBound
            let leftover = accumulated.subdata(in: bodyStart..<accumulated.count)
            self.dispatch(requestData: headerData, initialBody: leftover,
                          connection: connection, root: root,
                          user: user, password: password, useAuth: useAuth)
        }
    }

    private func dispatch(requestData: Data, initialBody: Data, connection: NWConnection,
                          root: URL, user: String, password: String, useAuth: Bool) {
        guard let request = WebDAVRequest(data: requestData) else {
            respond(connection: connection, status: "400 Bad Request", headers: [], body: nil)
            return
        }
        if useAuth, !request.authorized(user: user, password: password) {
            respond(connection: connection, status: "401 Unauthorized",
                    headers: [("WWW-Authenticate", #"Basic realm="FileDeck", charset="UTF-8"#)],
                    body: Data("Authentication required.".utf8))
            return
        }
        var body = initialBody
        let expected = request.contentLength ?? 0
        if body.count < expected {
            receiveBody(connection: connection, accumulated: body, remaining: expected - body.count,
                        request: request, root: root, completion: { finalBody in
                            self.route(request: request, body: finalBody, connection: connection, root: root)
                        })
        } else {
            route(request: request, body: body, connection: connection, root: root)
        }
    }

    private func receiveBody(connection: NWConnection, accumulated: Data, remaining: Int,
                             request: WebDAVRequest, root: URL,
                             completion: @escaping (Data) -> Void) {
        connection.receive(minimumIncompleteLength: 1, maximumLength: remaining) { data, _, _, _ in
            var next = accumulated
            if let data { next.append(data) }
            if next.count >= (request.contentLength ?? 0) {
                completion(next)
            } else {
                self.receiveBody(connection: connection, accumulated: next,
                                 remaining: (request.contentLength ?? 0) - next.count,
                                 request: request, root: root, completion: completion)
            }
        }
    }

    private func route(request: WebDAVRequest, body: Data, connection: NWConnection, root: URL) {
        let path = safePath(root: root, rel: request.path)
        HotdogAccessManager.shared.grantForMutation(url: path)
        switch request.method {
        case "OPTIONS":
            respond(connection: connection, status: "200 OK", headers: [
                ("DAV", "1,2,3"),
                ("Allow", "OPTIONS,GET,HEAD,PROPFIND,PUT,MKCOL,DELETE,COPY,MOVE,PROPPATCH"),
                ("Content-Length", "0")], body: nil)
        case "PROPFIND":
            let depth = request.headers["depth"] ?? "infinity"
            let xml = propfindXML(path: path, root: root, depthOne: depth != "0")
            respond(connection: connection, status: "207 Multi-Status",
                    headers: [("Content-Type", "application/xml; charset=utf-8")], body: Data(xml.utf8))
        case "GET", "HEAD":
            serveGET(path: path, request: request, body: body, connection: connection, headOnly: request.method == "HEAD")
        case "PUT":
            do {
                try FileManager.default.createDirectory(at: path.deletingLastPathComponent(),
                                                        withIntermediateDirectories: true)
                try body.write(to: path, options: .atomic)
                respond(connection: connection, status: "201 Created", headers: [("Content-Length", "0")], body: nil)
            } catch {
                respond(connection: connection, status: "500 Internal Server Error",
                        headers: [("Content-Length", "0")], body: nil)
            }
        case "MKCOL":
            do {
                try FileManager.default.createDirectory(at: path, withIntermediateDirectories: true)
                respond(connection: connection, status: "201 Created", headers: [("Content-Length", "0")], body: nil)
            } catch {
                respond(connection: connection, status: "405 Method Not Allowed", headers: [("Content-Length", "0")], body: nil)
            }
        case "DELETE":
            do { try FileManager.default.removeItem(at: path)
                respond(connection: connection, status: "204 No Content", headers: [("Content-Length", "0")], body: nil)
            } catch {
                respond(connection: connection, status: "404 Not Found", headers: [("Content-Length", "0")], body: nil)
            }
        case "COPY", "MOVE":
            guard let destHeader = request.headers["destination"],
                  let destURL = URL(string: destHeader) else {
                respond(connection: connection, status: "403 Forbidden", headers: [("Content-Length", "0")], body: nil)
                return
            }
            let dest = self.safePath(root: root, rel: destURL.path)
            HotdogAccessManager.shared.grantForMutation(url: dest)
            do {
                try FileManager.default.createDirectory(at: dest.deletingLastPathComponent(), withIntermediateDirectories: true)
                if request.method == "COPY" { try FileManager.default.copyItem(at: path, to: dest) }
                else { try FileManager.default.moveItem(at: path, to: dest) }
                respond(connection: connection, status: "201 Created", headers: [("Content-Length", "0")], body: nil)
            } catch {
                respond(connection: connection, status: "403 Forbidden", headers: [("Content-Length", "0")], body: nil)
            }
        case "PROPPATCH":
            respond(connection: connection, status: "207 Multi-Status", headers: [("Content-Length", "0")], body: nil)
        default:
            respond(connection: connection, status: "501 Not Implemented", headers: [("Content-Length", "0")], body: nil)
        }
    }

    private func serveGET(path: URL, request: WebDAVRequest, body: Data, connection: NWConnection, headOnly: Bool) {
        var isDir: ObjCBool = false
        guard FileManager.default.fileExists(atPath: path.path, isDirectory: &isDir) else {
            respond(connection: connection, status: "404 Not Found", headers: [], body: nil); return
        }
        if isDir.boolValue {
            let html = directoryHTML(path: path)
            respond(connection: connection, status: "200 OK",
                    headers: [("Content-Type", "text/html; charset=utf-8")],
                    body: headOnly ? nil : Data(html.utf8))
            return
        }
        let attrs = try? FileManager.default.attributesOfItem(atPath: path.path)
        let size = (attrs?[.size] as? NSNumber)?.int64Value ?? 0
        let mime = mime(for: path.pathExtension)
        var headers: [(String, String)] = [("Content-Type", mime), ("Content-Length", String(size))]
        if let date = attrs?[.modificationDate] as? Date { headers.append(("Last-Modified", httpDate(date))) }
        if headOnly { respond(connection: connection, status: "200 OK", headers: headers, body: nil); return }
        do {
            let data = try Data(contentsOf: path, options: .mappedIfSafe)
            respond(connection: connection, status: "200 OK", headers: headers, body: data)
        } catch {
            respond(connection: connection, status: "500 Internal Server Error", headers: [], body: nil)
        }
    }

    // MARK: WebDAV XML

    private func propfindXML(path: URL, root: URL, depthOne: Bool) -> String {
        var entries: [URL] = [path]
        if depthOne,
           let kids = try? FileManager.default.contentsOfDirectory(at: path, includingPropertiesForKeys: nil) {
            entries.append(contentsOf: kids)
        }
        var xml = #"<?xml version="1.0" encoding="utf-8"?><D:multistatus xmlns:D="DAV:">"#
        for url in entries {
            let rel = "/" + url.path.dropFirst(root.path.count).trimmingCharacters(in: CharacterSet(charactersIn: "/"))
            let attrs = try? FileManager.default.attributesOfItem(atPath: url.path)
            let isDir = (attrs?[.type] as? FileAttributeType) == .typeDirectory
            let size = (attrs?[.size] as? NSNumber)?.int64Value ?? 0
            let date = attrs?[.modificationDate] as? Date ?? Date()
            xml += "<D:response><D:href>\(escape(rel))</D:href><D:propstat><D:prop>"
            xml += "<D:displayname>\(escape(url.lastPathComponent))</D:displayname>"
            xml += "<D:getcontentlength>\(size)</D:getcontentlength>"
            xml += "<D:getlastmodified>\(httpDate(date))</D:getlastmodified>"
            xml += isDir ? "<D:resourcetype><D:collection/></D:resourcetype>" : "<D:resourcetype/>"
            xml += "</D:prop><D:status>HTTP/1.1 200 OK</D:status></D:propstat></D:response>"
        }
        xml += "</D:multistatus>"
        return xml
    }

    private func directoryHTML(path: URL) -> String {
        let kids = (try? FileManager.default.contentsOfDirectory(at: path, includingPropertiesForKeys: nil)) ?? []
        var html = "<!doctype html><html><head><meta charset='utf-8'><title>FileDeck WebDAV</title>"
        html += "<style>body{background:#0b0b10;color:#eee;font-family:-apple-system,sans-serif;margin:2rem}a{color:#7aa2ff;display:block;padding:6px 0}</style></head><body>"
        html += "<h2>📁 \(escape(path.lastPathComponent))</h2>"
        if path.path != "/" && path.path.count > 1 { html += "<a href='../'>⬆ Parent folder</a>" }
        for k in kids.sorted(by: { $0.lastPathComponent < $1.lastPathComponent }) {
            let name = escape(k.lastPathComponent)
            let isDir = (try? k.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true
            html += "<a href='\(name.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? name)'>\(isDir ? "📁 " : "📄 ")\(name)</a>"
        }
        html += "</body></html>"
        return html
    }

    // MARK: Response writer

    private func respond(connection: NWConnection, status: String, headers: [(String, String)], body: Data?) {
        var head = "HTTP/1.1 \(status)\r\n"
        var allHeaders = headers
        if !headers.contains(where: { $0.0.lowercased() == "content-length" }) {
            allHeaders.append(("Content-Length", String(body?.count ?? 0)))
        }
        allHeaders.append(("Connection", "close"))
        for (k, v) in allHeaders { head += "\(k): \(v)\r\n" }
        head += "\r\n"
        var out = Data(head.utf8)
        if let body { out.append(body) }
        connection.send(content: out, completion: .contentProcessed { _ in
            connection.cancel()
        })
    }

    // MARK: Helpers

    private func safePath(root: URL, rel: String) -> URL {
        let decoded = rel.removingPercentEncoding ?? rel
        let cleaned = decoded.hasPrefix("/") ? String(decoded.dropFirst()) : decoded
        let url = root.appendingPathComponent(cleaned).standardizedFileURL
        let base = root.standardizedFileURL.path
        if url.path.hasPrefix(base) { return url }
        return root
    }

    private func mime(for ext: String) -> String {
        switch ext.lowercased() {
        case "html","htm": return "text/html; charset=utf-8"
        case "txt","md","log","csv","json","plist","conf","sh": return "text/plain; charset=utf-8"
        case "png": return "image/png"; case "jpg","jpeg": return "image/jpeg"
        case "gif": return "image/gif"; case "webp": return "image/webp"
        case "mp4","m4v": return "video/mp4"; case "mov": return "video/quicktime"
        case "mp3","m4a": return "audio/mpeg"; case "wav": return "audio/wav"
        case "pdf": return "application/pdf"
        case "zip": return "application/zip"; case "gz": return "application/gzip"
        default: return "application/octet-stream"
        }
    }

    private func httpDate(_ date: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone(identifier: "GMT")
        f.dateFormat = "EEE, dd MMM yyyy HH:mm:ss 'GMT'"
        return f.string(from: date)
    }

    private func escape(_ s: String) -> String {
        s.replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
            .replacingOccurrences(of: "\"", with: "&quot;")
    }
}

enum WebDAVError: LocalizedError {
    case invalidPort(Int)
    var errorDescription: String? { "Port must be 1024–65535." }
}

/// Minimal parsed HTTP request.
struct WebDAVRequest {
    let method: String
    let path: String
    let headers: [String: String]
    let contentLength: Int?

    init?(data: Data) {
        guard let text = String(data: data, encoding: .utf8) else { return nil }
        let lines = text.components(separatedBy: "\r\n")
        guard let first = lines.first else { return nil }
        let parts = first.split(separator: " ")
        guard parts.count >= 2 else { return nil }
        method = String(parts[0]); path = String(parts[1])
        var headers: [String: String] = [:]
        for line in lines.dropFirst() {
            guard let r = line.range(of: ":") else { continue }
            let key = String(line[..<r.lowerBound]).lowercased().trimmingCharacters(in: .whitespaces)
            let value = String(line[r.upperBound...]).trimmingCharacters(in: .whitespaces)
            headers[key] = value
        }
        contentLength = min(max(Int(headers["content-length"] ?? "0") ?? 0, 0), 512 * 1024 * 1024)
        self.headers = headers
    }

    func authorized(user: String, password: String) -> Bool {
        guard let auth = headers["authorization"] else { return false }
        let token = auth.hasPrefix("Basic ") ? String(auth.dropFirst(6)) : auth
        guard let data = Data(base64Encoded: token),
              let decoded = String(data: data, encoding: .utf8) else { return false }
        let pair = decoded.split(separator: ":", maxSplits: 1).map(String.init)
        return pair.first == user && pair.last == password
    }
}
