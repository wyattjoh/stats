import AppKit
import SwiftUI

/// One inline value: a short text title and its already-formatted, fixed-width value.
private struct LabelField: Identifiable {
    let title: String
    let value: String
    /// Drawn after `value` in a monospaced face, so units of different widths (B/s, KB/s) keep the field width.
    var unit = ""
    var id: String { title }
}

/// The menubar item. The label content is drawn with `ImageRenderer` into a template `NSImage`,
/// which the system tints for light and dark menubars, so fonts and spacing are under our control.
///
/// Adding a percentage metric means adding one `LabelField` to `percents`, in menubar order. Read
/// the store here, not inside the rendered views: only reads made during this body make the label refresh.
struct MenuBarLabel: View {
    let store: MetricsStore

    private var percents: [LabelField] {
        [
            LabelField(title: "CPU", value: Format.percentField(store.cpu?.percent)),
            LabelField(title: "MEM", value: Format.percentField(store.memory?.percent)),
            LabelField(title: "SSD", value: Format.percentField(store.disk?.percent)),
        ]
    }

    /// Stacked top to bottom: upload, then download.
    private var rates: [LabelField] {
        [
            rateField(title: "\u{2191}", store.network.rate?.sentPerSecond),
            rateField(title: "\u{2193}", store.network.rate?.receivedPerSecond),
        ]
    }

    private func rateField(title: String, _ bytesPerSecond: Double?) -> LabelField {
        let parts = Format.rateParts(bytesPerSecond)
        return LabelField(title: title, value: parts.number, unit: parts.unit)
    }

    var body: some View {
        let percents = percents
        let rates = rates
        Image(nsImage: Self.render(percents: percents, rates: rates))
            .accessibilityLabel(
                (percents + rates).map { "\($0.title) \($0.value)\($0.unit)" }.joined(separator: ", "))
    }

    private static func render(percents: [LabelField], rates: [LabelField]) -> NSImage {
        let renderer = ImageRenderer(content: LabelContent(percents: percents, rates: rates))
        renderer.scale = 2  // retina; a fixed scale avoids blur when the focused display changes
        let image = renderer.nsImage ?? NSImage()
        image.isTemplate = true
        return image
    }
}

/// The percentage fields in a row, then the network rates stacked in one column. Each value is a
/// fixed-width string, so the rendered width never changes as values tick.
private struct LabelContent: View {
    let percents: [LabelField]
    let rates: [LabelField]

    var body: some View {
        HStack(spacing: 6) {
            ForEach(percents) { field in
                HStack(spacing: 1) {
                    StackedTitle(text: field.title)
                    // Left-align the number against the title; the padding slack falls after the "%".
                    Text(field.value).monospacedDigit().hidden().overlay(alignment: .leading) {
                        Text(String(field.value.drop { String($0) == Format.figureSpace })).monospacedDigit().fixedSize()
                    }
                }
            }
            VStack(alignment: .trailing, spacing: 0) {
                ForEach(rates) { field in
                    HStack(spacing: 1) {
                        Text(field.title)
                        Text(field.value).monospacedDigit()
                        Text(field.unit).fontDesign(.monospaced)
                    }
                    .frame(height: 10.5)
                }
            }
            .font(.system(size: 9, weight: .medium))
        }
        .font(.system(size: 13, weight: .medium))
        .foregroundStyle(.black)
        .fixedSize()
    }
}

/// A small title with its letters upright and stacked, reading top to bottom. Each letter gets a
/// fixed cell so every title is the same size and three letters fit the menubar height.
private struct StackedTitle: View {
    let text: String

    /// Just over the 6.5 pt bold cap height (about 4.6 pt), so letters sit close without touching.
    private static let letterHeight: CGFloat = 5.5

    var body: some View {
        VStack(spacing: 0) {
            ForEach(Array(text.enumerated()), id: \.offset) { _, letter in
                Text(String(letter))
                    .font(.system(size: 6.5, weight: .bold))
                    .fixedSize()
                    .frame(height: Self.letterHeight)
            }
        }
    }
}
