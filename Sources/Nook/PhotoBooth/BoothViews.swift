import SwiftUI

struct BoothRootView: View {
    @ObservedObject var model: BoothModel

    var body: some View {
        ZStack {
            BoothTheme.plum.ignoresSafeArea()
            switch model.stage {
            case .cabin: CabinView(model: model)
            case .layout: LayoutPickView(model: model)
            case .shooting: ShootView(model: model, camera: model.camera)
            case .picking: PickView(model: model)
            case .decorating: DecorateView(model: model)
            }
        }
        .frame(minWidth: 900, minHeight: 640)
        .preferredColorScheme(.dark)
    }
}

// MARK: - Shared bits

struct BoothButton: View {
    let title: String
    var symbol: String? = nil
    var primary = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 7) {
                if let symbol { Image(systemName: symbol) }
                Text(title)
            }
            .font(BoothTheme.rounded(15, primary ? .bold : .semibold))
            .padding(.horizontal, 18).padding(.vertical, 10)
            .foregroundColor(primary ? BoothTheme.plum : BoothTheme.cream)
            .background(RoundedRectangle(cornerRadius: 12).fill(primary ? BoothTheme.cream : Color.clear))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(BoothTheme.lilac.opacity(primary ? 0 : 0.55), lineWidth: 1.5))
            .contentShape(RoundedRectangle(cornerRadius: 12))
        }
        .buttonStyle(.plain)
    }
}

struct BoothHeader: View {
    let title: String
    var subtitle: String? = nil
    var back: (() -> Void)? = nil

    var body: some View {
        ZStack {
            VStack(spacing: 4) {
                Text(title).font(BoothTheme.rounded(26, .heavy)).foregroundColor(BoothTheme.cream)
                if let subtitle {
                    Text(subtitle).font(BoothTheme.rounded(14, .medium)).foregroundColor(BoothTheme.lilac)
                }
            }
            if let back {
                HStack {
                    Button(action: back) {
                        Label("Back", systemImage: "chevron.left")
                            .font(BoothTheme.rounded(14, .semibold))
                            .foregroundColor(BoothTheme.lilac)
                    }
                    .buttonStyle(.plain)
                    Spacer()
                }
            }
        }
        .padding(.horizontal, 24).padding(.top, 18)
    }
}

/// A small drawing of a layout: cream card with lilac photo slots.
struct LayoutThumb: View {
    let layout: BoothLayout
    var cellW: CGFloat = 46

    var body: some View {
        let cellH = cellW * 0.75
        VStack(spacing: 4) {
            ForEach(0..<layout.rows, id: \.self) { _ in
                HStack(spacing: 4) {
                    ForEach(0..<layout.columns, id: \.self) { _ in
                        Rectangle().fill(BoothTheme.lilac).frame(width: cellW, height: cellH)
                    }
                }
            }
            NookLogo(height: max(7, cellW * 0.18), color: BoothTheme.curtainB).padding(.top, 3)
        }
        .padding(6)
        .background(Color(red: 0.953, green: 0.914, blue: 0.855))
    }
}

// MARK: - 1. Layout

struct LayoutPickView: View {
    @ObservedObject var model: BoothModel

    var body: some View {
        VStack(spacing: 0) {
            BoothHeader(title: "Choose your layout",
                        subtitle: "You'll take a few extra shots, then pick your favourites.",
                        back: { model.reset() })
            Spacer(minLength: 16)
            HStack(alignment: .bottom, spacing: 18) {
                ForEach(BoothLayout.allCases) { l in
                    let on = model.layout == l
                    Button { model.chooseLayout(l) } label: {
                        VStack(spacing: 12) {
                            Spacer(minLength: 0)
                            LayoutThumb(layout: l, cellW: l == .single ? 92 : (l.columns == 2 ? 40 : 52))
                            Spacer(minLength: 0)
                            VStack(spacing: 3) {
                                Text(l.title).font(BoothTheme.rounded(15, .bold)).foregroundColor(BoothTheme.cream)
                                Text("\(l.shots) shots, keep \(l.count)").font(BoothTheme.rounded(12, .medium))
                                    .foregroundColor(BoothTheme.lilac)
                            }
                        }
                        .padding(14)
                        .frame(width: 150, height: 330)
                        .background(RoundedRectangle(cornerRadius: 16).fill(on ? BoothTheme.plumLine : BoothTheme.plumPanel))
                        .overlay(RoundedRectangle(cornerRadius: 16).stroke(on ? BoothTheme.cream : Color.clear, lineWidth: 2.5))
                        .contentShape(RoundedRectangle(cornerRadius: 16))
                    }
                    .buttonStyle(.plain)
                }
            }
            Spacer(minLength: 16)
            BoothButton(title: "Next: strike a pose", symbol: "camera.fill", primary: true) { model.beginShooting() }
                .padding(.bottom, 28)
        }
    }
}

