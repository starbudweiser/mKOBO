// mKOBO — essais silencieux (jamais de fenêtre au premier plan) :
//   --selftest            interroge chaque source, détecte la Kobo, vérifie les textes ;
//   --capture <png>       écrit une image de la fenêtre (options : --select N, --view list, --screen device|jobs, --query texte).
import AppKit
import Foundation

@MainActor
enum SelfTest {
    static func arg(_ name: String) -> String? {
        let a = CommandLine.arguments
        guard let i = a.firstIndex(of: name), i + 1 < a.count else { return nil }
        return a[i + 1]
    }

    static func runIfRequested() {
        if let i = CommandLine.arguments.firstIndex(of: "--selftest-mp3z"), CommandLine.arguments.count > i + 1 {
            do { print("mp3z : \(try Store.flatAudioZip(URL(fileURLWithPath: CommandLine.arguments[i + 1])).path)") } catch { print("mp3z : ERREUR \(error.localizedDescription)") }
            exit(0)
        }
        if CommandLine.arguments.contains("--selftest-devices") { Task { await runDevices(); exit(0) } }
        if CommandLine.arguments.contains("--selftest-components") { Task { await runComponents(); exit(0) } }
        if CommandLine.arguments.contains("--selftest-send") { Task { await runSend(); exit(0) } }
        if CommandLine.arguments.contains("--selftest") { Task { await run(); exit(0) } }
        if let path = arg("--capture") { capture(path) }
    }

    static func run() async {
        print("Langue : \(L.code) · textes incomplets : \(L.problems())")
        print("Appareils (disque) : \(DeviceMonitor.detectDisks().map { "\($0.model) [\($0.profileID)]" }) · kepubify : \(Kepubify.path ?? "absent")")
        let q = arg("--query") ?? "verne"
        for p in Providers.all {
            for query in [q, ""] {
                let t = Date()
                do {
                    let r = try await p.search(query: query, langs: ["fr", "en"], kind: nil, page: 1)
                    print("[\(p.id.rawValue)] « \(query) » : \(r.count) résultats en \(String(format: "%.1f", Date().timeIntervalSince(t))) s" + (r.first.map { " — ex. : \($0.title) / \($0.author) (\($0.kind.rawValue), \($0.files.first?.format ?? "fichiers à la demande"))" } ?? ""))
                    if let b = r.first, b.lazyFiles, let f = try? await p.files(for: b) { print("    fichiers de « \(b.title) » : \(f.map { "\($0.format) \($0.size ?? 0)" })") }
                } catch { print("[\(p.id.rawValue)] « \(query) » : ERREUR \(error.localizedDescription)") }
            }
        }
    }

