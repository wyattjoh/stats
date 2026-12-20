import AppKit
import SwiftUI

/// One inline value: a short text title and its already-formatted value.
private struct LabelField: Identifiable {
    let title: String
    let value: String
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
            LabelField(title: "CPU", value: Format.percent(store.cpu?.percent)),
            LabelField(title: "MEM", value: Format.percent(store.memory?.percent)),
            LabelField(title: "SSD", value: Format.percent(store.disk?.percent)),
        ]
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
        Image(nsImage: Self.render(percents: percents, rates: rates))
            .accessibilityLabel(
                (percents + rates).map { "\($0.title) \($0.value)" }.joined(separator: ", "))
    }

    private static func render(percents: [LabelField], rates: [LabelField]) -> NSImage {
        let renderer = ImageRenderer(content: LabelContent(percents: percents, rates: rates))
        renderer.scale = 2  // retina; a fixed scale avoids blur when the focused display changes
        let image = renderer.nsImage ?? NSImage()
        image.isTemplate = true
        return image
    }
}

/// A small title over each percentage, then upload over download. Everything is left-aligned, and
/// every value sits in a `Slot`, so the rendered width never changes as values tick.
private struct LabelContent: View {
    let percents: [LabelField]
    let rates: [LabelField]

    var body: some View {
        HStack(spacing: 5) {
            ForEach(percents) { field in
                // Negative spacing pulls the title down onto the number's line box.
                VStack(alignment: .leading, spacing: -3.5) {
                    Text(field.title).font(.system(size: 8, weight: .heavy))
                    Slot(template: Format.percentTemplate, text: field.value)
                        .font(.system(size: 11, weight: .semibold))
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
        .foregroundStyle(.black)
        .fixedSize()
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
