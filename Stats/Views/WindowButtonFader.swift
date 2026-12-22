import AppKit
import SwiftUI

/// Fades the hosting window's close, minimize and zoom buttons. Faded buttons keep working.
struct WindowButtonFader: NSViewRepresentable {
    let isVisible: Bool

    func makeNSView(context: Context) -> FaderView { FaderView() }

    func updateNSView(_ view: FaderView, context: Context) {
        view.isButtonsVisible = isVisible
    }

    final class FaderView: NSView {
        var isButtonsVisible = false {
            didSet { if isButtonsVisible != oldValue { apply(animated: true) } }
        }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            apply(animated: false)
        }

        private func apply(animated: Bool) {
            let kinds: [NSWindow.ButtonType] = [.closeButton, .miniaturizeButton, .zoomButton]
            let buttons = kinds.compactMap { window?.standardWindowButton($0) }
            let alpha: CGFloat = isButtonsVisible ? 1 : 0
            NSAnimationContext.runAnimationGroup { context in
                context.duration = animated ? 0.2 : 0
                buttons.forEach { $0.animator().alphaValue = alpha }
            }
        }
    }
}
