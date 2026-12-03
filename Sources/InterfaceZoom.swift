// MODÈLE (Socle) : taille de toute l'interface (mMOUSE 1.4.0, 03/12/2026). Voir README, « Taille de l'interface ».
// La fenêtre grandit ou rétrécit d'un bloc : les proportions ne changent pas, rien ne peut déborder à une taille
// sans déborder à toutes. Demande TitleBand.swift (`WindowChrome`).
// Mise en place :
//   1. la fenêtre principale hérite de `ZoomableWindow` (sans elle, tout est flou) ;
//   2. son contenu est `NSHostingController(rootView:)` d'une vue qui observe la taille et rend
//      `ZoomedContent(zoom: taille) { RootView() }` ;
//   3. à la création : `WindowChrome.scale = taille`, contenu et taille minimale = taille de base × taille ;
//   4. au changement : publier la nouvelle taille, puis `InterfaceZoom.resize(window, to:base:)` ;
//   5. clavier : `InterfaceZoom.shortcut(event)` dans un moniteur local ; menu : `InterfaceZoom.addMenuItems` ;
//   6. fenêtres purement AppKit (« À propos ») : envelopper leur contenu dans `ZoomView`.
// Réglage enregistré : un `Double` (1 par défaut). Taille utilisée : `fitting(réglage, in: écran, base:)`.
import AppKit
import SwiftUI

enum InterfaceZoom {
    static let levels: [Double] = [0.9, 1.0, 1.15, 1.3, 1.5]

    /// Tailles qui tiennent dans l'écran ; la normale et les plus petites restent toujours proposées.
    static func available(in area: NSSize, base: NSSize) -> [Double] {
        levels.filter { $0 <= 1 || (base.width * $0 <= area.width && base.height * $0 <= area.height) }
    }
    /// La taille voulue, ou la plus grande qui tienne sur cet écran.
    static func fitting(_ level: Double, in area: NSSize, base: NSSize) -> Double {
        available(in: area, base: base).last { $0 <= level + 0.001 } ?? 1
    }
    /// Taille suivante (`step` +1 ou −1), ou la normale (0).
    static func next(from current: Double, step: Int, in allowed: [Double]) -> Double {
        if step == 0 { return 1 }
        return (step > 0 ? allowed.first { $0 > current + 0.001 } : allowed.last { $0 < current - 0.001 }) ?? current
    }
    static func label(_ level: Double) -> String { "\(Int((level * 100).rounded())) %" }

    /// +1, −1 ou 0 d'après la touche, quelle que soit la disposition du clavier (`plain` : sans modificateur, `shifted` : avec ⇧).
    static func step(plain: String, shifted: String) -> Int? {
        if plain == "+" || plain == "=" || shifted == "+" { return 1 }
        if plain == "-" || plain == "−" { return -1 }
        if plain == "0" || shifted == "0" { return 0 }
        return nil
    }
    /// ⌥ ou ⌘ (seul, ⇧ permis) avec + − 0.
    static func step(of e: NSEvent) -> Int? {
        let modifiers = e.modifierFlags.intersection([.command, .option, .control])
        guard modifiers == .option || modifiers == .command else { return nil }
        return step(plain: e.characters(byApplyingModifiers: []) ?? "", shifted: e.characters(byApplyingModifiers: .shift) ?? "")
    }
    /// Comme `step(of:)`, mais pendant la saisie d'un texte ⌥ garde son usage.
    @MainActor static func shortcut(_ e: NSEvent) -> Int? {
        if e.modifierFlags.contains(.option) && NSApp.keyWindow?.firstResponder is NSTextView { return nil }
        return step(of: e)
    }

    /// « Agrandir », « Réduire », « Taille réelle » avec ⌥ + ⌥ − ⌥ 0 (la frappe est traitée par `shortcut`).
    @MainActor static func addMenuItems(to menu: NSMenu, titles: (enlarge: String, shrink: String, reset: String),
                                        target: AnyObject, actions: (enlarge: Selector, shrink: Selector, reset: Selector)) {
        for (key, title, action) in [("+", titles.enlarge, actions.enlarge), ("-", titles.shrink, actions.shrink), ("0", titles.reset, actions.reset)] {
            let item = NSMenuItem(title: title, action: action, keyEquivalent: key)
            item.target = target
            item.keyEquivalentModifierMask = .option
            menu.addItem(item)
        }
    }

    /// La fenêtre grandit ou rétrécit avec son contenu, coin haut gauche fixe, sans sortir de l'écran.
    @MainActor static func resize(_ window: NSWindow, to level: CGFloat, base: NSSize) {
        guard let view = window.contentView else { return }
        let ratio = level / WindowChrome.scale
        let smallest = NSSize(width: base.width * level, height: base.height * level)
        var size = NSSize(width: max(smallest.width, view.frame.width * ratio), height: max(smallest.height, view.frame.height * ratio))
        let area = window.screen?.visibleFrame
        if let area { size.width = min(size.width, max(smallest.width, area.width)); size.height = min(size.height, max(smallest.height, area.height)) }
        // Au pixel entier : une fraction de pixel suffit à brouiller le rendu.
        size = NSSize(width: size.width.rounded(), height: size.height.rounded())
        var corner = NSPoint(x: window.frame.minX, y: window.frame.maxY)
        WindowChrome.scale = level
        window.contentMinSize = smallest
        window.setContentSize(size)
        if let area {
            corner.x = max(area.minX, min(corner.x, area.maxX - size.width))
            corner.y = min(area.maxY, max(corner.y, area.minY + size.height))
        }
        window.setFrameTopLeftPoint(corner)
        WindowChrome.placeButtons(window)
    }
}

/// Fenêtre dont le contenu est dessiné à la densité de la taille choisie : sans cela, SwiftUI dessine à 100 % puis
/// étire l'image, et tout est flou.
class ZoomableWindow: NSWindow {
    override var backingScaleFactor: CGFloat { super.backingScaleFactor * WindowChrome.scale }
}

/// Contenu SwiftUI à l'échelle voulue. `scaleEffect` garde les clics justes ; agrandir les « bounds » de la NSView
/// hôte donne de belles captures mais les clics tombent à côté.
struct ZoomedContent<Content: View>: View {
    let zoom: CGFloat
    @ViewBuilder let content: () -> Content
    var body: some View {
        GeometryReader { g in
            content()
                .frame(width: g.size.width / zoom, height: g.size.height / zoom)
                .scaleEffect(zoom, anchor: .topLeading)
        }.ignoresSafeArea(.container, edges: .top)
    }
}

/// Contenu purement AppKit à l'échelle voulue : il garde ses mesures, AppKit les agrandit d'un bloc, clics compris.
final class ZoomView: NSView {
    private let content: NSView
    var zoom: CGFloat { didSet { fit() } }

    init(_ content: NSView, zoom: CGFloat) {
        self.content = content
        self.zoom = zoom
        super.init(frame: NSRect(origin: .zero, size: NSSize(width: content.frame.width * zoom, height: content.frame.height * zoom)))
        content.translatesAutoresizingMaskIntoConstraints = true
        content.autoresizingMask = []
        addSubview(content)
        fit()
    }
    required init?(coder: NSCoder) { fatalError() }

    override func setFrameSize(_ size: NSSize) { super.setFrameSize(size); fit() }
    private func fit() {
        setBoundsSize(NSSize(width: frame.width / zoom, height: frame.height / zoom))
        content.frame = bounds
        needsDisplay = true
    }
}
