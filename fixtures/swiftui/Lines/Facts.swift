import SwiftUI

// What the app says about itself in one line each. The same code run on Apple's simulator says what is right.

protocol Keyed<Value> {
  associatedtype Value
  static var live: Value { get }
}
enum Number: Keyed { static var live: Int { 7 } }
struct Listed<T>: Keyed { static var live: [T] { [] } }
enum Unkeyed {}

/// What a library does to find the live value of a dependency, given no more than its key.
func live<V>(_ key: Any.Type, _: V.Type) -> V? { (key as? any Keyed<V>.Type)?.live }
func isKeyed<V>(_ value: Any, _: V.Type) -> Bool { value is any Keyed<V> }

@MainActor func size(_ view: some View, _ width: CGFloat = 1000, _ height: CGFloat = .infinity) -> String {
  let s = UIHostingController(rootView: view.font(.system(size: 20))).sizeThatFits(in: CGSize(width: width, height: height))
  return String(format: "%.2f", s.height)
}

@MainActor func facts() -> [String] {
  let three = "one\ntwo\nthree"
  var mixed = AttributedString("one\ntwo")
  mixed[mixed.range(of: "one")!].lineHeight = .exact(points: 50)
  return [
    "live \(live(Number.self, Int.self) as Any) \(live(Number.self, String.self) as Any)",
    "live \(live(Listed<Int>.self, [Int].self) as Any) \(live(Unkeyed.self, Int.self) as Any)",
    "keyed \(isKeyed(Listed<Int>(), [Int].self)) \(isKeyed(Listed<Int>(), Int.self))",
    "exact \(size(Text(three).lineHeight(.exact(points: 30)))) \(size(Text(three).lineHeight(.exact(points: 10))))",
    "multiple \(size(Text(three).lineHeight(.multiple(factor: 1.5)))) \(size(Text(three).lineHeight(.loose)))",
    "leading \(size(Text(three).lineHeight(.leading(increase: 5)))) \(size(Text(three).lineHeight(.tight)))",
    "variable \(size(Text(three))) \(size(Text(three).lineHeight(.variable).lineHeight(.exact(points: 90))))",
    "spacing \(size(Text(three).lineSpacing(4).lineHeight(.exact(points: 30)))) \(size(Text(three).lineSpacing(-4).lineHeight(.exact(points: 30))))",
    "fits \(size(Text(three).lineHeight(.exact(points: 30)), 1000, 65)) \(size(Text(three).lineHeight(.exact(points: 30)), 1000, 5))",
    "reserves \(size(Text("one").lineHeight(.exact(points: 30)).lineLimit(3, reservesSpace: true)))",
    "attribute \(size(Text(mixed))) \(size(Text(mixed).lineHeight(.exact(points: 30))))",
    "field \(size(TextField("", text: .constant("one")).lineHeight(.exact(points: 40)))) \(size(TextField("hint", text: .constant("")).lineHeight(.exact(points: 40))))",
    "equal \(AttributedString.LineHeight.loose == .multiple(factor: 1.5)) \(AttributedString.LineHeight.exact(points: 3) == .leading(increase: 3))",
    "shown \(AttributedString.LineHeight.exact(points: 3))".replacingOccurrences(of: "(extension in CoreText):", with: ""),
    "coded " + String(decoding: try! JSONEncoder().encode([AttributedString.LineHeight.leading(increase: 2.5), .variable]), as: UTF8.self),
  ]
}
