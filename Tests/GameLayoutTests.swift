import CoreGraphics
import Testing
@testable import Scorekeeper

@Test func duoKeepsTheOriginalControlsAndFoldClearance() throws {
    let size = CGSize(width: 669, height: 903)
    let fold = CGRect(x: 0, y: 425, width: 669, height: 48)
    let layout = GameLayout(size: size, display: .hinged(fold, topInset: 48))
    let split = try #require(layout.split)
    #expect(split.hasHinge)
    #expect(layout.scale == 1)
    #expect(split.upperHeight == 425)
    #expect(split.lowerHeight == 430)
}

@Test(arguments: [CGFloat(669), 900])
func duoStatusStaysAtTheGaugeCenterRegardlessOfPanelScale(width: CGFloat) throws {
    let size = CGSize(width: width, height: 1200)
    let fold = CGRect(x: 0, y: 610, width: width, height: 48)
    let layout = GameLayout(size: size, display: .hinged(fold, topInset: 82))
    let split = try #require(layout.split)
    let centerY = 82 - split.statusRowHeight * layout.scale / 2
    #expect(abs(centerY - 48) < 0.01)
}

@Test func scaledPanelsStayOnTheirOwnSidesOfAnOffCenterFold() throws {
    let size = CGSize(width: 900, height: 1200)
    let fold = CGRect(x: 0, y: 610, width: 900, height: 48)
    let layout = GameLayout(size: size, display: .hinged(fold, topInset: 54))
    let split = try #require(layout.split)
    let logical = layout.logicalSize(for: size)
    #expect(layout.scale > 1)
    #expect(abs(split.upperHeight * layout.scale - fold.minY) < 0.01)
    #expect(abs((logical.height - split.lowerHeight) * layout.scale - fold.maxY) < 0.01)
}

@Test(arguments: [
    CGSize(width: 768, height: 980),
    CGSize(width: 834, height: 1150),
    CGSize(width: 1032, height: 1332),
    CGSize(width: 1332, height: 1032)
])
func tabletFitsTheWholeKeypadAndUsesTheAvailableSpace(size: CGSize) throws {
    let layout = GameLayout(size: size, display: .tablet)
    let split = try #require(layout.split)
    let logical = layout.logicalSize(for: size)
    #expect(!split.hasHinge)
    #expect(split.statusRowHeight == 0)
    #expect(layout.scale > 1)
    #expect(logical.width >= 668.99)
    #expect(split.lowerHeight >= 429.99)
    #expect(logical.width < 669.01 || split.lowerHeight < 430.01)
    #expect(abs(split.upperHeight + split.lowerHeight - logical.height) < 0.01)
}

@Test func rotatingAndResizingRecomputesTheFit() throws {
    let portrait = GameLayout(size: CGSize(width: 834, height: 1150), display: .tablet)
    let landscape = GameLayout(size: CGSize(width: 1150, height: 834), display: .tablet)
    let narrow = GameLayout(size: CGSize(width: 560, height: 1150), display: .tablet)
    #expect(portrait.scale > landscape.scale)
    #expect(try #require(landscape.split).lowerHeight == 430)
    #expect(narrow.split == nil)
    #expect(narrow.scale == 1)
}

@Test(arguments: [
    CGSize(width: 320, height: 548),
    CGSize(width: 375, height: 647),
    CGSize(width: 390, height: 763),
    CGSize(width: 430, height: 620),
    CGSize(width: 820, height: 375),
    .zero
])
func compactAndShortWindowsPreserveTapTargets(size: CGSize) {
    let layout = GameLayout(size: size, display: .phone)
    #expect(layout.split == nil)
    #expect(layout.scale <= 1)
    #expect(layout.scale * GameLayout.controlHeight >= 44)
    if size.width > size.height {
        #expect(layout.logicalSize(for: size) == size)
    }
}

@Test(arguments: [
    CGSize(width: 375, height: 647),
    CGSize(width: 375, height: 731),
    CGSize(width: 390, height: 763),
    CGSize(width: 414, height: 716),
    CGSize(width: 402, height: 790),
    CGSize(width: 440, height: 860)
])
func portraitPhonesFitTheScoreEntryControls(size: CGSize) {
    let layout = GameLayout(size: size, display: .phone)
    let logical = layout.logicalSize(for: size)
    #expect(layout.split == nil)
    #expect(logical.width >= 389.99)
    #expect(logical.height >= 760)
    #expect(layout.scale * GameLayout.controlHeight >= 44)
}

@Test func largerPhonesGrowWithoutLosingRoomForTheSaveButton() {
    let size = CGSize(width: 440, height: 854)
    let layout = GameLayout(size: size, display: .phone)
    let logical = layout.logicalSize(for: size)
    #expect(layout.split == nil)
    #expect(layout.scale > 1.1)
    #expect(logical.width >= 390)
    #expect(logical.height >= 769.99)
}

@Test func keyboardOnlyShortensTheSetupViewport() {
    let size = CGSize(width: 1032, height: 1332)
    let layout = GameLayout(size: size, display: .tablet)
    let full = layout.logicalSize(for: size)
    let editing = layout.logicalSize(for: CGSize(width: 1032, height: 740))
    #expect(editing.width == full.width)
    #expect(abs(editing.height * layout.scale - 740) < 0.01)
}

@Test func wideningTabletWindowPreservesControlSizeAtTheSplit() {
    let compact = GameLayout(size: CGSize(width: 599, height: 1150), display: .tablet)
    let wide = GameLayout(size: CGSize(width: 600, height: 1150), display: .tablet)
    #expect(compact.split == nil)
    #expect(wide.split != nil)
    for height in [GameLayout.controlHeight, GameLayout.keyHeight] {
        #expect(compact.scale * height >= 44)
        #expect(wide.scale * height >= compact.scale * height)
    }
}
