// mKOBO — partage Wi-Fi : le Mac sert les titres choisis sur le réseau local (page web simple et catalogue OPDS).
// Éteint par défaut, protégé par un code, ne sert que les titres partagés et s'arrête seul après 30 minutes.
import AppKit
import CoreImage
import Network

/// État lu par le serveur, hors du fil principal.
final class ShareState: @unchecked Sendable {
    struct Item: Identifiable, Sendable { let id: String; let title: String; let author: String; let ext: String; let url: URL; let size: Int64; var fileName: String }
    private let lock = NSLock()
    private var _items: [Item] = []
    private var _code = ""
    var items: [Item] { lock.lock(); defer { lock.unlock() }; return _items }
    var code: String { lock.lock(); defer { lock.unlock() }; return _code }
    func set(items: [Item]? = nil, code: String? = nil) { lock.lock(); if let items { _items = items }; if let code { _code = code }; lock.unlock() }
}

@MainActor
final class Share: ObservableObject {
    static let shared = Share()
    @Published private(set) var items: [ShareState.Item] = []
    @Published private(set) var running = false
    @Published private(set) var code = ""
    @Published private(set) var port: UInt16 = 8484
    @Published private(set) var stopAt: Date?
    @Published var showSheet = false
    private let state = ShareState()
    private var listener: NWListener?
    private var stopTimer: Timer?
    private let queue = DispatchQueue(label: "mkobo.share")
    private let dir = FileManager.default.temporaryDirectory.appendingPathComponent("mKOBO-share", isDirectory: true)
    static let lifetime: TimeInterval = 30 * 60

    var host: String { Self.localIP() ?? "?" }
    var address: String { "\(host):\(port)" }
    var pageURL: String { "http://\(address)/?code=\(code)" }

    /// Ajoute un titre au partage (le fichier est copié) et démarre le serveur s'il ne tourne pas.
    func add(_ file: URL, ext: String, book: Book) throws {
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let id = String(UUID().uuidString.prefix(8)).lowercased()
        let dest = dir.appendingPathComponent(id + "." + ext)
        try FileManager.default.copyItem(at: file, to: dest)
        let size = (try? FileManager.default.attributesOfItem(atPath: dest.path)[.size] as? Int64) ?? 0
        items.removeAll { $0.title == book.title && $0.author == book.author }
        items.append(.init(id: id, title: book.title, author: book.author, ext: ext, url: dest, size: size, fileName: Naming.fileName(book, ext: ext)))
        state.set(items: items)
        start()
    }

    func start() {
        if listener == nil {
            code = String(format: "%04d", Int.random(in: 0...9999))
            state.set(code: code)
            listen(on: 8484)
        }
        stopAt = Date().addingTimeInterval(Self.lifetime)
        stopTimer?.invalidate()
        stopTimer = Timer.scheduledTimer(withTimeInterval: Self.lifetime, repeats: false) { _ in Task { @MainActor in Share.shared.stop() } }
    }

    func stop() {
        listener?.cancel(); listener = nil
        stopTimer?.invalidate(); stopTimer = nil
        running = false; stopAt = nil; items = []
        state.set(items: [])
        try? FileManager.default.removeItem(at: dir)
    }

    private func listen(on wanted: UInt16?) {
        guard let l = try? NWListener(using: .tcp, on: wanted.flatMap { NWEndpoint.Port(rawValue: $0) } ?? .any) else { return }
        listener = l
        let state = self.state
        l.newConnectionHandler = { c in ShareServer(connection: c, state: state).start() }
        l.stateUpdateHandler = { [weak self] s in
            Task { @MainActor in
                guard let self, self.listener === l else { return }
                switch s {
                case .ready: self.port = l.port?.rawValue ?? 0; self.running = true
                case .failed: l.cancel(); self.listener = nil; self.running = false; if wanted != nil { self.listen(on: nil) }   // port occupé : un autre
                default: break
                }
            }
        }
        l.start(queue: queue)
    }

