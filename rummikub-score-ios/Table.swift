import SwiftUI

struct Table: View {
    let session: Session
    let tabletop: Bool

    var body: some View {
        if tabletop {
            ArrangementView {
                upright
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .padding(.horizontal, 20)
                    .padding(.vertical, 8)
            } secondary: {
                controls.frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .arrangementViewStyle(.split.axes(.vertical))
        } else {
            controls
        }
    }

    @ViewBuilder private var upright: some View {
        if session.screen == .duration {
            DurationEditor(session: session, tabletop: tabletop)
        } else if let game = session.game {
            if session.active {
                Scoreboard(game: game, clock: session.clock)
            } else {
                ScrollView {
                    Standings(game: game, compact: true)
                }
                .defaultScrollAnchor(.center, for: .alignment)
                .scrollBounceBehavior(.basedOnSize)
            }
        } else if session.screen == .setup {
            Setup(session: session, tabletop: true)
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
            if tabletop {
                StartGameControls(session: session)
                    .padding(20)
                    .frame(maxWidth: 580)
            } else {
                Setup(session: session, tabletop: false)
            }
        } else {
            GameHistory(session: session, tabletop: tabletop)
        }
    }

    @ViewBuilder private func panel(game: Game) -> some View {
        if session.screen == .play {
            Play(session: session, game: game, tabletop: tabletop)
        } else {
            VStack(spacing: 0) {
                if tabletop && session.active && session.screen != .duration {
                    TimerControls(session: session, compact: true)
                        .padding(.horizontal, 16).padding(.top, 4)
                }
                details(game: game)
            }
        }
    }

    @ViewBuilder private func details(game: Game) -> some View {
        @Bindable var session = session
        switch session.screen {
        case .score:
            ScoreEntry(names: game.names, draft: $session.draft, number: game.rounds.count + 1,
                       correcting: false, cancel: session.cancelEntry, save: session.saveEntry)
        case .correct(let index):
            ScoreEntry(names: game.names, draft: $session.draft, number: index + 1,
                       correcting: true, cancel: session.cancelEntry, save: session.saveEntry)
        case .rounds: RoundHistory(game: game, session: session)
        case .standings: Results(session: session, game: game, tabletop: tabletop)
        case .duration:
            if tabletop {
                TileFan().frame(maxHeight: .infinity)
            } else {
                DurationEditor(session: session, tabletop: tabletop)
            }
        default: EmptyView()
        }
    }
}

private struct Play: View {
    let session: Session
    let game: Game
    let tabletop: Bool

    var body: some View {
        GeometryReader { geometry in
            let compact = geometry.size.height < 470
            VStack(spacing: compact ? 6 : 14) {
                HStack {
                    BackButton(title: "Games", back: session.history)
                    Spacer()
                    Text("Round \(game.rounds.count + 1)").font(.headline)
                    Spacer()
                    Button("End Game") { session.setActive(false) }
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.coral).frame(minHeight: 44)
                }
                if tabletop {
                    TabletopTimer(session: session)
                } else {
                    Scoreboard(game: game, clock: session.clock)
                    TimerControls(session: session, compact: compact)
                }
                let actionHeight: CGFloat = compact ? 46 : 56
                HStack(spacing: 10) {
                    Button("End Round", systemImage: "checkmark.circle") { session.scoreRound() }
                    Button("Round History", systemImage: "list.number", action: session.showRounds)
                    if tabletop {
                        DurationButton(session: session, size: actionHeight)
                    }
                }
                .buttonStyle(ActionStyle(height: actionHeight))
            }
            .padding(.vertical, compact ? 4 : 12)
            .padding(.horizontal, 18)
            .frame(maxWidth: tabletop ? .infinity : 820)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}

private struct Scoreboard: View {
    let game: Game
    let clock: TurnClock

    var body: some View {
        GeometryReader { geometry in
            let wide = geometry.size.width > 510 || geometry.size.height < 320
            let tight = geometry.size.height < 245
            VStack(spacing: tight ? 5 : 14) {
                PlayerTotals(names: game.names, totals: game.totals, wide: wide, tight: tight)
                Countdown(clock: clock)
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
                        Circle().fill(seat.color).frame(width: 8, height: 8)
                        Text(names[seat]).font(.headline)
                    }
                    Text(totals[seat].signedPoints)
                        .font(.system(size: tight ? 31 : 42, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(seat.color)
                }
                .lineLimit(1).minimumScaleFactor(0.55)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, tight ? 9 : 14)
                .padding(.vertical, tight ? 5 : 12)
                .surface(seat.color.opacity(0.095), radius: 16)
                .accessibilityElement(children: .combine)
            }
        }
    }
}

private struct Countdown: View {
    let clock: TurnClock