// MARK: - 2. Camera

struct ShootView: View {
    @ObservedObject var model: BoothModel
    @ObservedObject var camera: BoothCamera

    var body: some View {
        VStack(spacing: 14) {
            BoothHeader(title: model.isShooting ? "Photo \(model.shotNumber) of \(model.batchSize)" : "Get ready",
                        subtitle: model.isShooting ? "Strike a pose!" : "Pick a filter, then press Start. Each photo has a 3-second countdown.",
                        back: model.isShooting ? nil : {
                            if model.shots.isEmpty { model.backToLayouts() } else { model.camera.stop(); model.backToPicking() }
                        })
            cameraArea
                .frame(maxWidth: 760)
                .padding(.horizontal, 24)
            filterRow.opacity(model.isShooting ? 0.4 : 1).disabled(model.isShooting)
            HStack(spacing: 16) {
                Toggle(isOn: $model.snowOn) {
                    Label("Snow on the photos", systemImage: "snowflake").font(BoothTheme.rounded(14, .semibold))
                }
                .toggleStyle(.switch)
                .foregroundColor(BoothTheme.cream)
                .disabled(model.isShooting)
                Spacer()
                if !model.isShooting {
                    BoothButton(title: model.nextBatch == 1 ? "Start · 1 more photo" : "Start · \(model.nextBatch) photos",
                                symbol: "camera.fill", primary: true) { model.startCountdown() }
                        .opacity(camera.state == .running ? 1 : 0.45)
                }
            }
            .frame(maxWidth: 760)
            .padding(.horizontal, 24)
            .padding(.bottom, 20)
        }
    }

    @ViewBuilder private var cameraArea: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 14).fill(Color.black)
            switch camera.state {
            case .running:
                if let frame = camera.preview {
                    Image(decorative: frame, scale: 1).resizable().aspectRatio(4.0 / 3.0, contentMode: .fit)
                } else {
                    ProgressView().controlSize(.large)
                }
                if model.snowOn { BoothSnowfall(snow: model.snow, start: model.snowStart) }
            case .asking:
                message("Waiting for the camera", "Click OK in the box macOS shows to let Nook use the camera. Your photos never leave your Mac.")
            case .denied:
                VStack(spacing: 14) {
                    message("Nook can't use the camera yet",
                            "Turn on Nook under System Settings → Privacy & Security → Camera, then come back.")
                    BoothButton(title: "Open Camera Settings", symbol: "gearshape") {
                        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Camera") {
                            NSWorkspace.shared.open(url)
                        }
                    }
                    BoothButton(title: "Try again", symbol: "arrow.clockwise") { camera.start() }
                }
            case .noCamera:
                message("No camera found", "Connect a camera to your Mac, then try again.")
            case .idle:
                ProgressView().controlSize(.large)
            }
            if let c = model.countdown {
                Text("\(c)")
                    .font(.system(size: 150, weight: .black, design: .rounded))
                    .foregroundColor(.white)
                    .shadow(color: .black.opacity(0.45), radius: 12)
                    .id(c)
                    .transition(.scale.combined(with: .opacity))
            }
            Rectangle().fill(Color.white).opacity(model.flash ? 0.95 : 0).allowsHitTesting(false)
        }
        .aspectRatio(4.0 / 3.0, contentMode: .fit)
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .animation(.easeOut(duration: 0.25), value: model.countdown)
    }

    private func message(_ title: String, _ text: String) -> some View {
        VStack(spacing: 8) {
            Image(systemName: "camera.fill").font(.system(size: 34)).foregroundColor(BoothTheme.lilac)
            Text(title).font(BoothTheme.rounded(20, .bold)).foregroundColor(BoothTheme.cream)
            Text(text).font(BoothTheme.rounded(14)).foregroundColor(BoothTheme.lilac)
                .multilineTextAlignment(.center).frame(maxWidth: 420)
        }
    }

    private var filterRow: some View {
        FilterChips(selected: $model.filter)
    }
}

