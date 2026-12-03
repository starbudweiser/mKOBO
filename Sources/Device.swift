// mKOBO — réglages, profils d'appareils et hub des appareils branchés (liseuses en disque USB, appareils Android en MTP).
import AppKit
import Foundation

enum Prefs {
    private static let d = UserDefaults.standard
    static var koboFolder: String { get { d.string(forKey: "koboFolder") ?? "mKOBO" } set { d.set(newValue, forKey: "koboFolder") } }
    static var tabletFolder: String { get { d.string(forKey: "tabletFolder") ?? "mKOBO" } set { d.set(newValue, forKey: "tabletFolder") } }
    static var classifyByAuthor: Bool { get { d.object(forKey: "classify") as? Bool ?? true } set { d.set(newValue, forKey: "classify") } }
    static var nameWithAuthor: Bool { get { d.object(forKey: "nameAuthor") as? Bool ?? true } set { d.set(newValue, forKey: "nameAuthor") } }
    static var kepub: Bool { get { d.object(forKey: "kepub") as? Bool ?? true } set { d.set(newValue, forKey: "kepub") } }
    static var ejectAfter: Bool { get { d.bool(forKey: "eject") } set { d.set(newValue, forKey: "eject") } }
    static var drivePath: String? { get { d.string(forKey: "drivePath") } set { d.set(newValue, forKey: "drivePath") } }
    static var theme: String { get { d.string(forKey: "theme") ?? "auto" } set { d.set(newValue, forKey: "theme") } }
    static var viewMode: String { get { d.string(forKey: "viewMode") ?? "grid" } set { d.set(newValue, forKey: "viewMode") } }
    static var sources: Set<SourceID> {
        // une source ajoutée dans une version plus récente est activée d'office (« sourcesSeen » = sources déjà connues de l'utilisateur)
        get {
            let seen = Set((d.string(forKey: "sourcesSeen") ?? d.string(forKey: "sources") ?? "").split(separator: ",").map(String.init))
            let fresh = Set(SourceID.allCases.filter { !seen.contains($0.rawValue) })
            guard let saved = d.string(forKey: "sources") else { return Set(SourceID.allCases) }
            return Set(saved.split(separator: ",").compactMap { SourceID(rawValue: String($0)) }).union(fresh)
        }
        set {
            d.set(newValue.map(\.rawValue).sorted().joined(separator: ","), forKey: "sources")
            d.set(SourceID.allCases.map(\.rawValue).joined(separator: ","), forKey: "sourcesSeen")
        }
    }
    static var langs: Set<String> {
        get { (d.string(forKey: "langs")).map { Set($0.split(separator: ",").map(String.init)) } ?? ["fr", "en"] }
        set { d.set(newValue.sorted().joined(separator: ","), forKey: "langs") }
    }
    static func applyTheme() {
        switch theme { case "dark": NSApp.appearance = NSAppearance(named: .darkAqua); case "light": NSApp.appearance = NSAppearance(named: .aqua); default: NSApp.appearance = nil }
    }
}

struct DeviceBook: Identifiable, Hashable {
    var id: String { url.path }
    var name: String
    var url: URL
    var size: Int64
    var date: Date
}


