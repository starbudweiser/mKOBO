// mKOBO — tablette Android (Huion Note E) branchée en USB : macOS ne la monte pas comme un disque, on lui parle en MTP (libmtp).
import Foundation
import IOKit

struct TabletDevice: Equatable, Sendable {
    var model: String
    var firmware: String
    var free: Int64
    var total: Int64
}

enum TabletState: Equatable, Sendable {
    case none
    case locked                 // vue en USB, mais fichiers inaccessibles (écran verrouillé, autre appli sur le port)
    case ready(TabletDevice)
}

struct TabletNode: Sendable {
    var id: String
    var name: String
    var size: Int64
    var date: Date
    var isFolder: Bool
}

enum TabletError: LocalizedError {
    case gone, write(String)
    var errorDescription: String? {
        switch self {
        case .gone: L.t("err.notablet")
        case .write(let s): L.t("err.copy", s)
        }
    }
}

/// Les quelques gestes qu'on demande à une tablette ; `parent == nil` désigne la racine.
protocol TabletLink: AnyObject {
    func state() -> TabletState
    func children(of parent: String?) throws -> [TabletNode]
    func makeFolder(_ name: String, in parent: String?) throws -> String
    func delete(_ id: String) throws
    func upload(_ file: URL, as name: String, in parent: String, progress: @escaping (Double) -> Void) throws
}

/// Accès à la tablette, toujours sur la même file : libmtp ne supporte pas deux appels à la fois.
final class Tablet: @unchecked Sendable {
    static let shared = Tablet()
    private let queue = DispatchQueue(label: "mkobo.tablet", qos: .utility)
    private let link: TabletLink

    init(link: TabletLink? = nil) {
        // MKOBO_FAKE_TABLET=<dossier> : un dossier joue la tablette (essais sans l'appareil).
        self.link = link ?? ProcessInfo.processInfo.environment["MKOBO_FAKE_TABLET"].map { FolderLink(root: URL(fileURLWithPath: $0)) } ?? MTPLink()
    }

    private func run<T: Sendable>(_ work: @escaping @Sendable (TabletLink) throws -> T) async throws -> T {
        try await withCheckedThrowingContinuation { c in
            queue.async { c.resume(with: Result { try work(self.link) }) }
        }
    }

    func state() async -> TabletState { (try? await run { $0.state() }) ?? .none }

    /// Titres présents dans Books et Audiobooks (les dossiers standard d'Android).
    func books() async -> [DeviceBook] {
        (try? await run { link in
            let exts: Set<String> = ["epub", "kepub", "cbz", "cbr", "pdf", "mp3", "m4b"]
            var out: [DeviceBook] = []
            func walk(_ id: String, _ depth: Int) {
                guard depth < 5, out.count < 3000, let nodes = try? link.children(of: id) else { return }
                for n in nodes where !n.name.hasPrefix(".") {
                    if n.isFolder { walk(n.id, depth + 1) }
                    else if exts.contains((n.name as NSString).pathExtension.lowercased()) {
                        out.append(DeviceBook(name: (n.name as NSString).deletingPathExtension, url: URL(fileURLWithPath: "/tablet/\(n.id)/\(n.name)"), size: n.size, date: n.date))
                    }
                }
            }
            for n in try link.children(of: nil) where n.isFolder && ["Books", "Audiobooks"].contains(n.name) { walk(n.id, 0) }
            return out.sorted { $0.date > $1.date }
        }) ?? []
    }

    /// Envoie des fichiers dans un chemin de dossiers (créés au besoin) ; un fichier de même nom est remplacé.
    func send(_ files: [(url: URL, name: String)], to path: [String], progress: @escaping @Sendable (Double) -> Void) async throws {
        try await run { link in
            var parent: String?
            for name in path {
                if let found = try link.children(of: parent).first(where: { $0.isFolder && $0.name.caseInsensitiveCompare(name) == .orderedSame }) { parent = found.id }
                else { parent = try link.makeFolder(name, in: parent) }
            }
            guard let folder = parent else { throw TabletError.write(path.joined(separator: "/")) }
            let existing = try link.children(of: folder)
            for (i, f) in files.enumerated() {
                for old in existing where !old.isFolder && old.name == f.name { try link.delete(old.id) }
                try link.upload(f.url, as: f.name, in: folder) { p in progress((Double(i) + p) / Double(files.count)) }
            }
        }
    }
}

