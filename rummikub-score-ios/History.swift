import SwiftUI

struct GameHistory: View {
    let session: Session
    let tabletop: Bool

    var body: some View {
        VStack(spacing: 12) {
            if !tabletop {
                HStack {
                    Text("Game History").font(.largeTitle.bold()).minimumScaleFactor(0.8)
                    Spacer()
                    if !session.book.games.isEmpty {
                        Text("\(session.book.games.count)").font(.headline.monospacedDigit())
                            .padding(.horizontal, 14).padding(.vertical, 7).surface()
                    }
                }
            }
            if session.book.games.isEmpty {
                if tabletop {
                    invitation.frame(maxHeight: .infinity)
                } else {
                    ViewThatFits(in: .vertical) {
                        VStack(spacing: 26) {
                            TileFan()
                            invitation
                        }
                        HStack(spacing: 12) {
                            TileFan()
                            invitation
                        }
                        invitation
                    }
                    .frame(maxHeight: .infinity)
                }
            } else {
                ScrollView {
                    LazyVStack(spacing: 14) {
                        ForEach(session.book.games) { game in
                            Button(action: withHaptic { session.open(game) }) {
                                GameCard(game: game, active: session.book.activeID == game.id)
                            }
                            .accessibilityHint("Review scores and rounds")
                        }
                    }
                }
                .scrollIndicators(.hidden)
            }
            Button("New Game", systemImage: "plus", action: withHaptic(session.setup))
                .buttonStyle(ActionStyle(colors: .primary, height: 60))
        }
        .padding(.vertical, 12)
        .padding(.horizontal, 20)
        .frame(maxWidth: 640)
    }

    private var invitation: some View {
        VStack(spacing: 8) {
            Text("Ready for a game?").font(.title2.bold())
            Text("Keep score and time each turn for four players.")
                .foregroundStyle(.ink.opacity(0.76))
                .frame(maxWidth: 260)
        }
        .multilineTextAlignment(.center)
    }
}

private struct GameCard: View {
    let game: Game
    let active: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text(active ? "In progress" : "Finished")
                    .font(.subheadline.bold())
                    .foregroundStyle(active ? Color.seaGreen : Color.ink)
                Text(game.rounds.count == 1 ? "1 round" : "\(game.rounds.count) rounds")
                    .font(.subheadline).foregroundStyle(.ink.opacity(0.76))
                Spacer()
                Image(systemName: "chevron.right").foregroundStyle(.ink.opacity(0.76))
            }
            let totals = game.totals
            HStack(spacing: 6) {
                ForEach(Seat.allCases, id: \.self) { seat in
                    VStack(spacing: 4) {
                        Text(game.names[seat]).font(.subheadline.weight(.medium))
                        Text(totals[seat].signedPoints).font(.title3.bold().monospacedDigit())
                            .foregroundStyle(seat.colors.ink)
                    }
                    .lineLimit(1).minimumScaleFactor(0.65)
                    .frame(maxWidth: .infinity)
                }
            }
            Text(game.created.formatted(date: .abbreviated, time: .shortened))
                .font(.caption).foregroundStyle(.ink.opacity(0.76))
        }
        .padding(16)
        .surface(active ? .white.mix(with: .seaGreen, by: 0.06) : .white)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(active ? "In progress" : "Finished"), \(game.created.formatted(date: .abbreviated, time: .shortened))")
        .accessibilityValue(scoreSummary)
    }

    private var scoreSummary: String {
        let totals = game.totals
        let scores = Seat.allCases.map { "\(game.names[$0]) \(totals[$0].signedPoints)" }
        let rounds = game.rounds.count == 1 ? "1 round" : "\(game.rounds.count) rounds"
        return ([rounds] + scores).joined(separator: ", ")
    }
}