extension Prefs {
        /// Surnoms donnés aux appareils (« Kobo de Léa »), par identifiant d'appareil.
    static func nickname(_ id: String) -> String? { (d.dictionary(forKey: "nicknames") as? [String: String])?[id] }
    static func setNickname(_ id: String, _ name: String?) {
        var all = d.dictionary(forKey: "nicknames") as? [String: String] ?? [:]
        all[id] = name.flatMap { $0.trimmingCharacters(in: .whitespaces).isEmpty ? nil : $0.trimmingCharacters(in: .whitespaces) }
        d.set(all, forKey: "nicknames")
    }
    /// Appareils non reconnus que l'utilisateur a acceptés : « profil|dossier ».
    static func adopted(_ id: String) -> (profile: String, folder: String)? {
        guard let s = (d.dictionary(forKey: "adopted") as? [String: String])?[id] else { return nil }
        let p = s.split(separator: "|", maxSplits: 1).map(String.init)
        return (p[0], p.count > 1 ? p[1] : "")
    }
    static func adopt(_ id: String, profile: String, folder: String) {
        var all = d.dictionary(forKey: "adopted") as? [String: String] ?? [:]
        all[id] = profile + "|" + folder
        d.set(all, forKey: "adopted")
    }
    static var ignored: Set<String> { get { Set(d.stringArray(forKey: "ignoredDevices") ?? []) } set { d.set(Array(newValue), forKey: "ignoredDevices") } }
    static var lastTarget: String? { get { d.string(forKey: "lastTarget") } set { d.set(newValue, forKey: "lastTarget") } }
}

enum DeviceLink: String, Sendable { case disk, mtp }
enum AudioMode: Sendable { case mp3z, tracks, none }

/// Fiche d'une famille d'appareils : comment la ranger et ce qu'elle lit. Ajouter une liseuse = ajouter une fiche.
struct Profile: Identifiable, Sendable {
    let id: String
    let name: String
    let link: DeviceLink
    let verified: Bool          // essayé sur un vrai appareil
    let generic: Bool
    let formats: [String]       // dans l'ordre de préférence
    let audio: AudioMode
    var kepub = false
    var needsReader = false     // pas de lecteur intégré : proposer KOReader

    static let all: [Profile] = [
        Profile(id: "kobo", name: "Kobo", link: .disk, verified: true, generic: false, formats: ["epub", "kepub", "cbz", "cbr", "pdf"], audio: .mp3z, kepub: true),
        Profile(id: "pocketbook", name: "PocketBook", link: .disk, verified: false, generic: false, formats: ["epub", "cbz", "cbr", "pdf"], audio: .tracks),
        Profile(id: "vivlio", name: "Vivlio", link: .disk, verified: false, generic: false, formats: ["epub", "cbz", "cbr", "pdf"], audio: .tracks),
        Profile(id: "tolino", name: "Tolino", link: .disk, verified: false, generic: false, formats: ["epub", "pdf"], audio: .none),
        Profile(id: "generic", name: L.t("profile.generic"), link: .disk, verified: false, generic: true, formats: ["epub", "pdf", "cbz"], audio: .none),
        Profile(id: "huion", name: "Huion Note E", link: .mtp, verified: false, generic: false, formats: ["epub", "cbz", "cbr", "pdf"], audio: .tracks, needsReader: true),
        Profile(id: "boox", name: "Boox", link: .mtp, verified: false, generic: false, formats: ["epub", "cbz", "cbr", "pdf"], audio: .tracks),
        Profile(id: "android", name: "Android", link: .mtp, verified: false, generic: true, formats: ["epub", "cbz", "cbr", "pdf"], audio: .tracks, needsReader: true),
    ]
    static func get(_ id: String) -> Profile { all.first { $0.id == id } ?? all.first { $0.id == "generic" }! }
    static var diskChoices: [Profile] { all.filter { $0.link == .disk } }

    func accepts(_ f: FileOption) -> Bool { formats.contains(f.ext) || (audio != .none && f.ext == "zip" && f.format == "MP3") }
}

enum ReaderState: Sendable { case ready, locked, unknown }

/// Un appareil branché (ou vu mais pas encore utilisable).
struct Reader: Identifiable, Equatable, Sendable {
    var id: String
    var profileID: String
    var model: String
    var detail = ""
    var free: Int64 = 0
    var total: Int64 = 0
    var volume: URL?            // racine pour un disque (ou dossier d'essai)
    var folder: String?         // dossier choisi pour un appareil générique
    var state: ReaderState = .ready
    var profile: Profile { Profile.get(profileID) }
    var name: String { Prefs.nickname(id) ?? model }

