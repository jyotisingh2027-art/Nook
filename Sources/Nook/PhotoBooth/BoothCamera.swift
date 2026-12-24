import AVFoundation
import AppKit
import CoreImage
import Vision

/// The Mac's camera for the Photo Booth. It only runs while you're on the camera screen,
/// and every frame stays on your Mac.
final class BoothCamera: NSObject, ObservableObject, AVCaptureVideoDataOutputSampleBufferDelegate {
    enum State: Equatable { case idle, asking, denied, noCamera, running }

    @Published private(set) var state: State = .idle
    /// The latest picture for the live view (cropped, mirrored and filtered).
    @Published private(set) var preview: CGImage?

    private let session = AVCaptureSession()
    private let queue = DispatchQueue(label: "app.nook.booth.camera")
    private let context = CIContext(options: [.cacheIntermediates: false])
    private let lock = NSLock()
    private var configured = false
    private var latest: CIImage?
    private var currentFilter: BoothFilter = .natural

    var filter: BoothFilter {
        get { lock.lock(); defer { lock.unlock() }; return currentFilter }
        set { lock.lock(); currentFilter = newValue; lock.unlock() }
    }
    private var currentBackdrop: Backdrop?
    /// The wall shown behind you.
    var backdrop: Backdrop? {
        get { lock.lock(); defer { lock.unlock() }; return currentBackdrop }
        set { lock.lock(); currentBackdrop = newValue; lock.unlock() }
    }
    private let cutout: VNGeneratePersonSegmentationRequest = {
        let r = VNGeneratePersonSegmentationRequest()
        r.qualityLevel = .balanced
        r.outputPixelFormat = kCVPixelFormatType_OneComponent8
        return r
    }()

    func start() {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            run()
        case .notDetermined:
            state = .asking
            AVCaptureDevice.requestAccess(for: .video) { granted in
                DispatchQueue.main.async {
                    if granted { self.run() } else { self.state = .denied }
                }
            }
        default:
            state = .denied
        }
    }

    private func run() {
        if !configured {
            guard let device = AVCaptureDevice.default(for: .video),
                  let input = try? AVCaptureDeviceInput(device: device) else {
                state = .noCamera
                return
            }
            session.beginConfiguration()
            if session.canSetSessionPreset(.hd1280x720) {
                session.sessionPreset = .hd1280x720
            } else {
                session.sessionPreset = .high
            }
            if session.canAddInput(input) { session.addInput(input) }
            let output = AVCaptureVideoDataOutput()
            output.videoSettings = [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA]
            output.alwaysDiscardsLateVideoFrames = true
            output.setSampleBufferDelegate(self, queue: queue)
            if session.canAddOutput(output) { session.addOutput(output) }
            session.commitConfiguration()
            configured = true
        }
        state = .running
        queue.async {
            if !self.session.isRunning { self.session.startRunning() }
        }
    }

    /// Turns the camera off (its green light goes out).
    func stop() {
        queue.async {
            if self.session.isRunning { self.session.stopRunning() }
        }
        lock.lock(); latest = nil; lock.unlock()
        preview = nil
        if state == .running || state == .asking { state = .idle }
    }

    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer,
                       from connection: AVCaptureConnection) {
        guard let buffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        let raw = BoothCamera.prepare(CIImage(cvPixelBuffer: buffer))
        lock.lock()
        latest = raw
        let filter = currentFilter, wall = currentBackdrop
        lock.unlock()

        var scene = raw
        if let wall, let mask = Cutout.mask(of: raw, with: cutout) {
            scene = Cutout.blend(raw, mask, wall.frame(at: Date().timeIntervalSince(Cutout.clock), width: 720))
        }
        let shown = filter.apply(scene)
        let scale = min(1, 720 / max(1, raw.extent.width))
        let small = shown.transformed(by: CGAffineTransform(scaleX: scale, y: scale))
        guard let image = context.createCGImage(small, from: small.extent) else { return }
        DispatchQueue.main.async { self.preview = image }
    }

    /// The photo exactly as the camera sees it now (no filter), for keeping.
    func snapshot() -> CGImage? {
        lock.lock()
        let raw = latest
        lock.unlock()
        guard let raw else { return nil }
        return context.createCGImage(raw, from: raw.extent)
    }

    /// Crops the camera picture to 4:3 and mirrors it, like looking in a mirror.
    static func prepare(_ image: CIImage) -> CIImage {
        var img = image.transformed(by: CGAffineTransform(translationX: -image.extent.minX, y: -image.extent.minY))
        let w = img.extent.width, h = img.extent.height
        let aspect: CGFloat = 4.0 / 3.0
        var crop = CGRect(x: 0, y: 0, width: w, height: h)
        if w / h > aspect {
            crop.size.width = (h * aspect).rounded()
            crop.origin.x = ((w - crop.width) / 2).rounded()
        } else {
            crop.size.height = (w / aspect).rounded()
            crop.origin.y = ((h - crop.height) / 2).rounded()
        }
        img = img.cropped(to: crop)
            .transformed(by: CGAffineTransform(translationX: -crop.minX, y: -crop.minY))
        let mirror = CGAffineTransform(scaleX: -1, y: 1).concatenating(CGAffineTransform(translationX: crop.width, y: 0))
        return img.transformed(by: mirror)
    }
}

