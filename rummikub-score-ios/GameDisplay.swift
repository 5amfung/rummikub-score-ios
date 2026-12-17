import SwiftUI

struct GameDisplay<Content: View>: View {
    let pause: () -> Void
    @ViewBuilder let content: (_ split: TableSplit?) -> Content

    @State private var hinge: DeviceHinge.Status?

    var body: some View {
        GeometryReader { viewport in
            // The keyboard reduces the scroll viewport, but must not change the layout or scale.
            GeometryReader { display in
                let layout = layout(for: display)
                if let layout {
                    let size = layout.logicalSize(for: viewport.size)
                    content(layout.split)
                        .frame(width: size.width, height: size.height)
                        .scaleEffect(layout.scale)
                        .frame(width: viewport.size.width, height: viewport.size.height)
                } else {
                    TabletopGuide(sideways: hinge != .closed)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .onAppear(perform: pause)
                }
            }
            .ignoresSafeArea(.keyboard, edges: .bottom)
        }
        .ignoresSafeArea(.keyboard, edges: hinge == nil ? [] : .bottom)
        .onHingeChange { _, context in
            hinge = context.hinge?.status
        }
    }

    private func layout(for geometry: GeometryProxy) -> GameLayout? {
        let size = geometry.size
        guard let hinge else {
            return GameLayout(size: size, display: UIDevice.current.userInterfaceIdiom == .pad ? .tablet : .phone)
        }
        guard hinge == .fullyOpen || hinge == .partiallyOpen else { return nil }
        let division = geometry.reservedRegions(kind: .division, options: .includeInactive).first
        if let fold = division?.frame {
            guard fold.width > fold.height else { return nil }
            return GameLayout(size: size, display: .hinged(fold))
        }
        guard size.height > size.width else { return nil }
        let insets = geometry.safeAreaInsets
        let center = (size.height + insets.bottom - insets.top) / 2
        let clearance: CGFloat = 24
        let fold = CGRect(x: 0, y: center - clearance, width: size.width, height: 2 * clearance)
        return GameLayout(size: size, display: .hinged(fold))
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