// MARK: MTP (libmtp)

final class MTPLink: TabletLink {
    private var dev: UnsafeMutablePointer<LIBMTP_mtpdevice_t>?
    private static let root: UInt32 = 0xFFFF_FFFF
    private static let initOnce: Void = LIBMTP_Init()

    /// Une interface USB « MTP » (ou « image fixe ») est-elle présente ? Évite de sonder les disques et autres périphériques.
    static func candidatePresent() -> Bool {
        var it: io_iterator_t = 0
        guard IOServiceGetMatchingServices(kIOMainPortDefault, IOServiceMatching("IOUSBHostInterface"), &it) == KERN_SUCCESS else { return false }
        defer { IOObjectRelease(it) }
        var found = false
        while case let s = IOIteratorNext(it), s != 0 {
            func prop(_ key: String) -> Any? { IORegistryEntryCreateCFProperty(s, key as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue() }
            let cls = prop("bInterfaceClass") as? Int, sub = prop("bInterfaceSubClass") as? Int
            let name = (prop("kUSBString") as? String) ?? (prop("USB Interface Name") as? String) ?? ""
            if (cls == 6 && sub == 1) || name.localizedCaseInsensitiveContains("MTP") { found = true }
            IOObjectRelease(s)
        }
        return found
    }

    private func release() { if let d = dev { LIBMTP_Release_Device(d) }; dev = nil }

    private func open() -> Bool {
        _ = Self.initOnce
        var raw: UnsafeMutablePointer<LIBMTP_raw_device_t>?
        var count: Int32 = 0
        guard LIBMTP_Detect_Raw_Devices(&raw, &count) == LIBMTP_ERROR_NONE, let list = raw else { return false }
        defer { free(list) }
        guard count > 0 else { return false }
        dev = LIBMTP_Open_Raw_Device_Uncached(list)
        return dev != nil
    }

    private func text(_ s: UnsafeMutablePointer<CChar>?) -> String {
        guard let s else { return "" }
        defer { free(s) }
        return String(cString: s)
    }

    func state() -> TabletState {
        guard Self.candidatePresent() else { release(); return .none }
        if dev == nil, !open() { return .locked }
        guard let d = dev else { return .locked }
        // échec ou aucun stockage : écran verrouillé, mode « charge seule » ou câble retiré ; on rouvrira au prochain passage
        guard LIBMTP_Get_Storage(d, 0) == 0, let st = d.pointee.storage else { LIBMTP_Clear_Errorstack(d); release(); return .locked }
        let maker = text(LIBMTP_Get_Manufacturername(d)), model = text(LIBMTP_Get_Modelname(d))
        var name = model.isEmpty ? text(LIBMTP_Get_Friendlyname(d)) : model
        if maker.localizedCaseInsensitiveContains("huion"), !name.localizedCaseInsensitiveContains("huion") { name = "Huion " + name }
        if name.isEmpty { name = "Android" }
        return .ready(TabletDevice(model: name, firmware: text(LIBMTP_Get_Deviceversion(d)), free: Int64(st.pointee.FreeSpaceInBytes), total: Int64(st.pointee.MaxCapacity)))
    }

    private func ready() throws -> (UnsafeMutablePointer<LIBMTP_mtpdevice_t>, UInt32) {
        guard let d = dev, let st = d.pointee.storage else { throw TabletError.gone }
        return (d, st.pointee.id)
    }

    private func failure(_ d: UnsafeMutablePointer<LIBMTP_mtpdevice_t>) -> TabletError {
        let message = LIBMTP_Get_Errorstack(d)?.pointee.error_text.map { String(cString: $0) } ?? "MTP"
        LIBMTP_Clear_Errorstack(d)
        return .write(message)
    }

    func children(of parent: String?) throws -> [TabletNode] {
        let (d, storage) = try ready()
        var next = LIBMTP_Get_Files_And_Folders(d, storage, parent.flatMap { UInt32($0) } ?? Self.root)
        var out: [TabletNode] = []
        while let f = next {
            next = f.pointee.next
            out.append(TabletNode(id: String(f.pointee.item_id), name: f.pointee.filename.map { String(cString: $0) } ?? "", size: Int64(f.pointee.filesize),
                                  date: Date(timeIntervalSince1970: TimeInterval(f.pointee.modificationdate)), isFolder: f.pointee.filetype == LIBMTP_FILETYPE_FOLDER))
            LIBMTP_destroy_file_t(f)
        }
        return out
    }

    func makeFolder(_ name: String, in parent: String?) throws -> String {
        let (d, storage) = try ready()
        let c = strdup(name)
        defer { free(c) }
        let id = LIBMTP_Create_Folder(d, c, parent.flatMap { UInt32($0) } ?? Self.root, storage)
        guard id != 0 else { throw failure(d) }
        return String(id)
    }

    func delete(_ id: String) throws {
        let (d, _) = try ready()
        guard let n = UInt32(id), LIBMTP_Delete_Object(d, n) == 0 else { throw failure(d) }
    }

    private final class Progress { let report: (Double) -> Void; init(_ r: @escaping (Double) -> Void) { report = r } }

    func upload(_ file: URL, as name: String, in parent: String, progress: @escaping (Double) -> Void) throws {
        let (d, storage) = try ready()
        guard let parentID = UInt32(parent), let meta = LIBMTP_new_file_t() else { throw TabletError.write(name) }
        defer { LIBMTP_destroy_file_t(meta) }   // libère aussi le nom
        let size = (try FileManager.default.attributesOfItem(atPath: file.path)[.size] as? Int64) ?? 0
        meta.pointee.filename = strdup(name)
        meta.pointee.filesize = UInt64(size)
        meta.pointee.filetype = LIBMTP_FILETYPE_UNKNOWN
        meta.pointee.parent_id = parentID
        meta.pointee.storage_id = storage
        let box = Progress(progress)
        let result = withExtendedLifetime(box) {
            LIBMTP_Send_File_From_File(d, file.path, meta, { sent, total, data in
                if total > 0, let data { Unmanaged<Progress>.fromOpaque(data).takeUnretainedValue().report(Double(sent) / Double(total)) }
                return 0
            }, Unmanaged.passUnretained(box).toOpaque())
        }
        guard result == 0 else { throw failure(d) }
        // contrôle de taille, comme pour la Kobo
        guard let written = LIBMTP_Get_Filemetadata(d, meta.pointee.item_id) else { throw failure(d) }
        defer { LIBMTP_destroy_file_t(written) }
        guard Int64(written.pointee.filesize) == size else { throw TabletError.write(L.t("err.size")) }
    }
}

// MARK: Dossier jouant la tablette (essais)

final class FolderLink: TabletLink {
    let root: URL
    init(root: URL) { self.root = root }
    private func url(_ id: String?) -> URL { id.map { URL(fileURLWithPath: $0) } ?? root }