    /// Chemin de rangement d'un titre sur l'appareil (avant le dossier d'auteur).
    func basePath(_ kind: Kind) -> [String] {
        switch profile.link {
        case .mtp: return [kind == .audio ? "Audiobooks" : "Books", Naming.clean(Prefs.tabletFolder.isEmpty ? "mKOBO" : Prefs.tabletFolder)]
        case .disk:
            if let f = folder, !f.isEmpty { return [f] }
            return [Naming.clean(Prefs.koboFolder.isEmpty ? "mKOBO" : Prefs.koboFolder)]
        }
    }
}

/// Repère les appareils branchés, en garde la liste et lit leur contenu.
@MainActor
final class DeviceMonitor: ObservableObject {
    static let shared = DeviceMonitor()
    @Published private(set) var readers: [Reader] = []
    @Published private(set) var files: [String: [DeviceBook]] = [:]
    @Published private(set) var driveFiles: [DeviceBook] = []
    private var disks: [Reader] = []
    private var mtp: [Reader] = []
    private var probing = false
    private var timer: Timer?

    nonisolated static let bookExts: Set<String> = ["epub", "cbz", "cbr", "pdf", "kepub", "mp3z", "mp3", "m4b"]

    var ready: [Reader] { readers.filter { $0.state == .ready } }
    func reader(_ id: String) -> Reader? { readers.first { $0.id == id } }
    /// Destination proposée en premier : la dernière utilisée si elle est branchée.
    var defaultTarget: Reader? { ready.first { $0.id == Prefs.lastTarget } ?? ready.first }
    var titleCount: Int { ready.reduce(0) { $0 + (files[$1.id]?.count ?? 0) } }

    func start() {
        refresh()
        for n in [NSWorkspace.didMountNotification, NSWorkspace.didUnmountNotification] {
            NSWorkspace.shared.notificationCenter.addObserver(forName: n, object: nil, queue: .main) { [weak self] _ in Task { @MainActor in self?.refresh() } }
        }
        timer = Timer.scheduledTimer(withTimeInterval: 6, repeats: true) { [weak self] _ in Task { @MainActor in self?.refresh() } }
    }

    func refresh() {
        let found = Self.detectDisks()
        let fresh = found.filter { r in r.state == .ready && !disks.contains { $0.id == r.id && $0.state == .ready } }
        disks = found
        publish()
        for r in fresh { rescan(r.id) }
        for r in disks where r.state == .ready && files[r.id] == nil { rescan(r.id) }
        probeMTP()
        if let p = Prefs.drivePath { Task { driveFiles = await Self.scan(URL(fileURLWithPath: p), allFiles: true) } } else { driveFiles = [] }
    }

    private func publish() {
        let all = disks + mtp
        if all != readers { readers = all }
        for id in files.keys where !all.contains(where: { $0.id == id && $0.state == .ready }) { files[id] = nil }
    }

    /// Appareils Android : sondés sur la file des appareils, sans bloquer l'interface.
    private func probeMTP() {
        guard !probing else { return }
        probing = true
        Task {
            let found = await Self.detectMTP()
            let fresh = found.filter { r in r.state == .ready && !mtp.contains { $0.id == r.id && $0.state == .ready } }
            mtp = found
            publish()
            for r in fresh { rescan(r.id) }
            probing = false
        }
    }

    /// Relit la liste des titres d'un appareil (au branchement et après un envoi).
    func rescan(_ id: String) {
        guard let r = reader(id), r.state == .ready else { return }
        Task {
            let list: [DeviceBook]
            if r.profile.link == .disk, let v = r.volume { list = await Self.scan(v) }
            else { list = (try? await DeviceIO.run { Self.transport(r)?.books(under: ["Books", "Audiobooks"], exts: Self.bookExts) ?? [] }) ?? [] }
            if reader(id)?.state == .ready { files[id] = list }
        }
    }

    /// À appeler sur `DeviceIO.queue`.
    nonisolated static func transport(_ r: Reader) -> Transport? {
        if let v = r.volume { return DiskTransport(root: v) }
        return MTPHub.shared.transport(r.id)
    }

