// mKOBO — trouve des livres, BD et livres audio gratuits et légaux, et les envoie sur une liseuse Kobo ou sur Google Drive.
import AppKit
import SwiftUI

@main
struct MkoboApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var delegate

    var body: some Scene {
        // La fenêtre principale est une fenêtre AppKit (`ZoomableWindow`) : c'est elle qui garde l'interface nette à toutes les tailles.
        Settings { EmptyView() }
            .commands {
                CommandGroup(replacing: .newItem) {}
                CommandGroup(replacing: .appInfo) { Button(L.t("menu.about")) { AppDelegate.shared?.showAbout() } }
                CommandGroup(replacing: .appSettings) { Button(L.t("menu.settings")) { AppDelegate.shared?.showSettings() }.keyboardShortcut(",") }
                CommandGroup(after: .toolbar) {
                    // la frappe ⌥ + − 0 (et ⌘) est traitée par `InterfaceZoom.shortcut` dans le moniteur clavier
                    Button(L.t("menu.zoomIn")) { Look.shared.step(1) }.keyboardShortcut("+", modifiers: .option)
                    Button(L.t("menu.zoomOut")) { Look.shared.step(-1) }.keyboardShortcut("-", modifiers: .option)
                    Button(L.t("menu.zoomReset")) { Look.shared.step(0) }.keyboardShortcut("0", modifiers: .option)
                }
            }
    }
}

final class MainWindow: ZoomableWindow {}

final class AppDelegate: NSObject, NSApplicationDelegate {
    static var shared: AppDelegate?
    var window: NSWindow?
    private var settingsWindow: NSWindow?
    private var aboutWindow: NSWindow?
    static let isDev = (Bundle.main.bundleIdentifier ?? "").hasSuffix(".dev")

    func applicationDidFinishLaunching(_ notification: Notification) {
        AppDelegate.shared = self
        UserDefaults.standard.register(defaults: ["autoUpdate": true])
        Prefs.applyTheme()
        Look.shared.start()
        NSEvent.addLocalMonitorForEvents(matching: [.keyDown]) { e in
            MainActor.assumeIsolated {
                if let s = InterfaceZoom.shortcut(e) { Look.shared.step(s); return nil }
                return e
            }
        }
        makeWindow()
        Presence.shared.apply()
        DeviceMonitor.shared.start()
        UpdateEngine.shared.configure(repo: "mKOBO", lang: { L.code }, brandName: "mKOBO")
        UpdateEngine.shared.autoInstall = { UserDefaults.standard.bool(forKey: "autoUpdate") }
        if !AppDelegate.isDev, !CommandLine.arguments.contains("--selftest"), !CommandLine.arguments.contains("--capture") { UpdateEngine.shared.start() }
        UpdateEngine.shared.installAppMenuItem()
        SelfTest.runIfRequested()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { !IconMode.current.showsMenuBar }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool { showMain(); return true }

    @MainActor func showMain() {
        if window == nil { makeWindow() }
        NSApp.activate()
        window?.makeKeyAndOrderFront(nil)
    }

    /// Fenêtre principale à la taille de l'interface choisie ; centrée au lancement (règle Socle), jamais à la position précédente.
    @MainActor func makeWindow() {
        let z = CGFloat(Look.shared.shown)
        WindowChrome.scale = z
        let shown = NSSize(width: (Look.base.width * z).rounded(), height: (Look.base.height * z).rounded())
        let w = MainWindow(contentRect: NSRect(origin: .zero, size: shown), styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView], backing: .buffered, defer: false)
        w.title = "mKOBO"
        w.titlebarAppearsTransparent = true
        w.titleVisibility = .hidden
        w.titlebarSeparatorStyle = .none
        w.isMovableByWindowBackground = false
        w.isMovable = false   // déplacement uniquement par WindowDragArea (barre du haut)
        w.backgroundColor = Theme.ns(0x131316, 0xece3d0)
        w.isReleasedWhenClosed = false
        let host = NSHostingController(rootView: ZoomedRoot())
        host.sizingOptions = []
        w.contentViewController = host
        w.setContentSize(shown)
        w.contentMinSize = NSSize(width: 600 * z, height: 540 * z)
        window = w
        WindowChrome.keepAligned(w)
        w.socleCenter()
        w.orderFront(nil)
    }

