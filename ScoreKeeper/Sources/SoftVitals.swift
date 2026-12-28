//
//  SoftVitals.swift
//  Design system "Soft Vitals" per SwiftUI — iOS/iPadOS 17+, macOS 14+.
//
//  Contiene: colori con tema chiaro e scuro, stili di testo con Dynamic Type,
//  spazi, raggi, misure, aure delle card e i componenti base
//  (MetricCard, Panel, Pill, InsightRow, EventRow, Sparkline, BarSeries, ProgressBar, Greeting, pulsanti).
//
//  Font: aggiungi i file Figtree (Regular, Medium, SemiBold, da Google Fonts) al target
//  e a "Fonts provided by application" in Info.plist. Se mancano si usa SF Pro.
//

import SwiftUI
#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

// MARK: - Namespace

enum SV {}

// MARK: - Colori

extension Color {
    /// Un colore che cambia da solo tra tema chiaro e scuro.
    static func sv(light: UInt32, dark: UInt32) -> Color {
        #if canImport(UIKit)
        return Color(uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark ? UIColor(svHex: dark) : UIColor(svHex: light)
        })
        #elseif canImport(AppKit)
        return Color(nsColor: NSColor(name: nil) { appearance in
            appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? NSColor(svHex: dark) : NSColor(svHex: light)
        })
        #endif
    }
}

#if canImport(UIKit)
extension UIColor {
    convenience init(svHex hex: UInt32) {
        self.init(red: CGFloat((hex >> 16) & 0xFF) / 255,
                  green: CGFloat((hex >> 8) & 0xFF) / 255,
                  blue: CGFloat(hex & 0xFF) / 255,
                  alpha: 1)
    }
}
#elseif canImport(AppKit)
extension NSColor {
    convenience init(svHex hex: UInt32) {
        self.init(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
                  green: CGFloat((hex >> 8) & 0xFF) / 255,
                  blue: CGFloat(hex & 0xFF) / 255,
                  alpha: 1)
    }
}
#endif