    func eject(_ id: String) {
        guard let r = reader(id), r.profile.link == .disk, let v = r.volume else { return }
        try? NSWorkspace.shared.unmountAndEjectDevice(at: v)
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { self.refresh() }
    }

    func rename(_ id: String, _ name: String?) { Prefs.setNickname(id, name); objectWillChange.send() }
    func adopt(_ id: String, profile: String, folder: String) { Prefs.adopt(id, profile: profile, folder: folder); refresh() }
    func ignore(_ id: String) { Prefs.ignored.insert(id); refresh() }

    // MARK: Détection

    /// Essais sans appareil : MKOBO_FAKE_DEVICES="kobo=/dossier,huion=/autre" ; chaque dossier joue un appareil du profil donné.
    nonisolated static var fakes: [(profile: String, url: URL)] {
        (ProcessInfo.processInfo.environment["MKOBO_FAKE_DEVICES"] ?? "").split(separator: ",").compactMap {
            let p = $0.split(separator: "=", maxSplits: 1).map(String.init)
            return p.count == 2 ? (p[0], URL(fileURLWithPath: p[1])) : nil
        }
    }

    nonisolated static func detectDisks() -> [Reader] {
        var out: [Reader] = []
        let keys: [URLResourceKey] = [.volumeAvailableCapacityForImportantUsageKey, .volumeAvailableCapacityKey, .volumeTotalCapacityKey, .volumeIsInternalKey,
                                      .volumeIsEjectableKey, .volumeIsRemovableKey, .volumeIsLocalKey, .volumeUUIDStringKey, .volumeNameKey]
        let ignored = Prefs.ignored
        for f in fakes where Profile.get(f.profile).link == .disk && FileManager.default.fileExists(atPath: f.url.path) {
            out.append(Reader(id: "fake:" + f.url.path, profileID: f.profile, model: f.profile == "generic" ? f.url.lastPathComponent : Profile.get(f.profile).name,
                              free: 27_700_000_000, total: 29_000_000_000, volume: f.url, state: f.profile == "generic" && Prefs.adopted("fake:" + f.url.path) == nil ? .unknown : .ready))
        }
        for v in FileManager.default.mountedVolumeURLs(includingResourceValuesForKeys: keys, options: [.skipHiddenVolumes]) ?? [] {
            guard let rv = try? v.resourceValues(forKeys: Set(keys)), rv.volumeIsLocal != false, rv.volumeIsInternal != true,
                  rv.volumeIsEjectable == true || rv.volumeIsRemovable == true else { continue }
            let id = "disk:" + (rv.volumeUUIDString ?? v.path)
            guard !ignored.contains(id) else { continue }
            let name = rv.volumeName ?? v.lastPathComponent
            let avail = Int64(rv.volumeAvailableCapacityForImportantUsage ?? 0)
            var r = Reader(id: id, profileID: "generic", model: name, free: avail > 0 ? avail : Int64(rv.volumeAvailableCapacity ?? 0), total: Int64(rv.volumeTotalCapacity ?? 0), volume: v)
            let has = { (p: String) in FileManager.default.fileExists(atPath: v.appendingPathComponent(p).path) }
            if let kobo = koboInfo(v) { r.profileID = "kobo"; r.model = kobo.model; r.detail = kobo.firmware }
            else if let a = Prefs.adopted(id) { r.profileID = a.profile; r.folder = a.folder; if a.profile != "generic" { r.model = Profile.get(a.profile).name } }
            else if name.localizedCaseInsensitiveContains("vivlio") { r.profileID = "vivlio"; r.model = "Vivlio" }
            else if name.localizedCaseInsensitiveContains("tolino") { r.profileID = "tolino"; r.model = "Tolino" }
            else if name.localizedCaseInsensitiveContains("pocketbook") || has("system/config") { r.profileID = "pocketbook"; r.model = "PocketBook" }
            else if r.total < 600_000_000_000, ["Digital Editions", ".adobe-digital-editions", "Books", "ebooks"].contains(where: has) { r.state = .unknown }
            else { continue }
            out.append(r)
        }
        return out
    }