/// Finds the people in a picture and puts a backdrop behind them. All done on the Mac by macOS itself.
enum Cutout {
    /// Backdrops move to this clock, so the photo matches what you saw on the screen.
    static let clock = Date()

    static func mask(of image: CIImage, with request: VNGeneratePersonSegmentationRequest) -> CIImage? {
        guard (try? VNImageRequestHandler(ciImage: image, options: [:]).perform([request])) != nil,
              let buffer = request.results?.first?.pixelBuffer else { return nil }
        let m = CIImage(cvPixelBuffer: buffer)
        return m.transformed(by: CGAffineTransform(scaleX: image.extent.width / m.extent.width, y: image.extent.height / m.extent.height))
    }

    /// The careful version, for the finished photo. Returns nil when there's nobody in the picture.
    static func fineMask(of image: CGImage) -> CIImage? {
        let r = VNGeneratePersonSegmentationRequest()
        r.qualityLevel = .accurate
        r.outputPixelFormat = kCVPixelFormatType_OneComponent8
        guard let m = mask(of: CIImage(cgImage: image), with: r) else { return nil }
        var px = [UInt8](repeating: 0, count: 4)
        let average = m.applyingFilter("CIAreaAverage", parameters: [kCIInputExtentKey: CIVector(cgRect: m.extent)])
        CIContext(options: [.workingColorSpace: NSNull()]).render(average, toBitmap: &px, rowBytes: 4, bounds: CGRect(x: 0, y: 0, width: 1, height: 1), format: .RGBA8, colorSpace: nil)
        return px[0] >= 3 ? m : nil
    }

    static func blend(_ person: CIImage, _ mask: CIImage, _ wall: CGImage) -> CIImage {
        let e = person.extent
        let back = CIImage(cgImage: wall).transformed(by: CGAffineTransform(scaleX: e.width / CGFloat(wall.width), y: e.height / CGFloat(wall.height)))
        return person.applyingFilter("CIBlendWithMask", parameters: [kCIInputBackgroundImageKey: back, kCIInputMaskImageKey: mask]).cropped(to: e)
    }

    /// Opens a photo from the Mac, turned the right way up and cropped to the booth's shape around any faces.
    static func open(_ url: URL) -> CGImage? {
        guard let src = CGImageSourceCreateWithURL(url as CFURL, nil),
              let img = CGImageSourceCreateThumbnailAtIndex(src, 0, [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceCreateThumbnailWithTransform: true,
                                                                     kCGImageSourceThumbnailMaxPixelSize: 2000] as CFDictionary) else { return nil }
        let w = CGFloat(img.width), h = CGFloat(img.height), a: CGFloat = 4.0 / 3.0
        let faces = VNDetectFaceRectanglesRequest()
        try? VNImageRequestHandler(cgImage: img, options: [:]).perform([faces])
        var focus = CGPoint(x: 0.5, y: w / h > a ? 0.5 : 0.4)       // from the top-left
        if let boxes = faces.results?.map(\.boundingBox), let f = boxes.first {
            let all = boxes.dropFirst().reduce(f) { $0.union($1) }
            focus = CGPoint(x: all.midX, y: 1 - all.midY + 0.05)
        }
        let size = w / h > a ? CGSize(width: h * a, height: h) : CGSize(width: w, height: w / a)
        let crop = CGRect(x: min(max(focus.x * w - size.width / 2, 0), w - size.width), y: min(max(focus.y * h - size.height / 2, 0), h - size.height), width: size.width, height: size.height).integral
        guard let part = img.cropping(to: crop) else { return nil }
        let out = min(1280, crop.width)
        return Paint.image(out, (out / a).rounded()) { $0.box(CGRect(x: 0, y: 0, width: out, height: out), Paint.hex(0xFFFFFF)); $0.picture(part, in: CGRect(x: 0, y: 0, width: out, height: (out / a).rounded())) }
    }
}
