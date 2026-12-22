import SwiftUI

/// One metric on a 0-100 bar: the warning and critical zones in colour, solid up to the current
/// reading and faded past it, with a draggable thumb at the start of each enabled zone.
struct ThresholdBar: View {
    @Binding var thresholds: AlertThresholds
    let current: Double?

    private static let thumbSize: CGFloat = 16
    private static let trackHeight: CGFloat = 8

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            ZStack(alignment: .leading) {
                // Flattened first, so the yellow under the critical zone doesn't show through.
                zones(width: width).compositingGroup().opacity(0.3)
                zones(width: width).mask(alignment: .leading) {
                    Rectangle().frame(width: width * min(max(current ?? 0, 0), 100) / 100)
                }
                if thresholds.warningEnabled {
                    thumb("Warning level", AlertColor.warning, $thresholds.warningPercent, width: width)
                }
                if thresholds.criticalEnabled {
                    thumb("Critical level", AlertColor.critical, $thresholds.criticalPercent, width: width)
                }
            }
            .frame(maxHeight: .infinity)
            .coordinateSpace(.named(Self.space))
        }
        .frame(height: Self.thumbSize)
    }

    private static let space = "ThresholdBar"

    private func zones(width: CGFloat) -> some View {
        ZStack(alignment: .leading) {
            Color.secondary
            if thresholds.warningEnabled {
                AlertColor.warning.padding(.leading, width * CGFloat(thresholds.warningPercent) / 100)
            }
            if thresholds.criticalEnabled {
                AlertColor.critical.padding(.leading, width * CGFloat(thresholds.criticalPercent) / 100)
            }
        }
        .frame(height: Self.trackHeight)
        .clipShape(Capsule())
    }

    private func thumb(_ label: String, _ color: Color, _ percent: Binding<Int>, width: CGFloat) -> some View {
        Circle()
            .fill(.white)
            .strokeBorder(color, lineWidth: 4)
            .shadow(color: .black.opacity(0.3), radius: 1, y: 0.5)
            .frame(width: Self.thumbSize, height: Self.thumbSize)
            .offset(x: width * CGFloat(percent.wrappedValue) / 100 - Self.thumbSize / 2)
            .gesture(
                DragGesture(minimumDistance: 0, coordinateSpace: .named(Self.space)).onChanged { drag in
                    guard width > 0 else { return }
                    percent.wrappedValue = Int((drag.location.x / width * 100).rounded())
                }
            )
            // The steppers below the bar carry the same values for keyboard and VoiceOver.
            .accessibilityHidden(true)
            .help("\(label): \(percent.wrappedValue)%")
    }
}
