import SwiftUI

struct ScoreEntry: View {
    let names: Four<String>
    @Binding var draft: Draft
    let number: Int
    let correcting: Bool
    let cancel: () -> Void
    let save: () -> Void

    private var cancelTitle: String { correcting ? "Cancel" : "Resume Round" }
    private var saveTitle: String { correcting ? "Save Changes" : "Save Round" }

    var body: some View {
        GeometryReader { geometry in
            let compact = geometry.size.height < 510 && geometry.size.width >= 540
            let roomy = compact && geometry.size.height >= 350
            ScrollView {
                VStack(spacing: compact ? 6 : 16) {
                    HStack {
                        BackButton(title: cancelTitle, back: cancel)
                        Spacer()
                        Text("Round \(number)").font(.headline)
                        if compact {
                            Spacer()
                            undoButtons
                            saveButton.frame(maxWidth: 180)
                        }
                    }
                    players(compact: compact)
                    HStack {
                        Text(names[draft.selected])
                            .lineLimit(1)
                        if draft.scores[draft.selected] != 0 {
                            Text(draft.scores[draft.selected].signedPoints)
                                .monospacedDigit()
                        }
                        Spacer(minLength: 0)
                        if compact {
                            entryDetails
                        } else {
                            undoButtons
                        }
                    }
                    .font(compact ? .headline : .title2.bold())
                    .foregroundStyle(draft.selected.colors.ink)
                    if !compact { entryDetails }
                    keys(compact: compact, height: roomy ? 64 : compact ? 44 : 54)
                    if !compact { saveButton }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, compact ? 2 : 12)
                .frame(maxWidth: compact ? 900 : 570)
                .frame(maxWidth: .infinity)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
    }

    private var entryDetails: some View {
        HStack {
            if draft.canUndo {
                Text(draft.selectedTiles.map(String.init).joined(separator: " + "))
                    .font(.subheadline.monospacedDigit())
                    .lineLimit(1).truncationMode(.head)
                    .foregroundStyle(.ink.opacity(0.8))
            }
            Spacer(minLength: 0)
            if let winner = draft.winner {
                Text("\(names[winner]) wins \(draft.scores[winner].signedPoints)")
                    .lineLimit(1)
            } else if draft.scores.values.allSatisfy({ $0 < 0 }) {
                Text("Select the winner and tap Clear.")
            } else {
                Text("Enter penalties. Leave the winner blank.")
            }
        }
        .font(.footnote)
        .foregroundStyle(.warning)
    }

    private var saveButton: some View {
        Button(saveTitle, systemImage: "checkmark", action: save)
            .buttonStyle(ActionStyle(colors: .primary, height: 48))
            .disabled(draft.round == nil)
    }

    private var undoButtons: some View {
        HStack(spacing: 8) {
            Button { draft.clear() } label: {
                Text("Clear").font(.subheadline.bold())
                    .frame(minWidth: 52, minHeight: 44).contentShape(.rect)
            }
            Button { draft.backspace() } label: {
                Label("Backspace", systemImage: "delete.left")
                    .labelStyle(.iconOnly).font(.title3)
                    .frame(width: 48, height: 44).surface(radius: 12)
                    .contentShape(.rect)
            }
        }
        .foregroundStyle(draft.canUndo ? Color.ink : TileColors.disabled.ink)
        .disabled(!draft.canUndo)
    }

    private func players(compact: Bool) -> some View {
        let scores = draft.scores
        return LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: compact ? 4 : 2), spacing: 8) {
            ForEach(Seat.allCases, id: \.self) { seat in
                let selected = draft.selected == seat
                let winner = draft.winner == seat
                let score = scores[seat] == 0 ? "" : scores[seat].signedPoints
                Button {
                    draft.selected = seat
                } label: {
                    VStack(spacing: 2) {
                        HStack(spacing: 5) {
                            if winner { Image(systemName: "crown.fill") }
                            if selected { Image(systemName: "pencil") }
                            Text(names[seat]).font(.headline)
                        }
                        Text(score).font(.title3.bold().monospacedDigit())
                    }
                    .lineLimit(1).minimumScaleFactor(0.65)
                    .frame(maxWidth: .infinity, minHeight: compact ? 50 : 68)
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
        }
    }

    private func keys(compact: Bool, height: CGFloat) -> some View {
        let values = Array(1...13) + [20, 30, 100]
        return LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: compact ? 8 : 4),
                         spacing: compact ? 7 : 10) {
            ForEach(values, id: \.self) { value in
                Button(String(value)) { draft.add(value) }
                    .buttonStyle(TileKeyStyle(shortcut: value > 13, height: height))
            }
        }
        .sensoryFeedback(.selection, trigger: draft.scores[draft.selected])
    }
}

private struct TileKeyStyle: ButtonStyle {
    let shortcut: Bool
    let height: CGFloat

    func makeBody(configuration: Configuration) -> some View {
        let down = configuration.isPressed
        configuration.label
            .font(.system(size: height < 50 ? 21 : 25, weight: .heavy, design: .rounded))
            .lineLimit(1).minimumScaleFactor(0.72)
            .foregroundStyle(.ink)
            .frame(maxWidth: .infinity, minHeight: height)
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
