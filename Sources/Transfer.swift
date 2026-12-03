// mKOBO — envoi : téléchargement, conversion KEPUB (kepubify s'il est présent), dépôt sur un appareil (disque ou MTP), dans le dossier Google Drive ou dans le partage Wi-Fi.
import AppKit
import Foundation

enum JobError: LocalizedError {
    case noFile, noDevice, noAudio, noDrive, badFile, copy(String), kepub(String)
    var errorDescription: String? {
        switch self {
        case .noFile: L.t("err.nofile")
        case .noDevice: L.t("err.nodevice")
        case .noAudio: L.t("err.noaudio")
        case .noDrive: L.t("err.nodrive")
        case .badFile: L.t("err.badfile")
        case .copy(let s): L.t("err.copy", s)
        case .kepub(let s): L.t("err.kepub", s)
        }
    }
}

/// Téléchargements avec progression (URLSession à délégué).
final class Downloader: NSObject, URLSessionDownloadDelegate, @unchecked Sendable {
    static let shared = Downloader()
    private var session: URLSession!
    private let lock = NSLock()
    private var handlers: [Int: (progress: (Double) -> Void, cont: CheckedContinuation<URL, Error>, ext: String)] = [:]

    override init() {
        super.init()
        let c = URLSessionConfiguration.default
        c.timeoutIntervalForRequest = 90
        c.timeoutIntervalForResource = 3600
        c.httpAdditionalHeaders = ["User-Agent": "mKOBO/0.1 (+https://github.com/starbudweiser/mKOBO)"]
        session = URLSession(configuration: c, delegate: self, delegateQueue: nil)
    }

    /// Project Gutenberg : si gutenberg.org est en maintenance (503), repli sur le miroir officiel pglaf.org.
    static func gutenbergMirror(_ url: URL) -> URL? {
        guard url.host?.hasSuffix("gutenberg.org") == true else { return nil }
        let id = url.path.range(of: #"(?<=ebooks/)\d+|(?<=epub/)\d+"#, options: .regularExpression).map { String(url.path[$0]) }
        guard let id, !id.isEmpty, id.allSatisfy(\.isNumber) else { return nil }
        return URL(string: "https://gutenberg.pglaf.org/cache/epub/\(id)/pg\(id)-images.epub")
    }

    func download(_ url: URL, ext: String, progress: @escaping (Double) -> Void) async throws -> URL {
        do { return try await fetch(url, ext: ext, progress: progress) }
        catch {
            guard let mirror = Self.gutenbergMirror(url) else { throw error }
            return try await fetch(mirror, ext: ext, progress: progress)
        }
    }

    private func fetch(_ url: URL, ext: String, progress: @escaping (Double) -> Void) async throws -> URL {
        try await withCheckedThrowingContinuation { cont in
            let t = session.downloadTask(with: url)
            lock.lock(); handlers[t.taskIdentifier] = (progress, cont, ext); lock.unlock()
            t.resume()
        }
    }

    private func take(_ id: Int) -> (progress: (Double) -> Void, cont: CheckedContinuation<URL, Error>, ext: String)? {
        lock.lock(); defer { lock.unlock() }
        return handlers.removeValue(forKey: id)
    }

    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didWriteData bytesWritten: Int64, totalBytesWritten: Int64, totalBytesExpectedToWrite: Int64) {
        guard totalBytesExpectedToWrite > 0 else { return }
        lock.lock(); let h = handlers[downloadTask.taskIdentifier]; lock.unlock()
        h?.progress(Double(totalBytesWritten) / Double(totalBytesExpectedToWrite))
    }

    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didFinishDownloadingTo location: URL) {
        guard let h = take(downloadTask.taskIdentifier) else { return }
        let code = (downloadTask.response as? HTTPURLResponse)?.statusCode ?? 0
        guard (200..<300).contains(code) else { h.cont.resume(throwing: NetError.http(code)); return }
        do {
            let dir = FileManager.default.temporaryDirectory.appendingPathComponent("mKOBO", isDirectory: true)
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            let dest = dir.appendingPathComponent(UUID().uuidString + "." + h.ext)
            try FileManager.default.moveItem(at: location, to: dest)
            h.cont.resume(returning: dest)
        } catch { h.cont.resume(throwing: error) }
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        guard let error, let h = take(task.taskIdentifier) else { return }
        h.cont.resume(throwing: error)
    }
}

