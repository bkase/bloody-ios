import SwiftUI

struct ContentView: View {
    @State private var count = 0

    var body: some View {
        VStack(spacing: 16) {
            Text("Count: \(count)")
                .font(.largeTitle)
            Button("Tap me") {
                count += 1
                print("tapped", count)
            }
        }
        .padding()
    }
}