    nonisolated static func koboInfo(_ v: URL) -> (model: String, firmware: String)? {
        guard let text = try? String(contentsOf: v.appendingPathComponent(".kobo/version"), encoding: .utf8) else { return nil }
        let f = text.trimmingCharacters(in: .whitespacesAndNewlines).components(separatedBy: ",")
        let models = ["N428": "Kobo Libra Colour", "N418": "Kobo Libra 2", "N873": "Kobo Libra H2O", "N605": "Kobo Clara 2E", "N367": "Kobo Clara HD", "N306": "Kobo Nia", "N709": "Kobo Clara BW", "N708": "Kobo Clara Colour", "N506": "Kobo Elipsa"]
        let model = models[String((f.first ?? "").prefix(4))] ?? "Kobo"
        let fw = f.first { $0.range(of: #"^\d+\.\d+\.\d+$"#, options: .regularExpression) != nil && ($0.split(separator: ".").first.flatMap { Int($0) } ?? 0) > 3 } ?? ""
        return (model, fw)
    }

    nonisolated static func detectMTP() async -> [Reader] {
        let fakes = fakes.filter { Profile.get($0.profile).link == .mtp && FileManager.default.fileExists(atPath: $0.url.path) }
            .map { Reader(id: "fake:" + $0.url.path, profileID: $0.profile, model: Profile.get($0.profile).name, detail: "Android 15", free: 96_000_000_000, total: 128_000_000_000, volume: $0.url) }
        let infos = (try? await DeviceIO.run { MTPHub.shared.scan() }) ?? []
        return fakes + infos.map { i in
            guard i.ready else { return Reader(id: i.id, profileID: "android", model: "Android", state: .locked) }
            let label = (i.maker + " " + i.model).lowercased()
            let profile = label.contains("huion") ? "huion" : label.contains("onyx") || label.contains("boox") ? "boox" : "android"
            var model = i.model.isEmpty ? "Android" : i.model
            if profile == "huion", !model.lowercased().contains("huion") { model = "Huion " + model }
            if profile == "boox", !model.lowercased().contains("boox") { model = "Boox " + model }
            return Reader(id: i.id, profileID: profile, model: model, detail: i.version, free: i.free, total: i.total)
        }
    }

    nonisolated static func scan(_ root: URL, allFiles: Bool = false) async -> [DeviceBook] {
        await Task.detached(priority: .utility) {
            var out: [DeviceBook] = []
            let keys: [URLResourceKey] = [.fileSizeKey, .contentModificationDateKey, .isDirectoryKey]
            guard let en = FileManager.default.enumerator(at: root, includingPropertiesForKeys: keys, options: [.skipsHiddenFiles, .skipsPackageDescendants]) else { return [] }
            while let u = en.nextObject() as? URL {
                if out.count > 3000 { break }
                let rv = try? u.resourceValues(forKeys: Set(keys))
                if rv?.isDirectory == true { continue }
                if !allFiles, !bookExts.contains(u.pathExtension.lowercased()) { continue }
                out.append(DeviceBook(name: u.deletingPathExtension().lastPathComponent, url: u, size: Int64(rv?.fileSize ?? 0), date: rv?.contentModificationDate ?? .distantPast))
            }
            return out.sorted { $0.date > $1.date }
        }.value
    }

    /// Dossier Google Drive probable (Google Drive pour ordinateur ou CloudMounter) : proposé au premier choix.
    static func suggestedDriveFolder() -> URL? {
        let base = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/CloudStorage")
        let drives = (try? FileManager.default.contentsOfDirectory(at: base, includingPropertiesForKeys: nil)) ?? []
        return drives.first { $0.lastPathComponent.localizedCaseInsensitiveContains("GoogleDrive") }
    }
}