extension SV {
    /// Stessi nomi dei token web, in camelCase. Le note d'uso sono nel design system.
    enum Palette {
        /// Sfondo della pagina e della sidebar, dietro a tutte le card.
        static let canvas = Color.sv(light: 0xF4F4F1, dark: 0x0E0E0F)
        /// Card, pannelli, popover. Sempre su canvas.
        static let surface = Color.sv(light: 0xFFFFFF, dark: 0x18181A)
        /// Campo di ricerca, voce di menu attiva, binari di timeline e progress, tasto ⌘K.
        static let surfaceSunken = Color.sv(light: 0xEFEFEC, dark: 0x222225)
        /// Hairline 1px attorno alle card neutre e ai campi. Le card con aura non hanno bordo.
        static let line = Color.sv(light: 0xE6E6E2, dark: 0x2B2B2F)
        /// Valori metrici, nome nel saluto, titoli e label. Su canvas, surface, surface-sunken e tutte le tinte/glow (≥11:1).
        static let ink = Color.sv(light: 0x151515, dark: 0xF3F3F1)
        /// Testo di riga nelle liste e testo secondario DENTRO le card con aura, dove ink-muted non arriva a 4.5:1 sul glow.
        static let inkSecondary = Color.sv(light: 0x3D3D3B, dark: 0xD0D0CD)
        /// Unità (years, ms, %), timestamp, stati 'Completed'/'Upcoming', tick degli assi. ≥4.5:1 su canvas, surface, surface-sunken e sulle tinte; non sui glow.
        static let inkMuted = Color.sv(light: 0x686865, dark: 0x9C9C99)
        /// Solo decorazione e placeholder: anelli, onde, linee guida. Mai per testo da leggere (2.5:1).
        static let inkFaint = Color.sv(light: 0xA3A3A0, dark: 0x66666A)
        /// Bubble dell'ora corrente sulla timeline e linea 'now'.
        static let inverse = Color.sv(light: 0x1B1B1D, dark: 0xF3F3F1)
        /// Testo sulla bubble inverse (17:1).
        static let onInverse = Color.sv(light: 0xFFFFFF, dark: 0x151515)
        /// Base dell'aura mint (card Heart Age) e cerchio dietro le icone di insight positive.
        static let mintTint = Color.sv(light: 0xE6F3E1, dark: 0x15231A)
        /// Nucleo del gradiente radiale dell'aura mint.
        static let mintGlow = Color.sv(light: 0xC9E8BF, dark: 0x1F3A24)
        /// Riempimento delle pill positive (es. '−6 years').
        static let mintSoft = Color.sv(light: 0xD3ECCA, dark: 0x24402A)
        /// Segni di dato: segmenti 'completato', pallini di stato, barra di progresso. Mai come testo (2:1 su surface): sempre accanto a una label.
        static let mint = Color.sv(light: 0x86C97B, dark: 0x8FD383)
        /// Testo e icone positive su mint-soft, mint-tint, mint-glow e surface (≥4.8:1).
        static let mintInk = Color.sv(light: 0x336B2F, dark: 0xA8E39C)
        /// Base dell'aura peach (card Blood Oxygen).
        static let peachTint = Color.sv(light: 0xFBE7D7, dark: 0x2A1C12)
        /// Nucleo caldo dell'aura peach. Sopra ci va solo ink o ink-secondary.
        static let peachGlow = Color.sv(light: 0xF6C896, dark: 0x4A2C14)
        /// Segni di dato 'in arrivo' e marker di valore corrente sulle onde. Mai come testo.
        static let peach = Color.sv(light: 0xF0A352, dark: 0xF3AD63)
        /// Testo/icone d'attenzione su peach-tint e surface (≥5:1). Non sul glow.
        static let peachInk = Color.sv(light: 0x94500F, dark: 0xF6C08A)
        /// Aura sky (card HRV) e cerchio dietro le icone del sonno.
        static let skyTint = Color.sv(light: 0xE9EFFB, dark: 0x151B2B)
        /// Nucleo dell'aura sky libera (slide, hero, widget). Come gli altri glow: sopra solo ink o ink-secondary.
        static let skyGlow = Color.sv(light: 0xCFDAF6, dark: 0x1C2846)
        /// Barre HRV, segmenti 'in corso', linea del sonno, pallino 'in progress'. Mai come testo.
        static let sky = Color.sv(light: 0x97ABEE, dark: 0xA3B5F3)
        /// Testo 'In progress', ago del gauge, link, focus ring. Su surface, canvas, sky-tint, surface-sunken (≥5:1).
        static let skyInk = Color.sv(light: 0x3B5BD6, dark: 0x8EA6FF)
        /// Base dell'aura rose (card Stress).
        static let roseTint = Color.sv(light: 0xFBEEED, dark: 0x28181A)
        /// Nucleo dell'aura rose, dietro il gauge.
        static let roseGlow = Color.sv(light: 0xF6D9D6, dark: 0x3A2022)
        /// Cerchio dietro le icone di suggerimento (sole, routine).
        static let butterTint = Color.sv(light: 0xFAF0D8, dark: 0x282214)
        /// Pallino dei body marker sull'immagine e raggi del sole. Decorativo: sempre con un anello surface e una label.
        static let butter = Color.sv(light: 0xECC94B, dark: 0xECC25E)
        /// Icone/testo di suggerimento su butter-tint e surface (≥5.5:1).
        static let butterInk = Color.sv(light: 0x7F5A0C, dark: 0xEFCB75)
        /// Barre inattive dei grafici a colonne (Activity).
        static let bar = Color.sv(light: 0xD6D6D2, dark: 0x3D3D41)
        /// Barra evidenziata (oggi / picco). 6:1 su surface.
        static let barStrong = Color.sv(light: 0x5F5F5C, dark: 0xBDBDBA)
    }
}

// MARK: - Spazi, raggi, misure

extension SV {
    enum Space {
        static let s1: CGFloat = 4
        static let s2: CGFloat = 8
        static let s3: CGFloat = 12
        static let s4: CGFloat = 16   // margini su iPhone, gap tra card
        static let s5: CGFloat = 20   // padding interno delle card
        static let s6: CGFloat = 24
        static let s8: CGFloat = 32
        static let s10: CGFloat = 40
        static let s12: CGFloat = 48
        static let s16: CGFloat = 64
        static let s24: CGFloat = 96
    }

