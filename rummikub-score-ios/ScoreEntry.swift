import SwiftUI

struct ScoreEntry: View {
    let names: Four<String>
    @Binding var draft: Draft
    let number: Int
    let tabletop: Bool
    let correcting: Bool
    let cancel: () -> Void
    let save: () -> Void

    private var cancelTitle: String { correcting ? "Cancel" : "Resume Round" }
    private var saveTitle: String { correcting ? "Save Changes" : "Save Round" }

    private static let keyRows = Four(
        [1, 2, 3, 10],
        [4, 5, 6, 20],
        [7, 8, 9, 30],
        [11, 12, 13, 100]
    )

    var body: some View {
        ScrollView {
            VStack(spacing: tabletop ? 8 : 16) {
                HStack {
                    BackButton(title: cancelTitle, back: cancel)
                    Spacer()
                    Text("Round \(number)").font(.headline)
                    if tabletop {
                        Spacer()
                        saveButton.frame(maxWidth: 180)
                    }
                }
                if !tabletop {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 2), spacing: 8) {
                        ForEach(Seat.allCases, id: \.self) { seat in
                            player(seat)
                        }
                    }
                    feedback
                }
                HStack(spacing: 12) {
                    subtotal
                    Spacer(minLength: 0)
                    if tabletop { feedback }
                    undoButtons
                }
                keypad
                if !tabletop { saveButton }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, tabletop ? 4 : 12)
            .frame(maxWidth: tabletop ? 900 : 570)
            .frame(maxWidth: .infinity)
        }
        .scrollBounceBehavior(.basedOnSize)
    }

    private var subtotal: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack {
                Text(names[draft.selected]).minimumScaleFactor(0.75)
                Text(draft.scores[draft.selected].signedPoints)
                    .monospacedDigit().layoutPriority(1)
            }
            .font(tabletop ? .headline : .title2.bold())
            .foregroundStyle(draft.selected.colors.ink)
            if draft.canUndo {
                Text(draft.selectedTiles.map(String.init).joined(separator: " + "))
                    .font(.subheadline.monospacedDigit())
                    .truncationMode(.head)
                    .foregroundStyle(.ink.opacity(0.8))
            }
        }
        .lineLimit(1)
    }

    private var feedback: some View {
        Group {
            if let winner = draft.winner {
                Text("\(names[winner]) wins \(draft.scores[winner].signedPoints)")
            } else if draft.scores.values.allSatisfy({ $0 < 0 }) {
                Text("Select the winner and tap Clear.")
            } else {
                Text("Enter penalties. Leave the winner blank.")
            }
        }
        .font(.footnote)
        .foregroundStyle(.warning)
        .lineLimit(1).minimumScaleFactor(0.75)
    }

    private var saveButton: some View {
        Button(saveTitle, systemImage: "checkmark", action: save)
            .buttonStyle(ActionStyle(colors: .primary, height: 48))
            .disabled(draft.round == nil)
    }

    private var undoButtons: some View {
        HStack(spacing: 8) {
            Button { draft.backspace() } label: {
                Label("Backspace", systemImage: "delete.left")
                    .labelStyle(.iconOnly).font(.title3)
                    .frame(width: 56, height: 44).surface(radius: 12)
                    .contentShape(.rect)
            }
            Button { draft.clear() } label: {
                Text("Clear").font(.subheadline.bold())
                    .frame(minWidth: 64, minHeight: 44).surface(radius: 12)
                    .contentShape(.rect)
            }
        }
        .foregroundStyle(draft.canUndo ? Color.ink : TileColors.disabled.ink)
        .disabled(!draft.canUndo)
    }

    private func player(_ seat: Seat) -> some View {
        let selected = draft.selected == seat
        let winner = draft.winner == seat
        let points = draft.scores[seat]
        let score = points == 0 ? "" : points.signedPoints
        let layout = tabletop ? AnyLayout(HStackLayout(spacing: 6)) : AnyLayout(VStackLayout(spacing: 2))
        return Button {
            draft.selected = seat
        } label: {
            layout {
                HStack(spacing: 5) {
                    if winner { Image(systemName: "crown.fill") }
                    if selected { Image(systemName: "pencil") }
                    Text(names[seat]).font(.headline)
                }
                if tabletop { Spacer(minLength: 0) }
                Text(score).font(.title3.bold().monospacedDigit()).layoutPriority(1)
            }
            .lineLimit(1).minimumScaleFactor(0.65)
            .padding(.horizontal, 12)
            .frame(maxWidth: .infinity, minHeight: tabletop ? 54 : 68)
            .foregroundStyle(seat.colors.ink)
            .surface(selected ? seat.colors.fill : seat.colors.fill.mix(with: .white, by: 0.65), radius: 14)
            .overlay {
                if selected {
                    RoundedRectangle(cornerRadius: 14)
                        .strokeBorder(seat.colors.ink, lineWidth: 3)
                        .allowsHitTesting(false)
                }
            }
        }
        .accessibilityLabel(names[seat])
        .accessibilityValue(winner ? "Winner, \(score)" : score)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private var keypad: some View {
        VStack(spacing: tabletop ? 9 : 10) {
            ForEach(Seat.allCases, id: \.self) { seat in
                HStack(spacing: 8) {
                    if tabletop { player(seat).frame(width: 220) }
                    ForEach(Self.keyRows[seat], id: \.self) { value in
                        Button(String(value)) { draft.add(value) }
                            .buttonStyle(TileKeyStyle(shortcut: value > 13))
                    }
                }
            }
        }
        .sensoryFeedback(.selection, trigger: draft.scores[draft.selected])
    }
}

