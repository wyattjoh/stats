import AppKit
import SwiftUI

/// One inline field: a short text title and its already-formatted, fixed-width value.
private struct LabelField: Identifiable {
    let title: String
    let value: String
    /// Drawn after `value` in a monospaced face, so units of different widths (B/s, KB/s) keep the field width.
    var unit = ""
    /// Draws the title small and rotated 90° counter-clockwise (reading bottom to top).
    var vertical = false
    var id: String { title }
}

/// The menubar item. The label content is drawn with `ImageRenderer` into a template `NSImage`,
/// which the system tints for light and dark menubars, so fonts and spacing are under our control.
///
/// Adding a metric means adding one `LabelField` to `fields`, in menubar order. Read the store
/// here, not inside the rendered views: only reads made during this body make the label refresh.
struct MenuBarLabel: View {
    let store: MetricsStore

    private var fields: [LabelField] {
        [
            LabelField(title: "CPU", value: Format.percentField(store.cpu?.percent), vertical: true),
            LabelField(title: "MEM", value: Format.percentField(store.memory?.percent), vertical: true),
            LabelField(title: "SSD", value: Format.percentField(store.disk?.percent), vertical: true),
            rateField(title: "\u{2193}", store.network.rate?.receivedPerSecond),
            rateField(title: "\u{2191}", store.network.rate?.sentPerSecond),
        ]
    }

    private func rateField(title: String, _ bytesPerSecond: Double?) -> LabelField {
        let parts = Format.rateParts(bytesPerSecond)
        return LabelField(title: title, value: parts.number, unit: parts.unit)
    }

    var body: some View {
        Image(nsImage: Self.render(fields))
            .accessibilityLabel(fields.map { "\($0.title) \($0.value)\($0.unit)" }.joined(separator: ", "))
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
                HStack(spacing: 1) {
                    if field.vertical {
                        VerticalTitle(text: field.title)
                    } else {
                        Text(field.title)
                    }
                    HStack(spacing: 2) {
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

/// A small title rotated 90° counter-clockwise. `rotationEffect` does not change layout, so the
/// frames swap the text's width and height by hand; the frame is fixed so every title is the same size.
private struct VerticalTitle: View {
    let text: String

    private static let length: CGFloat = 20
    private static let thickness: CGFloat = 9

    var body: some View {
        Text(text)
            .font(.system(size: 8, weight: .bold))
            .fixedSize()
            .frame(width: Self.length, height: Self.thickness)
            .rotationEffect(.degrees(-90))
            .frame(width: Self.thickness, height: Self.length)
    }
}
