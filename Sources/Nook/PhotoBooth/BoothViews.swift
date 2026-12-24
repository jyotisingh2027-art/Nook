import SwiftUI

/// The window: the 3D booth, with the machine's screen drawn exactly on top of its real screen.
struct BoothRootView: View {
    @ObservedObject var model: BoothModel
    /// Developer previews use a still picture of the booth.
    var still: CGImage? = nil

    var body: some View {
        GeometryReader { geo in
            let rect = BoothWorld.screenRect(in: geo.size)
            ZStack(alignment: .topLeading) {
                Color.black
                if model.stage == .album {
                    AlbumView(album: model.album) { model.closeAlbum() }
                } else {
                    if let still { Image(decorative: still, scale: 1).resizable() }
                    else {
                        BoothWorldView(world: model.world)
                            .onAppear { model.world.setAspect(geo.size.width / geo.size.height) }
                            .onChange(of: geo.size) { model.world.setAspect($0.width / $0.height) }
                    }
                    screen
                        .frame(width: rect.width, height: rect.height)
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                        .position(x: rect.midX, y: rect.midY)
                    if model.stage == .outside {
                        Color.clear.contentShape(Rectangle()).onTapGesture { model.skipWalk() }
                        pill("Click to skip").position(x: geo.size.width / 2, y: geo.size.height - 34).allowsHitTesting(false)
                    }
                    if model.stage == .printing { pill("Printing your photos…").position(x: geo.size.width / 2, y: geo.size.height - 40) }
                    if model.stage == .done {
                        KeepView(model: model).frame(width: geo.size.width * 0.42).position(x: geo.size.width * 0.715, y: geo.size.height * 0.5)
                    }
                }
            }
        }
        .frame(minWidth: 1000, minHeight: 680)
        .preferredColorScheme(.light)
    }

    @ViewBuilder private var screen: some View {
        switch model.stage {
        case .home: HomeView(model: model)
        case .layout: LayoutPickView(model: model)
        case .shooting: ShootView(model: model, camera: model.camera)
        case .picking: PickView(model: model)
        case .decorating: DecorateView(model: model)
        default: EmptyView()
        }
    }
    private func pill(_ s: String) -> some View {
        Text(s).font(BoothTheme.rounded(14, .bold)).foregroundColor(.white).padding(.horizontal, 16).padding(.vertical, 8).background(Capsule().fill(Color.black.opacity(0.45)))
    }
}

/// A page of the machine's touch screen.
struct BoothScreen<Content: View>: View {
    let title: String
    var subtitle: String? = nil
    var back: (() -> Void)? = nil
    @ViewBuilder let content: () -> Content