private struct TileKeyStyle: ButtonStyle {
    let shortcut: Bool

    func makeBody(configuration: Configuration) -> some View {
        let down = configuration.isPressed
        configuration.label
            .font(.system(size: 25, weight: .heavy, design: .rounded))
            .lineLimit(1).minimumScaleFactor(0.72)
            .foregroundStyle(.ink)
            .frame(maxWidth: .infinity, minHeight: 54)
            .background {
                RoundedRectangle(cornerRadius: 11)
                    .fill(shortcut ? Color.sunshine : .white)
                    .shadow(color: .tileEdge.opacity(shortcut ? 0.45 : 0.24), radius: 0, y: down ? 0 : 3)
            }
            .offset(y: down ? 3 : 0)
    }
}

struct RoundHistory: View {
    let game: Game
    let session: Session

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                BackButton(title: session.active ? "Play" : "Standings", back: session.backToGame)
                Spacer()
                Text("Round History").font(.title2.bold())
            }
            if game.rounds.isEmpty {
                ContentUnavailableView("No rounds yet", systemImage: "list.number",
                                       description: Text("Saved rounds will appear here."))
            } else {
                ScrollView {
                    LazyVStack(spacing: 12) {
                        ForEach(game.rounds.indices.reversed(), id: \.self) { index in
                            let round = game.rounds[index]
                            let scores = round.scores
                            Button { session.edit(index, round: round) } label: {
                                VStack(alignment: .leading, spacing: 10) {
                                    HStack {
                                        Text("Round \(index + 1)").font(.headline)
                                        Spacer()
                                        Label("Edit", systemImage: "pencil").foregroundStyle(.seaGreen)
                                    }
                                    HStack(spacing: 8) {
                                        ForEach(Seat.allCases, id: \.self) { seat in
                                            VStack {
                                                Text(game.names[seat]).font(.subheadline)
                                                Text(scores[seat].signedPoints)
                                                    .foregroundStyle(seat.colors.ink)
                                                    .font(.title3.bold().monospacedDigit())
                                            }
                                            .lineLimit(1).minimumScaleFactor(0.6)
                                            .frame(maxWidth: .infinity)
                                        }
                                    }
                                }
                                .padding(14).surface()
                            }
                            .accessibilityLabel("Round \(index + 1), won by \(game.names[round.winner])")
                            .accessibilityValue(Seat.allCases.map { "\(game.names[$0]) \(scores[$0].signedPoints)" }.joined(separator: ", "))
                            .accessibilityHint("Edit this round")
                        }
                    }
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 6)
        .frame(maxWidth: 750)
    }
}
