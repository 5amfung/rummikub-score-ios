import AppKit
import CoreImage

// Run from AppStore. Use the unmodified simulator captures as the display textures.
let pages: [(screen: String, first: String, second: String, top: Int, bottom: Int, accent: Int)] = [
    ("play", "Four scores.", "One turn timer.", 0x09675F, 0x032931, 0xFFDB74),
    ("score", "Tap the tiles.", "Skip the math.", 0xFFE195, 0xFFB746, 0x9A3816),
    ("history", "Revisit scores", "from past games.", 0xC8E9FF, 0x78BDF3, 0x135BA3),
    ("standings", "See who won", "and by how much.", 0xFFCEBE, 0xFF8E7A, 0xA12840),
    ("setup", "Choose your", "turn length.", 0xB7F5DA, 0x5DCCAB, 0x006458)
]
let cream = 0xFFF7E7
let ink = 0x122F40
let tileColors = [0xEF5036, 0x0D84C9, 0xF49706]
let icon = NSImage(contentsOfFile: "../rummikub-score-ios/Assets.xcassets/AppIcon.appiconset/TileScore.png")!

func color(_ value: Int, _ alpha: CGFloat = 1) -> NSColor {
    NSColor(srgbRed: CGFloat(value >> 16) / 255, green: CGFloat(value >> 8 & 255) / 255,
            blue: CGFloat(value & 255) / 255, alpha: alpha)
}

func render(_ path: String, _ width: Int, _ height: Int, _ draw: (CGRect) -> Void) throws {
    let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8,
        bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!,
        bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: false)
    NSGraphicsContext.current!.imageInterpolation = .high
    draw(CGRect(x: 0, y: 0, width: width, height: height))
    NSGraphicsContext.restoreGraphicsState()
    let image = NSBitmapImageRep(cgImage: context.makeImage()!)
    try image.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: path), options: .atomic)
}

func label(_ text: String, _ size: CGFloat, _ paint: Int) -> NSAttributedString {
    let font = NSFont.systemFont(ofSize: size, weight: .heavy)
    let rounded = NSFont(descriptor: font.fontDescriptor.withDesign(.rounded)!, size: size)!
    return NSAttributedString(string: text, attributes: [.font: rounded, .foregroundColor: color(paint),
                                                         .kern: -size * 0.032])
}

func center(_ text: NSAttributedString, _ x: CGFloat, _ y: CGFloat) {
    let size = text.size()
    text.draw(at: CGPoint(x: x - size.width / 2, y: y - size.height / 2))
}

func rounded(_ rect: CGRect, _ radius: CGFloat) -> NSBezierPath {
    NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius)
}

func tile(_ number: Int, x: CGFloat, y: CGFloat, angle: CGFloat, size: CGFloat, paint: Int? = nil) {
    NSGraphicsContext.saveGraphicsState()
    let transform = NSAffineTransform()
    transform.translateX(by: x, yBy: y)
    transform.rotate(byDegrees: angle)
    transform.scale(by: size / 160)
    transform.concat()
    let face = CGRect(x: -80, y: -114, width: 160, height: 228)
    let shadow = NSShadow()
    shadow.shadowOffset = CGSize(width: 4, height: -12)
    shadow.shadowColor = color(0x052229, 0.24)
    shadow.shadowBlurRadius = max(18, size / 10)
    shadow.set()
    color(0xCABD99).setFill()
    rounded(face.offsetBy(dx: 0, dy: -10), 26).fill()
    NSShadow().set()
    NSGradient(starting: .white, ending: color(0xFFF0CA))!.draw(in: rounded(face, 26), angle: -90)
    let numeral = paint ?? tileColors[number % 3]
    center(label(String(number), number > 9 ? 104 : 126, numeral), 0, 28)
    color(0xE4D7B6).setFill()
    NSBezierPath(ovalIn: CGRect(x: -19, y: -84, width: 38, height: 38)).fill()
    NSGraphicsContext.restoreGraphicsState()
}

let play = pages[0]

func creativeBackground(_ rect: CGRect) {
    NSGradient(starting: color(play.top), ending: color(play.bottom))!.draw(in: rect, angle: -90)
    NSGradient(colors: [color(0x19B69D, 0.65), color(0x17A89D, 0.19), color(0x001E2C, 0.44)])!
        .draw(in: rect, relativeCenterPosition: CGPoint(x: 0, y: 0.14))
    color(cream, 0.12).setStroke()
    for radius in stride(from: CGFloat(1810), through: 2020, by: 105) {
        let arc = NSBezierPath(ovalIn: CGRect(x: rect.midX - radius, y: rect.height * 0.73 - 1630 - radius,
                                             width: radius * 2, height: radius * 2))
        arc.lineWidth = 7
        arc.stroke()
    }
}

