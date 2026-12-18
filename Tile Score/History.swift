import SwiftUI

struct HistoryScrollView<Content: View>: View {
    @ViewBuilder let content: Content
    @State private var overflow = Overflow()

    private struct Overflow: Equatable {
        var top = false
        var bottom = false
    }

    var body: some View {
        ScrollView {
            content.padding(.vertical, 4)
        }
        .scrollIndicators(.hidden)
        .onScrollGeometryChange(for: Overflow.self) { geometry in
            Overflow(top: geometry.visibleRect.minY > 0.5,
                     bottom: geometry.visibleRect.maxY < geometry.contentSize.height - 0.5)
        } action: { _, value in
            overflow = value
        }
        .mask {
            VStack(spacing: 0) {
                if overflow.top {
                    LinearGradient(colors: [.clear, .black], startPoint: .top, endPoint: .bottom)
                        .frame(height: 32)
                }
                Color.black
                if overflow.bottom {
                    LinearGradient(colors: [.black, .clear], startPoint: .top, endPoint: .bottom)
                        .frame(height: 32)
                }
            }
        }
    }
}

struct GameHistory: View {
    let session: Session
    let split: TableSplit?
    @State private var showingPrivacyPolicy = false

    var body: some View {
        let tabletop = split != nil
        VStack(spacing: 12) {
            if session.book.games.isEmpty {
                if split?.hasHinge == true {
                    Spacer()
                } else if tabletop {
                    GameInvitation().frame(maxHeight: .infinity)
                } else {
                    GameHistoryHeader(count: 0).frame(maxHeight: .infinity)
                }
            } else {
                HistoryScrollView {
                    LazyVStack(spacing: 14) {
                        if !tabletop {
                            GameHistoryHeader(count: session.book.games.count)
                        }
                        ForEach(session.book.games) { game in
                            Button(action: withHaptic { session.open(game) }) {
                                GameCard(game: game, active: session.book.activeID == game.id, tabletop: tabletop)
                            }
                            .accessibilityHint("Review scores and rounds")
                        }
                    }
                }
            }
            Button("New Game", systemImage: "plus", action: withHaptic(session.setup))
                .buttonStyle(ActionStyle(colors: .primary, height: tabletop ? 80 : 68,
                                         font: tabletop ? .title.bold() : .title2.bold()))
            Button(action: withHaptic { showingPrivacyPolicy = true }) {
                Text("Privacy Policy")
                    .font(.headline).underline()
                    .foregroundStyle(.seaGreen)
                    .frame(minHeight: GameLayout.controlHeight)
                    .contentShape(.rect)
            }
            .accessibilityRemoveTraits(.isButton)
            .accessibilityAddTraits(.isLink)
        }
        .padding(.vertical, 12)
        .padding(.horizontal, 20)
        .frame(maxWidth: 640)
        .sheet(isPresented: $showingPrivacyPolicy) {
            PrivacyPolicy()
        }
    }
}

struct GameHistoryHeader: View {
    let count: Int

    var body: some View {
        VStack(spacing: 30) {
            ViewThatFits(in: .vertical) {
                VStack(spacing: 26) {
                    TileFan()
                    GameInvitation()
                }
                HStack(spacing: 12) {
                    TileFan()
                    GameInvitation()
                }
                GameInvitation()
            }
            if count > 0 {
                HStack {
                    Text("Game History").font(.title2.bold())
                        .accessibilityAddTraits(.isHeader)
                    Spacer()
                    Text("\(count)").font(.headline.monospacedDigit())
                        .padding(.horizontal, 14).padding(.vertical, 7).surface()
                }
            }
        }
    }
}

private struct GameInvitation: View {
    var body: some View {
        VStack(spacing: 8) {
            Text("Ready for a game?").font(.title2.bold())
            Text("Keep score and time each turn for four players.")
                .foregroundStyle(.ink.opacity(0.76))
                .frame(maxWidth: 260)
        }
        .multilineTextAlignment(.center)
    }
}

private struct PrivacyPolicy: View {
    @Environment(\.dismiss) private var dismiss

    private static let paragraphs: [String] = {
        guard let url = Bundle.main.url(forResource: "privacy", withExtension: "md"),
              let policy = try? String(contentsOf: url, encoding: .utf8) else { return [] }
        return policy.trimmingCharacters(in: .whitespacesAndNewlines).components(separatedBy: "\n\n")
    }()

