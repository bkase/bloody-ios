import SwiftUI

struct TaskList: View {
    @Environment(Store.self) private var store
    @State private var adding = false
    @State private var path: [Item.ID] = []

    var body: some View {
        NavigationStack(path: $path) {
            List {
                Section("To do") {
                    ForEach(store.open) { item in
                        NavigationLink(value: item.id) {
                            TaskRow(item: item)
                        }
                    }
                    .onDelete { offsets in
                        for id in offsets.map({ store.open[$0].id }) { store.remove(id) }
                    }
                }
                if !store.finished.isEmpty {
                    Section {
                        ForEach(store.finished) { item in
                            TaskRow(item: item)
                        }
                    } header: {
                        Text("Done")
                    } footer: {
                        Text("\(store.finished.count) finished, \(store.minutesLeft) minutes left")
                    }
                }
            }
            .navigationTitle("Tasks")
            .navigationDestination(for: Item.ID.self) { id in
                TaskDetail(id: id)
            }
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Sort") { withAnimation { store.sort() } }
                }
                ToolbarItem(placement: .primaryAction) {
                    Button("Add", systemImage: "plus") { adding = true }
                }
            }
            .sheet(isPresented: $adding) {
                AddTask()
            }
        }
    }
}

struct TaskRow: View {
    @Environment(Store.self) private var store
    let item: Item

    var body: some View {
        HStack(spacing: 12) {
            Button {
                store.toggle(item.id)
            } label: {
                Image(systemName: item.done ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(item.done ? .green : .secondary)
                    .imageScale(.large)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(item.done ? "Reopen \(item.title)" : "Finish \(item.title)")

            VStack(alignment: .leading, spacing: 2) {
                Text(item.title)
                    .strikethrough(item.done)
                    .foregroundStyle(item.done ? .secondary : .primary)
                Text("\(item.minutes) min")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            PriorityBadge(priority: item.priority)
        }
        .padding(.vertical, 2)
    }
}

struct PriorityBadge: View {
    let priority: Priority

    private var color: Color {
        switch priority {
        case .low: .blue
        case .medium: .orange
        case .high: .red
        }
    }

    var body: some View {
        Text(priority.title)
            .font(.caption2.weight(.semibold))
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(color.opacity(0.15), in: Capsule())
            .foregroundStyle(color)
    }
}

#Preview {
    TaskList().environment(Store())
}