    var body: some View {
        VStack(spacing: 10) {
            ZStack {
                VStack(spacing: 2) {
                    Text(title).font(BoothTheme.rounded(23, .heavy)).foregroundColor(BoothTheme.ink)
                    if let subtitle { Text(subtitle).font(BoothTheme.rounded(13, .medium)).foregroundColor(BoothTheme.ink.opacity(0.7)) }
                }
                if let back { HStack { BoothButton(title: "Back", symbol: "chevron.left", small: true, action: back); Spacer() } }
            }
            content().frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .padding(16)
        .background(LinearGradient(colors: [BoothTheme.blush, BoothTheme.blushDeep], startPoint: .top, endPoint: .bottom))
    }
}

// MARK: - Home

struct HomeView: View {
    @ObservedObject var model: BoothModel
    var body: some View {
        BoothScreen(title: "Hello, lovely! What shall we make?") {
            HStack(spacing: 18) {
                card("Take photos", "Pose for the camera", "camera") { model.start(uploading: false) }
                card("Use my photos", "Pick photos from your Mac", "hearts") { model.start(uploading: true) }
                card("My album", model.album.book.pages.isEmpty ? "Your photo book" : "\(model.album.book.pages.count) page\(model.album.book.pages.count == 1 ? "" : "s") so far", "bear") { model.openAlbum() }
            }.padding(.horizontal, 26).padding(.vertical, 20)
        }
    }
    private func card(_ title: String, _ sub: String, _ art: String, _ go: @escaping () -> Void) -> some View { HomeCard(title: title, sub: sub, art: art, go: go) }
}
private struct HomeCard: View {
    let title, sub, art: String
    let go: () -> Void
    @State private var hover = false
    var body: some View {
        Button(action: go) {
            VStack(spacing: 8) {
                Image(decorative: DecorArt.sticker(art), scale: 1).resizable().scaledToFit().frame(maxHeight: 230).rotationEffect(.degrees(hover ? -5 : 0))
                Text(title).font(BoothTheme.rounded(21, .heavy)).foregroundColor(BoothTheme.ink)
                Text(sub).font(BoothTheme.rounded(13, .medium)).foregroundColor(BoothTheme.ink.opacity(0.7))
            }
            .padding(16).frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(RoundedRectangle(cornerRadius: 24).fill(Color.white))
            .overlay(RoundedRectangle(cornerRadius: 24).stroke(BoothTheme.pink.opacity(hover ? 1 : 0.35), lineWidth: 3))
            .scaleEffect(hover ? 1.02 : 1).contentShape(Rectangle())
        }
        .buttonStyle(.plain).onHover { hover = $0 }.animation(.easeOut(duration: 0.15), value: hover)
    }
}

// MARK: - Layout

struct LayoutThumb: View {
    let layout: BoothLayout
    let cell: CGFloat
    var body: some View {
        VStack(spacing: 4) {
            ForEach(0..<layout.rows, id: \.self) { _ in
                HStack(spacing: 4) { ForEach(0..<layout.columns, id: \.self) { _ in Rectangle().fill(BoothTheme.blushDeep).frame(width: cell, height: cell * 0.75).overlay(Image(systemName: "heart.fill").font(.system(size: cell * 0.22)).foregroundColor(.white)) } }
            }
            Spacer().frame(height: cell * 0.14)
        }
        .padding(6).background(BoothTheme.cream).shadow(color: .black.opacity(0.2), radius: 4, y: 2)
    }
}

struct LayoutPickView: View {
    @ObservedObject var model: BoothModel
    var body: some View {
        BoothScreen(title: "Choose your layout",
                    subtitle: model.uploading ? "Then pick the photos you like from your Mac." : "You'll take a few extra shots, then keep your favourites.",
                    back: { model.goHome() }) {
            VStack(spacing: 14) {
                HStack(spacing: 12) {
                    ForEach(BoothLayout.allCases) { l in
                        let on = model.layout == l
                        Button { model.layout = l } label: {
                            VStack(spacing: 8) {
                                Spacer(minLength: 0)
                                LayoutThumb(layout: l, cell: l == .single ? 118 : (l.columns == 2 ? 58 : 74))
                                Spacer(minLength: 0)
                                Text(l.title).font(BoothTheme.rounded(15, .bold)).foregroundColor(BoothTheme.ink)
                            }
                            .padding(12).frame(maxWidth: .infinity, maxHeight: .infinity)
                            .background(RoundedRectangle(cornerRadius: 18).fill(Color.white.opacity(on ? 1 : 0.6)))
                            .overlay(RoundedRectangle(cornerRadius: 18).stroke(on ? BoothTheme.pink : .clear, lineWidth: 3.5)).contentShape(Rectangle())
                        }.buttonStyle(.plain)
                    }
                }
                if let m = model.message { Text(m).font(BoothTheme.rounded(13, .medium)).foregroundColor(BoothTheme.ink) }
                BoothButton(title: model.uploading ? "Choose my photos" : "Next: strike a pose", symbol: model.uploading ? "photo.on.rectangle" : "camera.fill", primary: true) { model.confirmLayout() }
            }
        }
    }
}

// MARK: - Backdrops

struct BackdropGrid: View {
    let selected: String?
    var columns = 2
    let pick: (String?) -> Void
    @State private var group = Backdrop.Group.party