    enum Radius {
        static let xs: CGFloat = 6
        static let sm: CGFloat = 8
        static let md: CGFloat = 10
        static let lg: CGFloat = 16   // card e pannelli
        static let xl: CGFloat = 20
    }

    enum Size {
        static let iconSm: CGFloat = 16
        static let iconMd: CGFloat = 18
        static let controlSm: CGFloat = 28
        static let controlMd: CGFloat = 36
        static let controlLg: CGFloat = 44
        static let touchMin: CGFloat = 44
        static let insightBadge: CGFloat = 32
    }
}

// MARK: - Tipografia

enum SVTextStyle {
    case hero, greeting, greetingSm, metric, metricSm, salutation, reading
    case title, lead, label, body, caption, overline

    var size: CGFloat {
        switch self {
        case .hero: return 64
        case .greeting, .metric: return 40
        case .greetingSm: return 32
        case .metricSm: return 28
        case .salutation: return 24
        case .reading: return 20
        case .title, .lead: return 16
        case .label, .body: return 14
        case .caption: return 12
        case .overline: return 11
        }
    }

    var lineHeight: CGFloat {
        switch self {
        case .hero: return 68
        case .greeting, .metric: return 44
        case .greetingSm: return 36
        case .metricSm: return 32
        case .salutation: return 30
        case .reading: return 24
        case .title: return 22
        case .lead: return 24
        case .label, .body: return 20
        case .caption: return 16
        case .overline: return 14
        }
    }

    var weight: Font.Weight {
        switch self {
        case .hero, .greeting, .greetingSm, .title: return .semibold
        case .metric, .metricSm, .reading, .label, .overline: return .medium
        case .salutation, .lead, .body, .caption: return .regular
        }
    }

    /// Tracking in em, come nei token web.
    var trackingEm: CGFloat {
        switch self {
        case .hero: return -0.04
        case .greeting, .greetingSm, .metric: return -0.03
        case .metricSm, .reading: return -0.02
        case .salutation, .title: return -0.01
        case .overline: return 0.08
        default: return 0
        }
    }

    var relativeTo: Font.TextStyle {
        switch self {
        case .hero, .greeting, .greetingSm, .metric: return .largeTitle
        case .metricSm: return .title
        case .salutation: return .title2
        case .reading: return .title3
        case .title: return .headline
        case .lead: return .body
        case .label, .body: return .subheadline
        case .caption: return .caption
        case .overline: return .caption2
        }
    }

    var tabularDigits: Bool {
        switch self {
        case .metric, .metricSm, .reading: return true
        default: return false
        }
    }

    var uppercase: Bool { self == .overline }

    fileprivate var weightName: String {
        switch weight {
        case .semibold: return "SemiBold"
        case .medium: return "Medium"
        default: return "Regular"
        }
    }
}

extension SV {
    /// Prefisso PostScript del font. Cambialo se usi un'altra famiglia (es. "Satoshi").
    static let fontFamily = "Figtree"

    static func font(_ style: SVTextStyle, size: CGFloat? = nil) -> Font {
        let s = size ?? style.size
        let name = "\(fontFamily)-\(style.weightName)"
        var font: Font = isFontAvailable(name) ? .custom(name, fixedSize: s) : .system(size: s, weight: style.weight)
        if style.tabularDigits { font = font.monospacedDigit() }
        return font
    }

    private static func isFontAvailable(_ name: String) -> Bool {
        #if canImport(UIKit)
        return UIFont(name: name, size: 12) != nil
        #elseif canImport(AppKit)
        return NSFont(name: name, size: 12) != nil
        #endif
    }
}

/// Applica stile, tracking, interlinea e Dynamic Type in un colpo solo: `Text("72").svText(.metric)`.
struct SVTextModifier: ViewModifier {
    let style: SVTextStyle
    @ScaledMetric private var size: CGFloat

    init(_ style: SVTextStyle) {
        self.style = style
        _size = ScaledMetric(wrappedValue: style.size, relativeTo: style.relativeTo)
    }

    func body(content: Content) -> some View {
        let scale = size / style.size
        return content
            .font(SV.font(style, size: size))
            .tracking(style.trackingEm * size)
            .lineSpacing(max(0, style.lineHeight * scale - size * 1.2))
            .textCase(style.uppercase ? .uppercase : nil)
    }
}