enum Kepubify {
    /// Outil de conversion EPUB → KEPUB : dans l'appli, ou installé (Homebrew).
    static var path: String? {
        let candidates = [Bundle.main.resourcePath.map { $0 + "/kepubify" }, Components.binDir.appendingPathComponent("kepubify").path, "/opt/homebrew/bin/kepubify", "/usr/local/bin/kepubify"].compactMap { $0 }
        return candidates.first { FileManager.default.isExecutableFile(atPath: $0) }
    }

    static func convert(_ input: URL) async throws -> URL {
        guard let tool = path else { throw JobError.kepub("kepubify") }
        return try await Task.detached {
            let out = FileManager.default.temporaryDirectory.appendingPathComponent("mKOBO/k-" + UUID().uuidString, isDirectory: true)
            try FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
            let p = Process(), pipe = Pipe()
            p.executableURL = URL(fileURLWithPath: tool); p.arguments = ["-o", out.path, input.path]
            p.standardOutput = pipe; p.standardError = pipe
            try p.run()
            let data = pipe.fileHandleForReading.readDataToEndOfFile(); p.waitUntilExit()
            guard p.terminationStatus == 0,
                  let f = (try? FileManager.default.contentsOfDirectory(at: out, includingPropertiesForKeys: nil))?.first(where: { $0.lastPathComponent.hasSuffix(".kepub.epub") })
            else { throw JobError.kepub(String(decoding: data, as: UTF8.self).prefix(160).description) }
            return f
        }.value
    }
}

enum Naming {
    static func clean(_ s: String) -> String {
        let bad = CharacterSet(charactersIn: "/\\:?%*|\"<>\n\r\t")
        let t = s.components(separatedBy: bad).joined(separator: "-").trimmingCharacters(in: .whitespaces.union(CharacterSet(charactersIn: ".")))
        return String(t.prefix(110))
    }
    /// Nom réduit à l'ASCII : le lecteur audio de la Kobo gère mal les caractères accentués.
    static func ascii(_ s: String) -> String {
        let spelled = s.replacingOccurrences(of: "’", with: "'").replacingOccurrences(of: "—", with: "-").replacingOccurrences(of: "œ", with: "oe").replacingOccurrences(of: "æ", with: "ae")
        let latin = (spelled.applyingTransform(.toLatin, reverse: false) ?? spelled).folding(options: .diacriticInsensitive, locale: nil)
        let out = String(latin.unicodeScalars.filter { $0.isASCII }.map(Character.init)).trimmingCharacters(in: .whitespaces)
        return out.isEmpty || out.hasPrefix(".") ? "audiobook" + out : out
    }
    static func fileName(_ b: Book, ext: String) -> String {
        let base = Prefs.nameWithAuthor && !b.author.isEmpty ? "\(b.author) - \(b.title)" : b.title
        return clean(base) + "." + ext
    }
}

extension Store {
    /// Choix du fichier à envoyer : EPUB d'abord, puis BD, puis PDF ; pour un appareil, seulement ce que son profil lit.
    static func pick(_ files: [FileOption], for profile: Profile?) -> FileOption? {
        for ext in ["epub", "cbz", "cbr", "pdf", "zip"] { if let f = files.first(where: { $0.ext == ext }), profile?.accepts(f) ?? true { return f } }
        return profile == nil ? files.first : nil
    }