    /// One long page with a heading for each category; the little pictures on top jump to one.
    var body: some View {
        ScrollViewReader { page in
            VStack(spacing: 8) {
                HStack(spacing: 2) {
                    ForEach(Backdrop.Group.allCases) { g in
                        Button { group = g; withAnimation(.easeInOut(duration: 0.3)) { page.scrollTo(g.id, anchor: .top) } } label: {
                            Text(g.emoji).font(.system(size: 15)).frame(maxWidth: .infinity).padding(.vertical, 5)
                                .background(Capsule().fill(group == g ? BoothTheme.pink.opacity(0.45) : .clear)).contentShape(Capsule())
                        }.buttonStyle(.plain).help(g.title).accessibilityLabel(g.title)
                    }
                }.padding(3).background(Capsule().fill(Color.white.opacity(0.85)))
                ScrollView {
                    VStack(alignment: .leading, spacing: 8) {
                        grid { tile(nil, "My own room", selected == nil) }
                        ForEach(Backdrop.Group.allCases) { g in
                            Text("\(g.emoji)  \(g.title)").font(BoothTheme.rounded(14, .heavy)).foregroundColor(BoothTheme.ink)
                                .padding(.top, 8).id(g.id)
                            grid { ForEach(Backdrop.all.filter { $0.group == g }) { b in tile(b, b.title, selected == b.id).id(b.id) } }
                        }
                    }.padding(3)
                }
            }
            .onAppear {
                guard let b = Backdrop.find(selected) else { return }
                group = b.group
                DispatchQueue.main.async { page.scrollTo(b.group.id, anchor: .top) }
            }
        }
    }
    private func grid<V: View>(@ViewBuilder _ tiles: () -> V) -> some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: columns), spacing: 8, content: tiles)
    }
    private func tile(_ b: Backdrop?, _ title: String, _ on: Bool) -> some View {
        Button { pick(b?.id) } label: {
            VStack(spacing: 3) {
                ZStack {
                    if let b { if let i = b.thumbnail { Image(decorative: i, scale: 1).resizable() } } else { Color.white; Image(systemName: "house").font(.system(size: 22)).foregroundColor(BoothTheme.pink) }
                }
                .aspectRatio(4.0 / 3.0, contentMode: .fit).clipShape(RoundedRectangle(cornerRadius: 9))
                .overlay(RoundedRectangle(cornerRadius: 9).stroke(on ? BoothTheme.pink : .white, lineWidth: 3))
                Text(title).font(BoothTheme.rounded(11, .bold)).foregroundColor(BoothTheme.ink).lineLimit(1)
            }.contentShape(Rectangle())
        }.buttonStyle(.plain)
    }
}

// MARK: - Camera

struct ShootView: View {
    @ObservedObject var model: BoothModel
    @ObservedObject var camera: BoothCamera

    var body: some View {
        BoothScreen(title: model.isShooting ? "Photo \(model.shotNumber) of \(model.batchSize) · look up here!" : "Pick a backdrop and get ready",
                    back: model.isShooting ? nil : { model.backFromCamera() }) {
            HStack(alignment: .top, spacing: 14) {
                VStack(spacing: 10) {
                    picture
                    HStack(spacing: 6) {
                        ForEach(BoothFilter.allCases) { f in
                            Button { model.filter = f } label: {
                                Text(f.title).font(BoothTheme.rounded(12, .bold)).lineLimit(1).padding(.horizontal, 10).padding(.vertical, 6)
                                    .foregroundColor(model.filter == f ? .white : BoothTheme.ink).background(Capsule().fill(model.filter == f ? BoothTheme.pink : Color.white)).contentShape(Capsule())
                            }.buttonStyle(.plain)
                        }
                    }.disabled(model.isShooting).opacity(model.isShooting ? 0.4 : 1)
                }.frame(maxWidth: .infinity)
                VStack(spacing: 10) {
                    BackdropGrid(selected: model.backdropID) { model.backdropID = $0 }
                    Toggle(isOn: $model.snowOn) { Text("Falling snow").font(BoothTheme.rounded(13, .bold)).foregroundColor(BoothTheme.ink) }.toggleStyle(.switch).tint(BoothTheme.pink)
                    BoothButton(title: model.nextBatch == 1 ? "Take 1 photo" : "Start · \(model.nextBatch) photos", symbol: "camera.fill", primary: true) { model.startCountdown() }
                        .opacity(camera.state == .running ? 1 : 0.45)
                }
                .frame(width: 262).disabled(model.isShooting).opacity(model.isShooting ? 0.4 : 1)
            }
        }
    }

