import SwiftUI

enum BoothTheme {
    static let ink = Color(red: 0.29, green: 0.08, blue: 0.16)
    static let pink = Color(red: 0.91, green: 0.33, blue: 0.53)
    static let blush = Color(red: 1.0, green: 0.89, blue: 0.93)
    static let blushDeep = Color(red: 0.99, green: 0.80, blue: 0.87)
    static let cream = Color(red: 0.98, green: 0.93, blue: 0.85)
    static let plum = Color(red: 0.12, green: 0.05, blue: 0.11)
    static func rounded(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font { .system(size: size, weight: weight, design: .rounded) }
}

struct BoothButton: View {
    let title: String
    var symbol: String? = nil
    var primary = false
    var small = false
    let action: () -> Void
    @State private var hover = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if let symbol { Image(systemName: symbol) }
                Text(title).lineLimit(1)
            }
            .font(BoothTheme.rounded(small ? 12.5 : 15, .bold))
            .padding(.horizontal, small ? 12 : 20).padding(.vertical, small ? 6 : 10)
            .foregroundColor(primary ? .white : BoothTheme.ink)
            .background(Capsule().fill(primary ? BoothTheme.pink : Color.white))
            .overlay(Capsule().stroke(primary ? Color.white.opacity(0.7) : BoothTheme.pink.opacity(0.45), lineWidth: 1.5))
            .scaleEffect(hover ? 1.04 : 1)
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .onHover { hover = $0 }
        .animation(.easeOut(duration: 0.12), value: hover)
    }
}

struct BoothTabs: View {
    let titles: [String]
    let selected: Int
    let pick: (Int) -> Void
    var body: some View {
        HStack(spacing: 3) {
            ForEach(0..<titles.count, id: \.self) { i in
                Button { pick(i) } label: {
                    Text(titles[i]).font(BoothTheme.rounded(12.5, .bold)).lineLimit(1).minimumScaleFactor(0.8)
                        .frame(maxWidth: .infinity).padding(.vertical, 6)
                        .foregroundColor(selected == i ? .white : BoothTheme.ink)
                        .background(Capsule().fill(selected == i ? BoothTheme.pink : Color.clear)).contentShape(Capsule())
                }.buttonStyle(.plain)
            }
        }
        .padding(3).background(Capsule().fill(Color.white.opacity(0.85)))
    }
}

/// Gentle snowfall over the live camera.
struct BoothSnowfall: View {
    let snow: BoothSnow
    let start: Date
    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { timeline in
            Canvas { ctx, size in
                for (p, r) in snow.positions(at: timeline.date.timeIntervalSince(start)) {
                    let radius = r * size.width
                    ctx.fill(Path(ellipseIn: CGRect(x: p.x * size.width - radius, y: p.y * size.height - radius, width: radius * 2, height: radius * 2)), with: .color(.white.opacity(0.92)))
                }
            }
        }
        .allowsHitTesting(false)
    }
}