extension View {
    func svText(_ style: SVTextStyle) -> some View { modifier(SVTextModifier(style)) }
}

// MARK: - Toni e aure

/// Il significato di ogni tinta: mint età/miglioramento, peach ossigeno/attenzione,
/// sky HRV/sonno/in corso, rose stress, butter suggerimenti.
enum SVTone {
    case neutral, mint, peach, sky, rose, butter

    /// Fondo chiaro (cerchi delle icone, pill).
    var tint: Color {
        switch self {
        case .neutral: return SV.Palette.surfaceSunken
        case .mint: return SV.Palette.mintTint
        case .peach: return SV.Palette.peachTint
        case .sky: return SV.Palette.skyTint
        case .rose: return SV.Palette.roseTint
        case .butter: return SV.Palette.butterTint
        }
    }

    /// Segni di dato: barre, linee, pallini. Mai per il testo.
    var mark: Color {
        switch self {
        case .neutral: return SV.Palette.bar
        case .mint: return SV.Palette.mint
        case .peach: return SV.Palette.peach
        case .sky: return SV.Palette.sky
        case .rose: return SV.Palette.roseGlow
        case .butter: return SV.Palette.butter
        }
    }

    /// Testo e icone colorate sopra `tint`.
    var ink: Color {
        switch self {
        case .neutral, .rose: return SV.Palette.inkSecondary
        case .mint: return SV.Palette.mintInk
        case .peach: return SV.Palette.peachInk
        case .sky: return SV.Palette.skyInk
        case .butter: return SV.Palette.butterInk
        }
    }

    var pillFill: Color { self == .mint ? SV.Palette.mintSoft : tint }

    /// Il gradiente "aura" delle card. nil = card neutra con bordo.
    var aura: EllipticalGradient? {
        let surface = SV.Palette.surface
        switch self {
        case .mint:
            return EllipticalGradient(stops: [.init(color: SV.Palette.mintGlow, location: 0),
                                              .init(color: SV.Palette.mintTint, location: 0.46),
                                              .init(color: surface, location: 1)],
                                      center: UnitPoint(x: 0.22, y: 0.34), startRadiusFraction: 0, endRadiusFraction: 1.2)
        case .peach:
            return EllipticalGradient(stops: [.init(color: SV.Palette.peachGlow, location: 0),
                                              .init(color: SV.Palette.peachTint, location: 0.55),
                                              .init(color: surface, location: 1)],
                                      center: UnitPoint(x: 0.5, y: 0.58), startRadiusFraction: 0, endRadiusFraction: 0.85)
        case .sky:
            return EllipticalGradient(stops: [.init(color: SV.Palette.skyTint, location: 0),
                                              .init(color: surface, location: 0.78)],
                                      center: UnitPoint(x: 0.74, y: 0.26), startRadiusFraction: 0, endRadiusFraction: 0.8)
        case .rose:
            return EllipticalGradient(stops: [.init(color: SV.Palette.roseGlow, location: 0),
                                              .init(color: SV.Palette.roseTint, location: 0.55),
                                              .init(color: surface, location: 1)],
                                      center: UnitPoint(x: 0.5, y: 0.78), startRadiusFraction: 0, endRadiusFraction: 1.1)
        case .neutral, .butter:
            return nil
        }
    }
}

// MARK: - Card

struct SVCardModifier: ViewModifier {
    var tone: SVTone = .neutral
    var padding: CGFloat = SV.Space.s5

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: SV.Radius.lg, style: .continuous)
        return content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                ZStack {
                    shape.fill(SV.Palette.surface)
                    if let aura = tone.aura { shape.fill(aura) }
                }
            }
            .overlay {
                if tone.aura == nil { shape.strokeBorder(SV.Palette.line, lineWidth: 1) }
            }
            .clipShape(shape)
            .shadow(color: .black.opacity(0.04), radius: 1, x: 0, y: 1)
    }
}

extension View {
    /// Card bianca con bordo (neutral) o con l'aura del tono.
    func svCard(_ tone: SVTone = .neutral, padding: CGFloat = SV.Space.s5) -> some View {
        modifier(SVCardModifier(tone: tone, padding: padding))
    }
}

