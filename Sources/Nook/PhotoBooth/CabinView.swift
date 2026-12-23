import SwiftUI

enum BoothTheme {
    static let plum = Color(red: 0.12, green: 0.05, blue: 0.11)
    static let plumPanel = Color(red: 0.20, green: 0.10, blue: 0.19)
    static let plumLine = Color(red: 0.32, green: 0.18, blue: 0.30)
    static let cream = Color(red: 0.98, green: 0.93, blue: 0.85)
    static let lilac = Color(red: 0.78, green: 0.67, blue: 0.85)
    static let curtainA = Color(red: 0.42, green: 0.13, blue: 0.33)
    static let curtainB = Color(red: 0.33, green: 0.09, blue: 0.26)
    static let wood = Color(red: 0.47, green: 0.29, blue: 0.18)
    static let woodDark = Color(red: 0.32, green: 0.19, blue: 0.12)
    static let woodLine = Color(red: 0.38, green: 0.23, blue: 0.14)

    static func rounded(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font {
        .system(size: size, weight: weight, design: .rounded)
    }
}

/// The two Nook eyes as a shape: a ring with the hole nudged up and to the right.
struct NookEyeShape: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        let d = min(rect.width, rect.height)
        let c = CGPoint(x: rect.midX, y: rect.midY)
        p.addEllipse(in: CGRect(x: c.x - d / 2, y: c.y - d / 2, width: d, height: d))
        let h = d * 0.6
        p.addEllipse(in: CGRect(x: c.x - h / 2 + d * 0.05, y: c.y - h / 2 - d * 0.05, width: h, height: h))
        return p
    }
}

struct NookLogo: View {
    var height: CGFloat
    var color: Color
    var body: some View {
        HStack(spacing: height * 0.07) {
            Text("N")
            eye
            eye
            Text("K")
        }
        .font(.system(size: height, weight: .black, design: .rounded))
        .foregroundColor(color)
    }
    private var eye: some View {
        ZStack {
            NookEyeShape().fill(color, style: FillStyle(eoFill: true))
            Circle().fill(color).frame(width: height * 0.15, height: height * 0.15)
                .offset(x: height * 0.13, y: -height * 0.07)
        }
        .frame(width: height * 0.74, height: height * 0.74)
        .offset(y: height * 0.03)
    }
}

/// Gentle snowfall for the booth screens.
struct BoothSnowfall: View {
    let snow: BoothSnow
    let start: Date
    var opacity: Double = 0.9
    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { timeline in
            Canvas { ctx, size in
                let t = timeline.date.timeIntervalSince(start)
                for (p, r) in snow.positions(at: t) {
                    let radius = r * size.width
                    ctx.fill(Path(ellipseIn: CGRect(x: p.x * size.width - radius, y: p.y * size.height - radius,
                                                    width: radius * 2, height: radius * 2)),
                             with: .color(.white.opacity(opacity)))
                }
            }
        }
        .allowsHitTesting(false)
    }
}