    func state() -> TabletState {
        guard FileManager.default.fileExists(atPath: root.path) else { return .none }
        return .ready(TabletDevice(model: "Huion Note E", firmware: "15", free: 96_000_000_000, total: 128_000_000_000))
    }
    func children(of parent: String?) throws -> [TabletNode] {
        let keys: Set<URLResourceKey> = [.fileSizeKey, .contentModificationDateKey, .isDirectoryKey]
        return try FileManager.default.contentsOfDirectory(at: url(parent), includingPropertiesForKeys: Array(keys)).map {
            let v = try? $0.resourceValues(forKeys: keys)
            return TabletNode(id: $0.path, name: $0.lastPathComponent, size: Int64(v?.fileSize ?? 0), date: v?.contentModificationDate ?? .distantPast, isFolder: v?.isDirectory == true)
        }
    }
    func makeFolder(_ name: String, in parent: String?) throws -> String {
        let u = url(parent).appendingPathComponent(name, isDirectory: true)
        try FileManager.default.createDirectory(at: u, withIntermediateDirectories: false)
        return u.path
    }
    func delete(_ id: String) throws { try FileManager.default.removeItem(atPath: id) }
    func upload(_ file: URL, as name: String, in parent: String, progress: @escaping (Double) -> Void) throws {
        try FileManager.default.copyItem(at: file, to: url(parent).appendingPathComponent(name))
        progress(1)
    }
}
