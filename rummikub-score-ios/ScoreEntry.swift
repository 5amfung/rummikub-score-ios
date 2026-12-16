import SwiftUI

struct ScoreEntry: View {
    let names: Four<String>
    @Binding var draft: Draft
    let number: Int
    let correcting: Bool
    let cancel: () -> Void
    let save: () -> Void

    private var pickingWinner: Bool { draft.winner == nil }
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
                        if compact && !pickingWinner {
                            Spacer()
                            undoButtons
                            saveButton.frame(maxWidth: 180)
                        }
                    }
                    if pickingWinner {
                        Text("Who won?").font(.title.bold())
                        players(compact: compact)
                    } else {
                        players(compact: compact)
                        if !compact {
                            HStack {
                                VStack(alignment: .leading) {
                                    Text("Penalty for \(names[draft.selected])").font(.subheadline)
                                    Text(draft.scores[draft.selected].signedPoints)
                                        .font(.title.bold().monospacedDigit())
                                        .foregroundStyle(draft.selected.color)
                                }
                                Spacer()
                                undoButtons
                            }
                        }
                        HStack {
                            if compact {
                                Text("Penalty for \(names[draft.selected])")
                                    .font(.headline)
                                    .foregroundStyle(draft.selected.color)
                            }
                            Text(draft.canUndo ? draft.selectedTiles.map(String.init).joined(separator: " + ") : "Tap tiles to add points")
                                .font(.subheadline.monospacedDigit())
                                .lineLimit(1).truncationMode(.head)
                                .foregroundStyle(.ivory.opacity(0.8))
                            Spacer(minLength: 0)
                            if roomy {
                                Text("Tap the crown to change the winner.")
                                    .font(.footnote)
                                    .foregroundStyle(.honey)
                            }
                        }
                        keys(compact: compact, height: roomy ? 64 : compact ? 44 : 54)
                        if !compact {
                            Text("Tap the winner’s crown to change the winner.")
                                .font(.footnote).foregroundStyle(.ivory.opacity(0.76))
                            saveButton
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, compact ? 2 : 12)
                .frame(maxWidth: compact ? 900 : 570)
                .frame(maxWidth: .infinity)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
    }

    private var saveButton: some View {
        Button(saveTitle, systemImage: "checkmark", action: save)
            .buttonStyle(ActionStyle(primary: true, height: 48))
            .disabled(draft.round == nil)
    }

    private var undoButtons: some View {
        HStack(spacing: 8) {
            Button("Clear") { draft.clear() }.font(.subheadline.bold())
                .frame(minWidth: 52, minHeight: 44)
            Button("Backspace", systemImage: "delete.left") { draft.backspace() }
                .labelStyle(.iconOnly).font(.title3)
                .frame(width: 48, height: 44).surface(radius: 12)
        }
        .disabled(!draft.canUndo)
        .opacity(draft.canUndo ? 1 : 0.45)
    }

    private func players(compact: Bool) -> some View {
        let scores = draft.scores
        return LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: compact ? 4 : 2), spacing: 8) {
            ForEach(Seat.allCases, id: \.self) { seat in
                let selected = !pickingWinner && draft.selected == seat
                let winner = draft.winner == seat
                Button {
                    if pickingWinner {
                        draft.chooseWinner(seat)
                    } else if winner {
                        draft.reselectWinner()
                    } else {
                        draft.select(seat)
                    }
                } label: {
                    VStack(spacing: 2) {
                        HStack(spacing: 5) {
                            if winner { Image(systemName: "crown.fill").foregroundStyle(.honey) }
                            if selected { Image(systemName: "pencil") }
                            Text(names[seat]).font(.headline)
                        }
                        if !pickingWinner {
                            Text(scores[seat].signedPoints).font(.title3.bold().monospacedDigit())
                        }
                    }
                    .lineLimit(1).minimumScaleFactor(0.65)
                    .frame(maxWidth: .infinity, minHeight: compact ? 50 : 68)
                    .foregroundStyle(selected ? Color.ink : seat.color)
                    .surface(selected ? seat.color : seat.color.opacity(0.12), radius: 14)
                }
                .accessibilityLabel(pickingWinner ? names[seat] : "\(names[seat]), \(winner ? "winner" : "penalty"), \(scores[seat].signedPoints)")
                .accessibilityHint(winner && !pickingWinner ? "Change winner" : "")
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
    }

    private func keys(compact: Bool, height: CGFloat) -> some View {
        let values = Array(1...13) + [20, 30, 100]
        return LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: compact ? 8 : 4),
                         spacing: compact ? 7 : 10) {
            ForEach(values, id: \.self) { value in
                Button { draft.add(value) } label: {
                    VStack(spacing: 0) {
                        Text(value > 13 ? "+\(value)" : String(value))
                        if value == 30 {
                            Text("JOKER").font(.system(size: 10, weight: .bold))
                        }
                    }
                }
                .buttonStyle(TileKeyStyle(shortcut: value > 13, height: height))
                .accessibilityLabel(value == 30 ? "Add 30, joker" : "Add \(value)")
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
                    .fill((shortcut ? Color.honey : Color.ivory).gradient)
                    .shadow(color: shortcut ? .brown : Color(white: 0.62), radius: 0, y: down ? 0 : 3)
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
                                        Label("Edit", systemImage: "pencil").foregroundStyle(.mintLeaf)
                                    }
                                    HStack(spacing: 8) {
                                        ForEach(Seat.allCases, id: \.self) { seat in
                                            VStack {
                                                Text(game.names[seat]).font(.subheadline)
                                                Text(scores[seat].signedPoints)
                                                    .foregroundStyle(seat.color)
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