struct Setup: View {
    @Bindable var session: Session
    let tabletop: Bool
    @FocusState private var focused: Seat?
    @FocusState private var editingDuration: Bool

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: tabletop ? 10 : 16) {
                if tabletop {
                    HStack {
                        BackButton(title: "Game History", back: session.history)
                        Spacer()
                        Text("New Game").font(.title.bold())
                    }
                } else {
                    BackButton(title: "Game History", back: session.history)
                    Text("New Game").font(.largeTitle.bold())
                    Text("Player names").font(.headline).foregroundStyle(.ink.opacity(0.76))
                }
                LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: tabletop ? 2 : 1),
                          spacing: tabletop ? 10 : 14) {
                    ForEach(Seat.allCases, id: \.self) { seat in
                        HStack(spacing: 14) {
                            SeatBadge(seat: seat)
                            TextField("Player \(seat.rawValue + 1)", text: $session.names[seat])
                                .font(.title3.weight(.semibold))
                                .textInputAutocapitalization(.words)
                                .autocorrectionDisabled()
                                .focused($focused, equals: seat)
                                .submitLabel(seat == .fourth ? .done : .next)
                                .onSubmit { focused = Seat(rawValue: seat.rawValue + 1) }
                        }
                        .padding(tabletop ? 8 : 12).surface()
                    }
                }
                HStack {
                    Text("Turn duration").font(.headline)
                    Spacer()
                    TextField("Seconds", text: $session.durationText)
                        .accessibilityLabel("Turn duration in seconds")
                        .keyboardType(.numberPad)
                        .font(.title3.bold().monospacedDigit())
                        .multilineTextAlignment(.center)
                        .frame(width: 84, height: 44)
                        .surface(.cream, radius: 12)
                        .focused($editingDuration)
                        .onSubmit { editingDuration = false }
                    Text("sec").foregroundStyle(.ink.opacity(0.76))
                    if editingDuration {
                        Button("Done", action: withHaptic { editingDuration = false })
                            .font(.headline).foregroundStyle(.seaGreen)
                            .frame(minHeight: 44)
                    }
                }
                .padding(.horizontal, 12).padding(.vertical, 6).surface()
                if session.enteredDuration == nil {
                    Text(Scorebook.InvalidInput.invalidDuration.localizedDescription)
                        .font(.footnote).foregroundStyle(.urgent)
                }
                if !tabletop { StartGameControls(session: session) }
            }
            .padding(tabletop ? 0 : 20)
            .frame(maxWidth: 580)
            .frame(maxWidth: .infinity)
        }
        .scrollDismissesKeyboard(.interactively)
    }
}

struct StartGameControls: View {
    let session: Session

    var body: some View {
        VStack(spacing: 16) {
            if session.book.activeID != nil {
                Text("Starting a new game finishes your current game.")
                    .font(.footnote).foregroundStyle(.ink.opacity(0.76))
            }
            Button("Start Game", systemImage: "play.fill", action: withHaptic(session.start))
                .buttonStyle(ActionStyle(colors: .primary))
                .disabled(session.enteredDuration == nil || session.names.values.contains {
                    $0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                })
        }
    }
}

struct Results: View {
    let session: Session
    let game: Game
    let tabletop: Bool

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                BackButton(title: "Game History", back: session.history)
                if !tabletop { Standings(game: game, compact: false) }
                Button("Round History", systemImage: "list.number", action: withHaptic(session.showRounds))
                    .buttonStyle(ActionStyle())
                Button("Continue Game", systemImage: "play.fill", action: withHaptic { session.setActive(true) })
                    .buttonStyle(ActionStyle(colors: .primary))
                if session.book.activeID != nil {
                    Text("Continuing finishes your current game.").font(.footnote).foregroundStyle(.ink.opacity(0.76))
                }
            }
            .padding(20).frame(maxWidth: 580)
            .frame(maxWidth: .infinity)
        }
    }
}

struct Standings: View {
    let game: Game
    let compact: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: compact ? 6 : 14) {
            Text("Final Standings").font(.largeTitle.bold())
            Text(game.created.formatted(date: .abbreviated, time: .shortened))
                .foregroundStyle(.ink.opacity(0.76))
            ForEach(game.standings, id: \.seat) { standing in
                HStack(spacing: 12) {
                    SeatBadge(seat: standing.seat)
                    Text(game.names[standing.seat]).font(.headline)
                        .lineLimit(1).minimumScaleFactor(0.5)
                    Spacer()
                    if let medal = standing.medal {
                        Label(String(describing: medal).capitalized, systemImage: "medal.fill")
                            .font(.subheadline.bold())
                            .fixedSize()
                            .foregroundStyle(medal.color)
                            .accessibilityLabel("\(String(describing: medal)) medal")
                    }
                    Text(standing.total.signedPoints)
                        .font(.title.bold().monospacedDigit())
                        .foregroundStyle(standing.seat.colors.ink)
                        .lineLimit(1).minimumScaleFactor(0.6)
                }
                .padding(compact ? 8 : 16)
                .surface()
                .accessibilityElement(children: .combine)
            }
        }
    }
}

private extension Medal {
    var color: Color {
        switch self {
        case .gold: Color(red: 0.53, green: 0.36, blue: 0)
        case .silver: Color(white: 0.37)
        case .bronze: Color(red: 0.58, green: 0.26, blue: 0.12)
        }
    }
}