    func driveFolder(_ book: Book) throws -> URL {
        guard let p = Prefs.drivePath, FileManager.default.fileExists(atPath: p) else { throw JobError.noDrive }
        var root = URL(fileURLWithPath: p, isDirectory: true)
        if Prefs.classifyByAuthor { root.appendPathComponent(Naming.clean(book.author.isEmpty ? L.t("job.unknownAuthor") : book.author), isDirectory: true) }
        do { try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true) } catch { throw JobError.copy(error.localizedDescription) }
        return root
    }

    /// Nom affiché d'une destination.
    func label(_ dest: Destination) -> String {
        switch dest {
        case .device(let id): DeviceMonitor.shared.reader(id)?.name ?? L.t("err.nodevice")
        case .drive: "Drive"
        case .wifi: "Wi-Fi"
        }
    }

    func send(to dest: Destination) { send(to: [dest]) }

    /// Une destination par appareil (« Tous les appareils branchés » en donne plusieurs).
    func send(to dests: [Destination]) {
        let picked = selection.values.sorted { $0.title < $1.title }
        guard !picked.isEmpty, !dests.isEmpty else { return }
        if dests.count == 1, case .device(let id) = dests[0] { Prefs.lastTarget = id }
        jobs.removeAll { $0.stage == .done || $0.stage == .failed }
        for d in dests { jobs += picked.map { Job(book: $0, dest: d) } }
        selection = [:]
        showJobs = true
        startRunner()
    }

    func retry(_ id: UUID) { update(id) { $0.stage = .waiting; $0.error = nil; $0.progress = 0 }; startRunner() }
    func clearFinished() { jobs.removeAll { $0.stage == .done || $0.stage == .failed } }

    private func update(_ id: UUID, _ change: (inout Job) -> Void) {
        if let i = jobs.firstIndex(where: { $0.id == id }) { change(&jobs[i]) }
    }

    private func startRunner() {
        guard runner == nil else { return }
        runner = Task {
            while let job = jobs.first(where: { $0.stage == .waiting }) { await run(job) }
            runner = nil
            fetched.values.forEach { try? FileManager.default.removeItem(at: $0) }
            fetched = [:]
        }
    }

    /// BD en images : télécharge chaque page puis les range dans un CBZ (001.jpg, 002.jpg…).
    private func buildComic(_ pages: [URL], id: UUID, temps: inout [URL]) async throws -> URL {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("mKOBO-cbz-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        temps.append(dir)
        for (i, u) in pages.enumerated() {
            let tmp = try await Downloader.shared.download(u, ext: "jpg") { _ in }
            try FileManager.default.moveItem(at: tmp, to: dir.appendingPathComponent(String(format: "%03d.", i + 1) + (u.pathExtension.isEmpty ? "jpg" : u.pathExtension)))
            update(id) { $0.progress = Double(i + 1) / Double(pages.count) }
        }
        let out = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".cbz")
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/zip")
        p.currentDirectoryURL = dir
        p.arguments = ["-q", "-0", "-r", out.path, "."]
        try p.run(); p.waitUntilExit()
        guard p.terminationStatus == 0 else { throw JobError.badFile }
        return out
    }

    /// Livre audio pour la Kobo : zip de MP3 à plat, noms sans accents, à renommer en .mp3z (lecteur non officiel de la liseuse).
    nonisolated static func flatAudioZip(_ zip: URL) throws -> URL {
        let fm = FileManager.default
        let work = fm.temporaryDirectory.appendingPathComponent("mKOBO-mp3z-\(UUID().uuidString)", isDirectory: true)
        let raw = work.appendingPathComponent("raw", isDirectory: true), flat = work.appendingPathComponent("flat", isDirectory: true)
        defer { try? fm.removeItem(at: work) }
        try fm.createDirectory(at: raw, withIntermediateDirectories: true)
        try fm.createDirectory(at: flat, withIntermediateDirectories: true)
        func tool(_ path: String, _ args: [String]) throws {
            let p = Process()
            p.executableURL = URL(fileURLWithPath: path); p.arguments = args
            try p.run(); p.waitUntilExit()
            guard p.terminationStatus == 0 else { throw JobError.badFile }
        }
        let tracks = try audioTracks(zip, into: raw)
        var outputs: [String] = []
        for (i, u) in tracks.enumerated() {
            var dest = flat.appendingPathComponent(Naming.ascii(u.lastPathComponent))
            if fm.fileExists(atPath: dest.path) { dest = flat.appendingPathComponent(String(format: "%03d-", i + 1) + dest.lastPathComponent) }
            try fm.moveItem(at: u, to: dest); outputs.append(dest.path)
        }
        let out = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".mp3z")
        try tool("/usr/bin/zip", ["-q", "-0", "-j", out.path] + outputs)
        return out
    }

    /// Décompresse un zip audio et rend ses pistes MP3 dans l'ordre.
    nonisolated static func audioTracks(_ zip: URL, into folder: URL) throws -> [URL] {
        let fm = FileManager.default
        try fm.createDirectory(at: folder, withIntermediateDirectories: true)
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/ditto"); p.arguments = ["-x", "-k", zip.path, folder.path]
        try p.run(); p.waitUntilExit()
        guard p.terminationStatus == 0 else { throw JobError.badFile }
        var tracks: [URL] = []
        let en = fm.enumerator(at: folder, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles])
        while let u = en?.nextObject() as? URL { if u.pathExtension.lowercased() == "mp3" { tracks.append(u) } }
        tracks.sort { $0.path.localizedStandardCompare($1.path) == .orderedAscending }
        guard !tracks.isEmpty else { throw JobError.badFile }
        return tracks
    }

    /// Appareil : conversion selon son profil (KEPUB, livre audio), puis dépôt par son transport (disque ou MTP).
    private func sendToDevice(_ source: URL, ext source_ext: String, job: Job, reader rid: String, temps: inout [URL]) async throws {
        guard let r = DeviceMonitor.shared.reader(rid), r.state == .ready else { throw JobError.noDevice }
        let id = job.id, book = job.book, p = r.profile
        var file = source, ext = source_ext
        if ext == "epub", p.kepub, Prefs.kepub, Kepubify.path != nil {
            update(id) { $0.stage = .convert; $0.progress = 0 }
            file = try await Kepubify.convert(file); temps.append(file); ext = "kepub.epub"
        }
        let audio = book.kind == .audio && ext == "zip"
        let ascii = audio && p.audio == .mp3z   // le lecteur audio de la Kobo gère mal les accents
        var path = r.basePath(book.kind)
        if Prefs.classifyByAuthor {
            let author = Naming.clean(book.author.isEmpty ? L.t("job.unknownAuthor") : book.author)
            path.append(ascii ? Naming.ascii(author) : author)
        }
        var files: [(url: URL, name: String)] = [(file, Naming.fileName(book, ext: ext))]
        if audio {
            update(id) { $0.stage = .convert; $0.progress = 0.5 }
            switch p.audio {
            case .none: throw JobError.noAudio
            case .mp3z:
                let zip = file
                file = try await Task.detached { try Store.flatAudioZip(zip) }.value; temps.append(file)
                files = [(file, Naming.ascii(Naming.fileName(book, ext: "mp3z")))]
            case .tracks:
                let dir = FileManager.default.temporaryDirectory.appendingPathComponent("mKOBO-audio-\(UUID().uuidString)", isDirectory: true)
                temps.append(dir)
                let zip = file
                let tracks = try await Task.detached { try Store.audioTracks(zip, into: dir) }.value
                var used: Set<String> = []
                files = tracks.enumerated().map { i, u in
                    var name = Naming.clean(u.deletingPathExtension().lastPathComponent) + ".mp3"
                    if !used.insert(name.lowercased()).inserted { name = String(format: "%03d-", i + 1) + name; used.insert(name.lowercased()) }
                    return (u, name)
                }
                path.append(Naming.clean(Prefs.nameWithAuthor && !book.author.isEmpty ? "\(book.author) - \(book.title)" : book.title))
            }
        }
        update(id) { $0.stage = .copy; $0.progress = 0 }
        let send = files, dest = path
        let progress: @Sendable (Double) -> Void = { v in Task { @MainActor in Store.shared.progressCopy(id, v) } }
        try await DeviceIO.run {
            guard let t = DeviceMonitor.transport(r) else { throw TransportError.gone }
            try t.put(send, in: dest, progress: progress)
        }
        let last = files[0].name
        update(id) { $0.finalURL = URL(fileURLWithPath: "/" + last) }
    }

    func progressCopy(_ id: UUID, _ v: Double) { if jobs.first(where: { $0.id == id })?.stage == .copy { update(id) { $0.progress = v } } }

    private func run(_ job: Job) async {
        let id = job.id
        update(id) { $0.stage = .resolving }
        var temps: [URL] = []
        defer { temps.forEach { try? FileManager.default.removeItem(at: $0) } }
        do {
            var files = job.book.files
            if job.book.lazyFiles { files = try await Providers.provider(job.book.source).files(for: job.book) }
            var profile: Profile?
            if case .device(let rid) = job.dest {
                guard let r = DeviceMonitor.shared.reader(rid), r.state == .ready else { throw JobError.noDevice }
                profile = r.profile
            }
            guard let opt = Self.pick(files, for: profile) else { throw job.book.kind == .audio ? JobError.noAudio : JobError.noFile }
            update(id) { $0.stage = .download }
            var file: URL
            if let local = opt.url.isFileURL ? opt.url : fetched[opt.url], FileManager.default.fileExists(atPath: local.path) {   // boutique, ou déjà téléchargé
                let copy = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + "." + opt.ext)
                try FileManager.default.copyItem(at: local, to: copy)
                file = copy
            } else {
                if opt.parts.isEmpty {
                    file = try await Downloader.shared.download(opt.url, ext: opt.ext) { p in Task { @MainActor in self.update(id) { $0.progress = p } } }
                } else {
                    file = try await buildComic(opt.parts, id: id, temps: &temps)
                }
                if jobs.contains(where: { $0.id != id && $0.stage == .waiting && $0.book.id == job.book.id }) {
                    let keep = FileManager.default.temporaryDirectory.appendingPathComponent("keep-" + UUID().uuidString + "." + opt.ext)
                    try? FileManager.default.copyItem(at: file, to: keep)
                    fetched[opt.url] = keep
                }
            }
            temps.append(file)
            if ["epub", "cbz", "zip"].contains(opt.ext) {
                let head = try FileHandle(forReadingFrom: file).read(upToCount: 4) ?? Data()
                if head.prefix(2) != Data("PK".utf8) { throw JobError.badFile }
            }
            switch job.dest {
            case .device(let rid):
                try await sendToDevice(file, ext: opt.ext, job: job, reader: rid, temps: &temps)
            case .wifi:
                update(id) { $0.stage = .copy; $0.progress = 0.5 }
                try Share.shared.add(file, ext: opt.ext, book: job.book)
            case .drive:
                update(id) { $0.stage = .copy; $0.progress = 0.5 }
                let target = try driveFolder(job.book).appendingPathComponent(Naming.fileName(job.book, ext: opt.ext))
                let from = file
                do {
                    try await Task.detached {   // un livre audio pèse lourd : copie hors du fil principal
                        if FileManager.default.fileExists(atPath: target.path) { try FileManager.default.removeItem(at: target) }
                        try FileManager.default.copyItem(at: from, to: target)
                    }.value
                } catch { throw JobError.copy(error.localizedDescription) }
                update(id) { $0.finalURL = target }
            }
            update(id) { $0.stage = .done; $0.progress = 1 }
        } catch {
            update(id) { $0.stage = .failed; $0.error = error.localizedDescription }
        }
        if case .device(let rid) = job.dest {
            let left = jobs.contains { $0.dest == job.dest && $0.stage.rawValue < Stage.done.rawValue }
            if !left {
                DeviceMonitor.shared.rescan(rid)
                if Prefs.ejectAfter, jobs.contains(where: { $0.dest == job.dest && $0.stage == .done }) { DeviceMonitor.shared.eject(rid) }
            }
        }
        DeviceMonitor.shared.refresh()
    }
}
