import SwiftUI

extension ShapeStyle where Self == Color {
    static var ink: Color { Color(red: 0.026, green: 0.09, blue: 0.105) }
    static var ivory: Color { Color(red: 1, green: 0.97, blue: 0.885) }
    static var mintLeaf: Color { Color(red: 0.53, green: 0.96, blue: 0.74) }
    static var coral: Color { Color(red: 1, green: 0.54, blue: 0.45) }
    static var honey: Color { Color(red: 1, green: 0.8, blue: 0.37) }
}

extension Seat {
    var color: Color {
        switch self {
        case .first: .coral
        case .second: Color(red: 0.45, green: 0.79, blue: 1)
        case .third: .honey
        case .fourth: .mintLeaf
        }
    }
}

extension Int {
    var signedPoints: String { self > 0 ? "+\(self)" : String(self).replacingOccurrences(of: "-", with: "−") }
    var time: String { String(format: "%ld:%02ld", self / 60, self % 60) }
}

struct Felt: View {
    var body: some View {
        LinearGradient(colors: [Color(red: 0.06, green: 0.21, blue: 0.21), .ink, .ink],
                       startPoint: .topLeading, endPoint: .bottomTrailing)
            .ignoresSafeArea()
    }
}

struct ActionStyle: ButtonStyle {
    @Environment(\.isEnabled) private var enabled
    var primary = false
    var height: CGFloat = 54
    var font: Font = .headline

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(font)
            .lineLimit(1).minimumScaleFactor(0.7)
            .foregroundStyle(primary && enabled ? Color.ink : Color.ivory.opacity(enabled ? 1 : 0.66))
            .frame(maxWidth: .infinity, minHeight: height)
            .background(primary && enabled ? Color.mintLeaf : Color.white.opacity(0.095), in: .rect(cornerRadius: 17))
            .opacity(configuration.isPressed ? 0.7 : 1)
            .scaleEffect(configuration.isPressed ? 0.975 : 1)
    }
}

struct SeatBadge: View {
    let seat: Seat

    var body: some View {
        Text("\(seat.rawValue + 1)")
            .font(.headline.bold())
            .frame(width: 32, height: 38)
            .foregroundStyle(.ink)
            .background(seat.color, in: .rect(cornerRadius: 8))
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
                        .foregroundStyle(seat.color.mix(with: .black, by: 0.24))
                    Circle().fill(.black.opacity(0.09)).frame(width: 11, height: 11)
                        .shadow(color: .white, radius: 1, y: 1)
                }
                .frame(width: 66, height: 94)
                .background(.ivory.gradient, in: .rect(cornerRadius: 13))
                .shadow(color: .ivory.opacity(0.65), radius: 0, y: 4)
                .shadow(color: .black.opacity(0.38), radius: 6, x: -3, y: 11)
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
        Button(action: back) {
            Label(title, systemImage: "chevron.left")
                .font(.headline)
                .foregroundStyle(.mintLeaf)
                .frame(minHeight: 44)
                .contentShape(.rect)
        }
    }
}

extension View {
    func surface(_ color: Color = .white.opacity(0.065), radius: CGFloat = 20) -> some View {
        background(color, in: .rect(cornerRadius: radius))
            .overlay {
                RoundedRectangle(cornerRadius: radius)
                    .strokeBorder(.white.opacity(0.08))
                    .allowsHitTesting(false)
            }
    }
}
