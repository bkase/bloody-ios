import SwiftUI

/// Line heights, casts to `any P<A>.Type`, and wrapped values that are changed in place.
@main struct LinesApp: App {
  var body: some Scene { WindowGroup { Page() } }
}

/// Changes a value where it is. Through a key path the app asks the wrapper for the place.
@MainActor func change<R, V>(_ root: R, _ path: ReferenceWritableKeyPath<R, V>, _ how: (inout V) -> Void) { how(&root[keyPath: path]) }

struct Page: View {
  @State private var count = 1
  @AppStorage("kept") private var kept = 10
  @SceneStorage("scene") private var scene = "a"
  @State private var said = facts()

  var body: some View {
    VStack(alignment: .leading, spacing: 4) {
      ForEach(Array(said.enumerated()), id: \.offset) { Text($1).font(.system(size: 11)).accessibilityIdentifier("fact.\($0)") }
      Text("\(count) \(kept) \(scene)").accessibilityIdentifier("values")
      Button("Change") {
        change($count, \.wrappedValue) { $0 += 1 }
        change($kept, \.wrappedValue) { $0 += 10 }
        add(&count)
        add(&kept)
        scene += "b"
      }
      .accessibilityIdentifier("change")
      Text("first line\nsecond line\nthird line").lineHeight(.exact(points: 40)).accessibilityIdentifier("text")
    }
    .padding()
  }

  private func add(_ n: inout Int) { n += 1 }
}
