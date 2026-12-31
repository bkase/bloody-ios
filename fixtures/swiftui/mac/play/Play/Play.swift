import ObjectiveC
import XCTest

/// Plays a script on an installed app and writes down what Apple's simulator shows.
///
/// PLAY_BUNDLE   bundle id of the app
/// PLAY_SCRIPT   path of the script (simulator processes see the Mac's files)
/// PLAY_OUT      folder for NAME.png, NAME.json, app.log, app-errors.log and result.json
/// PLAY_LOGGER   the built log.c
final class Play: XCTestCase {
    private var app: XCUIApplication!
    private var out: URL!
    private var problems: [String] = []
    /// Script time: `run N` waits until N ms after the finger went up, however long looking took.
    private var clock = Date()
    /// Measured: XCTest returns from a gesture this long after the finger went up,
    private let tail = 0.2
    /// and needs this long to find an element and tap it.
    private let lead = 0.17

    /// XCTest's own complaints belong to the script line that caused them.
    override func record(_ issue: XCTIssue) { problems.append(issue.compactDescription) }

    func testScript() throws {
        continueAfterFailure = true
        let env = ProcessInfo.processInfo.environment
        guard let bundle = env["PLAY_BUNDLE"], let script = env["PLAY_SCRIPT"], let folder = env["PLAY_OUT"] else {
            throw XCTSkip("PLAY_BUNDLE, PLAY_SCRIPT and PLAY_OUT are needed")
        }
        out = URL(fileURLWithPath: folder)
        let lines = try String(contentsOfFile: script, encoding: .utf8).components(separatedBy: "\n")
        stopWaitingForIdle()
        app = XCUIApplication(bundleIdentifier: bundle)
        if let logger = env["PLAY_LOGGER"] {
            app.launchEnvironment = ["DYLD_INSERT_LIBRARIES": logger, "PLAY_OUT": folder]
        }
        app.launch()
        clock = Date()

        var results: [[String: Any]] = []
        let steps = lines.enumerated().map { ($0.offset + 1, $0.element.trimmingCharacters(in: .whitespaces)) }
            .filter { !$0.1.isEmpty && !$0.1.hasPrefix("#") }
        for (i, (number, line)) in steps.enumerated() {
            problems = []
            var note = ""
            let start = Date()
            do { note = try play(line, before: i + 1 < steps.count ? steps[i + 1].1 : "") } catch { problems.append("\(error)") }
            var result: [String: Any] = ["line": number, "text": line, "ok": problems.isEmpty]
            result["ms"] = Int(Date().timeIntervalSince(start) * 1000)
            if !note.isEmpty { result["note"] = note }
            if !problems.isEmpty { result["why"] = String(problems.joined(separator: "; ").prefix { $0 != "\n" }) }
            results.append(result)
        }
        problems = []
        try save(results, "result.json")
    }

    // MARK: Script lines

    private func play(_ line: String, before next: String) throws -> String {
        let parts = line.split(separator: " ", maxSplits: 1).map(String.init)
        let rest = parts.count > 1 ? parts[1] : ""
        if parts[0] != "run", app.state == .notRunning { throw Problem("the app is not running") }
        switch parts[0] {
        case "run":
            guard let ms = Double(rest) else { throw Problem("run needs a number") }
            clock += ms / 1000
            let taps = next.hasPrefix("tap ") || next == "back"
            Thread.sleep(until: taps ? clock - lead : clock)
            return ""
        case "tap" where rest.hasPrefix("@"):
            return try tap(point(rest.dropFirst()), "")
        case "tap":
            let found = try patiently { try target(rest) }
            return try tap(found.center, "\(found.type) ")
        case "double":
            let at = rest.hasPrefix("@") ? try point(rest.dropFirst()) : try patiently { try target(rest) }.center
            place(at).doubleTap()
            clock = Date() - tail
            return "at \(Int(at.x)),\(Int(at.y))"
        case "back":
            let button = try patiently { try backButton() }
            return try tap(button.center, "\(button.label) ")
        case "drag":
            let words = rest.split(separator: " ")
            guard words.count == 3, let ms = Double(words[2]), ms > 0 else { throw Problem("drag x,y x2,y2 ms") }
            let from = try point(words[0]), to = try point(words[1])
            let way = hypot(to.x - from.x, to.y - from.y)
            if way < 2 {
                // A finger that stays.
                place(from).press(forDuration: ms / 1000)
            } else {
                // Swiping back from the edge works only from less than 5 points, and only if the finger rests before it moves.
                let edge = from.x < 5 || from.x > screen.width - 5
                place(from).press(forDuration: edge ? 0.05 : 0, thenDragTo: place(to), withVelocity: XCUIGestureVelocity(way / (ms / 1000)), thenHoldForDuration: 0)
            }
            clock = Date() - tail
            return ""
        case "type":
            app.typeText(rest.replacingOccurrences(of: "\\n", with: "\n").replacingOccurrences(of: "\\u{8}", with: XCUIKeyboardKey.delete.rawValue))
        case "expect":
            try patiently { if try !isShown(rest) { throw Problem("not on screen") } }
        case "refuse":
            if try isShown(rest) { throw Problem("on screen") }
        case "shot":
            guard rest.range(of: "^[A-Za-z0-9_-]+$", options: .regularExpression) != nil else { throw Problem("bad name") }
            let picture = XCUIScreen.main.screenshot()
            let all = try elements()
            if !all.contains(where: { $0.type == "keyboard" }) || !all.contains(where: { $0.type == "secureTextField" }) {
                try picture.pngRepresentation.write(to: out.appendingPathComponent(rest + ".png"))
            } else if !askMac(for: rest) {
                throw Problem("the Mac did not take the picture")
            }
            try save(all.map(\.json), rest + ".json")
        default:
            throw Problem("unknown command")
        }
        clock = Date()
        return ""
    }