    /// Envoi complet vers un dossier temporaire jouant le rôle du dossier Google Drive : recherche, téléchargement, copie, contrôle.
    static func runSend() async {
        for src in [SourceID.gutenberg, .archive, .librivox, .beq] {
            let r = (try? await Providers.provider(src).search(query: "", langs: ["fr"], kind: nil, page: 2)) ?? []
            if src == .beq {
                let a = (try? await Providers.provider(.beq).search(query: "", langs: ["fr"], kind: nil, page: 1)) ?? []
                let b = (try? await Providers.provider(.beq).search(query: "dumas", langs: ["fr"], kind: nil, page: 1)) ?? []
                print("[beq] accueil \(a.count), « dumas » \(b.count) — ex. : \(b.first.map { "\($0.title) / \($0.author)" } ?? "-")")
            }
            print("[\(src.rawValue)] page 2 (fr) : \(r.count) résultats — \(r.first?.title ?? "-")")
        }
        let drive = FileManager.default.temporaryDirectory.appendingPathComponent("mkobo-test-drive-\(UUID().uuidString.prefix(6))")
        try? FileManager.default.createDirectory(at: drive, withIntermediateDirectories: true)
        Prefs.drivePath = drive.path
        let store = Store.shared
        var picks: [Book] = []
        for (src, q) in [(SourceID.archive, "twenty thousand leagues"), (.librivox, "")] {
            if let b = (try? await Providers.provider(src).search(query: q, langs: ["en"], kind: nil, page: 1))?.first, src != .librivox || false { picks.append(b) }
        }
        if let b = (try? await Providers.provider(.wikisource).search(query: "Le Horla", langs: ["fr"], kind: nil, page: 1))?.first { picks.append(b) }
        if let b = (try? await Providers.provider(.gutenberg).search(query: "Vingt mille lieues", langs: ["fr"], kind: nil, page: 1))?.first { picks.append(b) }
        else {   // Gutendex indisponible : livre construit à la main (teste le repli sur le miroir si gutenberg.org répond 503)
            picks.append(Book(id: "gutenberg:164", title: "Vingt mille lieues sous les mers", author: "Jules Verne", kind: .book, language: "fr", summary: "", source: .gutenberg, coverURL: nil, pageURL: nil,
                              files: [FileOption(format: "EPUB", ext: "epub", url: URL(string: "https://www.gutenberg.org/ebooks/164.epub3.images")!, size: nil)], popularity: 0))
        }
        if let b = (try? await Providers.provider(.pepper).search(query: "potion of flight", langs: ["fr"], kind: nil, page: 1))?.first { picks.append(b) }
        for b in picks { store.selection[b.id] = b }
        print("Envoi de \(picks.count) titres vers \(drive.path)")
        store.send(to: .drive)
        for _ in 0..<120 { try? await Task.sleep(nanoseconds: 1_000_000_000); if !store.jobs.contains(where: { $0.stage.rawValue < Stage.done.rawValue }) { break } }
        for j in store.jobs { print("  \(j.book.title) [\(j.book.source.rawValue)] → \(j.stage) \(j.finalURL?.path.replacingOccurrences(of: drive.path, with: "…") ?? j.error ?? "")") }
        let files = (try? FileManager.default.subpathsOfDirectory(atPath: drive.path)) ?? []
        print("Contenu du dossier : \(files)")
    }

