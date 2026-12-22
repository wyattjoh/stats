import AppKit
import SwiftUI

/// One inline value: a short text title and its already-formatted value.
private struct LabelField: Identifiable {
    let title: String
    let value: String
    var alert: AlertLevel = .normal
    var id: String { title }

    var accessibilityText: String {
        [title, value, alert.word].compactMap(\.self).joined(separator: " ")
    }
}

/// The alert colours, shared by the label and the settings window.
enum AlertColor {
    static let warning = Color(red: 1, green: 0.84, blue: 0.04)
    static let critical = Color(red: 0.9, green: 0.1, blue: 0.1)
    /// Brighter than the card, so bare red text stays readable on a dark menubar.
    static let criticalText = Color(red: 1, green: 0.27, blue: 0.23)
}

/// The menubar item. The label content is drawn with `ImageRenderer` into a template `NSImage`,
/// which the system tints for light and dark menubars, so fonts and spacing are under our control.
///
/// A template image is tinted a single colour, so while any metric has an alert the image is drawn in
/// real colours instead, with black or white text picked from the colour scheme.
///
/// Adding a percentage metric means adding one `percentField` to `percents`, in menubar order. Read
/// the store here, not inside the rendered views: only reads made during this body make the label refresh.
struct MenuBarLabel: View {
    let store: MetricsStore
    let alerts: AlertMonitor
    let settings: AlertSettings
    @Environment(\.colorScheme) private var colorScheme

    private var percents: [LabelField] {
        [
            percentField("CPU", .cpu),
            percentField("MEM", .memory),
            percentField("SSD", .disk),
        ]
    }

    private func percentField(_ title: String, _ metric: AlertMetric) -> LabelField {
        LabelField(
            title: title, value: Format.percent(store.percent(of: metric)), alert: alerts.level(of: metric))
    }

    /// Stacked top to bottom: upload, then download.
    private var rates: [LabelField] {
        [
            LabelField(title: "\u{2191}", value: Format.rate(store.network.rate?.sentPerSecond)),
            LabelField(title: "\u{2193}", value: Format.rate(store.network.rate?.receivedPerSecond)),
        ]
    }

    var body: some View {
        let percents = percents
        let rates = rates
        let hasAlert = percents.contains { $0.alert != .normal }
        let content = LabelContent(
            percents: percents, rates: rates, isFlashLit: alerts.isFlashLit, showsStripes: settings.showsStripes,
            textColor: hasAlert && colorScheme == .dark ? .white : .black)
        Image(nsImage: Self.render(content, isTemplate: !hasAlert))
            .accessibilityLabel((percents + rates).map(\.accessibilityText).joined(separator: ", "))
    }

    private static func render(_ content: LabelContent, isTemplate: Bool) -> NSImage {
        let renderer = ImageRenderer(content: content)
        renderer.scale = 2  // retina; a fixed scale avoids blur when the focused display changes
        let image = renderer.nsImage ?? NSImage()
        image.isTemplate = isTemplate
        return image
    }
}

/// A small title over each percentage, then upload over download. Everything is left-aligned, and
/// every value sits in a `Slot`, so the rendered width only changes when an alert starts or ends.
private struct LabelContent: View {
    let percents: [LabelField]
    let rates: [LabelField]
    let isFlashLit: Bool
    let showsStripes: Bool
    let textColor: Color

    var body: some View {
        HStack(spacing: 5) {
            ForEach(percents) { field in
                if let word = field.alert.word {
                    AlertCard(
                        text: "\(word.uppercased()) \(field.title) \(field.value)",
                        isCritical: field.alert == .critical, isFlashLit: isFlashLit, showsStripes: showsStripes)
                } else {
                    // Negative spacing pulls the title down onto the number's line box.
                    VStack(alignment: .leading, spacing: -3.5) {
                        Text(field.title).font(.system(size: 8, weight: .heavy))
                        Slot(template: Format.percentTemplate, text: field.value)
                            .font(.system(size: 11, weight: .semibold))
                    }
                }
            }
            VStack(alignment: .leading, spacing: 0) {
                ForEach(rates) { field in
                    HStack(spacing: 1) {
                        Text(field.title)
                        Slot(template: Format.rateTemplate, text: field.value)
                    }
                    .frame(height: 10)
                }
            }
            .font(.system(size: 8.5, weight: .semibold))
        }
        .foregroundStyle(textColor)
        .frame(height: AlertCard.height)
        .fixedSize()
    }
}

/// A metric with an alert: "WARNING SSD 81%" on one line, in capitals nearly as tall as the card.
/// Critical flashes between a red card with white text and bare red text of the same width.
private struct AlertCard: View {
    static let height: CGFloat = 20

    let text: String
    let isCritical: Bool
    let isFlashLit: Bool
    let showsStripes: Bool

    private var colors: (text: Color, fill: Color) {
        guard isCritical else { return (.black, AlertColor.warning) }
        return isFlashLit ? (.white, AlertColor.critical) : (AlertColor.criticalText, .clear)
    }

    var body: some View {
        let colors = colors
        HStack(spacing: 0) {
            if showsStripes {
                HazardStripes().fill(colors.text).frame(width: 9).clipped()
            }
            // The compressed width keeps the tall letters narrow.
            Text(text)
                .font(.system(size: 22, weight: .bold).width(.compressed))
                .monospacedDigit()
                .fixedSize()
                .padding(.horizontal, 4)
        }
        .foregroundStyle(colors.text)
        .frame(height: Self.height)
        .background(colors.fill)
        .clipShape(RoundedRectangle(cornerRadius: 4))
    }
}

/// Diagonal stripes that run past the frame on both sides; clip them to it.
private struct HazardStripes: Shape {
    func path(in rect: CGRect) -> Path {
        Path { path in
            for x in stride(from: rect.minX - rect.height, to: rect.maxX, by: 6) {
                path.addLines([
                    CGPoint(x: x, y: rect.maxY), CGPoint(x: x + rect.height, y: rect.minY),
                    CGPoint(x: x + rect.height + 3, y: rect.minY), CGPoint(x: x + 3, y: rect.maxY),
                ])
                path.closeSubpath()
            }
        }
    }
}

/// A fixed-width value: sized by a hidden template (the widest value), with the text left-aligned in it.
private struct Slot: View {
    let template: String
    let text: String

    var body: some View {
        Text(template).monospacedDigit().hidden().overlay(alignment: .leading) {
            Text(text).monospacedDigit().fixedSize()
        }
    }
}
