import SwiftUI

struct Table: View {
    let session: Session
    let split: TableSplit?

    private var tabletop: Bool { split != nil }

    var body: some View {
        if session.screen == .setup && split?.hasHinge != true {
            Setup(session: session, split: split)
        } else if let split {
            let tabletHistory = !split.hasHinge && session.game == nil
            VStack(spacing: 0) {
                upright
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .padding(.horizontal, 20)
                    .padding(.vertical, 8)
                    .frame(height: tabletHistory ? 300 : split.upperHeight)
                    .overlay(alignment: .top) {
                        if session.active && split.statusRowHeight > 0 {
                            GeometryReader { row in
                                session.clock.statusLabel
                                    .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                                    .frame(width: row.size.width / 2, height: row.size.height)
                                    .frame(maxWidth: .infinity)
                            }
                            .frame(height: split.statusRowHeight)
                            .offset(y: -split.statusRowHeight)
                        }
                    }
                if split.hasHinge { Spacer(minLength: 0) }
                controls
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .frame(height: tabletHistory ? nil : split.lowerHeight)
            }
        } else {
            controls
        }
    }

    @ViewBuilder private var upright: some View {
        if let game = session.game {
            if session.active {
                Scoreboard(game: game, clock: session.clock, inlineStatus: split?.statusRowHeight == 0)
            } else {
                let standings = Standings(game: game, tabletop: true)
                ViewThatFits(in: .vertical) {
                    standings
                    ScrollView { standings }
                }
            }
        } else if session.screen == .setup {
            Setup(session: session, split: split)
        } else if split?.hasHinge == true {
            GameHistoryHeader(count: session.book.games.count)
                .frame(maxWidth: 600)
        } else {
            VStack(spacing: 20) {
                TileFan()
                Text("Game History").font(.largeTitle.bold())
            }
        }
    }

    @ViewBuilder private var controls: some View {
        if let game = session.game {
            panel(game: game)
        } else if session.screen == .setup {
            StartGameControls(session: session, tabletop: true)
                .padding(20)
        } else {
            GameHistory(session: session, split: split)
        }
    }

    @ViewBuilder private func panel(game: Game) -> some View {
        @Bindable var session = session
        switch session.screen {
        case .play: Play(session: session, game: game, tabletop: tabletop)
        case .score:
            ScoreEntry(names: game.names, draft: $session.draft, number: game.rounds.count + 1,
                       tabletop: tabletop, correcting: false, cancel: session.cancelEntry, save: session.saveEntry)
        case .correct(let index):
            ScoreEntry(names: game.names, draft: $session.draft, number: index + 1,
                       tabletop: tabletop, correcting: true, cancel: session.cancelEntry, save: session.saveEntry)
        case .rounds: RoundHistory(game: game, session: session, tabletop: tabletop)
        case .standings: Results(session: session, game: game, tabletop: tabletop)
        default: EmptyView()
        }
    }
}

private struct Play: View {
    @Environment(TurnSounds.self) private var audio
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    let session: Session
    let game: Game
    let tabletop: Bool

    var body: some View {
        let toggle = withHaptic {
            audio.send(.tap)
            session.clock.toggle()
        }
        let reset = withHaptic {
            audio.send(.tap)
            session.clock.reset()
        }
        GeometryReader { geometry in
            let compact = geometry.size.height < (tabletop ? 470 : 680)
            VStack(spacing: compact ? 6 : 14) {
                HStack {
                    BackButton(title: "Games", back: session.history)
                    Spacer()
                    Text("Round \(game.rounds.count + 1)")
                        .font(tabletop ? .title.bold() : .title3.bold())
                        .lineLimit(1).minimumScaleFactor(0.75)
                    Spacer()
                    Button(action: withHaptic { session.setActive(false) }) {
                        Text("End Game")
                            .font(tabletop ? .title2.bold() : .title3.bold())
                            .lineLimit(1).minimumScaleFactor(0.75)
                            .foregroundStyle(.urgent)
                            .frame(minHeight: GameLayout.controlHeight).contentShape(.rect)
                    }
                }
                if tabletop {
                    TabletopTimer(clock: session.clock, toggle: toggle, reset: reset)
                } else {
                    Scoreboard(game: game, clock: session.clock)
                    TimerControls(clock: session.clock, compact: compact, toggle: toggle, reset: reset)
                }
                HStack(spacing: 10) {
                    Button("End Round", systemImage: "checkmark.circle", action: withHaptic { session.scoreRound() })
                    Button("Round History", systemImage: "list.number", action: withHaptic(session.showRounds))
                }
                .buttonStyle(ActionStyle(height: tabletop ? 76 : (compact ? GameLayout.controlHeight : 68),
                                         font: tabletop ? .title.bold() : .title3.bold()))
            }
            .padding(.vertical, compact ? 4 : 12)
            .padding(.horizontal, 18)
            .frame(maxWidth: tabletop ? .infinity : 820)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .dynamicTypeSize(...(verticalSizeClass == .compact && !tabletop ? DynamicTypeSize.xxxLarge : .accessibility5))
        }
        .onAppear { audio.send(.prepareTap) }
    }
}

