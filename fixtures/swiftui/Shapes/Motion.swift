import SwiftUI

struct MotionTab: View {
    @State private var on = false
    @State private var turns = 0.0
    @State private var showing = false
    @State private var offset = CGSize.zero
    @Namespace private var space

    var body: some View {
        VStack(spacing: 24) {
            RoundedRectangle(cornerRadius: on ? 50 : 10)
                .fill(on ? .orange : .blue)
                .frame(width: on ? 200 : 100, height: 100)
                .animation(.spring(duration: 0.4, bounce: 0.3), value: on)
            Star(points: 6, depth: on ? 0.8 : 0.3)
                .fill(.pink)
                .frame(width: 80, height: 80)
                .rotationEffect(.degrees(turns))
                .scaleEffect(on ? 1.2 : 1)
            if showing {
                Text("Hello there")
                    .padding()
                    .background(.mint, in: RoundedRectangle(cornerRadius: 12))
                    .transition(.move(edge: .leading).combined(with: .opacity))
            }
            HStack {
                Button("Animate") {
                    withAnimation(.easeInOut(duration: 0.5)) {
                        on.toggle()
                        turns += 180
                    }
                }
                Button(showing ? "Hide" : "Show") {
                    withAnimation { showing.toggle() }
                }
            }
            .buttonStyle(.borderedProminent)
            Circle()
                .fill(.purple)
                .frame(width: 60, height: 60)
                .offset(offset)
                .gesture(
                    DragGesture()
                        .onChanged { offset = $0.translation }
                        .onEnded { value in
                            print("dragged", Int(value.translation.width), Int(value.translation.height))
                            withAnimation(.spring) { offset = .zero }
                        }
                )
                .accessibilityLabel("Ball")
        }
        .frame(maxHeight: .infinity)
    }
}

struct WidthKey: PreferenceKey {
    static let defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = max(value, nextValue()) }
}

struct Flow: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        arrange(subviews, width: proposal.width ?? .infinity).size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let places = arrange(subviews, width: bounds.width).places
        for (subview, place) in zip(subviews, places) {
            subview.place(at: CGPoint(x: bounds.minX + place.x, y: bounds.minY + place.y), proposal: .unspecified)
        }
    }

    private func arrange(_ subviews: Subviews, width: CGFloat) -> (size: CGSize, places: [CGPoint]) {
        var places: [CGPoint] = [], x: CGFloat = 0, y: CGFloat = 0, row: CGFloat = 0, widest: CGFloat = 0
        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x > 0, x + size.width > width { x = 0; y += row + spacing; row = 0 }
            places.append(CGPoint(x: x, y: y))
            x += size.width + spacing
            row = max(row, size.height)
            widest = max(widest, x - spacing)
        }
        return (CGSize(width: widest, height: y + row), places)
    }
}

struct LayoutTab: View {
    @State private var width: CGFloat = 0
    let words = "SwiftUI lays out its views in three steps the parent proposes a size the child picks one".split(separator: " ")

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            GeometryReader { proxy in
                HStack(spacing: 0) {
                    Color.red.frame(width: proxy.size.width * 0.25)
                    Color.green.frame(width: proxy.size.width * 0.5)
                    Color.blue
                }
                .overlay(Text("\(Int(proxy.size.width)) wide").foregroundStyle(.white))
            }
            .frame(height: 40)
            Text("Measured me")
                .background(GeometryReader { Color.clear.preference(key: WidthKey.self, value: $0.size.width) })
                .onPreferenceChange(WidthKey.self) { width = $0 }
            Text(width > 50 ? "It has a width" : "It has none")
            Flow {
                ForEach(Array(words.enumerated()), id: \.offset) { _, word in
                    Text(word).padding(.horizontal, 10).padding(.vertical, 5).background(.yellow.opacity(0.4), in: Capsule())
                }
            }
            Grid(alignment: .leading, horizontalSpacing: 20, verticalSpacing: 8) {
                GridRow { Text("Name").bold(); Text("Size").bold() }
                Divider()
                GridRow { Text("Small"); Text("10").gridColumnAlignment(.trailing) }
                GridRow { Text("Enormous"); Text("1000") }
            }
            HStack(alignment: .firstTextBaseline) {
                Text("Big").font(.largeTitle)
                Text("small").font(.footnote)
                Spacer(minLength: 0)
                Text("A longer text that needs more than one line to fit here").frame(width: 150).multilineTextAlignment(.trailing).lineLimit(2)
            }
            ViewThatFits {
                Text("This is far too long to fit on one single line of a phone, however wide")
                Text("This fits")
            }
            Spacer()
        }
        .padding()
    }
}
