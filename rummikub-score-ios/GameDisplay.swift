import SwiftUI

struct GameDisplay<Content: View>: View {
    let pause: () -> Void
    @ViewBuilder let content: (_ tabletop: Bool) -> Content

    @State private var hinge: DeviceHinge.Status?

    var body: some View {
        GeometryReader { geometry in
            let horizontal = geometry.reservedRegions(kind: .division).contains {
                $0.isActive && $0.frame.width > $0.frame.height
            }
            let tabletop = hinge == .partiallyOpen && horizontal
            let needsSetup = hinge != nil && !tabletop
            Group {
                if needsSetup {
                    TabletopGuide(sideways: hinge == .partiallyOpen)
                } else {
                    content(tabletop)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .onChange(of: needsSetup) { _, blocked in
                if blocked { pause() }
            }
        }
        .ignoresSafeArea(.keyboard, edges: hinge == nil ? [] : .bottom)
        .onHingeChange { _, context in
            hinge = context.hinge?.status
        }
    }
}

private struct TabletopGuide: View {
    let sideways: Bool

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: sideways ? "rotate.right" : "rectangle.split.1x2")
                .font(.system(size: 52, weight: .medium))
                .foregroundStyle(.tint)
                .accessibilityHidden(true)
            Text(sideways ? "Rotate your Duo" : "Set up your Duo")
                .font(.title.bold())
            Text(sideways
                ? "Turn the device so the fold runs across the screen. Rest the lower half on the table."
                : "Partially open your Duo and rest the lower half on the table. Face the countdown toward the players.")
                .frame(maxWidth: 320)
        }
        .padding(24)
        .multilineTextAlignment(.center)
    }
}
