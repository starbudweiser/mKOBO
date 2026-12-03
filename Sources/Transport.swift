// mKOBO — transports : « disque » (liseuse montée comme une clé USB) et « MTP » (appareil Android, par libmtp).
// Les deux offrent les mêmes gestes ; tout passe par une seule file, libmtp ne supportant pas deux appels à la fois.
import Foundation
import IOKit

struct DeviceNode: Sendable {
    var id: String
    var name: String
    var size: Int64
    var date: Date
    var isFolder: Bool
}

enum TransportError: LocalizedError {
    case gone, write(String)
    var errorDescription: String? {
        switch self {
        case .gone: L.t("err.nodevice")
        case .write(let s): L.t("err.copy", s)
        }
    }
}

/// Les gestes demandés à un appareil ; `parent == nil` désigne sa racine.
protocol Transport: AnyObject {
    func children(of parent: String?) throws -> [DeviceNode]
    func makeFolder(_ name: String, in parent: String?) throws -> String
    func delete(_ id: String) throws
    func upload(_ file: URL, as name: String, in parent: String, progress: @escaping (Double) -> Void) throws
}

extension Transport {
    /// Dossier au bout d'un chemin, créé au besoin (sans tenir compte de la casse).
    func folder(_ path: [String]) throws -> String? {
        var parent: String?
        for name in path {
            if let found = try children(of: parent).first(where: { $0.isFolder && $0.name.caseInsensitiveCompare(name) == .orderedSame }) { parent = found.id }
            else { parent = try makeFolder(name, in: parent) }
        }
        return parent
    }

    /// Envoie des fichiers dans un chemin ; un fichier de même nom est remplacé.
    func put(_ files: [(url: URL, name: String)], in path: [String], progress: @escaping (Double) -> Void) throws {
        guard let dest = try folder(path) else { throw TransportError.write(path.joined(separator: "/")) }
        let existing = try children(of: dest)
        for (i, f) in files.enumerated() {
            for old in existing where !old.isFolder && old.name == f.name { try delete(old.id) }
            try upload(f.url, as: f.name, in: dest) { p in progress((Double(i) + p) / Double(files.count)) }
        }
    }

    /// Titres présents sous quelques dossiers (MTP : on ne parcourt pas tout l'appareil, c'est lent).
    func books(under roots: [String], exts: Set<String>) -> [DeviceBook] {
        var out: [DeviceBook] = []
        func walk(_ id: String, _ depth: Int) {
            guard depth < 5, out.count < 3000, let nodes = try? children(of: id) else { return }
            for n in nodes where !n.name.hasPrefix(".") {
                if n.isFolder { walk(n.id, depth + 1) }
                else if exts.contains((n.name as NSString).pathExtension.lowercased()) {
                    out.append(DeviceBook(name: (n.name as NSString).deletingPathExtension, url: URL(fileURLWithPath: "/device/\(n.id)/\(n.name)"), size: n.size, date: n.date))
                }
            }
        }
        for n in (try? children(of: nil)) ?? [] where n.isFolder && roots.contains(where: { $0.caseInsensitiveCompare(n.name) == .orderedSame }) { walk(n.id, 0) }
        return out.sorted { $0.date > $1.date }
    }
}

/// File unique des échanges avec les appareils.
enum DeviceIO {
    static let queue = DispatchQueue(label: "mkobo.devices", qos: .utility)
    static func run<T: Sendable>(_ work: @escaping @Sendable () throws -> T) async throws -> T {
        try await withCheckedThrowingContinuation { c in queue.async { c.resume(with: Result { try work() }) } }
    }
}

// MARK: Disque

final class DiskTransport: Transport {
    let root: URL
    init(root: URL) { self.root = root }
    private func url(_ id: String?) -> URL { id.map { URL(fileURLWithPath: $0) } ?? root }

    func children(of parent: String?) throws -> [DeviceNode] {
        let keys: Set<URLResourceKey> = [.fileSizeKey, .contentModificationDateKey, .isDirectoryKey]
        return try FileManager.default.contentsOfDirectory(at: url(parent), includingPropertiesForKeys: Array(keys)).map {
            let v = try? $0.resourceValues(forKeys: keys)
            return DeviceNode(id: $0.path, name: $0.lastPathComponent, size: Int64(v?.fileSize ?? 0), date: v?.contentModificationDate ?? .distantPast, isFolder: v?.isDirectory == true)
        }
    }
    func makeFolder(_ name: String, in parent: String?) throws -> String {
        let u = url(parent).appendingPathComponent(name, isDirectory: true)
        do { try FileManager.default.createDirectory(at: u, withIntermediateDirectories: true) } catch { throw TransportError.write(error.localizedDescription) }
        return u.path
    }
    func delete(_ id: String) throws { try FileManager.default.removeItem(atPath: id) }
    func upload(_ file: URL, as name: String, in parent: String, progress: @escaping (Double) -> Void) throws {
        let target = url(parent).appendingPathComponent(name)
        do { try FileManager.default.copyItem(at: file, to: target) } catch { throw TransportError.write(error.localizedDescription) }
        let a = (try? FileManager.default.attributesOfItem(atPath: file.path)[.size] as? Int64) ?? 0
        let b = (try? FileManager.default.attributesOfItem(atPath: target.path)[.size] as? Int64) ?? -1
        guard a == b else { throw TransportError.write(L.t("err.size")) }
        progress(1)
    }
}

// MARK: MTP (libmtp)

/// Ce que l'on sait d'un appareil MTP au dernier passage.
struct MTPInfo: Sendable {
    var id: String              // « mtp:<numéro de série> », ou l'emplacement USB si l'appareil est verrouillé
    var ready: Bool
    var maker = ""
    var model = ""
    var version = ""
    var free: Int64 = 0
    var total: Int64 = 0
}

