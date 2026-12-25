import SwiftUI

struct TaskDetail: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var confirming = false
    let id: Item.ID

    var body: some View {
        @Bindable var store = store
        if let i = store.items.firstIndex(where: { $0.id == id }) {
            Form {
                Section("Title") {
                    TextField("Title", text: $store.items[i].title)
                    TextField("Notes", text: $store.items[i].notes, axis: .vertical)
                }
                Section("Details") {
                    Picker("Priority", selection: $store.items[i].priority) {
                        ForEach(Priority.allCases) { Text($0.title).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    Stepper("\(store.items[i].minutes) minutes", value: $store.items[i].minutes, in: 5...240, step: 5)
                    Toggle("Finished", isOn: $store.items[i].done)
                }
                Section {
                    Button("Delete Task", role: .destructive) { confirming = true }
                }
            }
            .navigationTitle(store.items[i].title)
            .navigationBarTitleDisplayMode(.inline)
            .alert("Delete this task?", isPresented: $confirming) {
                Button("Delete", role: .destructive) {
                    dismiss()
                    store.remove(id)
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("This cannot be undone.")
            }
        } else {
            ContentUnavailableView("No task", systemImage: "questionmark")
        }
    }
}

struct AddTask: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var title = ""
    @State private var priority = Priority.medium
    @FocusState private var focused: Bool

    var body: some View {
        NavigationStack {
            Form {
                TextField("What needs doing?", text: $title)
                    .focused($focused)
                Picker("Priority", selection: $priority) {
                    ForEach(Priority.allCases) { priority in
                        Text(priority.title).tag(priority)
                    }
                }
            }
            .navigationTitle("New Task")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        store.add(title, priority: priority)
                        dismiss()
                    }
                    .disabled(title.isEmpty)
                }
            }
            .onAppear { focused = true }
        }
        .presentationDetents([.medium, .large])
    }
}