// MARK: - Componenti

struct SVPill: View {
    let text: String
    var tone: SVTone = .neutral

    init(_ text: String, tone: SVTone = .neutral) {
        self.text = text
        self.tone = tone
    }

    var body: some View {
        Text(text)
            .svText(.caption)
            .fontWeight(.medium)
            .foregroundStyle(tone.ink)
            .padding(.horizontal, 10)
            .frame(height: 24)
            .background(Capsule().fill(tone.pillFill))
    }
}

/// Una metrica: label + ↗, numero grande, unità, un grafico opzionale, footer a due lati.
struct SVMetricCard<Chart: View>: View {
    let label: String
    let value: String
    var unit: String? = nil
    var tone: SVTone = .neutral
    var badge: String? = nil
    var footerStart: String? = nil
    var footerEnd: String? = nil
    /// true nella griglia a 2 colonne su iPhone.
    var compact: Bool = false
    @ViewBuilder var chart: () -> Chart

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(label).svText(.label).foregroundStyle(SV.Palette.ink)
                Spacer(minLength: SV.Space.s2)
                Image(systemName: "arrow.up.right")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(SV.Palette.inkSecondary)
            }
            .padding(.bottom, compact ? SV.Space.s1 : SV.Space.s2)

            Text(value).svText(compact ? .metricSm : .metric).foregroundStyle(SV.Palette.ink)

            if let unit {
                Text(unit)
                    .svText(.caption)
                    .foregroundStyle(tone == .neutral ? SV.Palette.inkMuted : SV.Palette.inkSecondary)
                    .padding(.top, SV.Space.s1)
            }
            if let badge {
                SVPill(badge, tone: tone).padding(.top, SV.Space.s3)
            }
            if Chart.self != EmptyView.self {
                chart()
                    .frame(maxWidth: .infinity, minHeight: compact ? 32 : 48, alignment: .bottom)
                    .padding(.top, compact ? SV.Space.s2 : SV.Space.s3)
            }
            Spacer(minLength: 0)
            if footerStart != nil || footerEnd != nil {
                HStack {
                    Text(footerStart ?? "")
                    Spacer()
                    Text(footerEnd ?? "")
                }
                .svText(.caption)
                .foregroundStyle(SV.Palette.ink)
                .padding(.top, SV.Space.s3)
            }
        }
        .frame(maxWidth: .infinity, minHeight: compact ? 124 : 166, alignment: .topLeading)
        .svCard(tone, padding: compact ? SV.Space.s4 : SV.Space.s5)
        .accessibilityElement(children: .combine)
    }
}

extension SVMetricCard where Chart == EmptyView {
    init(label: String, value: String, unit: String? = nil, tone: SVTone = .neutral, badge: String? = nil,
         footerStart: String? = nil, footerEnd: String? = nil, compact: Bool = false) {
        self.init(label: label, value: value, unit: unit, tone: tone, badge: badge,
                  footerStart: footerStart, footerEnd: footerEnd, compact: compact, chart: { EmptyView() })
    }
}

/// Pannello bianco con titolo e un'azione opzionale (timeline, insight).
struct SVPanel<Action: View, Content: View>: View {
    let title: String
    @ViewBuilder var action: () -> Action
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: SV.Space.s2) {
            HStack {
                Text(title).svText(.title).foregroundStyle(SV.Palette.ink)
                Spacer()
                action()
            }
            .padding(.bottom, SV.Space.s1)
            content()
        }
        .svCard(.neutral, padding: SV.Space.s4)
    }
}

extension SVPanel where Action == EmptyView {
    init(title: String, @ViewBuilder content: @escaping () -> Content) {
        self.init(title: title, action: { EmptyView() }, content: content)
    }
}

/// Riga di insight: icona in un cerchio tinto, frase, tempo relativo, chevron.
struct SVInsightRow: View {
    let icon: String          // SF Symbol, es. "chart.line.uptrend.xyaxis"
    var tone: SVTone = .mint
    let title: String
    var meta: String? = nil
    var action: () -> Void = {}

