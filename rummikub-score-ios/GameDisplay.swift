import SwiftUI

struct TableSplit {
    let upperHeight: CGFloat
    let lowerHeight: CGFloat

    init?(geometry: GeometryProxy, hinge: DeviceHinge.Status?) {
        guard hinge == .fullyOpen || hinge == .partiallyOpen else { return nil }
        let size = geometry.size
        let division = geometry.reservedRegions(kind: .division, options: .includeInactive).first
        if let fold = division?.frame {
            guard fold.width > fold.height else { return nil }
            upperHeight = fold.minY
            lowerHeight = size.height - fold.maxY
        } else {
            guard size.height > size.width else { return nil }
            let insets = geometry.safeAreaInsets
            let center = (size.height + insets.bottom - insets.top) / 2
            let clearance: CGFloat = 24
            upperHeight = center - clearance
            lowerHeight = size.height - center - clearance
        }
    }
}

struct GameDisplay<Content: View>: View {
    let pause: () -> Void
    @ViewBuilder let content: (_ split: TableSplit?) -> Content

    @State private var hinge: DeviceHinge.Status?

    var body: some View {
        GeometryReader { geometry in
            let split = TableSplit(geometry: geometry, hinge: hinge)
            let needsSetup = hinge != nil && split == nil
            Group {
                if needsSetup {
                    TabletopGuide(sideways: hinge != .closed)
                } else {
                    content(split)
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