/// The first screen: a little snowy wooden cabin with a plum curtain. Click the curtain to step in.
struct CabinView: View {
    @ObservedObject var model: BoothModel
    @State private var open = false
    @State private var hover = false
    private let backSnow = BoothSnow(count: 120, maxRadius: 0.006)

    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(red: 0.10, green: 0.05, blue: 0.14), Color(red: 0.27, green: 0.14, blue: 0.27)],
                           startPoint: .top, endPoint: .bottom)
            BoothSnowfall(snow: backSnow, start: model.snowStart, opacity: 0.75)
            VStack {
                Spacer()
                Ellipse().fill(Color.white.opacity(0.95)).frame(height: 170).padding(.horizontal, -120).offset(y: 90)
            }
            cabin.offset(y: -10)
            VStack {
                Spacer()
                Text(open ? "Say cheese!" : "Click the curtain to step inside")
                    .font(BoothTheme.rounded(17, .semibold))
                    .foregroundColor(BoothTheme.plum)
                    .padding(.bottom, 26)
            }
        }
        .clipped()
    }

    private var cabin: some View {
        ZStack {
            // Walls
            RoundedRectangle(cornerRadius: 6)
                .fill(BoothTheme.wood)
                .overlay(planks.clipShape(RoundedRectangle(cornerRadius: 6)))
                .frame(width: 380, height: 360)
                .offset(y: 60)

            // Roof with a thick cap of snow and fairy lights
            RoofShape().fill(BoothTheme.woodDark).frame(width: 460, height: 130).offset(y: -170)
            RoofShape().fill(Color.white).frame(width: 470, height: 112).offset(y: -186)
            snowDrips.offset(y: -118)
            lights.offset(y: -112)

            // Sign
            VStack(spacing: 2) {
                NookLogo(height: 30, color: BoothTheme.curtainB)
                Text("PHOTO BOOTH").font(BoothTheme.rounded(12, .heavy)).kerning(3)
                    .foregroundColor(BoothTheme.curtainB.opacity(0.8))
            }
            .padding(.horizontal, 22).padding(.vertical, 10)
            .background(RoundedRectangle(cornerRadius: 10).fill(BoothTheme.cream))
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(BoothTheme.woodDark, lineWidth: 4))
            .offset(y: -78)

            door.offset(x: -60, y: 100)
            photoSlot.offset(x: 120, y: 92)
        }
    }

    private var planks: some View {
        VStack(spacing: 0) {
            ForEach(0..<12, id: \.self) { i in
                Rectangle().fill(i.isMultiple(of: 2) ? BoothTheme.wood : BoothTheme.woodLine.opacity(0.55))
                    .frame(height: 30)
                    .overlay(Rectangle().fill(Color.black.opacity(0.18)).frame(height: 2), alignment: .bottom)
            }
        }
    }

    private var snowDrips: some View {
        HStack(spacing: 26) {
            ForEach(0..<9, id: \.self) { i in
                Capsule().fill(Color.white).frame(width: 18, height: CGFloat([22, 34, 18, 28, 40, 20, 30, 24, 16][i]))
            }
        }
    }

    private var lights: some View {
        let colors: [Color] = [.yellow, .pink, BoothTheme.lilac, .orange, .mint, .yellow, .pink, BoothTheme.lilac, .orange, .mint, .yellow]
        return HStack(spacing: 28) {
            ForEach(0..<colors.count, id: \.self) { i in
                Circle().fill(colors[i]).frame(width: 11, height: 11)
                    .shadow(color: colors[i].opacity(0.9), radius: 6)
                    .offset(y: i.isMultiple(of: 2) ? 4 : 0)
            }
        }
    }

    private var door: some View {
        ZStack(alignment: .leading) {
            // Warm light inside
            RoundedRectangle(cornerRadius: 4)
                .fill(Color(red: 1.0, green: 0.82, blue: 0.55))
                .overlay(
                    VStack(spacing: 0) {
                        Spacer()
                        Circle().fill(BoothTheme.woodDark).frame(width: 56, height: 12)
                        Rectangle().fill(BoothTheme.woodDark).frame(width: 6, height: 44)
                    }.padding(.bottom, 8)
                )
            // Curtain
            HStack(spacing: 0) {
                ForEach(0..<9, id: \.self) { i in
                    Rectangle().fill(i.isMultiple(of: 2) ? BoothTheme.curtainA : BoothTheme.curtainB)
                }
            }
            .frame(width: open ? 30 : 170)
            .brightness(hover && !open ? 0.06 : 0)
            // Rod
            Rectangle().fill(BoothTheme.woodDark).frame(height: 8).frame(maxHeight: .infinity, alignment: .top)
        }
        .frame(width: 170, height: 230)
        .overlay(RoundedRectangle(cornerRadius: 4).stroke(BoothTheme.woodDark, lineWidth: 6))
        .contentShape(Rectangle())
        .onHover { hover = $0 }
        .onTapGesture { stepIn() }
        .help("Step inside")
    }

    private var photoSlot: some View {
        VStack(spacing: 0) {
            RoundedRectangle(cornerRadius: 3).fill(Color.black.opacity(0.6)).frame(width: 84, height: 10)
            VStack(spacing: 4) {
                ForEach(0..<4, id: \.self) { _ in Rectangle().fill(BoothTheme.lilac).frame(width: 54, height: 38) }
                NookLogo(height: 9, color: BoothTheme.curtainB).padding(.vertical, 2)
            }
            .padding(5)
            .background(BoothTheme.cream)
            .rotationEffect(.degrees(-4))
            .offset(y: -3)
        }
    }

    private func stepIn() {
        guard !open else { return }
        withAnimation(.easeInOut(duration: 0.7)) { open = true }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
            model.enterBooth()
            open = false
        }
    }
}

struct RoofShape: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: rect.minX, y: rect.maxY))
        p.addLine(to: CGPoint(x: rect.midX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        p.closeSubpath()
        return p
    }
}