    private var picture: some View {
        ZStack {
            Color(red: 0.2, green: 0.08, blue: 0.15)
            switch camera.state {
            case .running:
                if let f = camera.preview { Image(decorative: f, scale: 1).resizable() } else { ProgressView().controlSize(.large) }
                if model.snowOn { BoothSnowfall(snow: model.snow, start: Cutout.clock) }
            case .asking: say("Waiting for the camera", "Click OK in the box macOS shows to let Nook use the camera. Your photos never leave your Mac.")
            case .denied:
                VStack(spacing: 12) {
                    say("Nook can't use the camera yet", "Turn on Nook under System Settings → Privacy & Security → Camera, then come back.")
                    HStack {
                        BoothButton(title: "Open Camera Settings", symbol: "gearshape", small: true) { if let u = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Camera") { NSWorkspace.shared.open(u) } }
                        BoothButton(title: "Try again", symbol: "arrow.clockwise", small: true) { camera.start() }
                    }
                }
            case .noCamera: say("No camera found", "Connect a camera to your Mac, or go back and use your own photos.")
            case .idle: ProgressView().controlSize(.large)
            }
            if let c = model.countdown {
                Text("\(c)").font(.system(size: 150, weight: .black, design: .rounded)).foregroundColor(.white).shadow(color: .black.opacity(0.5), radius: 12).id(c).transition(.scale.combined(with: .opacity))
            }
            Color.white.opacity(model.flash ? 0.95 : 0).allowsHitTesting(false)
        }
        .aspectRatio(4.0 / 3.0, contentMode: .fit)
        .clipShape(RoundedRectangle(cornerRadius: 14)).overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.white, lineWidth: 4))
        .animation(.easeOut(duration: 0.25), value: model.countdown)
    }
    private func say(_ t: String, _ s: String) -> some View {
        VStack(spacing: 8) {
            Text(t).font(BoothTheme.rounded(19, .bold))
            Text(s).font(BoothTheme.rounded(13)).multilineTextAlignment(.center).frame(maxWidth: 360)
        }.foregroundColor(.white).padding(10)
    }
}

// MARK: - Pick

struct PickView: View {
    @ObservedObject var model: BoothModel
    @State private var hovered: UUID?

