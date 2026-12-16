import SwiftUI

struct GameHistory: View {
    let session: Session

    var body: some View {
        VStack(spacing: 12) {
            HStack {
                Text("Game History").font(.largeTitle.bold()).minimumScaleFactor(0.8)
                Spacer()
                if !session.book.games.isEmpty {
                    Text("\(session.book.games.count)").font(.headline.monospacedDigit())
                        .padding(.horizontal, 14).padding(.vertical, 7).surface()
                }
            }
            if session.book.games.isEmpty {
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
            } else {
                ScrollView {
                    LazyVStack(spacing: 14) {
                        ForEach(session.book.games) { game in
                            Button { session.open(game) } label: {
                                GameCard(game: game, active: session.book.activeID == game.id)
                            }
                        }
                    }
                }
                .scrollIndicators(.hidden)
            }
            Button("New Game", systemImage: "plus", action: session.setup)
                .buttonStyle(ActionStyle(primary: true, height: 60))
        }
        .padding(.vertical, 12)
        .padding(.horizontal, 20)
        .frame(maxWidth: 640)
    }

    private var invitation: some View {
        VStack(spacing: 8) {
            Text("Ready for a game?").font(.title2.bold())
            Text("Keep score and time each turn for four players.")
                .foregroundStyle(.secondary)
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
                    .foregroundStyle(active ? Color.mintLeaf : Color.ivory)
                Text(game.rounds.count == 1 ? "1 round" : "\(game.rounds.count) rounds")
                    .font(.subheadline).foregroundStyle(.secondary)
                Spacer()
                Image(systemName: "chevron.right").foregroundStyle(.secondary)
            }
            let totals = game.totals
            HStack(spacing: 6) {
                ForEach(Seat.allCases, id: \.self) { seat in
                    VStack(spacing: 4) {
                        Text(game.names[seat]).font(.subheadline.weight(.medium))
                        Text(totals[seat].signedPoints).font(.title3.bold().monospacedDigit())
                            .foregroundStyle(seat.color)
                    }
                    .lineLimit(1).minimumScaleFactor(0.65)
                    .frame(maxWidth: .infinity)
                }
            }
            Text(game.created.formatted(date: .abbreviated, time: .shortened))
                .font(.caption).foregroundStyle(.secondary)
        }
        .padding(16)
        .surface(active ? .mintLeaf.opacity(0.1) : .white.opacity(0.06))
    }
}

struct Setup: View {
    @Bindable var session: Session
    @FocusState private var focused: Seat?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                BackButton(title: "Game History", back: session.history)
                Text("New Game").font(.largeTitle.bold())
                Text("Player names").font(.headline).foregroundStyle(.secondary)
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
                    .padding(12).surface()
                }
                if session.book.activeID != nil {
                    Text("Starting a new game finishes your current game.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
                Button("Start Game", systemImage: "play.fill", action: session.start)
                    .buttonStyle(ActionStyle(primary: true))
                    .disabled(session.names.values.contains { $0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty })
            }
            .padding(20)
            .frame(maxWidth: 580)
        }
        .scrollDismissesKeyboard(.interactively)
    }
}

struct Results: View {
    let session: Session
    let game: Game

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                BackButton(title: "Game History", back: session.history)
                Text("Final Standings").font(.largeTitle.bold())
                Text(game.created.formatted(date: .abbreviated, time: .shortened))
                    .foregroundStyle(.secondary)
                ForEach(game.standings, id: \.seat) { standing in
                    HStack(spacing: 12) {
                        SeatBadge(seat: standing.seat)
                        Text(game.names[standing.seat]).font(.headline)
                        Spacer()
                        if let medal = standing.medal {
                            Image(systemName: "medal.fill")
                                .font(.title)
                                .foregroundStyle(medal.color)
                                .accessibilityLabel("\(String(describing: medal)) medal")
                        }
                        Text(standing.total.signedPoints)
                            .font(.title.bold().monospacedDigit())
                            .foregroundStyle(standing.seat.color)
                            .lineLimit(1).minimumScaleFactor(0.6)
                    }
                    .padding(16)
                    .surface()
                    .accessibilityElement(children: .combine)
                }
                Button("Round History", systemImage: "list.number", action: session.showRounds)
                    .buttonStyle(ActionStyle())
                Button("Continue Game", systemImage: "play.fill") { session.setActive(true) }
                    .buttonStyle(ActionStyle(primary: true))
                if session.book.activeID != nil {
                    Text("Continuing finishes your current game.").font(.footnote).foregroundStyle(.secondary)
                }
            }
            .padding(20).frame(maxWidth: 580)
        }
    }
}

private extension Medal {
    var color: Color {
        switch self {
        case .gold: .honey
        case .silver: Color(white: 0.85)
        case .bronze: Color(red: 0.89, green: 0.55, blue: 0.31)
        }
    }
}
