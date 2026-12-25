import SwiftUI

@main
struct TilesApp: App {
    var body: some Scene {
        WindowGroup { GameView() }
    }
}

/// Always the same numbers for the same seed.
struct Dice: RandomNumberGenerator {
    var state: UInt64

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

enum Direction: CaseIterable {
    case up, down, left, right
}

struct Tile: Identifiable, Equatable {
    let id: Int
    var value: Int
}

struct Board: Equatable {
    static let size = 4
    private(set) var cells: [[Tile?]] = Array(repeating: Array(repeating: nil, count: size), count: size)
    private(set) var score = 0
    private var made = 0

    var isStuck: Bool {
        Direction.allCases.allSatisfy { direction in
            var copy = self
            return !copy.slide(direction)
        }
    }

    var empty: [(row: Int, column: Int)] {
        cells.indices.flatMap { row in
            cells[row].indices.filter { cells[row][$0] == nil }.map { (row, $0) }
        }
    }

    mutating func drop(using dice: inout Dice) {
        guard let place = empty.randomElement(using: &dice) else { return }
        made += 1
        cells[place.row][place.column] = Tile(id: made, value: Int.random(in: 0..<10, using: &dice) == 0 ? 4 : 2)
    }

    /// Whether anything moved.
    mutating func slide(_ direction: Direction) -> Bool {
        let before = cells
        for line in 0..<Self.size {
            let places = (0..<Self.size).map { i -> (Int, Int) in
                switch direction {
                case .left: (line, i)
                case .right: (line, Self.size - 1 - i)
                case .up: (i, line)
                case .down: (Self.size - 1 - i, line)
                }
            }
            var merged: [Tile] = []
            var canMerge = false
            for tile in places.compactMap({ cells[$0.0][$0.1] }) {
                if canMerge, let last = merged.last, last.value == tile.value {
                    merged[merged.count - 1] = Tile(id: tile.id, value: tile.value * 2)
                    score += tile.value * 2
                    canMerge = false
                } else {
                    merged.append(tile)
                    canMerge = true
                }
            }
            for (i, place) in places.enumerated() {
                cells[place.0][place.1] = i < merged.count ? merged[i] : nil
            }
        }
        return cells != before
    }
}

@Observable
final class Game {
    private(set) var board = Board()
    private(set) var moves = 0
    private var dice = Dice(state: 2048)
    private var history: [Board] = []

    init() { start() }

    var canUndo: Bool { !history.isEmpty }

    func start() {
        board = Board()
        history = []
        moves = 0
        for _ in 0..<2 { board.drop(using: &dice) }
    }

    func move(_ direction: Direction) {
        let before = board
        guard board.slide(direction) else { return }
        history.append(before)
        moves += 1
        board.drop(using: &dice)
        print(String(describing: direction), "score", board.score)
    }

    func undo() {
        guard let last = history.popLast() else { return }
        board = last
        moves -= 1
    }
}

struct GameView: View {
    @State private var game = Game()
    @AppStorage("best") private var best = 0
    @Namespace private var tiles

    var body: some View {
        VStack(spacing: 20) {
            HStack {
                Text("Tiles").font(.system(size: 44, weight: .black, design: .rounded))
                Spacer()
                ScoreBox(title: "SCORE", value: game.board.score)
                ScoreBox(title: "BEST", value: best)
            }
            board
            HStack(spacing: 16) {
                Button("New Game") { withAnimation { game.start() } }
                Button("Undo", systemImage: "arrow.uturn.backward") { withAnimation { game.undo() } }
                    .disabled(!game.canUndo)
            }
            .buttonStyle(.bordered)
            HStack {
                ForEach(Direction.allCases, id: \.self) { direction in
                    Button(String(describing: direction).capitalized) { move(direction) }
                }
            }
            Text(game.board.isStuck ? "Game over" : "\(game.moves) moves")
                .foregroundStyle(.secondary)
                .contentTransition(.numericText())
        }
        .padding()
        .onChange(of: game.board.score) { best = max(best, $1) }
    }

    private var board: some View {
        VStack(spacing: 8) {
            ForEach(0..<Board.size, id: \.self) { row in
                HStack(spacing: 8) {
                    ForEach(0..<Board.size, id: \.self) { column in
                        ZStack {
                            RoundedRectangle(cornerRadius: 8).fill(.gray.opacity(0.2))
                            if let tile = game.board.cells[row][column] {
                                TileView(tile: tile)
                                    .matchedGeometryEffect(id: tile.id, in: tiles)
                                    .transition(.scale)
                            }
                        }
                        .aspectRatio(1, contentMode: .fit)
                    }
                }
            }
        }
        .padding(8)
        .background(.brown.opacity(0.3), in: .rect(cornerRadius: 14))
        .gesture(
            DragGesture(minimumDistance: 20).onEnded { value in
                let t = value.translation
                if abs(t.width) > abs(t.height) { move(t.width > 0 ? .right : .left) } else { move(t.height > 0 ? .down : .up) }
            }
        )
    }

    private func move(_ direction: Direction) {
        withAnimation(.snappy(duration: 0.2)) { game.move(direction) }
    }
}

struct ScoreBox: View {
    let title: LocalizedStringKey
    let value: Int

    var body: some View {
        VStack {
            Text(title).font(.caption2.bold())
            Text(value, format: .number).font(.title3.bold())
        }
        .frame(minWidth: 64)
        .padding(6)
        .background(.brown.opacity(0.25), in: RoundedRectangle(cornerRadius: 8))
        .accessibilityElement(children: .combine)
    }
}

struct TileView: View {
    let tile: Tile

    private var color: Color {
        let step = log2(Double(tile.value))
        return Color(hue: 0.12 - step * 0.01, saturation: min(0.2 + step * 0.09, 1), brightness: 0.97)
    }

    var body: some View {
        RoundedRectangle(cornerRadius: 8)
            .fill(color)
            .overlay(
                Text("\(tile.value)")
                    .font(.system(size: 32, weight: .bold))
                    .minimumScaleFactor(0.5)
                    .foregroundStyle(tile.value > 4 ? .white : .black)
            )
    }
}