    var body: some View {
        VStack(spacing: 0) {
            Button(action: withHaptic { dismiss() }) {
                Text("Done").font(.headline).foregroundStyle(.seaGreen)
                    .frame(minWidth: GameLayout.controlHeight, minHeight: GameLayout.controlHeight)
                    .contentShape(.rect)
            }
            .frame(maxWidth: .infinity, alignment: .trailing)
            .padding(.horizontal, 20)
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    ForEach(Self.paragraphs.indices, id: \.self) { index in
                        let paragraph = Self.paragraphs[index]
                        if paragraph.hasPrefix("# ") {
                            Text(paragraph.dropFirst(2)).font(.largeTitle.bold())
                                .accessibilityAddTraits(.isHeader)
                        } else if paragraph.hasPrefix("## ") {
                            Text(paragraph.dropFirst(3)).font(.title2.bold())
                                .accessibilityAddTraits(.isHeader)
                                .padding(.top, 8)
                        } else {
                            Text(paragraph)
                        }
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 24)
            }
            .overlay {
                if Self.paragraphs.isEmpty {
                    ContentUnavailableView("Can’t open privacy policy", systemImage: "doc.text")
                }
            }
        }
        .fontDesign(.rounded)
        .foregroundStyle(.ink)
        .background(.cream)
    }
}

private struct GameCard: View {
    let game: Game
    let active: Bool
    let tabletop: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text(active ? "In progress" : "Finished")
                    .bold()
                    .foregroundStyle(active ? Color.seaGreen : Color.ink)
                Text(game.rounds.count == 1 ? "1 round" : "\(game.rounds.count) rounds")
                    .foregroundStyle(.ink.opacity(0.76))
                Spacer()
                Image(systemName: "chevron.right").foregroundStyle(.ink.opacity(0.76))
            }
            .font(tabletop ? .title3 : .body)
            HistoryScores(names: game.names, scores: game.totals, tabletop: tabletop)
            Text(game.created.formatted(date: .abbreviated, time: .shortened))
                .font(tabletop ? .body : .subheadline).foregroundStyle(.ink.opacity(0.76))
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

struct HistoryScores: View {
    let names: Four<String>
    let scores: Four<Int>
    let tabletop: Bool

    var body: some View {
        HStack(spacing: 6) {
            ForEach(Seat.allCases, id: \.self) { seat in
                VStack(spacing: 4) {
                    Text(names[seat]).font(tabletop ? .title2.bold() : .headline)
                    Text(scores[seat].signedPoints)
                        .font((tabletop ? Font.title : .title2).bold().monospacedDigit())
                        .foregroundStyle(seat.colors.ink)
                }
                .lineLimit(1).minimumScaleFactor(0.6)
                .frame(maxWidth: .infinity)
            }
        }
    }
}

struct Setup: View {
    @Bindable var session: Session
    let split: TableSplit?
    @FocusState private var focused: Seat?
    @FocusState private var editingDuration: Bool

    var body: some View {
        let tabletop = split?.hasHinge == true
        let tablet = split?.hasHinge == false
        let wide = split != nil
        ScrollView {
            VStack(alignment: .leading, spacing: tablet ? 24 : tabletop ? 10 : 16) {
                if tablet {
                    TileFan().frame(maxWidth: .infinity).padding(.vertical, 24)
                }
                if wide {
                    HStack {
                        BackButton(title: "Game History", back: session.history)
                        Spacer()
                        Text("New Game").font(.title.bold())
                    }
                } else {
                    BackButton(title: "Game History", back: session.history)
                    Text("New Game").font(.largeTitle.bold())
                    Text("Player names").font(.title3.bold()).foregroundStyle(.ink.opacity(0.76))
                }
                LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: wide ? 2 : 1),
                          spacing: tabletop ? 10 : 14) {
                    ForEach(Seat.allCases, id: \.self) { seat in
                        HStack(spacing: 14) {
                            SeatBadge(seat: seat, large: wide)
                            TextField("Player \(seat.rawValue + 1)", text: $session.names[seat])
                                .font(wide ? .title.bold() : .title2.bold())
                                .frame(minHeight: GameLayout.controlHeight)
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
                    Text("Turn duration").font(wide ? .title2.bold() : .title3.bold())
                    Spacer()
                    TextField("Seconds", text: $session.durationText)
                        .accessibilityLabel("Turn duration in seconds")
                        .keyboardType(.numberPad)
                        .font(.title2.bold().monospacedDigit())
                        .multilineTextAlignment(.center)
                        .frame(width: 90, height: GameLayout.controlHeight)
                        .surface(.cream, radius: 12)
                        .focused($editingDuration)
                        .onSubmit { editingDuration = false }
                    Text("sec").foregroundStyle(.ink.opacity(0.76))
                    if editingDuration {
                        Button(action: withHaptic { editingDuration = false }) {
                            Text("Done").font(.title3.bold()).foregroundStyle(.seaGreen)
                                .frame(minHeight: GameLayout.controlHeight).contentShape(.rect)
                        }
                    }
                }
                .padding(.horizontal, 12).padding(.vertical, 6).surface()
                if session.enteredDuration == nil {
                    Text(Scorebook.InvalidInput.invalidDuration.localizedDescription)
                        .font(.body).foregroundStyle(.urgent)
                }
                if !tabletop { StartGameControls(session: session, tabletop: tablet) }
            }
            .padding(tabletop ? 0 : 20)
            .frame(maxWidth: tablet ? 800 : 580)
            .frame(maxWidth: .infinity)
        }
        .defaultScrollAnchor(tablet ? .center : .top, for: .alignment)
        .scrollDismissesKeyboard(.interactively)
    }
}