    static func localIP() -> String? {
        var list: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&list) == 0, let first = list else { return nil }
        defer { freeifaddrs(list) }
        var found: [(String, String)] = []
        for p in sequence(first: first, next: { $0.pointee.ifa_next }) {
            guard let a = p.pointee.ifa_addr, a.pointee.sa_family == UInt8(AF_INET), (p.pointee.ifa_flags & UInt32(IFF_LOOPBACK)) == 0, (p.pointee.ifa_flags & UInt32(IFF_UP)) != 0 else { continue }
            var host = [CChar](repeating: 0, count: Int(NI_MAXHOST))
            guard getnameinfo(a, socklen_t(a.pointee.sa_len), &host, socklen_t(host.count), nil, 0, NI_NUMERICHOST) == 0 else { continue }
            let ip = String(cString: host)
            if !ip.hasPrefix("169.254") { found.append((String(cString: p.pointee.ifa_name), ip)) }
        }
        return (found.first { $0.0.hasPrefix("en") } ?? found.first)?.1
    }

    /// Code QR de l'adresse de la page (à photographier avec la liseuse ou un téléphone).
    func qr() -> NSImage? {
        guard let f = CIFilter(name: "CIQRCodeGenerator") else { return nil }
        f.setValue(Data(pageURL.utf8), forKey: "inputMessage")
        f.setValue("M", forKey: "inputCorrectionLevel")
        guard let out = f.outputImage?.transformed(by: CGAffineTransform(scaleX: 8, y: 8)) else { return nil }
        let rep = NSCIImageRep(ciImage: out)
        let img = NSImage(size: rep.size)
        img.addRepresentation(rep)
        return img
    }
}

/// Une connexion HTTP : une requête, une réponse, puis fermeture.
final class ShareServer: @unchecked Sendable {
    private let c: NWConnection
    private let state: ShareState
    private var buffer = Data()
    init(connection: NWConnection, state: ShareState) { c = connection; self.state = state }

    func start() {
        c.start(queue: DispatchQueue(label: "mkobo.share.conn"))
        receive()
    }

    private func receive() {
        c.receive(minimumIncompleteLength: 1, maximumLength: 65536) { data, _, done, error in
            if let data { self.buffer.append(data) }
            if let end = self.buffer.range(of: Data("\r\n\r\n".utf8)) { self.respond(String(decoding: self.buffer[..<end.lowerBound], as: UTF8.self)); return }
            if done || error != nil || self.buffer.count > 32_768 { self.c.cancel(); return }
            self.receive()
        }
    }

    private func respond(_ head: String) {
        let lines = head.components(separatedBy: "\r\n")
        let parts = (lines.first ?? "").split(separator: " ")
        guard parts.count >= 2, parts[0] == "GET" || parts[0] == "HEAD" else { return send(405, "text/plain", Data("405".utf8)) }
        var headers: [String: String] = [:]
        for l in lines.dropFirst() { if let i = l.firstIndex(of: ":") { headers[l[..<i].lowercased()] = l[l.index(after: i)...].trimmingCharacters(in: .whitespaces) } }
        let comps = URLComponents(string: String(parts[1]))
        let path = comps?.path ?? "/"
        let code = state.code
        let given = comps?.queryItems?.first { $0.name == "code" }?.value
        var authorized = given == code
        if !authorized, let auth = headers["authorization"], auth.hasPrefix("Basic "),
           let decoded = Data(base64Encoded: String(auth.dropFirst(6))).map({ String(decoding: $0, as: UTF8.self) }) {
            authorized = decoded.split(separator: ":", maxSplits: 1).last.map(String.init) == code
        }
        let items = state.items
        switch true {
        case path == "/":
            send(200, "text/html; charset=utf-8", Data((authorized ? listPage(items, code) : codePage(wrong: given != nil)).utf8))
        case path == "/opds" || path == "/opds/":
            guard authorized else { return send(401, "text/plain", Data("401".utf8), extra: ["WWW-Authenticate": "Basic realm=\"mKOBO\""]) }
            send(200, "application/atom+xml;profile=opds-catalog;kind=acquisition", Data(feed(items, code).utf8))
        case path.hasPrefix("/f/"):
            let p = path.split(separator: "/").map(String.init)   // f, code, id, nom
            guard p.count >= 3, p[1] == code, let item = items.first(where: { $0.id == p[2] }) else { return send(404, "text/plain", Data("404".utf8)) }
            sendFile(item, head: parts[0] == "HEAD")
        default:
            send(404, "text/plain", Data("404".utf8))
        }
    }