    var body: some View {
        BoothScreen(title: model.layout.count == 1 ? "Pick your favourite" : "Pick your favourite \(model.layout.count)",
                    subtitle: "Click them in the order you want. \(model.picked.count) of \(model.layout.count) picked." + (model.picked.count < model.layout.count && !model.picked.isEmpty ? " Empty spots repeat your photos." : ""),
                    back: { model.changeLayout() }) {
            VStack(spacing: 10) {
                ScrollView {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 4), spacing: 12) { ForEach(model.shots) { thumb($0) } }.padding(5)
                }
                if let m = model.message { Text(m).font(BoothTheme.rounded(12, .medium)).foregroundColor(BoothTheme.ink) }
                HStack(spacing: 10) {
                    if !model.uploading { BoothButton(title: "Retake all", symbol: "arrow.counterclockwise") { model.retakeAll() } }
                    BoothButton(title: "Take one more", symbol: "camera") { model.takeOneMore() }
                    BoothButton(title: "Add from my Mac", symbol: "photo.badge.plus") { model.choosePhotos() }
                    Spacer()
                    if model.busy { ProgressView().controlSize(.small) }
                    BoothButton(title: "Next: decorate", symbol: "sparkles", primary: true) { model.goDecorate() }.opacity(model.picked.isEmpty ? 0.45 : 1)
                }
            }
        }
    }

    private func thumb(_ shot: BoothShot) -> some View {
        let order = model.picked.firstIndex(of: shot.id)
        return ZStack(alignment: .topLeading) {
            Image(decorative: model.filtered(shot), scale: 1).resizable().aspectRatio(4.0 / 3.0, contentMode: .fit)
                .clipShape(RoundedRectangle(cornerRadius: 10))
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(order != nil ? BoothTheme.pink : .white, lineWidth: 4)).opacity(order == nil ? 0.65 : 1)
            if let order { Text("\(order + 1)").font(BoothTheme.rounded(15, .heavy)).foregroundColor(.white).frame(width: 28, height: 28).background(Circle().fill(BoothTheme.pink)).padding(7) }
            if hovered == shot.id {
                HStack { Spacer(); Button { model.removeShot(shot.id) } label: { Image(systemName: "trash.fill").font(.system(size: 12)).foregroundColor(.white).frame(width: 28, height: 28).background(Circle().fill(Color.black.opacity(0.55))) }.buttonStyle(.plain).help("Delete this photo") }.padding(7)
            }
        }
        .contentShape(Rectangle())
        .onTapGesture { model.togglePick(shot.id) }
        .onHover { hovered = $0 ? shot.id : (hovered == shot.id ? nil : hovered) }
    }
}

// MARK: - Decorate

struct DecorateView: View {
    @ObservedObject var model: BoothModel
    @State var tab = 0

    var body: some View {
        BoothScreen(title: "Make it yours", back: { model.backToPicking() }) {
            HStack(spacing: 16) {
                GeometryReader { geo in
                    if let image = model.stripImage {
                        let size = model.board.size, s = min(geo.size.width / size.width, geo.size.height / size.height)
                        DecorCanvas(board: model.board, base: image, scale: s)
                            .shadow(color: .black.opacity(0.3), radius: 9, y: 4)
                            .position(x: geo.size.width / 2, y: geo.size.height / 2)
                    }
                }
                VStack(spacing: 10) {
                    BoothTabs(titles: ["Frame", "Backdrop", "Filter", "Decorate"], selected: tab) { tab = $0 }
                    Group {
                        switch tab {
                        case 0: ScrollView { frame }
                        case 1: BackdropGrid(selected: model.shots.first?.backdrop, columns: 3) { model.setBackdrop($0) }
                        case 2: ScrollView { filters }
                        default: ScrollView { DecorTools(board: model.board).padding(.trailing, 4) }
                        }
                    }.frame(maxHeight: .infinity)
                    if let m = model.message { Text(m).font(BoothTheme.rounded(11, .medium)).foregroundColor(BoothTheme.ink).fixedSize(horizontal: false, vertical: true) }
                    BoothButton(title: model.busy ? "One moment…" : "Print", symbol: "printer.fill", primary: true) { model.printStrip() }.opacity(model.busy ? 0.5 : 1)
                }.frame(width: 340)
            }
        }
    }

