import SwiftUI

private extension Color {
    init(rgb: UInt32) {
        self.init(red: Double(rgb >> 16) / 255, green: Double((rgb >> 8) & 255) / 255, blue: Double(rgb & 255) / 255)
    }
}

extension ShapeStyle where Self == Color {
    static var cream: Color { Color(rgb: 0xFFF7E7) }
    static var ink: Color { Color(rgb: 0x182F47) }
    static var seaGreen: Color { Color(rgb: 0x00796F) }
    static var sunshine: Color { Color(rgb: 0xFFCC48) }
    static var warning: Color { Color(rgb: 0xA74A02) }
    static var urgent: Color { Color(rgb: 0xC22141) }
    static var tileEdge: Color { Color(rgb: 0x8B5725) }
}

struct TileColors {
    let fill: Color
    let ink: Color

    static let standard = TileColors(fill: .white, ink: .ink)
    static let primary = TileColors(fill: .seaGreen, ink: .white)
    static let reset = TileColors(fill: .sunshine, ink: .ink)
    static let disabled = TileColors(fill: Color(white: 0.91), ink: .ink.opacity(0.62))
}

extension Seat {
    var colors: TileColors {
        switch self {
        case .first: TileColors(fill: Color(rgb: 0xFFBBAF), ink: Color(rgb: 0x9D213C))
        case .second: TileColors(fill: Color(rgb: 0xA6D9FF), ink: Color(rgb: 0x154B98))
        case .third: TileColors(fill: Color(rgb: 0xFFDB74), ink: Color(rgb: 0x7D4000))
        case .fourth: TileColors(fill: Color(rgb: 0x8FE5C4), ink: Color(rgb: 0x006453))
        }
    }
}

extension Int {
    var signedPoints: String { self > 0 ? "+\(self)" : String(self).replacingOccurrences(of: "-", with: "−") }
    var time: String { String(format: "%ld:%02ld", self / 60, self % 60) }
}

func withHaptic(_ action: @escaping () -> Void) -> () -> Void {
    {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        action()
    }
}

struct ActionStyle: ButtonStyle {
    @Environment(\.isEnabled) private var enabled
    var colors: TileColors = .standard
    var height: CGFloat = 64
    var font: Font = .title2.bold()
    var fillHeight = false

    func makeBody(configuration: Configuration) -> some View {
        let palette = enabled ? colors : .disabled
        configuration.label
            .font(font)
            .lineLimit(1).minimumScaleFactor(0.7)
            .foregroundStyle(palette.ink)
            .frame(maxWidth: .infinity, minHeight: height, maxHeight: fillHeight ? .infinity : nil)
            .surface(palette.fill, radius: 17)
            .contentShape(.rect)
            .opacity(configuration.isPressed ? 0.7 : 1)
            .scaleEffect(configuration.isPressed ? 0.975 : 1)
    }
}

struct SeatBadge: View {
    let seat: Seat
    var large = false

    var body: some View {
        Text("\(seat.rawValue + 1)")
            .font(large ? .title.bold() : .title3.bold())
            .frame(width: large ? 46 : 36, height: large ? 52 : 42)
            .foregroundStyle(seat.colors.ink)
            .background(seat.colors.fill, in: .rect(cornerRadius: 8))
            .accessibilityHidden(true)
    }
}

struct TileFan: View {
    var body: some View {
        ZStack {
            ForEach(Seat.allCases, id: \.self) { seat in
                let position = Double(seat.rawValue) - 1.5
                VStack(spacing: 6) {
                    Text("\(seat.rawValue + 1)")
                        .font(.system(size: 48, weight: .heavy, design: .rounded))
                        .foregroundStyle(seat.colors.ink)
                    Circle().fill(seat.colors.fill).frame(width: 11, height: 11)
                        .shadow(color: .white, radius: 1, y: 1)
                }
                .frame(width: 66, height: 94)
                .surface(radius: 13)
                .shadow(color: .tileEdge.opacity(0.22), radius: 0, y: 4)
                .shadow(color: .tileEdge.opacity(0.16), radius: 6, x: -3, y: 9)
                .rotationEffect(.degrees(position * 12))
                .offset(x: position * 51, y: position * position * 7)
            }
        }
        .frame(width: 250, height: 150)
        .accessibilityHidden(true)
    }
}

struct BackButton: View {
    let title: String
    let back: () -> Void

    var body: some View {
        Button(action: withHaptic(back)) {
            Label(title, systemImage: "chevron.left")
                .font(.title3.bold())
                .lineLimit(1).minimumScaleFactor(0.75)
                .foregroundStyle(.seaGreen)
                .frame(minHeight: 52)
                .contentShape(.rect)
        }
    }
}

extension View {
    func surface(_ color: Color = .white, radius: CGFloat = 20) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius)
        return background {
            shape.fill(color)
                .shadow(color: .tileEdge.opacity(0.14), radius: 2, y: 2)
        }
        .overlay {
            shape.strokeBorder(.tileEdge.opacity(0.16))
                .allowsHitTesting(false)
        }
    }
}
