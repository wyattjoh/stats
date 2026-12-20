import AppKit
import SwiftUI

/// One inline field: an SF Symbol name and its already-formatted, fixed-width value.
private struct LabelField: Identifiable {
    let symbol: String
    let value: String
    /// Drawn after `value` in a monospaced face, so letters of different widths (K, M, G) keep the field width.
    var unit = ""
    var id: String { symbol }
}

/// The menubar item. `MenuBarExtra` labels drop SF Symbol images interpolated into `Text` (only the
/// text shows), so the label content is drawn with `ImageRenderer` into a template `NSImage`.
/// The system tints a template image for light and dark menubars.
///
/// Adding a metric means adding one `LabelField` to `fields`, in menubar order. Read the store
/// here, not inside the rendered views: only reads made during this body make the label refresh.
struct MenuBarLabel: View {
    let store: MetricsStore

    private var fields: [LabelField] {
        [
            LabelField(symbol: "cpu", value: Format.percentField(store.cpu?.percent)),
            LabelField(symbol: "memorychip", value: Format.percentField(store.memory?.percent)),
            LabelField(symbol: "internaldrive", value: Format.percentField(store.disk?.percent)),
            rateField(symbol: "arrow.down", store.network.rate?.receivedPerSecond),
            rateField(symbol: "arrow.up", store.network.rate?.sentPerSecond),
        ]
    }

    private func rateField(symbol: String, _ bytesPerSecond: Double?) -> LabelField {
        let parts = Format.rateParts(bytesPerSecond)
        return LabelField(symbol: symbol, value: parts.number, unit: parts.unit)
    }

    var body: some View {
        Image(nsImage: Self.render(fields))
            .accessibilityLabel(fields.map { $0.value + $0.unit }.joined(separator: ", "))
    }

    private static func render(_ fields: [LabelField]) -> NSImage {
        let renderer = ImageRenderer(content: LabelContent(fields: fields))
        renderer.scale = 2  // retina; a fixed scale avoids blur when the focused display changes
        let image = renderer.nsImage ?? NSImage()
        image.isTemplate = true
        return image
    }
}

/// Every inline field in order, separated by a fixed gap. Each value is a fixed-width string,
/// so the rendered width never changes as values tick.
private struct LabelContent: View {
    let fields: [LabelField]

    var body: some View {
        HStack(spacing: 10) {
            ForEach(fields) { field in
                HStack(spacing: 3) {
                    Image(systemName: field.symbol)
                    HStack(spacing: 0) {
                        Text(field.value).monospacedDigit()
                        if !field.unit.isEmpty {
                            Text(field.unit).fontDesign(.monospaced)
                        }
                    }
                }
            }
        }
        .font(.system(size: 13, weight: .medium))
        .foregroundStyle(.black)
        .fixedSize()
    }
}