    private var frame: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 11) {
                ForEach(FrameColor.all) { fc in
                    Button { model.frameColor = fc } label: {
                        Circle().fill(fc.color).frame(width: 27, height: 27).overlay(Circle().stroke(model.frameColor == fc ? BoothTheme.pink : BoothTheme.ink.opacity(0.2), lineWidth: model.frameColor == fc ? 3 : 1).padding(-2)).contentShape(Circle())
                    }.buttonStyle(.plain).help(fc.name)
                }
            }.padding(4)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 4), spacing: 8) {
                ForEach(FrameStyle.allCases) { s in
                    Button { model.frameStyle = s } label: {
                        VStack(spacing: 3) {
                            Image(decorative: sample(s), scale: 1).resizable().scaledToFit().frame(height: 62).overlay(Rectangle().stroke(model.frameStyle == s ? BoothTheme.pink : .clear, lineWidth: 3))
                            Text(s.title).font(BoothTheme.rounded(11, .bold)).foregroundColor(BoothTheme.ink).lineLimit(1)
                        }.contentShape(Rectangle())
                    }.buttonStyle(.plain)
                }
            }
            Toggle(isOn: $model.showDate) { Text("Show the date").font(BoothTheme.rounded(13, .bold)).foregroundColor(BoothTheme.ink) }.toggleStyle(.switch).tint(BoothTheme.pink)
        }
    }
    private func sample(_ s: FrameStyle) -> CGImage {
        let sp = StripRenderer.spec(for: .square4), size = StripRenderer.size(for: sp)
        return Paint.image(size.width, size.height, scale: 0.16) { c in
            c.box(CGRect(origin: .zero, size: size), model.frameColor.cgColor); s.pattern(c, size, model.frameColor)
            for i in 0..<4 { c.box(StripRenderer.cellRect(i, sp), Paint.hex(0xF7A9C0), radius: s.corner) }
            s.trim(c, size, sp, model.frameColor)
        }
    }

    private var filters: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 2), spacing: 10) {
            ForEach(BoothFilter.allCases) { f in
                Button { model.filter = f } label: {
                    Text(f.title).font(BoothTheme.rounded(14, .bold)).frame(maxWidth: .infinity, minHeight: 46)
                        .foregroundColor(model.filter == f ? .white : BoothTheme.ink).background(RoundedRectangle(cornerRadius: 13).fill(model.filter == f ? BoothTheme.pink : Color.white)).contentShape(Rectangle())
                }.buttonStyle(.plain)
            }
        }
    }
}

// MARK: - Keep it: download, or add to the album

struct KeepView: View {
    @ObservedObject var model: BoothModel
    var body: some View {
        VStack(spacing: 12) {
            Text("Ta-da! It's gorgeous.").font(BoothTheme.rounded(23, .heavy)).foregroundColor(BoothTheme.ink)
            HStack(spacing: 12) {
                big("Download", "Save it on your Mac", "arrow.down.circle.fill") { model.downloadPhoto() }
                big("Add to album", "A new page in your book", "book.fill") { model.addToAlbum() }
            }
            BoothButton(title: "Download as a moving GIF", symbol: "sparkles.tv", small: true) { if !model.busy { model.downloadGIF() } }
            if let m = model.message { Text(m).font(BoothTheme.rounded(13, .medium)).foregroundColor(BoothTheme.ink).multilineTextAlignment(.center) }
            if model.lastSaved != nil { Button("Show in Finder") { model.showInFinder() }.buttonStyle(.link) }
            Divider()
            HStack {
                BoothButton(title: "Change it", symbol: "chevron.left", small: true) { model.backToDecorating() }
                BoothButton(title: "Start again", symbol: "arrow.counterclockwise", small: true) { model.goHome() }
            }
        }
        .padding(20)
        .background(RoundedRectangle(cornerRadius: 24).fill(BoothTheme.blush).shadow(color: .black.opacity(0.35), radius: 16, y: 8))
    }
    private func big(_ t: String, _ s: String, _ icon: String, _ go: @escaping () -> Void) -> some View {
        Button(action: go) {
            VStack(spacing: 6) {
                Image(systemName: icon).font(.system(size: 34))
                Text(t).font(BoothTheme.rounded(17, .heavy))
                Text(s).font(BoothTheme.rounded(11.5, .medium)).opacity(0.9)
            }
            .foregroundColor(.white).padding(14).frame(maxWidth: .infinity, minHeight: 122)
            .background(RoundedRectangle(cornerRadius: 18).fill(BoothTheme.pink)).contentShape(Rectangle())
        }.buttonStyle(.plain)
    }
}