func sparkle(_ x: CGFloat, _ y: CGFloat, _ radius: CGFloat, _ paint: Int) {
    let star = NSBezierPath()
    let center = CGPoint(x: x, y: y)
    star.move(to: CGPoint(x: x, y: y + radius))
    for tip in [CGPoint(x: x + radius * 0.82, y: y), CGPoint(x: x, y: y - radius),
                CGPoint(x: x - radius * 0.82, y: y), CGPoint(x: x, y: y + radius)] {
        star.curve(to: tip, controlPoint1: center, controlPoint2: center)
    }
    color(paint).setFill()
    star.fill()
}

func stopwatch(x: CGFloat, y: CGFloat) {
    NSGraphicsContext.saveGraphicsState()
    let context = NSGraphicsContext.current!.cgContext
    context.translateBy(x: x, y: y)
    context.scaleBy(x: 0.96, y: 0.96)
    context.rotate(by: -.pi / 18)
    func disc(_ radius: CGFloat) -> NSBezierPath {
        NSBezierPath(ovalIn: CGRect(x: -radius, y: -radius, width: radius * 2, height: radius * 2))
    }
    let gold = NSGradient(colors: [color(0xF2930A), color(0xFFCE42), color(0xFFF1A4)])!
    for angle in [CGFloat(0), -.pi / 4] {
        context.saveGState()
        context.rotate(by: angle)
        if angle != 0 { context.scaleBy(x: 0.68, y: 0.91) }
        color(0xC87513).setFill()
        rounded(CGRect(x: -37, y: 244, width: 74, height: 80), 12).fill()
        let cap = CGRect(x: -76, y: 299, width: 152, height: 55)
        rounded(cap.offsetBy(dx: 0, dy: -11), 16).fill()
        gold.draw(in: rounded(cap, 16), angle: 90)
        context.restoreGState()
    }
    context.saveGState()
    context.translateBy(x: 0, y: -18)
    context.setShadow(offset: CGSize(width: 0, height: -20), blur: 32, color: color(0x001E27, 0.46).cgColor)
    color(0xBC650A).setFill()
    disc(270).fill()
    context.restoreGState()
    gold.draw(in: disc(270), angle: 72)
    NSGradient(starting: color(0xC06B13), ending: color(0xFFE887))!.draw(in: disc(231), angle: -90)
    NSGradient(starting: .white, ending: color(0xFFF0CA))!.draw(in: disc(220), angle: -90)
    let sector = NSBezierPath()
    sector.move(to: .zero)
    sector.appendArc(withCenter: .zero, radius: 217, startAngle: 90, endAngle: 40, clockwise: true)
    color(0xFFCF4C, 0.48).setFill()
    sector.fill()
    color(ink).setFill()
    for index in 0..<60 {
        let major = index.isMultiple(of: 5)
        let tick = major ? CGRect(x: -10, y: 157, width: 20, height: 44)
                         : CGRect(x: -3, y: 186, width: 6, height: 14)
        rounded(tick, tick.width / 2).fill()
        context.rotate(by: .pi / 30)
    }
    context.rotate(by: -50 * .pi / 180)
    color(tileColors[0]).setFill()
    rounded(CGRect(x: -15, y: -57, width: 30, height: 233), 15).fill()
    color(ink).setFill()
    disc(36).fill()
    color(play.accent).setFill()
    disc(14).fill()
    NSGraphicsContext.restoreGraphicsState()
}

try render("en-US/header.png", 3840, 1646) { rect in
    creativeBackground(rect)
    sparkle(946, 1034, 86, play.accent)
    sparkle(1056, 1117, 38, cream)
    sparkle(2080, 1197, 54, cream)
    sparkle(2840, 627, 78, play.accent)
    sparkle(2944, 724, 38, cream)
    tile(1, x: 1340, y: 804, angle: 17, size: 340, paint: tileColors[0])
    tile(2, x: 1614, y: 880, angle: 0, size: 340, paint: tileColors[1])
    tile(3, x: 1905, y: 804, angle: -17, size: 340, paint: tileColors[2])
    stopwatch(x: 2435, y: 790)
}

