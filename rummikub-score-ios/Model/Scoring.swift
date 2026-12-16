import Foundation

enum Seat: Int, CaseIterable, Codable {
    case first, second, third, fourth
}

struct Four<Value> {
    private var first, second, third, fourth: Value

    init(_ first: Value, _ second: Value, _ third: Value, _ fourth: Value) {
        self.first = first
        self.second = second
        self.third = third
        self.fourth = fourth
    }

    init(_ make: (Seat) -> Value) {
        self.init(make(.first), make(.second), make(.third), make(.fourth))
    }

    var values: [Value] { [first, second, third, fourth] }

    subscript(seat: Seat) -> Value {
        get {
            switch seat {
            case .first: first
            case .second: second
            case .third: third
            case .fourth: fourth
            }
        }
        set {
            switch seat {
            case .first: first = newValue
            case .second: second = newValue
            case .third: third = newValue
            case .fourth: fourth = newValue
            }
        }
    }
}

extension Four: Codable where Value: Codable {}
extension Four: Sendable where Value: Sendable {}

struct Round: Codable {
    let winner: Seat
    let penalties: Four<Int>

    var scores: Four<Int> {
        Four { $0 == winner ? penalties.values.reduce(0, +) : -penalties[$0] }
    }
}

struct Draft {
    private(set) var winner: Seat?
    private(set) var selected: Seat = .first
    private var taps = Four { _ in [Int]() }

    init(editing round: Round? = nil) {
        if let round {
            chooseWinner(round.winner)
            for seat in Seat.allCases where seat != winner {
                taps[seat] = [round.penalties[seat]]
            }
        }
    }

    mutating func chooseWinner(_ seat: Seat) {
        winner = seat
        selected = Seat.allCases.first { $0 != seat && taps[$0].isEmpty } ?? (seat == .first ? .second : .first)
    }

    mutating func reselectWinner() { winner = nil }

    mutating func select(_ seat: Seat) {
        if seat != winner { selected = seat }
    }

    mutating func add(_ value: Int) { taps[selected].append(value) }
    mutating func backspace() { _ = taps[selected].popLast() }
    mutating func clear() { taps[selected].removeAll() }
    var selectedTiles: [Int] { taps[selected] }
    var canUndo: Bool { !taps[selected].isEmpty }

    private var penalties: Four<Int> {
        Four { $0 == winner ? 0 : taps[$0].reduce(0, +) }
    }

    var scores: Four<Int> {
        guard let winner else { return Four { _ in 0 } }
        return Round(winner: winner, penalties: penalties).scores
    }

    var round: Round? {
        guard let winner, penalties.values.filter({ $0 > 0 }).count == 3 else { return nil }
        return Round(winner: winner, penalties: penalties)
    }
}

enum Medal: Int {
    case gold, silver, bronze
}

struct Standing {
    let seat: Seat
    let total: Int
    let medal: Medal?
}

struct Game: Identifiable, Codable {
    var id = UUID()
    var created = Date()
    let names: Four<String>
    var rounds: [Round] = []

    var totals: Four<Int> {
        rounds.reduce(into: Four { _ in 0 }) { totals, round in
            let scores = round.scores
            for seat in Seat.allCases { totals[seat] += scores[seat] }
        }
    }

    var standings: [Standing] {
        let totals = totals
        let positives = Set(totals.values.filter { $0 > 0 }).sorted(by: >)
        return Seat.allCases.sorted { totals[$0] > totals[$1] }.map { seat in
            let score = totals[seat]
            let medal = positives.firstIndex(of: score).flatMap(Medal.init(rawValue:))
            return Standing(seat: seat, total: score, medal: medal)
        }
    }
}