    /// Tries for two seconds: the last thing tapped may still be moving.
    private func patiently<T>(_ look: () throws -> T) throws -> T {
        let limit = Date() + 2
        while true {
            do { return try look() } catch { if Date() > limit { throw error } }
            Thread.sleep(forTimeInterval: 0.05)
        }
    }

    /// While a password is being typed, the mobile OS leaves the keyboard and the field out of pictures taken
    /// from the inside. apple.sh waits for NAME.want and then takes one from the outside.
    private func askMac(for name: String) -> Bool {
        let want = out.appendingPathComponent(name + ".want").path
        FileManager.default.createFile(atPath: want, contents: nil)
        let limit = Date() + 5
        while FileManager.default.fileExists(atPath: want), Date() < limit { Thread.sleep(forTimeInterval: 0.02) }
        return !FileManager.default.fileExists(atPath: want)
    }

    private var screen: CGRect { app.frame }

    private func point(_ text: Substring) throws -> CGPoint {
        let numbers = text.split(separator: ",").compactMap { Double($0) }
        guard numbers.count == 2 else { throw Problem("bad point \(text)") }
        return CGPoint(x: numbers[0], y: numbers[1])
    }

    private func place(_ point: CGPoint) -> XCUICoordinate {
        app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: point.x, dy: point.y))
    }

    private func tap(_ point: CGPoint, _ what: String) throws -> String {
        place(point).tap()
        clock = Date() - tail
        return "\(what)at \(Int(point.x)),\(Int(point.y))"
    }

    private func isShown(_ text: String) throws -> Bool {
        try elements().contains { ($0.label.trimmingCharacters(in: .whitespaces) == text || $0.value == text) && $0.onScreen(screen) }
    }

    /// The element a person would mean by this label: something to press rather than plain text.
    private func target(_ label: String) throws -> Element {
        let order = ["button", "cell", "switch", "tab", "link", "menuItem", "textField", "secureTextField", "textView", "searchField", "slider"]
        func rank(_ e: Element) -> Int { order.firstIndex(of: e.type) ?? (e.type == "staticText" ? 50 : 60) }
        let all = try elements()
        var found = all.filter { $0.label.trimmingCharacters(in: .whitespaces) == label && $0.onScreen(screen) }
        if found.isEmpty { found = all.filter { $0.placeholder == label && $0.onScreen(screen) } }
        guard let best = found.min(by: { rank($0) < rank($1) }) else { throw Problem("nothing on screen has this label") }
        if let keyboard = all.first(where: { $0.type == "keyboard" }), keyboard.frame.contains(best.center), best.depth <= keyboard.depth || best.type != "key" && best.type != "button" {
            throw Problem("covered by the keyboard")
        }
        let same = found.filter { rank($0) == rank(best) }
        let chosen = same.count == 1 ? best : same.first(where: isHittable) ?? best
        // A row with a switch is itself a switch, but only the knob inside it reacts to a tap.
        if chosen.type == "switch", let i = all.firstIndex(where: { $0.type == "switch" && $0.frame == chosen.frame }) {
            return all[(i + 1)...].prefix { $0.depth > chosen.depth }.last { $0.type == "switch" } ?? chosen
        }
        // The menu in a form's row opens only from its text, though the button is as wide as the row.
        if chosen.type == "button", let i = all.firstIndex(where: { $0.type == "button" && $0.frame == chosen.frame }) {
            return all[(i + 1)...].prefix { $0.depth > chosen.depth }.first { $0.type == "staticText" && $0.label == label } ?? chosen
        }
        return chosen
    }

    private func backButton() throws -> Element {
        let all = try elements()
        guard let i = all.firstIndex(where: { $0.type == "navigationBar" }),
            let button = all[(i + 1)...].prefix(while: { $0.depth > all[i].depth }).first(where: { $0.type == "button" })
        else { throw Problem("no back button") }
        return button
    }

    private func isHittable(_ element: Element) -> Bool {
        app.descendants(matching: element.raw).matching(NSPredicate(format: "label == %@", element.label))
            .allElementsBoundByIndex.contains { $0.frame == element.frame && $0.isHittable }
    }

    // MARK: The accessibility tree

    private func elements() throws -> [Element] {
        var all: [Element] = []
        func walk(_ node: XCUIElementSnapshot, _ depth: Int) {
            all.append(Element(node, depth))
            for child in node.children { walk(child, depth + 1) }
        }
        walk(try app.snapshot(), 0)
        return all
    }

    private func save(_ object: Any, _ name: String) throws {
        let data = try JSONSerialization.data(withJSONObject: object, options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes])
        try data.write(to: out.appendingPathComponent(name))
    }

    /// XCTest normally holds every step until the app has been still for a while, which would
    /// make the script's own times meaningless.
    private func stopWaitingForIdle() {
        guard let process = NSClassFromString("XCUIApplicationProcess") else { return }
        let nothing: @convention(block) (AnyObject, Bool, Bool) -> Void = { _, _, _ in }
        for name in ["waitForQuiescenceIncludingAnimationsIdle:", "waitForQuiescenceIncludingAnimationsIdle:isPreEvent:"] {
            guard let method = class_getInstanceMethod(process, NSSelectorFromString(name)) else { continue }
            method_setImplementation(method, imp_implementationWithBlock(nothing))
        }
    }
}