    /// Envoi vers chaque appareil prêt (vrais, ou dossiers désignés par MKOBO_FAKE_DEVICES) : un livre, une BD et un livre audio, deux fois.
    static func runDevices() async {
        print("Interface MTP vue : \(MTPHub.interfacePresent())")
        let dev = DeviceMonitor.shared
        dev.refresh()
        try? await Task.sleep(nanoseconds: 4_000_000_000)
        for r in dev.readers { print("Appareil : \(r.name) [\(r.profileID), \(r.state)] \(r.id)") }
        let ready = dev.ready
        guard !ready.isEmpty else { return }
        let store = Store.shared
        var picks: [Book] = []
        if let b = (try? await Providers.provider(.wikisource).search(query: "Le Horla", langs: ["fr"], kind: nil, page: 1))?.first { picks.append(b) }
        if let b = (try? await Providers.provider(.pepper).search(query: "potion of flight", langs: ["fr"], kind: nil, page: 1))?.first { picks.append(b) }
        for q in ["horla", "fables", ""] {
            if let b = (try? await Providers.provider(.librivox).search(query: q, langs: ["fr"], kind: nil, page: 1))?.first { picks.append(b); break }
        }
        print("Titres choisis : \(picks.map { "\($0.title) [\($0.kind.rawValue)]" })")
        for round in 1...2 {
            for b in picks { store.selection[b.id] = b }
            store.send(to: ready.map { .device($0.id) })
            for _ in 0..<300 { try? await Task.sleep(nanoseconds: 1_000_000_000); if !store.jobs.contains(where: { $0.stage.rawValue < Stage.done.rawValue }) { break } }
            for j in store.jobs { print("  passage \(round) · \(store.label(j.dest)) · \(j.book.title) [\(j.book.kind.rawValue)] → \(j.stage) \(j.finalURL?.lastPathComponent ?? "") \(j.error ?? "")") }
        }
        if CommandLine.arguments.contains("--wifi") {
            for b in picks.prefix(2) { store.selection[b.id] = b }
            store.send(to: .wifi)
            for _ in 0..<120 { try? await Task.sleep(nanoseconds: 1_000_000_000); if !store.jobs.contains(where: { $0.stage.rawValue < Stage.done.rawValue }) { break } }
            try? await Task.sleep(nanoseconds: 1_500_000_000)
            let s = Share.shared
            print("Wi-Fi : \(s.running) \(s.address) code \(s.code) · \(s.items.count) titres")
            func get(_ u: String, auth: String? = nil) async -> (Int, Int, String) {
                var req = URLRequest(url: URL(string: u)!)
                if let auth { req.setValue("Basic " + Data(auth.utf8).base64EncodedString(), forHTTPHeaderField: "Authorization") }
                guard let (d, r) = try? await URLSession.shared.data(for: req) else { return (0, 0, "") }
                return ((r as? HTTPURLResponse)?.statusCode ?? 0, d.count, String(decoding: d.prefix(400), as: UTF8.self))
            }
            let base = "http://127.0.0.1:\(s.port)"
            print("  / sans code : \(await get(base + "/").0) · mauvais code : \(await get(base + "/?code=x").0)")
            let page = await get(base + "/?code=" + s.code)
            print("  page : \(page.0), \(page.1) octets")
            print("  opds sans code : \(await get(base + "/opds").0) · avec : \(await get(base + "/opds", auth: "u:" + s.code).0)")
            if let i = s.items.first {
                let f = await get(base + "/f/\(s.code)/\(i.id)/x")
                print("  fichier : \(f.0), \(f.1) octets (attendu \(i.size)) · mauvais code : \(await get(base + "/f/0000x/\(i.id)/x").0)")
            }
            s.stop()
        }
        try? await Task.sleep(nanoseconds: 3_000_000_000)
        for r in ready { print("Titres sur \(r.name) : \(dev.files[r.id]?.count ?? 0)") }
    }

    /// Composants : résout la dernière version et son empreinte, sans rien télécharger.
    static func runComponents() async {
        for (repo, m) in [("pgaskin/kepubify", Components.isARM ? "kepubify-darwin-arm64" : "kepubify-darwin-64bit"), ("koreader/koreader", "android-arm64")] {
            do { let a = try await Components.latestAsset(repo) { $0 == m || ($0.contains(m) && $0.hasSuffix(".apk")) }; print("\(repo) : \(a.name) \(a.size) octets sha256 \(a.sha.prefix(12))…") }
            catch { print("\(repo) : ERREUR \(error.localizedDescription)") }
        }
    }

