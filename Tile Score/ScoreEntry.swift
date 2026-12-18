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
            VStack(spacing: tabletop ? 8 : 12) {
                HStack {
                    BackButton(title: cancelTitle, back: cancel)
                    Spacer()
                    Text("Round \(number)").font(tabletop ? .title.bold() : .title2.bold())
                    if tabletop {
                        Spacer()
                        saveButton.frame(maxWidth: 220)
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
                keypad
                if !tabletop { saveButton }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, tabletop ? 2 : 12)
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
            .font(.title2.bold())
            .foregroundStyle(draft.selected.colors.ink)
            .fixedSize(horizontal: false, vertical: true)
            Group {
                if draft.canUndo {
                    Text(draft.selectedTiles.map(String.init).joined(separator: " + "))
                } else {
                    Text("0").hidden()
                }
            }
            .font(.body.monospacedDigit())
            .truncationMode(.head)
            .foregroundStyle(.ink.opacity(0.8))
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
        .font(.body.weight(.medium))
        .foregroundStyle(.warning)
        .multilineTextAlignment(.center)
        .lineLimit(tabletop ? 2 : 1).minimumScaleFactor(0.75)
        .frame(maxWidth: tabletop ? 260 : nil)
        .layoutPriority(1)
    }

    private var saveButton: some View {
        Button(saveTitle, systemImage: "checkmark", action: withHaptic(save))
            .buttonStyle(ActionStyle(colors: .primary))
            .disabled(draft.round == nil)
    }

    private var undoButtons: some View {
        Group {
            Button(action: withHaptic { draft.backspace() }) {
                Label("Backspace", systemImage: "delete.left")
                    .labelStyle(.iconOnly).font(.title2.bold())
                    .frame(minWidth: 0, maxWidth: .infinity, minHeight: GameLayout.keyHeight).surface(radius: 12)
                    .contentShape(.rect)
            }
            Button(action: withHaptic { draft.clear() }) {
                Text("Clear").font(.title3.bold())
                    .lineLimit(1).minimumScaleFactor(0.7)
                    .frame(minWidth: 0, maxWidth: .infinity, minHeight: GameLayout.keyHeight).surface(radius: 12)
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
        return Button(action: withHaptic { draft.selected = seat }) {
            layout {
                HStack(spacing: 5) {
                    if winner { Image(systemName: "crown.fill") }
                    if selected { Image(systemName: "pencil") }
                    Text(names[seat])
                }
                .font(tabletop ? .title2.bold() : .title3.bold())
                if tabletop { Spacer(minLength: 0) }
                Text(score).font(.title.bold().monospacedDigit()).layoutPriority(1)
            }
            .lineLimit(1).minimumScaleFactor(0.65)
            .padding(.horizontal, 12)
            .frame(maxWidth: .infinity, minHeight: tabletop ? GameLayout.keyHeight : 80)
            .foregroundStyle(seat.colors.ink)
            .surface(selected ? seat.colors.fill : seat.colors.fill.mix(with: .white, by: 0.65), radius: 14)
            .contentShape(.rect)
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
        Grid(horizontalSpacing: 8, verticalSpacing: tabletop ? 8 : 10) {
            GridRow {
                subtotal
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .gridCellColumns(tabletop ? 1 : 2)
                    .gridCellUnsizedAxes(.horizontal)
                if tabletop {
                    feedback.gridCellColumns(2).gridCellUnsizedAxes(.horizontal)
                }
                undoButtons
            }
            ForEach(Seat.allCases, id: \.self) { seat in
                GridRow {
                    if tabletop { player(seat).frame(width: 220) }
                    ForEach(Self.keyRows[seat], id: \.self) { value in
                        Button(String(value), action: withHaptic { draft.add(value) })
                            .buttonStyle(TileKeyStyle(shortcut: value == Self.keyRows[seat].last))
                    }
                }
            }
        }
    }
}

private struct TileKeyStyle: ButtonStyle {
    let shortcut: Bool

    func makeBody(configuration: Configuration) -> some View {
        let down = configuration.isPressed
        configuration.label
            .font(.system(size: 32, weight: .heavy, design: .rounded))
            .lineLimit(1).minimumScaleFactor(0.72)
            .foregroundStyle(.ink)
            .frame(minWidth: 0, maxWidth: .infinity, minHeight: GameLayout.keyHeight)
            .contentShape(.rect)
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
    let tabletop: Bool
    @State private var revealed: Int?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                BackButton(title: session.active ? "Play" : "Standings", back: session.backToGame)
                Spacer()
                Text("Round History").font(tabletop ? .title.bold() : .title2.bold())
            }
            if game.rounds.isEmpty {
                ContentUnavailableView("No rounds yet", systemImage: "list.number",
                                       description: Text("Saved rounds will appear here."))
            } else {
                HistoryScrollView {
                    LazyVStack(spacing: 12) {
                        ForEach(game.rounds.indices.reversed(), id: \.self) { index in
                            let message = "This permanently removes Round \(index + 1) from the game. Scores will update."
                                + (index + 1 < game.rounds.count ? " Later rounds will be renumbered." : "")
                            HistoryRow(id: index, revealed: $revealed, title: "Delete Round \(index + 1)?",
                                       message: message, confirmation: "Delete Round",
                                       delete: { session.deleteRound(at: index) }) {
                                roundButton(at: index)
                            }
                        }
                    }
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 6)
        .frame(maxWidth: 750)
    }

    private func roundButton(at index: Int) -> some View {
        let round = game.rounds[index]
        let scores = round.scores
        return Button(action: withHaptic { session.edit(index, round: round) }) {
            VStack(alignment: .leading, spacing: 10) {
                Text("Round \(index + 1)").font(tabletop ? .title2.bold() : .title3.bold())
                HistoryScores(names: game.names, scores: scores, tabletop: tabletop)
            }
            .padding(14).surface().contentShape(.rect)
        }
        .accessibilityLabel("Round \(index + 1), won by \(game.names[round.winner])")
        .accessibilityValue(Seat.allCases.map { "\(game.names[$0]) \(scores[$0].signedPoints)" }.joined(separator: ", "))
        .accessibilityHint("Edit this round")
    }
}