    /// Nouvelle taille d'interface : la fenêtre principale grandit ou rétrécit avec son contenu ; réglages et « À propos » sont refaits.
    @MainActor func applyZoom() {
        guard let w = window else { return }
        InterfaceZoom.resize(w, to: CGFloat(Look.shared.shown), base: NSSize(width: 600, height: 540))
        let reopen = settingsWindow?.isVisible == true
        settingsWindow?.close(); settingsWindow = nil
        aboutWindow?.close(); aboutWindow = nil
        if reopen { showSettings() }
    }

    @MainActor func showSettings() {
        if settingsWindow == nil {
            let z = CGFloat(Look.shared.shown)
            let screen = (window?.screen ?? NSScreen.main)?.visibleFrame.height ?? 900
            let size = NSSize(width: (560 * z).rounded(), height: min(720 * z, screen - 40).rounded())
            let w = ZoomableWindow(contentRect: NSRect(origin: .zero, size: size), styleMask: [.titled, .closable, .fullSizeContentView], backing: .buffered, defer: false)
            w.isReleasedWhenClosed = false
            w.title = L.t("settings.title")
            w.titlebarAppearsTransparent = true
            w.backgroundColor = Theme.ns(0x131316, 0xece3d0)
            w.contentView = NSHostingView(rootView: ZoomedContent(zoom: z) { SettingsView().tint(Theme.accent).id("\(Look.shared.legible)") })
            settingsWindow = w
        }
        recenterOnOpen(settingsWindow)      // règle Socle : fenêtre secondaire centrée sur la fenêtre de l'appli, à chaque ouverture
    }

    @MainActor func showAbout() {
        if aboutWindow == nil {
            let w = ZoomableWindow(contentRect: .zero, styleMask: [.titled, .closable, .fullSizeContentView], backing: .buffered, defer: false)
            w.isReleasedWhenClosed = false
            w.title = L.t("about.menu")
            w.titlebarAppearsTransparent = true
            w.backgroundColor = Theme.ns(0x131316, 0xece3d0)
            let host = NSHostingView(rootView: Scaled { AboutView() })
            w.contentView = host
            w.setContentSize(host.fittingSize)
            aboutWindow = w
        }
        recenterOnOpen(aboutWindow)
    }

    /// Centre la fenêtre secondaire avant son affichage, puis une seconde fois quand sa taille définitive est connue (la vue SwiftUI la ajuste à l'ouverture).
    @MainActor private func recenterOnOpen(_ w: NSWindow?) {
        guard let w else { return }
        w.layoutIfNeeded()
        w.updaterCenter()
        w.present()
        for delay in [0.0, 0.15] {
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) { MainActor.assumeIsolated { w.updaterCenter() } }
        }
    }

    /// Choix du dossier Google Drive (dossier synchronisé). `completion(true)` si un dossier a été choisi.
    @MainActor func chooseDriveFolder(_ completion: ((Bool) -> Void)? = nil) {
        let p = NSOpenPanel()
        p.canChooseDirectories = true; p.canChooseFiles = false; p.canCreateDirectories = true
        p.message = L.t("drive.prompt")
        p.directoryURL = Prefs.drivePath.map { URL(fileURLWithPath: $0) } ?? DeviceMonitor.suggestedDriveFolder()
        NSApp.activate()
        if p.runModal() == .OK, let u = p.url {
            Prefs.drivePath = u.path
            NotificationCenter.default.post(name: .driveFolderChanged, object: nil)
            DeviceMonitor.shared.refresh()
            completion?(true)
        } else { completion?(false) }
    }
}

extension Notification.Name { static let driveFolderChanged = Notification.Name("mkobo.driveFolderChanged") }

extension NSWindow {
    @MainActor func present() {
        NSApp.activate()
        orderFrontRegardless()
        makeKeyAndOrderFront(nil)
    }
}