struct FilterChips: View {
    @Binding var selected: BoothFilter
    var body: some View {
        HStack(spacing: 8) {
            ForEach(BoothFilter.allCases) { f in
                let on = selected == f
                Button { selected = f } label: {
                    Text(f.title)
                        .font(BoothTheme.rounded(13, .semibold))
                        .padding(.horizontal, 12).padding(.vertical, 7)
                        .foregroundColor(on ? BoothTheme.plum : BoothTheme.cream)
                        .background(Capsule().fill(on ? BoothTheme.cream : BoothTheme.plumPanel))
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
            }
        }
    }
}

// MARK: - 3. Pick

struct PickView: View {
    @ObservedObject var model: BoothModel
    @State private var hovered: UUID?

    var body: some View {
        let need = model.layout.count
        VStack(spacing: 12) {
            BoothHeader(title: "Pick your favourite \(need == 1 ? "photo" : "\(need)")",
                        subtitle: "Click photos in the order you want them on the strip. \(model.picked.count) of \(need) picked.",
                        back: { model.reset(to: .layout) })
            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 190), spacing: 14)], spacing: 14) {
                    ForEach(model.shots) { shot in thumb(shot) }
                }
                .padding(24)
            }
            HStack(spacing: 12) {
                BoothButton(title: "Retake all", symbol: "arrow.counterclockwise") { model.retakeAll() }
                BoothButton(title: "Take one more", symbol: "camera") { model.takeOneMore() }
                Spacer()
                if model.picked.count != need {
                    Text(model.picked.count < need ? "Pick \(need - model.picked.count) more" : "")
                        .font(BoothTheme.rounded(14, .medium)).foregroundColor(BoothTheme.lilac)
                }
                BoothButton(title: "Next: decorate", symbol: "sparkles", primary: true) {
                    if model.picked.count == need { model.goDecorate() }
                }
                .opacity(model.picked.count == need ? 1 : 0.45)
            }
            .padding(.horizontal, 24).padding(.bottom, 20)
        }
    }

    private func thumb(_ shot: BoothShot) -> some View {
        let order = model.picked.firstIndex(of: shot.id)
        return ZStack(alignment: .topLeading) {
            Image(decorative: model.filtered(shot), scale: 1)
                .resizable().aspectRatio(4.0 / 3.0, contentMode: .fit)
                .clipShape(RoundedRectangle(cornerRadius: 10))
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(order != nil ? BoothTheme.cream : Color.clear, lineWidth: 4))
                .opacity(order == nil ? 0.6 : 1)
            if let order {
                Text("\(order + 1)")
                    .font(BoothTheme.rounded(16, .heavy)).foregroundColor(BoothTheme.plum)
                    .frame(width: 30, height: 30).background(Circle().fill(BoothTheme.cream))
                    .padding(8)
            }
            if hovered == shot.id {
                HStack {
                    Spacer()
                    Button { model.removeShot(shot.id) } label: {
                        Image(systemName: "trash.fill").font(.system(size: 13))
                            .foregroundColor(.white).frame(width: 30, height: 30)
                            .background(Circle().fill(Color.black.opacity(0.55)))
                    }
                    .buttonStyle(.plain).help("Delete this photo")
                }
                .padding(8)
            }
        }
        .contentShape(Rectangle())
        .onTapGesture { model.togglePick(shot.id) }
        .onHover { hovered = $0 ? shot.id : (hovered == shot.id ? nil : hovered) }
    }
}

// MARK: - 4. Decorate and download

struct DecorateView: View {
    @ObservedObject var model: BoothModel

    var body: some View {
        HStack(spacing: 0) {
            VStack(spacing: 0) {
                BoothHeader(title: "Make it yours", back: { model.backToPicking() })
                StripCanvas(model: model).padding(24)
            }
            ScrollView { sidePanel.padding(20) }
                .frame(width: 320)
                .background(BoothTheme.plumPanel)
        }
    }

