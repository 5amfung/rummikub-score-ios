import CoreGraphics

struct TableSplit {
    let upperHeight: CGFloat
    let lowerHeight: CGFloat
    let hasHinge: Bool
    let statusRowHeight: CGFloat
}

struct GameLayout {
    enum Display {
        case phone, tablet, hinged(CGRect, topInset: CGFloat)
    }

    static let controlHeight: CGFloat = 52
    static let keyHeight: CGFloat = 62
    private static let phoneSize = CGSize(width: 390, height: 770)
    private static let panelSize = CGSize(width: 669, height: 430)

    let scale: CGFloat
    let split: TableSplit?

    init(size: CGSize, display: Display) {
        let upper: CGFloat
        let lower: CGFloat
        let hasHinge: Bool
        let statusRowHeight: CGFloat
        switch display {
        case .hinged(let fold, let inset):
            upper = fold.minY
            lower = size.height - fold.maxY
            hasHinge = true
            let gaugeCenterBelowMidpoint: CGFloat = 7
            statusRowHeight = max(0, inset - 2 * gaugeCenterBelowMidpoint)
        case .tablet where size.width >= 600 && size.height >= 800:
            lower = max(Self.panelSize.height, size.height / 2)
            upper = size.height - lower
            hasHinge = false
            statusRowHeight = 0
        case .tablet, .phone:
            let minimumScale = 44 / Self.controlHeight
            let fit = min(size.width / Self.phoneSize.width, size.height / Self.phoneSize.height)
            let portrait = max(minimumScale, fit)
            if case .tablet = display {
                scale = min(1, portrait)
            } else {
                scale = size.width < size.height ? portrait : 1
            }
            split = nil
            return
        }

        scale = max(1, min(size.width / Self.panelSize.width, lower / Self.panelSize.height))
        split = TableSplit(upperHeight: upper / scale, lowerHeight: lower / scale,
                           hasHinge: hasHinge, statusRowHeight: statusRowHeight / scale)
    }

    func logicalSize(for viewport: CGSize) -> CGSize {
        CGSize(width: viewport.width / scale, height: viewport.height / scale)
    }
}