    var body: some View {
        Button(action: action) {
            HStack(spacing: SV.Space.s4) {
                Image(systemName: icon)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(tone.ink)
                    .frame(width: SV.Size.insightBadge, height: SV.Size.insightBadge)
                    .background(Circle().fill(tone.tint))
                VStack(alignment: .leading, spacing: 0) {
                    Text(title).svText(.body).foregroundStyle(SV.Palette.ink)
                    if let meta { Text(meta).svText(.caption).foregroundStyle(SV.Palette.inkMuted) }
                }
                Spacer(minLength: SV.Space.s2)
                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(SV.Palette.inkMuted)
            }
            .padding(.vertical, SV.Space.s2)
            .frame(minHeight: SV.Size.touchMin)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// Riga della timeline: pallino, titolo, orario, stato.
struct SVEventRow: View {
    enum Status: String {
        case completed = "Completed"
        case inProgress = "In progress"
        case upcoming = "Upcoming"
    }

    let title: String
    let time: String          // "12:30 – 13:15"
    var tone: SVTone = .mint
    var status: Status = .upcoming

    var body: some View {
        HStack(alignment: .top, spacing: SV.Space.s4) {
            Circle().fill(tone.mark).frame(width: 10, height: 10).padding(.top, 5)
            VStack(alignment: .leading, spacing: 0) {
                Text(title).svText(.body).foregroundStyle(SV.Palette.ink)
                Text(time).svText(.caption).foregroundStyle(SV.Palette.inkMuted)
            }
            Spacer()
            Text(status.rawValue)
                .svText(.caption)
                .fontWeight(status == .inProgress ? .medium : .regular)
                .foregroundStyle(status == .inProgress ? SV.Palette.skyInk : SV.Palette.inkMuted)
                .padding(.top, 2)
        }
        .padding(.vertical, 10)
    }
}

struct SVSparklineShape: Shape {
    var values: [Double]

    func path(in rect: CGRect) -> Path {
        var path = Path()
        guard values.count > 1, let lo = values.min(), let hi = values.max() else { return path }
        let range = max(hi - lo, 0.0001)
        let last = CGFloat(values.count - 1)
        let pts: [CGPoint] = values.enumerated().map { pair in
            CGPoint(x: rect.minX + rect.width * CGFloat(pair.offset) / last,
                    y: rect.maxY - 2 - (rect.height - 4) * CGFloat((pair.element - lo) / range))
        }
        path.move(to: pts[0])
        for i in 0..<(pts.count - 1) {
            let p0 = pts[max(i - 1, 0)], p1 = pts[i], p2 = pts[i + 1], p3 = pts[min(i + 2, pts.count - 1)]
            path.addCurve(to: p2,
                          control1: CGPoint(x: p1.x + (p2.x - p0.x) / 6, y: p1.y + (p2.y - p0.y) / 6),
                          control2: CGPoint(x: p2.x - (p3.x - p1.x) / 6, y: p2.y - (p3.y - p1.y) / 6))
        }
        return path
    }
}

/// Linea morbida da 1.5pt, senza assi.
struct SVSparkline: View {
    var values: [Double]
    var tone: SVTone = .sky
    var height: CGFloat = 48

    var body: some View {
        SVSparklineShape(values: values)
            .stroke(tone.mark, style: StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round))
            .frame(height: height)
            .accessibilityHidden(true)
    }
}

/// Colonne arrotondate; `thin` per segnali densi (HRV), piene per conteggi (passi).
struct SVBarSeries: View {
    var values: [Double]
    var highlight: Int? = nil
    var tone: SVTone = .neutral
    var thin: Bool = false
    var height: CGFloat = 56

    var body: some View {
        let maxValue = max(values.max() ?? 1, 0.0001)
        return HStack(alignment: .bottom, spacing: thin ? 4 : 6) {
            ForEach(values.indices, id: \.self) { i in
                Capsule()
                    .fill(color(for: i))
                    .frame(width: thin ? 3 : 8, height: max(4, height * CGFloat(values[i] / maxValue)))
                    .frame(maxWidth: .infinity)
            }
        }
        .frame(height: height, alignment: .bottom)
        .accessibilityHidden(true)
    }

    private func color(for i: Int) -> Color {
        if i == highlight { return tone == .sky ? SV.Palette.skyInk : SV.Palette.barStrong }
        return tone == .neutral ? SV.Palette.bar : tone.mark
    }
}

/// Barra da 6pt verso un obiettivo. value 0–100.
struct SVProgressBar: View {
    var value: Double
    var label: String? = nil
    var tone: SVTone = .mint

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let label { Text(label).svText(.caption).foregroundStyle(SV.Palette.inkMuted) }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(SV.Palette.surfaceSunken)
                    Capsule().fill(tone.mark).frame(width: geo.size.width * CGFloat(min(max(value, 0), 100) / 100))
                }
            }
            .frame(height: 6)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label ?? "Avanzamento")
        .accessibilityValue("\(Int(value))%")
    }
}

