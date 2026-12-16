import SwiftUI

struct TableSplit {
    let upperHeight: CGFloat
    let lowerHeight: CGFloat
    let hasHinge: Bool

    init?(geometry: GeometryProxy, hinge: DeviceHinge.Status?) {
        let size = geometry.size
        hasHinge = hinge != nil
        if hinge == nil {
            guard UIDevice.current.userInterfaceIdiom == .pad,
                  size.width >= 600, size.height >= 800 else { return nil }
            lowerHeight = max(430, size.height / 2)
            upperHeight = size.height - lowerHeight
            return
        }
        guard hinge == .fullyOpen || hinge == .partiallyOpen else { return nil }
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
            if sideways {
                Image(systemName: "rotate.right")
                    .font(.system(size: 52, weight: .medium))
                    .foregroundStyle(.tint)
                    .accessibilityHidden(true)
            } else {
                PartlyOpenDuo()
                    .fill(Color(white: 0.42))
                    .stroke(.white, lineWidth: 2.5)
                    .frame(width: 34, height: 40)
                    .frame(width: 68, height: 68)
                    .background(Color(white: 0.24), in: .rect(cornerRadius: 16))
                    .accessibilityHidden(true)
            }
            Text(sideways ? "Rotate your Duo" : "Open your Duo")
                .font(.title.bold())
            Text(sideways
                ? "Turn your Duo so the fold runs across the screen and the controls sit below it."
                : "Open it flat or rest the lower half on the table and tilt the countdown toward the players.")
                .frame(maxWidth: 320)
        }
        .padding(24)
        .multilineTextAlignment(.center)
    }
}

private struct PartlyOpenDuo: Shape {
    func path(in rect: CGRect) -> Path {
        let corners = [
            CGPoint(x: 0, y: 0), CGPoint(x: 25, y: 0), CGPoint(x: 23, y: 15),
            CGPoint(x: 25, y: 30), CGPoint(x: 0, y: 30), CGPoint(x: 2, y: 15)
        ]
        var path = Path()
        path.move(to: CGPoint(x: 12.5, y: 0))
        for index in 1...corners.count {
            path.addArc(tangent1End: corners[index % corners.count],
                        tangent2End: corners[(index + 1) % corners.count], radius: 2.5)
        }
        path.closeSubpath()
        return path.applying(CGAffineTransform(translationX: rect.minX, y: rect.minY)
            .scaledBy(x: rect.width / 25, y: rect.height / 30))
    }
}