    private var color: Color {
        switch clock.seconds {
        case ...5: .coral
        case ...15: .honey
        default: .ivory
        }
    }

    var body: some View {
        GeometryReader { geometry in
            let compact = geometry.size.height < 146
            VStack(spacing: compact ? 0 : 8) {
                if !compact {
                    Text(clock.status.uppercased()).font(.subheadline.bold()).tracking(3)
                        .foregroundStyle(color)
                        .accessibilityHidden(true)
                }
                Text(clock.seconds.time)
                    .font(.system(size: min(geometry.size.width * 0.48, geometry.size.height * (compact ? 0.72 : 0.66)),
                                  weight: .bold, design: .rounded))
                    .monospacedDigit().lineLimit(1).minimumScaleFactor(0.1)
                    .foregroundStyle(color)
                    .accessibilityLabel("\(clock.status), \(clock.seconds) seconds")
                ProgressView(value: Double(clock.seconds), total: Double(clock.duration))
                    .tint(clock.seconds <= 15 ? color : .mintLeaf)
                    .accessibilityHidden(true)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}

private struct TabletopTimer: View {
    let session: Session

    var body: some View {
        GeometryReader { geometry in
            let size = min(geometry.size.height * 0.21, geometry.size.width * 0.065)
            let clock = session.clock
            HStack(spacing: 14) {
                button(clock.action, icon: clock.running ? "pause.fill" : "play.fill", size: size, primary: true) {
                    session.clock.toggle()
                }
                button("Reset", icon: "arrow.counterclockwise", size: size) {
                    session.clock.reset()
                }
            }
        }
    }

    private func button(_ title: String, icon: String, size: CGFloat, primary: Bool = false,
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
            .foregroundStyle(primary ? Color.ink : .ivory)
            .frame(minWidth: 0, maxWidth: .infinity, maxHeight: .infinity)
            .background(primary ? Color.mintLeaf : Color.white.opacity(0.12), in: .rect(cornerRadius: 24))
            .contentShape(.rect)
        }
    }
}

private struct TimerControls: View {
    let session: Session
    let compact: Bool

    var body: some View {
        let clock = session.clock
        let height: CGFloat = compact ? 46 : 68
        HStack(spacing: 10) {
            Button(clock.action, systemImage: clock.running ? "pause.fill" : "play.fill") {
                session.clock.toggle()
            }
            .buttonStyle(ActionStyle(primary: true, height: height))
            Button("Reset", systemImage: "arrow.counterclockwise") { session.clock.reset() }
                .buttonStyle(ActionStyle(height: height))
                .frame(maxWidth: compact ? 145 : 110)
            if session.screen == .play {
                DurationButton(session: session, size: height)
            }
        }
    }
}

private struct DurationButton: View {
    let session: Session
    let size: CGFloat

    var body: some View {
        Button("Turn duration", systemImage: "timer", action: session.showDuration)
            .labelStyle(.iconOnly)
            .buttonStyle(ActionStyle(height: size))
            .frame(width: size)
            .accessibilityValue("\(session.clock.duration) seconds")
    }
}

private struct DurationEditor: View {
    @Bindable var session: Session
    let tabletop: Bool

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: tabletop ? 12 : 20) {
                if tabletop {
                    HStack {
                        BackButton(title: "Cancel", back: session.backToGame)
                        Spacer()
                        Text("Turn Duration").font(.title.bold())
                    }
                } else {
                    BackButton(title: "Cancel", back: session.backToGame)
                    Text("Turn Duration").font(.title.bold())
                }
                HStack {
                    TextField("Seconds", text: $session.durationText)
                        .keyboardType(.numberPad)
                        .font(.largeTitle.bold().monospacedDigit())
                    Text("seconds").foregroundStyle(.ivory.opacity(0.76))
                }
                .padding().surface()
                HStack {
                    ForEach([30, 60, 90, 120], id: \.self) { value in
                        Button("\(value)s") { session.durationText = String(value) }
                            .buttonStyle(ActionStyle(height: 44))
                    }
                }
                Text("Enter at least 30 seconds. Saving resets this turn.")
                    .font(.subheadline).foregroundStyle(.ivory.opacity(0.76))
                let seconds = session.enteredDuration ?? 0
                Button("Save Duration") { session.configure(seconds: seconds) }
                    .buttonStyle(ActionStyle(primary: true))
                    .disabled(seconds < 30)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, tabletop ? 6 : 20)
            .frame(maxWidth: 520)
            .frame(maxWidth: .infinity)
        }
        .scrollDismissesKeyboard(.interactively)
    }
}