struct Problem: Error, CustomStringConvertible {
    let description: String
    init(_ text: String) { description = text }
}

struct Element {
    let raw: XCUIElement.ElementType
    let label: String, value: String?, placeholder: String?, identifier: String
    let enabled: Bool, selected: Bool
    let frame: CGRect
    let depth: Int

    init(_ node: XCUIElementSnapshot, _ depth: Int) {
        raw = node.elementType
        label = node.label
        value = node.value.map { "\($0)" }
        placeholder = node.placeholderValue
        identifier = node.identifier
        enabled = node.isEnabled
        selected = node.isSelected
        frame = node.frame
        self.depth = depth
    }

    var type: String { Self.names[raw.rawValue] ?? "type\(raw.rawValue)" }
    var center: CGPoint { CGPoint(x: frame.midX, y: frame.midY) }

    func onScreen(_ screen: CGRect) -> Bool {
        !frame.isEmpty && !frame.isInfinite && screen.contains(center)
    }

    var json: [String: Any] {
        let numbers = [frame.minX, frame.minY, frame.width, frame.height].map { $0.isFinite ? (Double($0) * 1000).rounded() / 1000 : -1 }
        return [
            "type": type, "label": label, "value": value ?? NSNull(), "placeholder": placeholder ?? NSNull(),
            "identifier": identifier, "enabled": enabled, "selected": selected, "frame": numbers, "depth": depth,
        ]
    }

    /// XCUIElement.ElementType, in order.
    private static let names: [UInt: String] = Dictionary(uniqueKeysWithValues: """
        any other application group window sheet drawer alert dialog button radioButton radioGroup checkBox \
        disclosureTriangle popUpButton comboBox menuButton toolbarButton popover keyboard key navigationBar tabBar \
        tabGroup toolbar statusBar table tableRow tableColumn outline outlineRow browser collectionView slider \
        pageIndicator progressIndicator activityIndicator segmentedControl picker pickerWheel switch toggle link \
        image icon searchField scrollView scrollBar staticText textField secureTextField datePicker textView menu \
        menuItem menuBar menuBarItem map webView incrementArrow decrementArrow timeline ratingIndicator \
        valueIndicator splitGroup splitter relevanceIndicator colorWell helpTag matte dockItem ruler rulerMarker grid \
        levelIndicator cell layoutArea layoutItem handle stepper tab touchBar statusItem
        """.split(separator: " ").enumerated().map { (UInt($0.offset), String($0.element)) })
}