/// Appareils MTP ouverts. À n'utiliser que sur `DeviceIO.queue`.
final class MTPHub: @unchecked Sendable {
    static let shared = MTPHub()
    private var open: [String: MTPDevice] = [:]       // clé : emplacement USB « bus-appareil »
    private static let initOnce: Void = LIBMTP_Init()

    /// Une interface USB « MTP » est-elle présente ? Évite de sonder disques, iPhone et appareils photo.
    static func interfacePresent() -> Bool {
        var it: io_iterator_t = 0
        guard IOServiceGetMatchingServices(kIOMainPortDefault, IOServiceMatching("IOUSBHostInterface"), &it) == KERN_SUCCESS else { return false }
        defer { IOObjectRelease(it) }
        var found = false
        while case let s = IOIteratorNext(it), s != 0 {
            let name = (IORegistryEntryCreateCFProperty(s, "kUSBString" as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue() as? String) ?? ""
            if name.localizedCaseInsensitiveContains("MTP") { found = true }
            IOObjectRelease(s)
        }
        return found
    }

    func scan() -> [MTPInfo] {
        guard Self.interfacePresent() else { open.values.forEach { $0.close() }; open = [:]; return [] }
        _ = Self.initOnce
        var raw: UnsafeMutablePointer<LIBMTP_raw_device_t>?
        var count: Int32 = 0
        var seen: [String] = []
        var out: [MTPInfo] = []
        if LIBMTP_Detect_Raw_Devices(&raw, &count) == LIBMTP_ERROR_NONE, let list = raw {
            for i in 0..<Int(count) {
                let key = "\(list[i].bus_location)-\(list[i].devnum)"
                seen.append(key)
                if open[key] == nil, let d = LIBMTP_Open_Raw_Device_Uncached(list.advanced(by: i)) { open[key] = MTPDevice(d) }
                if let d = open[key], let info = d.info() { out.append(info) }
                else { open[key]?.close(); open[key] = nil; out.append(MTPInfo(id: "mtp-usb:" + key, ready: false)) }
            }
            free(list)
        }
        for (k, d) in open where !seen.contains(k) { d.close(); open[k] = nil }
        if out.isEmpty { out.append(MTPInfo(id: "mtp-usb:?", ready: false)) }   // interface vue, appareil pas encore accessible
        return out
    }

    func transport(_ id: String) -> Transport? { open.values.first { $0.id == id } }
}

final class MTPDevice: Transport {
    private var dev: UnsafeMutablePointer<LIBMTP_mtpdevice_t>?
    private(set) var id = ""
    private static let root: UInt32 = 0xFFFF_FFFF
    init(_ d: UnsafeMutablePointer<LIBMTP_mtpdevice_t>) { dev = d }
    func close() { if let d = dev { LIBMTP_Release_Device(d) }; dev = nil }

    private func text(_ s: UnsafeMutablePointer<CChar>?) -> String {
        guard let s else { return "" }
        defer { free(s) }
        return String(cString: s).trimmingCharacters(in: .whitespaces)
    }

    /// nil : fichiers inaccessibles (écran verrouillé, mode « charge seule ») ; l'appareil sera rouvert au prochain passage.
    func info() -> MTPInfo? {
        guard let d = dev, LIBMTP_Get_Storage(d, 0) == 0, let st = d.pointee.storage else { if let d = dev { LIBMTP_Clear_Errorstack(d) }; return nil }
        let serial = text(LIBMTP_Get_Serialnumber(d))
        var info = MTPInfo(id: "", ready: true, maker: text(LIBMTP_Get_Manufacturername(d)), model: text(LIBMTP_Get_Modelname(d)), version: text(LIBMTP_Get_Deviceversion(d)),
                           free: Int64(st.pointee.FreeSpaceInBytes), total: Int64(st.pointee.MaxCapacity))
        if info.model.isEmpty { info.model = text(LIBMTP_Get_Friendlyname(d)) }
        id = "mtp:" + (serial.isEmpty ? info.maker + info.model : serial)
        info.id = id
        return info
    }

    private func ready() throws -> (UnsafeMutablePointer<LIBMTP_mtpdevice_t>, UInt32) {
        guard let d = dev, let st = d.pointee.storage else { throw TransportError.gone }
        return (d, st.pointee.id)
    }

    private func failure(_ d: UnsafeMutablePointer<LIBMTP_mtpdevice_t>) -> TransportError {
        let message = LIBMTP_Get_Errorstack(d)?.pointee.error_text.map { String(cString: $0) } ?? "MTP"
        LIBMTP_Clear_Errorstack(d)
        return .write(message)
    }

    func children(of parent: String?) throws -> [DeviceNode] {
        let (d, storage) = try ready()
        var next = LIBMTP_Get_Files_And_Folders(d, storage, parent.flatMap { UInt32($0) } ?? Self.root)
        var out: [DeviceNode] = []
        while let f = next {
            next = f.pointee.next
            out.append(DeviceNode(id: String(f.pointee.item_id), name: f.pointee.filename.map { String(cString: $0) } ?? "", size: Int64(f.pointee.filesize),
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
        guard let parentID = UInt32(parent), let meta = LIBMTP_new_file_t() else { throw TransportError.write(name) }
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
        guard let written = LIBMTP_Get_Filemetadata(d, meta.pointee.item_id) else { throw failure(d) }
        defer { LIBMTP_destroy_file_t(written) }
        guard Int64(written.pointee.filesize) == size else { throw TransportError.write(L.t("err.size")) }
    }
}