    private var sidePanel: some View {
        VStack(alignment: .leading, spacing: 20) {
            section("Frame") {
                LazyVGrid(columns: Array(repeating: GridItem(.fixed(30), spacing: 10), count: 8), alignment: .leading, spacing: 10) {
                    ForEach(FrameColor.all) { fc in
                        Button { model.frameColor = fc } label: {
                            Circle().fill(fc.color).frame(width: 26, height: 26)
                                .overlay(Circle().stroke(model.frameColor == fc ? BoothTheme.cream : Color.white.opacity(0.2),
                                                         lineWidth: model.frameColor == fc ? 3 : 1).padding(-3))
                        }
                        .buttonStyle(.plain).help(fc.name)
                    }
                }
                Toggle("Show the date", isOn: $model.showDate).toggleStyle(.switch)
                    .font(BoothTheme.rounded(13, .medium)).foregroundColor(BoothTheme.cream)
            }
            section("Filter") {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 120), spacing: 8)], alignment: .leading, spacing: 8) {
                    ForEach(BoothFilter.allCases) { f in
                        let on = model.filter == f
                        Button { model.filter = f } label: {
                            Text(f.title).font(BoothTheme.rounded(13, .semibold))
                                .frame(maxWidth: .infinity).padding(.vertical, 7)
                                .foregroundColor(on ? BoothTheme.plum : BoothTheme.cream)
                                .background(Capsule().fill(on ? BoothTheme.cream : BoothTheme.plumLine))
                                .contentShape(Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            section("Stickers") {
                LazyVGrid(columns: Array(repeating: GridItem(.fixed(38), spacing: 6), count: 6), alignment: .leading, spacing: 6) {
                    ForEach(BoothModel.stickerChoices, id: \.self) { e in
                        Button { model.addSticker(e) } label: {
                            Text(e).font(.system(size: 24)).frame(width: 38, height: 38)
                                .background(RoundedRectangle(cornerRadius: 8).fill(BoothTheme.plumLine))
                        }
                        .buttonStyle(.plain)
                    }
                }
                if model.selectedSticker != nil {
                    HStack(spacing: 8) {
                        smallButton("Smaller", "minus.magnifyingglass") { model.resizeSelected(by: 0.8) }
                        smallButton("Bigger", "plus.magnifyingglass") { model.resizeSelected(by: 1.25) }
                        smallButton("Remove", "trash") { model.removeSelected() }
                    }
                } else {
                    hint("Click a sticker to add it, then drag it where you like.")
                }
            }
            section("Draw") {
                Toggle("Pen", isOn: $model.penOn).toggleStyle(.switch)
                    .font(BoothTheme.rounded(13, .medium)).foregroundColor(BoothTheme.cream)
                HStack(spacing: 10) {
                    ForEach(0..<BoothModel.penColors.count, id: \.self) { i in
                        Button { model.penColor = i; model.penOn = true } label: {
                            Circle().fill(Color(cgColor: BoothModel.penColors[i])).frame(width: 24, height: 24)
                                .overlay(Circle().stroke(model.penColor == i ? BoothTheme.cream : Color.white.opacity(0.25),
                                                         lineWidth: model.penColor == i ? 3 : 1).padding(-3))
                        }
                        .buttonStyle(.plain)
                    }
                }
                HStack(spacing: 8) {
                    smallButton("Undo", "arrow.uturn.backward") { model.undoStroke() }
                    smallButton("Clear", "xmark") { model.strokes.removeAll() }
                }
            }
            VStack(alignment: .leading, spacing: 10) {
                BoothButton(title: "Download photo", symbol: "arrow.down.circle.fill", primary: true) { model.savePhoto() }
                BoothButton(title: "Download moving GIF", symbol: "photo.stack") { model.saveGIF() }
                if let msg = model.savedMessage {
                    Text(msg).font(BoothTheme.rounded(12, .medium)).foregroundColor(BoothTheme.lilac)
                        .fixedSize(horizontal: false, vertical: true)
                    if model.lastSaved != nil {
                        Button("Show in Finder") { model.showInFinder() }
                            .buttonStyle(.link)
                    }
                }
                Divider().background(BoothTheme.plumLine).padding(.vertical, 4)
                BoothButton(title: "Take new photos", symbol: "camera") { model.reset(to: .layout) }
            }
        }
    }

    private func section<Content: View>(_ title: String, @ViewBuilder _ content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title.uppercased()).font(BoothTheme.rounded(11, .heavy)).kerning(1.5).foregroundColor(BoothTheme.lilac)
            content()
        }
    }

    private func hint(_ text: String) -> some View {
        Text(text).font(BoothTheme.rounded(12)).foregroundColor(BoothTheme.lilac.opacity(0.9))
    }

    private func smallButton(_ title: String, _ symbol: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: symbol).font(BoothTheme.rounded(12, .semibold))
                .padding(.horizontal, 10).padding(.vertical, 6)
                .foregroundColor(BoothTheme.cream)
                .background(Capsule().fill(BoothTheme.plumLine))
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
    }
}