    static func capture(_ path: String) {
        let store = Store.shared
        if let q = arg("--query") { store.query = q }
        if CommandLine.arguments.contains("--view") { store.viewMode = arg("--view") ?? "grid" }
        if let s = arg("--screen"), let sc = Screen(rawValue: s) { store.screen = sc }
        if let a = arg("--appearance") { Prefs.theme = a == "light" ? "light" : "dark"; Prefs.applyTheme() }
        if let w = arg("--width").flatMap(Double.init) { Task { try? await Task.sleep(nanoseconds: 1_200_000_000); AppDelegate.shared?.window?.setContentSize(NSSize(width: (w * Look.shared.shown).rounded(), height: ((arg("--height").flatMap(Double.init) ?? 760) * Look.shared.shown).rounded())) } }
        Task {
            for _ in 0..<40 { try? await Task.sleep(nanoseconds: 500_000_000); if !store.books.isEmpty && !store.loading { break } }
            if let n = arg("--select").flatMap(Int.init) { for b in store.books.prefix(n) { store.selection[b.id] = b } }
            if CommandLine.arguments.contains("--store") {
                store.query = ""; store.openKoboStore()
                try? await Task.sleep(nanoseconds: 8_000_000_000)
                let t = try? await store.browser.webView.evaluateJavaScript("document.title + ' | ' + document.body.innerText.slice(0, 160).replace(/\\s+/g, ' ')")
                print("boutique : \(store.browser.url) → \(t ?? "?")")
            }
            if CommandLine.arguments.contains("--inspect-en") { store.inspected = store.visible.first { $0.summary.count > 80 && $0.language == "en" } }
            if CommandLine.arguments.contains("--inspect") { store.inspected = store.visible.first }
            try? await Task.sleep(nanoseconds: CommandLine.arguments.contains("--inspect-en") ? 12_000_000_000 : 3_500_000_000)
            if let w = arg("--window") {
                if w == "settings" { AppDelegate.shared?.showSettings() } else { AppDelegate.shared?.showAbout() }
                try? await Task.sleep(nanoseconds: 1_500_000_000)
                let win = NSApp.windows.first { $0.title == (w == "settings" ? L.t("settings.title") : L.t("about.menu")) }
                if let m = AppDelegate.shared?.window, let win {
                    let scr = m.screen?.visibleFrame ?? .zero
                    print("centrage : fenêtre principale écart au centre de l'écran = (\(Int(m.frame.midX - scr.midX)), \(Int(m.frame.midY - scr.midY))) · fenêtre secondaire écart au centre de la fenêtre principale = (\(Int(win.frame.midX - m.frame.midX)), \(Int(win.frame.midY - m.frame.midY)))")
                }
                if let v = win?.contentView, let rep = v.bitmapImageRepForCachingDisplay(in: v.bounds) {
                    v.cacheDisplay(in: v.bounds, to: rep)
                    try? rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: path)); print("capture : \(path)"); exit(0)
                }
            }
            if let sh = arg("--sheet") {
                if sh == "wifi" { Share.shared.start(); Share.shared.showSheet = true } else { Components.shared.open(for: DeviceMonitor.shared.ready.first { $0.profile.needsReader }?.id) }
                try? await Task.sleep(nanoseconds: 2_500_000_000)
                if let v = AppDelegate.shared?.window?.attachedSheet?.contentView, let rep = v.bitmapImageRepForCachingDisplay(in: v.bounds) {
                    v.cacheDisplay(in: v.bounds, to: rep)
                    try? rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: path)); print("capture : \(path)"); Share.shared.stop(); exit(0)
                }
            }
            if arg("--hit") != nil, let w = AppDelegate.shared?.window, let root = w.contentView?.superview {
                let z = Look.shared.shown, pt = NSPoint(x: (Double(arg("--hit") ?? "300") ?? 300) * z, y: w.frame.height - 26 * z)
                var v = root.hitTest(pt)
                var chain: [String] = []
                while let c = v { chain.append("\(type(of: c))[\(c.mouseDownCanMoveWindow ? "déplace" : "ne déplace pas")]"); v = c.superview }
                print("clic dans le champ de recherche → \(chain.prefix(6).joined(separator: " < ")) · fenêtre movableByBackground=\(w.isMovableByWindowBackground)")
            }
            if let w = AppDelegate.shared?.window, CommandLine.arguments.contains("--real") {   // capture de la vraie fenêtre à l'écran (netteté)
                print("fenêtre \(w.windowNumber) \(Int(w.frame.width))×\(Int(w.frame.height))"); fflush(stdout)
                try? await Task.sleep(nanoseconds: 8_000_000_000); exit(0)
            }
            guard let view = AppDelegate.shared?.window?.contentView?.superview ?? AppDelegate.shared?.window?.contentView,
                  let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { print("capture impossible"); exit(1) }
            view.cacheDisplay(in: view.bounds, to: rep)
            try? rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: path))
            print("capture : \(path)")
            exit(0)
        }
    }
}
