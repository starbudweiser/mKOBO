// mKOBO — fonctions de base de Socle : « Police très lisible » (Atkinson Hyperlegible Next, licence OFL) et taille de toute l'interface.
import AppKit
import CoreText
import SwiftUI

enum Fonts {
    static let family = "Atkinson Hyperlegible Next"
    nonisolated(unsafe) static var legible = false

    private static let registered: Bool = {
        guard let url = Bundle.main.url(forResource: "AtkinsonHyperlegibleNext", withExtension: "ttf", subdirectory: "fonts") else { return false }
        CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
        return NSFontManager.shared.availableMembers(ofFontFamily: family)?.isEmpty == false
    }()

    /// La police du système reste en place si l'autre ne peut pas être chargée.
    static func apply(_ on: Bool) { legible = on && registered }
}

extension Font {
    /// Police de l'interface : celle du système, ou la police très lisible si l'option est cochée (le texte machine reste en chasse fixe).
    static func ui(size: CGFloat, weight: Font.Weight = .regular, design: Font.Design = .default) -> Font {
        guard Fonts.legible, design == .default else { return .system(size: size, weight: weight, design: design) }
        return .custom(Fonts.family, fixedSize: size).weight(weight)
    }
}

/// Réglages d'apparence partagés : police et taille de l'interface (taille choisie, taille utilisée si elle tient à l'écran).
@MainActor
final class Look: ObservableObject {
    static let shared = Look()
    static let base = NSSize(width: 1180, height: 760)
    @Published var legible = UserDefaults.standard.bool(forKey: "legibleFont") {
        didSet { UserDefaults.standard.set(legible, forKey: "legibleFont"); Fonts.apply(legible) }
    }
    @Published private(set) var shown = 1.0
    var wanted: Double {
        get { ProcessInfo.processInfo.environment["MKOBO_ZOOM"].flatMap(Double.init) ?? UserDefaults.standard.object(forKey: "zoom") as? Double ?? 1 }
        set { UserDefaults.standard.set(newValue, forKey: "zoom") }
    }

    static var screenArea: NSSize { (AppDelegate.shared?.window?.screen ?? NSScreen.main)?.visibleFrame.size ?? base }
    var allowed: [Double] { InterfaceZoom.available(in: Self.screenArea, base: Self.base) }

    func start() {
        // essais : MKOBO_ZOOM et MKOBO_LEGIBLE valent pour ce lancement, sans toucher aux réglages
        Fonts.apply(legible || ProcessInfo.processInfo.environment["MKOBO_LEGIBLE"] != nil)
        shown = InterfaceZoom.fitting(wanted, in: Self.screenArea, base: Self.base)
    }

    func set(_ level: Double) {
        wanted = level
        shown = InterfaceZoom.fitting(level, in: Self.screenArea, base: Self.base)
        AppDelegate.shared?.applyZoom()
    }
    func step(_ s: Int) { set(InterfaceZoom.next(from: shown, step: s, in: allowed)) }
}

/// Contenu de la fenêtre principale à la taille choisie ; la police très lisible reconstruit la vue.
struct ZoomedRoot: View {
    @ObservedObject var look = Look.shared
    var body: some View {
        ZoomedContent(zoom: CGFloat(look.shown)) { RootView().tint(Theme.accent).id("\(look.legible)-\(Fonts.legible)") }
    }
}

/// Feuille ou petite fenêtre à la taille de l'interface : sa taille naturelle × la taille choisie.
struct Scaled<Content: View>: View {
    @ObservedObject var look = Look.shared
    @ViewBuilder let content: () -> Content
    var body: some View {
        let z = CGFloat(look.shown)
        ScaledLayout(z: z) { content().id("\(look.legible)").scaleEffect(z, anchor: .topLeading) }
    }
}

struct ScaledLayout: Layout {
    var z: CGFloat
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let s = subviews.first?.sizeThatFits(.unspecified) else { return .zero }
        return CGSize(width: (s.width * z).rounded(), height: (s.height * z).rounded())
    }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard let v = subviews.first else { return }
        v.place(at: bounds.origin, anchor: .topLeading, proposal: ProposedViewSize(v.sizeThatFits(.unspecified)))
    }
}

/// Choix de la taille de l'interface : les tailles trop grandes pour l'écran sont grisées.
struct ZoomPicker: View {
    @ObservedObject var look = Look.shared
    var body: some View {
        let allowed = look.allowed
        HStack(spacing: 2) {
            ForEach(InterfaceZoom.levels, id: \.self) { level in
                let on = abs(look.shown - level) < 0.001, ok = allowed.contains(level)
                Button { look.set(level) } label: {
                    Text(InterfaceZoom.label(level)).font(.ui(size: 12.5, weight: on ? .semibold : .regular)).lineLimit(1).fixedSize()
                        .padding(.horizontal, 9).frame(height: 26)
                        .background(Capsule().fill(on ? Theme.win : .clear).shadow(color: .black.opacity(on ? 0.12 : 0), radius: 1.5, y: 1))
                }.buttonStyle(.plain).disabled(!ok).opacity(ok ? 1 : 0.4).help(ok ? "" : L.t("look.sizeTooBig"))
            }
        }.padding(3).background(Capsule().fill(Theme.fill))
    }
}