    private static func esc(_ s: String) -> String {
        s.replacingOccurrences(of: "&", with: "&amp;").replacingOccurrences(of: "<", with: "&lt;").replacingOccurrences(of: ">", with: "&gt;").replacingOccurrences(of: "\"", with: "&quot;")
    }
    private static func link(_ i: ShareState.Item, _ code: String) -> String {
        "/f/\(code)/\(i.id)/" + (i.fileName.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed.subtracting(CharacterSet(charactersIn: "/"))) ?? i.id)
    }
    private static func mime(_ ext: String) -> String {
        switch ext { case "epub", "kepub.epub": "application/epub+zip"; case "pdf": "application/pdf"; case "cbz": "application/vnd.comicbook+zip"
        case "cbr": "application/vnd.comicbook-rar"; case "zip": "application/zip"; default: "application/octet-stream" }
    }
    private static let style = "<style>body{font-family:sans-serif;font-size:22px;margin:24px;line-height:1.4}a{color:#000}small{color:#444}input,button{font-size:24px;padding:8px}</style>"

    private func codePage(wrong: Bool) -> String {
        "<!doctype html><html><head><meta charset=utf-8><meta name=viewport content='width=device-width'><title>mKOBO</title>\(Self.style)</head><body><h1>mKOBO</h1>"
        + "<form method=get action='/'><p>\(Self.esc(L.t(wrong ? "share.web.wrong" : "share.web.code")))</p><input name=code inputmode=numeric size=6 autofocus> <button>OK</button></form></body></html>"
    }

    private func listPage(_ items: [ShareState.Item], _ code: String) -> String {
        let rows = items.map { i in
            "<p><a href='\(Self.link(i, code))'>\(Self.esc(i.title))</a><br><small>\(Self.esc([i.author, i.ext.uppercased(), ByteCountFormatter.string(fromByteCount: i.size, countStyle: .file)].filter { !$0.isEmpty }.joined(separator: " · ")))</small></p>"
        }.joined()
        return "<!doctype html><html><head><meta charset=utf-8><meta name=viewport content='width=device-width'><title>mKOBO</title>\(Self.style)</head><body><h1>mKOBO</h1>"
            + (items.isEmpty ? "<p>\(Self.esc(L.t("share.web.empty")))</p>" : rows) + "</body></html>"
    }

    private func feed(_ items: [ShareState.Item], _ code: String) -> String {
        let now = ISO8601DateFormatter().string(from: Date())
        let entries = items.map { i in
            "<entry><title>\(Self.esc(i.title))</title><author><name>\(Self.esc(i.author))</name></author><id>urn:mkobo:\(i.id)</id><updated>\(now)</updated>"
            + "<link rel='http://opds-spec.org/acquisition' href='\(Self.esc(Self.link(i, code)))' type='\(Self.mime(i.ext))'/></entry>"
        }.joined()
        return "<?xml version='1.0' encoding='utf-8'?><feed xmlns='http://www.w3.org/2005/Atom' xmlns:opds='http://opds-spec.org/2010/catalog'>"
            + "<id>urn:mkobo:share</id><title>mKOBO</title><updated>\(now)</updated>\(entries)</feed>"
    }

    private func header(_ status: Int, _ type: String, length: Int64, extra: [String: String] = [:]) -> Data {
        let text = [200: "OK", 401: "Unauthorized", 404: "Not Found", 405: "Method Not Allowed"][status] ?? "OK"
        var h = "HTTP/1.1 \(status) \(text)\r\nContent-Type: \(type)\r\nContent-Length: \(length)\r\nConnection: close\r\nCache-Control: no-store\r\n"
        for (k, v) in extra { h += "\(k): \(v)\r\n" }
        return Data((h + "\r\n").utf8)
    }

    private func send(_ status: Int, _ type: String, _ body: Data, extra: [String: String] = [:]) {
        c.send(content: header(status, type, length: Int64(body.count), extra: extra) + body, isComplete: true, completion: .contentProcessed { _ in self.c.cancel() })
    }

    private func sendFile(_ item: ShareState.Item, head: Bool) {
        guard let h = FileHandle(forReadingAtPath: item.url.path) else { return send(404, "text/plain", Data("404".utf8)) }
        let ascii = Naming.ascii(item.fileName).replacingOccurrences(of: "\"", with: "")
        let utf = item.fileName.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? ascii
        let disposition = ["Content-Disposition": "attachment; filename=\"\(ascii)\"; filename*=UTF-8''\(utf)"]
        c.send(content: header(200, Self.mime(item.ext), length: item.size, extra: disposition), completion: .contentProcessed { error in
            guard error == nil, !head else { h.closeFile(); self.c.cancel(); return }
            self.pump(h)
        })
    }

    private func pump(_ h: FileHandle) {
        let chunk = h.readData(ofLength: 1 << 20)
        if chunk.isEmpty { h.closeFile(); c.send(content: nil, isComplete: true, completion: .contentProcessed { _ in self.c.cancel() }); return }
        c.send(content: chunk, completion: .contentProcessed { error in
            if error == nil { self.pump(h) } else { h.closeFile(); self.c.cancel() }
        })
    }
}