/// Saluto: riga leggera, nome con il punto, sottotitolo.
struct SVGreeting: View {
    let name: String              // "Marta."
    var salutation: String = "Hello,"
    var subtitle: String? = nil
    var compact: Bool = true      // false su iPad / Mac

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(salutation).svText(compact ? .lead : .salutation).foregroundStyle(SV.Palette.inkMuted)
            Text(name).svText(compact ? .greetingSm : .greeting).foregroundStyle(SV.Palette.ink)
            if let subtitle {
                Text(subtitle).svText(.lead).foregroundStyle(SV.Palette.inkMuted).padding(.top, SV.Space.s1)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Pulsanti

/// Pillola nera (bianca nel tema scuro). Una sola per schermata.
struct SVPrimaryButtonStyle: ButtonStyle {
    var block: Bool = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .svText(.label)
            .foregroundStyle(SV.Palette.onInverse)
            .padding(.horizontal, SV.Space.s5)
            .frame(maxWidth: block ? .infinity : nil, minHeight: SV.Size.controlLg)
            .background(Capsule().fill(SV.Palette.inverse))
            .opacity(configuration.isPressed ? 0.8 : 1)
            .contentShape(Capsule())
    }
}

/// Pillola bianca con bordo hairline.
struct SVSecondaryButtonStyle: ButtonStyle {
    var block: Bool = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .svText(.label)
            .foregroundStyle(SV.Palette.ink)
            .padding(.horizontal, SV.Space.s5)
            .frame(maxWidth: block ? .infinity : nil, minHeight: SV.Size.controlLg)
            .background(Capsule().fill(configuration.isPressed ? SV.Palette.surfaceSunken : SV.Palette.surface))
            .overlay(Capsule().strokeBorder(SV.Palette.line, lineWidth: 1))
            .contentShape(Capsule())
    }
}

extension ButtonStyle where Self == SVPrimaryButtonStyle {
    static var svPrimary: SVPrimaryButtonStyle { SVPrimaryButtonStyle() }
    static var svPrimaryBlock: SVPrimaryButtonStyle { SVPrimaryButtonStyle(block: true) }
}

extension ButtonStyle where Self == SVSecondaryButtonStyle {
    static var svSecondary: SVSecondaryButtonStyle { SVSecondaryButtonStyle() }
}

// MARK: - Aspetto (chiaro, scuro, sistema)

/// Scelta dell'utente nelle impostazioni dell'app. Di default l'app segue il sistema.
///
///     @AppStorage("appearance") private var appearance: SVAppearance = .system
///     ContentView().svAppearance(appearance)
enum SVAppearance: String, CaseIterable, Identifiable {
    case system, light, dark

    var id: String { rawValue }

    var title: String {
        switch self {
        case .system: return "System"
        case .light: return "Light"
        case .dark: return "Dark"
        }
    }

    /// nil = segue il sistema.
    var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
}

extension View {
    /// Applica la scelta dell'utente a tutta la gerarchia (mettilo sulla view radice).
    func svAppearance(_ appearance: SVAppearance) -> some View {
        preferredColorScheme(appearance.colorScheme)
    }
}

/// Riga pronta per le impostazioni: Picker a segmenti System / Light / Dark.
struct SVAppearancePicker: View {
    @Binding var selection: SVAppearance

    var body: some View {
        Picker("Appearance", selection: $selection) {
            ForEach(SVAppearance.allCases) { Text($0.title).tag($0) }
        }
        .pickerStyle(.segmented)
    }
}
