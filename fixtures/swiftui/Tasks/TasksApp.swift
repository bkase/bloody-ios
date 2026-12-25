import SwiftUI

@main
struct TasksApp: App {
    @State private var store = Store()

    var body: some Scene {
        WindowGroup {
            TaskList()
                .environment(store)
        }
    }
}
