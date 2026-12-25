import SwiftUI

@main
struct ShapesApp: App {
    var body: some Scene {
        WindowGroup {
            TabView {
                ShapesTab().tabItem { Label("Shapes", systemImage: "square.on.circle") }
                GridTab().tabItem { Label("Grid", systemImage: "square.grid.2x2") }
                MotionTab().tabItem { Label("Motion", systemImage: "play.fill") }
                LayoutTab().tabItem { Label("Layout", systemImage: "ruler") }
            }
            .tint(.purple)
        }
    }
}

struct Card: ViewModifier {
    var color: Color

    func body(content: Content) -> some View {
        content
            .padding()
            .frame(maxWidth: .infinity)
            .background(RoundedRectangle(cornerRadius: 16).fill(color.gradient))
            .shadow(color: .black.opacity(0.2), radius: 6, y: 3)
    }
}

extension View {
    func card(_ color: Color) -> some View { modifier(Card(color: color)) }
}

struct Star: Shape {
    var points = 5
    var depth: CGFloat = 0.45

    var animatableData: CGFloat {
        get { depth }
        set { depth = newValue }
    }

    func path(in rect: CGRect) -> Path {
        let center = CGPoint(x: rect.midX, y: rect.midY)
        let radius = min(rect.width, rect.height) / 2
        var path = Path()
        for i in 0..<(points * 2) {
            let angle = CGFloat(i) * .pi / CGFloat(points) - .pi / 2
            let r = i.isMultiple(of: 2) ? radius : radius * depth
            let p = CGPoint(x: center.x + cos(angle) * r, y: center.y + sin(angle) * r)
            if i == 0 { path.move(to: p) } else { path.addLine(to: p) }
        }
        path.closeSubpath()
        return path
    }
}

struct ShapesTab: View {
    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                HStack(spacing: 16) {
                    Circle().fill(.red)
                    Capsule().stroke(.blue, lineWidth: 4)
                    RoundedRectangle(cornerRadius: 12).fill(LinearGradient(colors: [.orange, .pink], startPoint: .top, endPoint: .bottom))
                    Star().fill(.yellow)
                }
                .frame(height: 70)
                Text("Gradient text")
                    .font(.system(size: 34, weight: .heavy, design: .rounded))
                    .foregroundStyle(LinearGradient(colors: [.purple, .blue], startPoint: .leading, endPoint: .trailing))
                Text("A card").foregroundStyle(.white).bold().card(.indigo)
                ZStack(alignment: .bottomTrailing) {
                    Rectangle().fill(.gray.opacity(0.2))
                    Circle().trim(from: 0, to: 0.7).stroke(.green, style: StrokeStyle(lineWidth: 10, lineCap: .round)).padding(20)
                    Text("70%").font(.headline).padding(8)
                }
                .frame(width: 160, height: 160)
                .clipShape(RoundedRectangle(cornerRadius: 20))
                .overlay(RoundedRectangle(cornerRadius: 20).strokeBorder(.black, lineWidth: 1))
                Path { path in
                    path.move(to: CGPoint(x: 0, y: 40))
                    path.addCurve(to: CGPoint(x: 300, y: 40), control1: CGPoint(x: 100, y: -40), control2: CGPoint(x: 200, y: 120))
                }
                .stroke(.teal, style: StrokeStyle(lineWidth: 3, dash: [8, 6]))
                .frame(width: 300, height: 80)
            }
            .padding()
        }
    }
}

struct GridTab: View {
    @State private var picked: Set<Int> = []
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 10), count: 3)

    var body: some View {
        VStack {
            Text("\(picked.count) picked").font(.title2)
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack {
                    ForEach(0..<20) { i in
                        Text("#\(i)").padding(8).background(.thinMaterial, in: Capsule())
                    }
                }
                .padding(.horizontal)
            }
            .frame(height: 44)
            ScrollView {
                LazyVGrid(columns: columns, spacing: 10) {
                    ForEach(1...60, id: \.self) { n in
                        RoundedRectangle(cornerRadius: 10)
                            .fill(Color(hue: Double(n) / 60, saturation: 0.6, brightness: 0.95))
                            .aspectRatio(1, contentMode: .fit)
                            .overlay { Text("\(n)").font(.title3.monospacedDigit()) }
                            .overlay(alignment: .topTrailing) {
                                if picked.contains(n) {
                                    Image(systemName: "checkmark.circle.fill").padding(6)
                                }
                            }
                            .onTapGesture {
                                if !picked.insert(n).inserted { picked.remove(n) }
                                print("picked", picked.sorted())
                            }
                            .accessibilityLabel("Tile \(n)")
                    }
                }
                .padding(.horizontal)
            }
        }
    }
}