private struct Scoreboard: View {
    let game: Game
    let clock: TurnClock
    var inlineStatus = true

    var body: some View {
        GeometryReader { geometry in
            let wide = geometry.size.width > 510 || geometry.size.height < 320
            let tight = geometry.size.height < 245
            VStack(spacing: tight ? 5 : 14) {
                Countdown(clock: clock, inlineStatus: inlineStatus)
                PlayerTotals(names: game.names, totals: game.totals, wide: wide, tight: tight)
            }
        }
    }
}

private struct PlayerTotals: View {
    let names: Four<String>
    let totals: Four<Int>
    let wide: Bool
    let tight: Bool

    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 9), count: wide ? 4 : 2),
                  spacing: 9) {
            ForEach(Seat.allCases, id: \.self) { seat in
                VStack(alignment: .leading, spacing: tight ? 0 : 6) {
                    HStack(spacing: 6) {
                        Circle().frame(width: 8, height: 8)
                        Text(names[seat]).font(tight ? .headline : .title2.bold())
                    }
                    Text(totals[seat].signedPoints)
                        .font(.system(size: tight ? 31 : 46, weight: .bold, design: .rounded))
                        .monospacedDigit()
                }
                .lineLimit(1).minimumScaleFactor(0.55)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, tight ? 9 : 14)
                .padding(.vertical, tight ? 5 : 12)
                .foregroundStyle(seat.colors.ink)
                .surface(seat.colors.fill, radius: 16)
                .accessibilityElement(children: .combine)
            }
        }
    }
}

private extension TurnClock {
    var countdownColor: Color {
        switch seconds {
        case ...5: .urgent
        case ...15: .warning
        default: .ink
        }
    }

    var statusLabel: some View {
        Text(status.uppercased()).font(.title3.bold()).tracking(3)
            .lineLimit(1).minimumScaleFactor(0.5)
            .foregroundStyle(countdownColor)
            .accessibilityHidden(true)
    }
}

private struct Countdown: View {
    let clock: TurnClock
    let inlineStatus: Bool

    var body: some View {
        GeometryReader { geometry in
            let compact = geometry.size.height < 146
            VStack(spacing: compact ? 0 : 8) {
                if inlineStatus { clock.statusLabel }
                Text(clock.seconds.time)
                    .font(.system(size: min(geometry.size.width * 0.48, geometry.size.height * (compact ? 0.72 : 0.66)),
                                  weight: .bold, design: .rounded))
                    .monospacedDigit().lineLimit(1).minimumScaleFactor(0.1)
                    .foregroundStyle(clock.countdownColor)
                    .accessibilityLabel("\(clock.status), \(clock.seconds) seconds")
                ProgressView(value: Double(clock.seconds), total: Double(clock.duration))
                    .tint(.seaGreen)
                    .accessibilityHidden(true)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}

private struct TabletopTimer: View {
    let clock: TurnClock
    let toggle: () -> Void
    let reset: () -> Void

    var body: some View {
        GeometryReader { geometry in
            let size = min(geometry.size.height * 0.21, geometry.size.width * 0.065)
            HStack(spacing: 14) {
                button(clock.action, icon: clock.running ? "pause.fill" : "play.fill", size: size,
                       colors: .primary, action: toggle)
                button("Reset", icon: "arrow.counterclockwise", size: size, colors: .reset, action: reset)
            }
        }
    }

    private func button(_ title: String, icon: String, size: CGFloat, colors: TileColors,
                        action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: size * 0.3) {
                Image(systemName: icon)
                    .font(.system(size: size * 2, weight: .bold))
                    .accessibilityHidden(true)
                Text(title)
                    .font(.system(size: size, weight: .heavy, design: .rounded))
                    .lineLimit(1).minimumScaleFactor(0.7)
            }
            .foregroundStyle(colors.ink)
            .frame(minWidth: 0, maxWidth: .infinity, maxHeight: .infinity)
            .surface(colors.fill, radius: 24)
            .contentShape(.rect)
        }
    }
}

private struct TimerControls: View {
    let clock: TurnClock
    let compact: Bool
    let toggle: () -> Void
    let reset: () -> Void

    var body: some View {
        let height: CGFloat = compact ? 56 : 108
        let font: Font = compact ? .title2.bold() : .title.bold()
        HStack(spacing: 10) {
            Button(clock.action, systemImage: clock.running ? "pause.fill" : "play.fill", action: toggle)
                .buttonStyle(ActionStyle(colors: .primary, height: height, font: font))
            Button("Reset", systemImage: "arrow.counterclockwise", action: reset)
                .buttonStyle(ActionStyle(colors: .reset, height: height, font: font))
        }
    }
}