struct StartGameControls: View {
    let session: Session
    let tabletop: Bool

    var body: some View {
        VStack(spacing: 16) {
            if session.book.activeID != nil {
                Text("Starting a new game finishes your current game.")
                    .font(tabletop ? .title3 : .body).foregroundStyle(.ink.opacity(0.76))
                    .multilineTextAlignment(.center)
            }
            Button("Start Game", systemImage: "play.fill", action: withHaptic(session.start))
                .buttonStyle(ActionStyle(colors: .primary, height: tabletop ? 120 : 72,
                                         font: tabletop ? .largeTitle.bold() : .title2.bold()))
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
        if tabletop {
            actions
                .padding(.horizontal, 18)
                .padding(.vertical, 12)
        } else {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    BackButton(title: "Game History", back: session.history)
                    Standings(game: game, tabletop: false)
                    actions
                }
                .padding(20).frame(maxWidth: 580)
                .frame(maxWidth: .infinity)
            }
        }
    }

    private var actions: some View {
        let font: Font = tabletop ? .largeTitle.bold() : .title2.bold()
        return VStack(spacing: 14) {
            if tabletop {
                Button("Game History", systemImage: "chevron.left", action: withHaptic(session.history))
            }
            Button("Round History", systemImage: "list.number", action: withHaptic(session.showRounds))
            Button("Continue Game", systemImage: "play.fill", action: withHaptic { session.setActive(true) })
                .buttonStyle(ActionStyle(colors: .primary, font: font, fillHeight: tabletop))
            if session.book.activeID != nil {
                Text("Continuing finishes your current game.")
                    .font(tabletop ? .title3 : .body).foregroundStyle(.ink.opacity(0.76))
            }
        }
        .buttonStyle(ActionStyle(font: font, fillHeight: tabletop))
    }
}

struct Standings: View {
    let game: Game
    let tabletop: Bool

    var body: some View {
        let header = tabletop ? AnyLayout(HStackLayout()) : AnyLayout(VStackLayout(alignment: .leading))
        VStack(alignment: .leading, spacing: tabletop ? 8 : 14) {
            header {
                Text("Final Standings").font(.largeTitle.bold())
                if tabletop { Spacer() }
                Text(game.created.formatted(date: .abbreviated, time: .shortened))
                    .font(tabletop ? .title3 : .body)
                    .foregroundStyle(.ink.opacity(0.76))
            }
            .lineLimit(1).minimumScaleFactor(0.65)
            ForEach(game.standings, id: \.seat) { standing in
                HStack(spacing: tabletop ? 14 : 8) {
                    SeatBadge(seat: standing.seat, large: tabletop)
                    Text(game.names[standing.seat]).font(tabletop ? .title.bold() : .title2.bold())
                        .lineLimit(1).minimumScaleFactor(0.5)
                    Spacer(minLength: 0)
                    if let medal = standing.medal {
                        Label(String(describing: medal).capitalized, systemImage: "medal.fill")
                            .font(tabletop ? .title2.bold() : .headline)
                            .fixedSize()
                            .foregroundStyle(medal.color)
                            .accessibilityLabel("\(String(describing: medal)) medal")
                    }
                    Text(standing.total.signedPoints)
                        .font(.system(size: tabletop ? 42 : 32, weight: .bold, design: .rounded).monospacedDigit())
                        .foregroundStyle(standing.seat.colors.ink)
                        .lineLimit(1).minimumScaleFactor(0.6)
                }
                .padding(.horizontal, tabletop ? 14 : 12)
                .frame(minHeight: tabletop ? 64 : 76, maxHeight: tabletop ? .infinity : nil)
                .surface(standing.seat.colors.fill.mix(with: .white, by: 0.5, in: .device))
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