/// The strip with stickers you can drag and a pen you can draw with.
struct StripCanvas: View {
    @ObservedObject var model: BoothModel
    @State private var drawing = false

    var body: some View {
        GeometryReader { geo in
            if let image = model.stripImage {
                let full = CGSize(width: image.width, height: image.height)
                let scale = min(geo.size.width / full.width, geo.size.height / full.height)
                let shown = CGSize(width: full.width * scale, height: full.height * scale)
                ZStack(alignment: .topLeading) {
                    Image(decorative: image, scale: 1).resizable()
                        .frame(width: shown.width, height: shown.height)
                        .onTapGesture { model.selectedSticker = nil }
                    Canvas { ctx, _ in
                        for s in model.strokes {
                            guard let first = s.points.first else { continue }
                            var p = Path()
                            p.move(to: CGPoint(x: first.x * scale, y: first.y * scale))
                            if s.points.count == 1 { p.addLine(to: CGPoint(x: first.x * scale + 0.1, y: first.y * scale)) }
                            for pt in s.points.dropFirst() { p.addLine(to: CGPoint(x: pt.x * scale, y: pt.y * scale)) }
                            ctx.stroke(p, with: .color(Color(cgColor: s.color)),
                                       style: StrokeStyle(lineWidth: s.width * scale, lineCap: .round, lineJoin: .round))
                        }
                    }
                    .frame(width: shown.width, height: shown.height)
                    .allowsHitTesting(false)
                    ForEach(model.stickers) { s in
                        Text(s.emoji)
                            .font(.system(size: s.size * scale))
                            .rotationEffect(.degrees(s.rotation))
                            .padding(4)
                            .overlay(
                                RoundedRectangle(cornerRadius: 6)
                                    .stroke(style: StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
                                    .foregroundColor(model.selectedSticker == s.id ? BoothTheme.lilac : .clear)
                            )
                            .position(x: s.x * scale, y: s.y * scale)
                            .gesture(
                                DragGesture(minimumDistance: 0, coordinateSpace: .named("strip"))
                                    .onChanged { v in
                                        guard !model.penOn else { return }
                                        model.selectedSticker = s.id
                                        model.moveSticker(s.id, to: CGPoint(x: v.location.x / scale, y: v.location.y / scale))
                                    }
                            )
                            .allowsHitTesting(!model.penOn)
                    }
                    if model.penOn {
                        Color.clear
                            .contentShape(Rectangle())
                            .frame(width: shown.width, height: shown.height)
                            .gesture(
                                DragGesture(minimumDistance: 0, coordinateSpace: .named("strip"))
                                    .onChanged { v in
                                        let p = CGPoint(x: v.location.x / scale, y: v.location.y / scale)
                                        if drawing { model.extendStroke(to: p) } else { drawing = true; model.beginStroke(at: p) }
                                    }
                                    .onEnded { _ in drawing = false }
                            )
                            .onHover { inside in if inside { NSCursor.crosshair.push() } else { NSCursor.pop() } }
                    }
                }
                .frame(width: shown.width, height: shown.height)
                .coordinateSpace(name: "strip")
                .clipped()
                .shadow(color: .black.opacity(0.4), radius: 14, y: 6)
                .position(x: geo.size.width / 2, y: geo.size.height / 2)
            }
        }
    }
}
