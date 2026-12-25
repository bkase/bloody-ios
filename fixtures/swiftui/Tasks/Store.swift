import Foundation
import Observation

enum Priority: String, CaseIterable, Identifiable, Codable {
    case low, medium, high
    var id: Self { self }
    var title: String { rawValue.capitalized }
}

struct Item: Identifiable, Hashable, Codable {
    let id: Int
    var title: String
    var notes = ""
    var done = false
    var priority = Priority.medium
    var minutes = 15
}

@Observable
final class Store {
    var items: [Item] = [
        Item(id: 1, title: "Buy milk", priority: .low),
        Item(id: 2, title: "Write the report", notes: "Two pages", priority: .high, minutes: 90),
        Item(id: 3, title: "Call the bank", minutes: 10),
        Item(id: 4, title: "Water the plants", done: true, priority: .low, minutes: 5),
    ]
    private var next = 5

    var open: [Item] { items.filter { !$0.done } }
    var finished: [Item] { items.filter(\.done) }
    var minutesLeft: Int { open.reduce(0) { $0 + $1.minutes } }

    func add(_ title: String, priority: Priority) {
        let title = title.trimmingCharacters(in: .whitespaces)
        guard !title.isEmpty else { return }
        items.append(Item(id: next, title: title, priority: priority))
        next += 1
        print("added", title, priority.rawValue)
    }

    func toggle(_ id: Item.ID) {
        guard let i = items.firstIndex(where: { $0.id == id }) else { return }
        items[i].done.toggle()
        print("toggled", items[i].title, items[i].done)
    }

    func remove(_ id: Item.ID) {
        items.removeAll { $0.id == id }
        print("removed", id, "left", items.map(\.title).sorted().joined(separator: ", "))
    }

    func sort() {
        let rank: [Priority: Int] = [.high: 0, .medium: 1, .low: 2]
        items.sort { (rank[$0.priority]!, $0.title) < (rank[$1.priority]!, $1.title) }
    }
}
