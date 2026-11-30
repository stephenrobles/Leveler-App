#if os(iOS)
import SwiftUI

/// How the device is folded, reduced to what the layout cares about.
enum HingePosture: String, Sendable {
    /// No hinge, or the hinge is closed or fully open: lay out as one screen.
    case flat
    /// The hinge is partially open (laptop or book posture): keep content off the fold.
    case partiallyOpen
}

/// Lays out `main` on one half of a partially folded display and `secondary` on the other,
/// leaving the hinge band clear. The hinge runs across the display's shorter axis, so in a
/// landscape (book) posture the band is vertical and in a portrait (laptop) posture it is
/// horizontal. When the device is flat, only `main` is shown and it fills the screen.
struct HingeLayout<Main: View, Secondary: View>: View {
    /// Simulator-only override from launch arguments; `nil` means follow the real hinge.
    var forcedPosture: HingePosture?
    /// Builds the main pane; receives the posture so it can adapt its chrome.
    @ViewBuilder var main: (HingePosture) -> Main
    @ViewBuilder var secondary: () -> Secondary

    @State private var observedPosture: HingePosture = .flat

    /// Points kept clear on each side of the fold line.
    static var hingeBand: CGFloat { 44 }

    private var posture: HingePosture { forcedPosture ?? observedPosture }

    var body: some View {
        GeometryReader { geo in
            // The fold is at the centre of the physical display, which includes the safe
            // areas around this view; measure against that, not the inset size.
            let insets = geo.safeAreaInsets
            let fullWidth = geo.size.width + insets.leading + insets.trailing
            let fullHeight = geo.size.height + insets.top + insets.bottom
            if posture == .partiallyOpen {
                if fullWidth > fullHeight {
                    let foldX = fullWidth / 2 - insets.leading
                    HStack(spacing: 0) {
                        main(.partiallyOpen).frame(width: max(0, foldX - Self.hingeBand / 2))
                        hingeGap.frame(width: Self.hingeBand, height: geo.size.height)
                        secondary().frame(width: max(0, geo.size.width - foldX - Self.hingeBand / 2))
                    }
                } else {
                    let foldY = fullHeight / 2 - insets.top
                    VStack(spacing: 0) {
                        main(.partiallyOpen).frame(height: max(0, foldY - Self.hingeBand / 2))
                        hingeGap.frame(width: geo.size.width, height: Self.hingeBand)
                        secondary().frame(height: max(0, geo.size.height - foldY - Self.hingeBand / 2))
                    }
                }
            } else {
                main(.flat).frame(width: geo.size.width, height: geo.size.height)
            }
        }
        .ignoresSafeArea(.keyboard)
        .modifier(HingeObserver(posture: $observedPosture))
        .animation(.default, value: posture)
    }

    private var hingeGap: some View {
        Color.clear
    }
}

/// Feeds SwiftUI's hinge updates (iOS 27.1 and later) into a `HingePosture`.
private struct HingeObserver: ViewModifier {
    @Binding var posture: HingePosture

    func body(content: Content) -> some View {
        if #available(iOS 27.1, *) {
            content.onHingeChange { _, context in
                if let hinge = context.hinge, hinge.status == .partiallyOpen {
                    posture = .partiallyOpen
                } else {
                    posture = .flat
                }
            }
        } else {
            content
        }
    }
}
#endif
