import AVFoundation
import AppKit
import CoreImage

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
        let filter = currentFilter
        lock.unlock()

        let shown = filter.apply(raw)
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