try render("en-US/search-results.png", 3840, 2560) { rect in
    creativeBackground(rect)
    tile(7, x: 992, y: 1288, angle: 21, size: 299)
    tile(8, x: 2855, y: 1052, angle: -17, size: 351)
    tile(9, x: 844, y: 540, angle: -15, size: 247)
    sparkle(626, 849, 54, play.accent)
    sparkle(2780, 1488, 69, cream)
    sparkle(2895, 1447, 35, play.accent)
    let first = label(play.first, 165, cream)
    let second = label(play.second, 165, play.accent)
    center(first, rect.midX - second.size().width / 2 - 24, 1693)
    center(second, rect.midX + first.size().width / 2 + 24, 1693)

    let capture = NSImage(contentsOfFile: "source/iPhone-Duo/play.png")!
    let scores = CGRect(x: 0, y: capture.size.height - 1401, width: capture.size.width, height: 1191)
    let panel = CGRect(x: rect.midX - 645, y: 810, width: 1290, height: 1290 * scores.height / scores.width)
    let shadow = NSShadow()
    shadow.shadowOffset = CGSize(width: 0, height: -22)
    shadow.shadowBlurRadius = 42
    shadow.shadowColor = color(0x04252E, 0.4)
    shadow.set()
    color(0xCABD99).setFill()
    rounded(panel.offsetBy(dx: 0, dy: -18), 85).fill()
    NSShadow().set()
    rounded(panel, 85).addClip()
    capture.draw(in: panel, from: scores, operation: .copy, fraction: 1)
}

let projection = CIContext()

