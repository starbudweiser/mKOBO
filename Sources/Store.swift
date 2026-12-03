// mKOBO — état de l'appli : recherche dans les sources, sélection, envois.
import AppKit
import Foundation
import SwiftUI

enum Screen: String { case discover, device, jobs }

@MainActor
final class Store: ObservableObject {
    static let shared = Store()

    @Published var query = ""
    @Published private(set) var books: [Book] = []
    @Published private(set) var loading = false
    @Published private(set) var loadingMore = false
    @Published private(set) var canLoadMore = false
    private var page = 1
    private var exhausted: Set<SourceID> = []
    @Published private(set) var sourceError: [SourceID: String] = [:]
    @Published private(set) var sourceCount: [SourceID: Int] = [:]
    @Published var enabled: Set<SourceID> = Prefs.sources { didSet { Prefs.sources = enabled } }
    @Published var langs: Set<String> = Prefs.langs { didSet { Prefs.langs = langs } }
    @Published var typeFilter: Kind?
    @Published var viewMode: String = Prefs.viewMode { didSet { Prefs.viewMode = viewMode } }
    @Published var selection: [String: Book] = [:]
    @Published var inspected: Book?
    @Published var screen: Screen = .discover
    @Published var jobs: [Job] = []
    @Published var showJobs = false
    @Published var showBrowser = false
    let browser = KoboBrowser()
    var runner: Task<Void, Never>?
    /// Fichiers déjà téléchargés pendant la série d'envois en cours : un titre envoyé à plusieurs appareils n'est téléchargé qu'une fois.
    var fetched: [URL: URL] = [:]

    private var raw: [SourceID: [Book]] = [:]

    /// Clé qui déclenche une nouvelle recherche (dans la vue : `.task(id:)`).
    var searchKey: String { query + "|" + enabled.map(\.rawValue).sorted().joined() + "|" + langs.sorted().joined() }

    /// Résultats retenus par le filtre de langue (aucune langue cochée = toutes ; un titre sans langue connue reste visible).
    private var inLangs: [Book] { langs.isEmpty ? books : books.filter { $0.language.isEmpty || langs.contains($0.language) } }
    var visible: [Book] { typeFilter.map { k in inLangs.filter { $0.kind == k } } ?? inLangs }
    func count(_ k: Kind?) -> Int { k.map { k in inLangs.filter { $0.kind == k }.count } ?? inLangs.count }
    func toggleLang(_ code: String) { if langs.contains(code) { langs.remove(code) } else { langs.insert(code) } }

    func search() async {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        loading = true
        sourceError = [:]; raw = [:]; sourceCount = [:]; page = 1; exhausted = []; canLoadMore = false
        let langs = self.langs
        let providers = Providers.all.filter { enabled.contains($0.id) }
        await withTaskGroup(of: (SourceID, [Book]?, String?).self) { group in
            for p in providers {
                group.addTask {
                    do { return (p.id, try await p.search(query: q, langs: langs, kind: nil, page: 1), nil) }
                    catch { return (p.id, nil, error is CancellationError ? nil : error.localizedDescription) }
                }
            }
            for await (id, result, err) in group {
                if Task.isCancelled { group.cancelAll(); return }
                if let result { raw[id] = result; sourceCount[id] = result.count }
                if let err { sourceError[id] = err }
                rebuild()
            }
        }
        if !Task.isCancelled { loading = false; canLoadMore = !raw.isEmpty }
    }

    /// Page suivante de chaque source (défilement infini : « Afficher plus de résultats »).
    func loadMore() async {
        guard !loading, !loadingMore else { return }
        loadingMore = true
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines), langs = self.langs, next = page + 1
        let providers = Providers.all.filter { enabled.contains($0.id) && !exhausted.contains($0.id) && raw[$0.id] != nil }
        await withTaskGroup(of: (SourceID, [Book]).self) { group in
            for p in providers { group.addTask { (p.id, (try? await p.search(query: q, langs: langs, kind: nil, page: next)) ?? []) } }
            for await (id, result) in group {
                let known = Set((raw[id] ?? []).map(\.id))
                let fresh = result.filter { !known.contains($0.id) }
                if fresh.isEmpty { exhausted.insert(id) } else { raw[id, default: []] += fresh; sourceCount[id] = raw[id]?.count }
            }
        }
        if !Task.isCancelled { page = next; rebuild(); canLoadMore = Providers.all.contains { enabled.contains($0.id) && raw[$0.id] != nil && !exhausted.contains($0.id) } }
        loadingMore = false
    }

    /// Fusionne les sources : un titre trouvé ailleurs devient une « autre édition », les sources alternent pour que chacune apparaisse.
    private func rebuild() {
        let lists = SourceID.allCases.compactMap { raw[$0] }.map { $0.sorted { $0.popularity > $1.popularity } }
        var ordered: [Book] = []
        var i = 0
        while ordered.count < lists.reduce(0, { $0 + $1.count }) { for l in lists where i < l.count { ordered.append(l[i]) }; i += 1 }
        var seen: [String: Int] = [:]
        var out: [Book] = []
        for b in ordered {
            if let at = seen[b.mergeKey] { out[at].alternatives.append(b) } else { seen[b.mergeKey] = out.count; out.append(b) }
        }
        books = out
    }

    /// Boutique officielle Kobo (Rakuten) dans le tiroir de l'appli : la recherche en cours est reprise, la session reste ouverte.
    func openKoboStore() {
        let region = ["fr": "fr/fr", "en": "us/en", "es": "es/es", "it": "it/it"][L.code] ?? "us/en"
        var c = URLComponents(string: "https://www.kobo.com/\(region)/search")!
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        if !q.isEmpty { c.queryItems = [URLQueryItem(name: "query", value: q)] }
        if let u = c.url?.absoluteString, browser.url.isEmpty || !q.isEmpty || !showBrowser { browser.load(u) }
        withAnimation(StoreDrawer.open) { showBrowser = true }
    }

    static var canTranslate: Bool { if #available(macOS 15.0, *) { return true } else { return false } }

    /// Formats qu'on peut envoyer sur la liseuse depuis un fichier téléchargé.
    static let sendableExts: Set<String> = ["epub", "kepub", "cbz", "cbr", "pdf"]

    /// Envoie un fichier téléchargé depuis la boutique vers l'appareil par défaut, sinon le dossier Drive.
    func sendLocal(_ file: URL) {
        let ext = file.pathExtension.lowercased()
        let isComic = ["cbz", "cbr"].contains(ext)
        let book = Book(id: "local:" + file.lastPathComponent, title: file.deletingPathExtension().lastPathComponent, author: "", kind: isComic ? .comic : .book,
                        language: "", summary: "", source: .local, coverURL: nil, pageURL: nil,
                        files: [FileOption(format: ext.uppercased(), ext: ext, url: file, size: nil)], popularity: 0)
        selection[book.id] = book
        send(to: DeviceMonitor.shared.defaultTarget.map { .device($0.id) } ?? .drive)
    }

    func toggle(_ b: Book) { if selection[b.id] != nil { selection[b.id] = nil } else { selection[b.id] = b } }

    /// Récupère la liste des fichiers d'un titre de l'Internet Archive (taille, formats) pour la fiche.
    func resolveFiles(_ b: Book) async -> Book {
        guard b.lazyFiles, let files = try? await Providers.provider(b.source).files(for: b) else { return b }
        var nb = b; nb.files = files; nb.lazyFiles = false
        if let i = books.firstIndex(where: { $0.id == b.id }) { books[i].files = files; books[i].lazyFiles = false }
        if selection[b.id] != nil { selection[b.id] = nb }
        return nb
    }
}
