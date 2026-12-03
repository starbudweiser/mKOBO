// mKOBO — composants téléchargés à la demande, après accord : kepubify (Kobo) et KOReader (lecteur pour Android).
// Toujours la dernière version publiée sur GitHub par leurs auteurs, contrôlée par l'empreinte SHA-256 que publie GitHub.
import CryptoKit
import Foundation

@MainActor
final class Components: ObservableObject {
    static let shared = Components()
    enum Kind: String { case kepubify, koreader }
    enum Status: Equatable { case idle, working(Double), done, failed(String) }
    @Published private(set) var status: [Kind: Status] = [:]
    @Published var showSheet = false
    @Published var target: String?          // appareil Android qui recevra KOReader

    /// Dossier des outils téléchargés (propre à chaque édition de l'appli).
    nonisolated static var binDir: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent(Bundle.main.bundleIdentifier ?? "fr.stephan.mkobo", isDirectory: true).appendingPathComponent("bin", isDirectory: true)
    }

    func open(for reader: String?) { target = reader; showSheet = true }
    func state(_ k: Kind) -> Status { status[k] ?? .idle }

    struct Asset: Sendable { let name: String; let url: URL; let sha: String; let size: Int64 }

    /// Fichier de la dernière version d'un dépôt GitHub, avec son empreinte.
    nonisolated static func latestAsset(_ repo: String, _ match: @Sendable (String) -> Bool) async throws -> Asset {
        var req = URLRequest(url: URL(string: "https://api.github.com/repos/\(repo)/releases/latest")!)
        req.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        req.setValue("mKOBO", forHTTPHeaderField: "User-Agent")
        let (data, resp) = try await URLSession.shared.data(for: req)
        guard (resp as? HTTPURLResponse)?.statusCode == 200 else { throw NetError.http((resp as? HTTPURLResponse)?.statusCode ?? 0) }
        struct Release: Decodable { struct A: Decodable { let name: String; let browser_download_url: URL; let digest: String?; let size: Int64 }; let assets: [A] }
        let rel = try JSONDecoder().decode(Release.self, from: data)
        guard let a = rel.assets.first(where: { match($0.name) }) else { throw JobError.noFile }
        guard let d = a.digest, d.hasPrefix("sha256:") else { throw JobError.copy(L.t("comp.noDigest")) }
        return Asset(name: a.name, url: a.browser_download_url, sha: String(d.dropFirst(7)).lowercased(), size: a.size)
    }

    nonisolated static func sha256(_ url: URL) throws -> String {
        let h = try FileHandle(forReadingFrom: url)
        defer { try? h.close() }
        var hasher = SHA256()
        while let chunk = try h.read(upToCount: 1 << 20), !chunk.isEmpty { hasher.update(data: chunk) }
        return hasher.finalize().map { String(format: "%02x", $0) }.joined()
    }

    /// Télécharge un fichier et le refuse si son empreinte ne correspond pas.
    private func fetch(_ a: Asset, _ k: Kind) async throws -> URL {
        let file = try await Downloader.shared.download(a.url, ext: (a.name as NSString).pathExtension.isEmpty ? "bin" : (a.name as NSString).pathExtension) { p in
            Task { @MainActor in Components.shared.status[k] = .working(p * 0.9) }
        }
        guard try Self.sha256(file) == a.sha else { try? FileManager.default.removeItem(at: file); throw JobError.copy(L.t("comp.badDigest")) }
        return file
    }

    func installKepubify() {
        if case .working = state(.kepubify) { return }
        status[.kepubify] = .working(0)
        Task {
            do {
                let arch = Self.isARM ? "kepubify-darwin-arm64" : "kepubify-darwin-64bit"
                let a = try await Self.latestAsset("pgaskin/kepubify") { $0 == arch }
                let file = try await fetch(a, .kepubify)
                try FileManager.default.createDirectory(at: Self.binDir, withIntermediateDirectories: true)
                let dest = Self.binDir.appendingPathComponent("kepubify")
                try? FileManager.default.removeItem(at: dest)
                try FileManager.default.moveItem(at: file, to: dest)
                try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: dest.path)
                status[.kepubify] = .done
            } catch { status[.kepubify] = .failed(error.localizedDescription) }
        }
    }

    /// Télécharge KOReader pour Android et le copie dans le dossier Download de l'appareil ; l'installation se fait sur l'appareil.
    func copyKOReader(to id: String) {
        if case .working = state(.koreader) { return }
        status[.koreader] = .working(0)
        Task {
            do {
                guard let r = DeviceMonitor.shared.reader(id), r.state == .ready else { throw JobError.noDevice }
                let a = try await Self.latestAsset("koreader/koreader") { $0.contains("android-arm64") && $0.hasSuffix(".apk") }
                let cached = Self.binDir.appendingPathComponent(a.name)
                var file = cached
                if (try? Self.sha256(cached)) != a.sha {
                    let fresh = try await fetch(a, .koreader)
                    try FileManager.default.createDirectory(at: Self.binDir, withIntermediateDirectories: true)
                    try? FileManager.default.removeItem(at: cached)
                    try FileManager.default.moveItem(at: fresh, to: cached)
                    file = cached
                }
                status[.koreader] = .working(0.9)
                let send = [(url: file, name: a.name)]
                try await DeviceIO.run {
                    guard let t = DeviceMonitor.transport(r) else { throw TransportError.gone }
                    try t.put(send, in: ["Download"]) { _ in }
                }
                status[.koreader] = .done
            } catch { status[.koreader] = .failed(error.localizedDescription) }
        }
    }

    nonisolated static var isARM: Bool {
        var v: Int32 = 0; var size = MemoryLayout<Int32>.size
        return sysctlbyname("hw.optional.arm64", &v, &size, nil, 0) == 0 && v == 1
    }
}