func drawDuo(_ capture: NSImage, in frame: CGRect) {
    // Project the bezel and the real screen together so they share the same hinge.
    let edge = 30
    let texture = CGContext(data: nil, width: 2007 + 2 * edge, height: 2853 + 2 * edge,
        bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    let body = CGRect(x: 0, y: 0, width: texture.width, height: texture.height)
    let display = body.insetBy(dx: CGFloat(edge), dy: CGFloat(edge))
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(cgContext: texture, flipped: false)
    rounded(body, 147).addClip()
    NSGradient(colors: [color(0x233845), color(0x71838B), color(0x152A36),
                        color(0x71838B), color(0x233845)])!.draw(in: body, angle: 0)
    color(0x10232D).setFill()
    rounded(body.insetBy(dx: 6, dy: 6), 141).fill()
    rounded(display, 117).addClip()
    capture.draw(in: display)
    let fold = CGRect(x: 0, y: body.midY - 70, width: body.width, height: 140)
    let shade = 0x122C37
    color(shade, 0.045).setFill()
    CGRect(x: 0, y: 0, width: body.width, height: fold.minY).fill()
    NSGradient(colors: [color(shade, 0.045), color(shade, 0.07), color(shade, 0.19),
                        color(0xFFFFFF, 0.38), color(0xFFFFFF, 0)])!.draw(in: fold, angle: 90)
    NSGraphicsContext.restoreGraphicsState()

    // Each panel tilts toward the viewer. Both meet at the same depth.
    let upper: CGFloat = 17 * .pi / 180
    let lower: CGFloat = 33 * .pi / 180
    let distance: CGFloat = 4.8 // camera distance in half-screen lengths
    let top = distance / (distance - sin(upper))
    let bottom = distance / (distance - sin(lower))
    let unit = frame.height / (cos(upper) * top + cos(lower) * bottom)
    let halfWidth = unit * body.width / body.height
    let hinge = round(frame.minY + unit * cos(lower) * bottom)
    let image = CIImage(cgImage: texture.makeImage()!)

    typealias Edge = (y: CGFloat, scale: CGFloat)
    func panel(_ source: CGRect, top: Edge, bottom: Edge) -> CIImage {
        image.cropped(to: source).applyingFilter("CIPerspectiveTransform", parameters: [
            "inputTopLeft": CIVector(x: frame.midX - halfWidth * top.scale, y: top.y),
            "inputTopRight": CIVector(x: frame.midX + halfWidth * top.scale, y: top.y),
            "inputBottomLeft": CIVector(x: frame.midX - halfWidth * bottom.scale, y: bottom.y),
            "inputBottomRight": CIVector(x: frame.midX + halfWidth * bottom.scale, y: bottom.y)
        ])
    }
    let (upperHalf, lowerHalf) = body.divided(atDistance: body.midY, from: .maxYEdge)
    // Overlap a pixel to keep antialiasing from opening a gap at the fold.
    let upperImage = panel(upperHalf, top: (frame.maxY, top), bottom: (hinge - 0.5, 1))
    let lowerImage = panel(lowerHalf, top: (hinge + 0.5, 1), bottom: (frame.minY, bottom))
    let phone = upperImage.composited(over: lowerImage)
    let bounds = phone.extent.integral
    guard let rendered = projection.createCGImage(phone, from: bounds) else {
        fatalError("Core Image could not render the Duo. Check graphics access.")
    }
    let context = NSGraphicsContext.current!.cgContext
    context.saveGState()
    context.setShadow(offset: CGSize(width: 0, height: -30), blur: 48, color: color(0x04252E, 0.38).cgColor)
    context.draw(rendered, in: bounds)
    context.restoreGState()
}

let devices: [(folder: String, width: Int, height: Int)] = [
    ("iPhone", 1320, 2868),
    ("iPhone-Duo", 2007, 2853),
    ("iPad", 2064, 2752)
]
for (device, width, height) in devices {
    let phone = device == "iPhone"
    let duo = device == "iPhone-Duo"
    try FileManager.default.createDirectory(atPath: "en-US/\(device)", withIntermediateDirectories: true)
    for (i, page) in pages.enumerated() {
        let capture = NSImage(contentsOfFile: "source/\(device)/\(page.screen).png")!
        try render("en-US/\(device)/0\(i+1)-\(page.screen).png", width, height) { rect in
            let mid = rect.midX
            let top = rect.height
            let primary = i == 0 ? cream : ink
            NSGradient(starting: color(page.top), ending: color(page.bottom))!.draw(in: rect, angle: -90)
            for n in 0..<3 {
                let radius = CGFloat(990 + 76*n)
                let arc = NSBezierPath(ovalIn: CGRect(x: mid-radius, y: 240-radius, width: radius*2, height: radius*2))
                color(cream, 0.15).setStroke()
                arc.lineWidth = 6
                arc.stroke()
            }
            let brand = label("Tile Score", 64, primary)
            let mark = CGRect(x: mid - (brand.size().width + 120)/2, y: top-175, width: 96, height: 96)
            NSGraphicsContext.saveGraphicsState()
            rounded(mark, 23).addClip()
            icon.draw(in: mark)
            NSGraphicsContext.restoreGraphicsState()
            center(brand, mark.maxX + 24 + brand.size().width/2, mark.midY)
            let maxWidth = max(label(page.first, 100, primary).size().width, label(page.second, 100, primary).size().width)
            let size = min(phone ? 157 : 167, 100 * (rect.width - (phone ? 128 : 300)) / maxWidth)
            center(label(page.first, size, primary), mid, top-323)
            center(label(page.second, size, page.accent), mid, top-481)
            let h: CGFloat = top - 755
            let w = h * capture.size.width / capture.size.height
            let screen = CGRect(x: mid-w/2, y: 92, width: w, height: h)
            let margin = duo ? screen.minX * 0.80 : screen.minX
            tile([7,4,9,6,3][i], x: margin*0.37, y: screen.maxY-190, angle: 21, size: margin*0.76)
            tile([8,7,5,2,1][i], x: rect.width-margin*0.37, y: screen.maxY-641, angle: -17, size: margin*0.79)
            tile([9,8,7,4,2][i], x: margin*0.34, y: 438, angle: -23, size: margin*0.80)
            if duo {
                drawDuo(capture, in: screen.insetBy(dx: -22, dy: -22))
                return
            }
            let radius: CGFloat = phone ? 116 : 30
            let bezel: CGFloat = phone ? 22 : 36
            NSGraphicsContext.saveGraphicsState()
            let shadow = NSShadow()
            shadow.shadowColor = color(0x04252E, 0.35)
            shadow.shadowBlurRadius = 52
            shadow.shadowOffset = CGSize(width: 0, height: -26)
            shadow.set()
            color(0x10232D).setFill()
            rounded(screen.insetBy(dx: -bezel, dy: -bezel), radius+bezel).fill()
            NSGraphicsContext.restoreGraphicsState()
            rounded(screen, radius).addClip()
            capture.draw(in: screen)
        }
    }
}

if let scratch = CommandLine.arguments.dropFirst().first {
    let history = pages.first { $0.screen == "history" }!
    let captions = [
        ("Four players.", "One turn timer."),
        ("Tap each tile", "left on the rack."),
        ("Leave the", "winner blank."),
        ("Save the round.", "Totals update."),
        (history.first, history.second),
        ("Leo wins", "by two points.")
    ]
    for (index, caption) in captions.enumerated() {
        try render("\(scratch)/caption-\(index).png", 886, 212) { rect in
            color(0x07554F).setFill()
            rect.fill()
            center(label(caption.0, 78, cream), 443, 151)
            center(label(caption.1, 78, 0xFFDB74), 443, 67)
        }
    }
}
