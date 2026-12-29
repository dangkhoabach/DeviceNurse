import AVFoundation
import DeviceNurseCore
import os
import SwiftUI

/// What the camera of this Mac sees. No picture is kept: a few points of each are looked at, and forgotten.
struct CameraTest: View {
    private enum Step { case asking, denied, missing, running }
    @State private var step = Step.asking
    @State private var feed = CameraFeed()
    @State private var log = FrameLog()

    var body: some View {
        Group {
            switch step {
            case .asking: ProgressView()
            case .denied: NotAllowed(id: .camera, kind: .video)
            case .missing:
                Obstacle(symbol: "video.slash", title: words("No camera answers"), advice: words("The camera of this Mac was not found. With the lid closed that is normal. With the lid open it is a fault."), button: ("Look Again", { Task { await start() } }))
            case .running:
                VStack(spacing: 14) {
                    CameraPreview(session: feed.session).aspectRatio(16 / 9, contentMode: .fit).clipShape(RoundedRectangle(cornerRadius: 14))
                        .accessibilityLabel(Text("Camera"))
                    finding
                }
                .padding(20)
            }
        }
        .task {
            await start()
            guard step == .running else { return }
            await watch(every: .milliseconds(250), { [feed] in feed.log }) {
                log = $0
                HandsOn.shared.report(.camera, isReady: log.isFine)
            }
        }
        .onDisappear { feed.stop() }
    }

    @ViewBuilder
    private var finding: some View {
        if log.frames == 0 {
            Finding(text: words("Waiting for the first picture…"))
        } else if log.isFrozen {
            Finding(text: words("The picture stands still"), verdict: .worthALook)
        } else if log.isBlack {
            Finding(text: words("The picture is black. Is the lens covered?"), verdict: .worthALook)
        } else {
            Finding(text: words("The picture is bright and moves"), verdict: log.isFine ? .good : .untested)
        }
    }

    private func start() async {
        guard await Permission(kind: .video).ask() else { return step = .denied }
        // Somebody may have gone on while macOS was asking: the camera then stays off.
        guard HandsOn.shared.current == .camera else { return }
        step = await feed.start() ? .running : .missing
    }
}

/// Runs the camera on a queue of its own: starting it takes longer than a window may stand still.
final class CameraFeed: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate, @unchecked Sendable {
    let session = AVCaptureSession()
    private let queue = DispatchQueue(label: "com.dangkhoabach.devicenurse.camera")
    private let state = OSAllocatedUnfairLock(initialState: FrameLog())

    var log: FrameLog { state.withLock { $0 } }

    func start() async -> Bool {
        await withCheckedContinuation { done in
            queue.async { [self] in
                // Never a phone or a camera on a cable: only the one that belongs to this Mac.
                guard let camera = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .unspecified),
                      let input = try? AVCaptureDeviceInput(device: camera), session.inputs.isEmpty, session.canAddInput(input) else { return done.resume(returning: !session.inputs.isEmpty) }
                session.addInput(input)
                let output = AVCaptureVideoDataOutput()
                output.videoSettings = [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange]
                output.alwaysDiscardsLateVideoFrames = true
                output.setSampleBufferDelegate(self, queue: queue)
                if session.canAddOutput(output) { session.addOutput(output) }
                session.startRunning()
                done.resume(returning: true)
            }
        }
    }

    func stop() { queue.async { [self] in session.stopRunning() } }

    func captureOutput(_ output: AVCaptureOutput, didOutput buffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        guard let picture = CMSampleBufferGetImageBuffer(buffer) else { return }
        CVPixelBufferLockBaseAddress(picture, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(picture, .readOnly) }
        guard let base = CVPixelBufferGetBaseAddressOfPlane(picture, 0) else { return }
        let width = CVPixelBufferGetWidthOfPlane(picture, 0), height = CVPixelBufferGetHeightOfPlane(picture, 0), row = CVPixelBufferGetBytesPerRowOfPlane(picture, 0)
        var points: [UInt8] = []
        points.reserveCapacity(24 * 14)
        for y in 0..<14 { for x in 0..<24 { points.append(base.load(fromByteOffset: (y * 2 + 1) * height / 28 * row + (x * 2 + 1) * width / 48, as: UInt8.self)) } }
        let time = CMSampleBufferGetPresentationTimeStamp(buffer).seconds
        // This kind of picture calls 16 black.
        state.withLock { [points] in $0.add(points.map { $0 < 16 ? 0 : $0 - 16 }, at: time) }
    }
}

private struct CameraPreview: NSViewRepresentable {
    let session: AVCaptureSession

    func makeNSView(context: Context) -> NSView {
        let view = NSView(), layer = AVCaptureVideoPreviewLayer(session: session)
        layer.videoGravity = .resizeAspectFill
        layer.backgroundColor = NSColor.black.cgColor
        view.layer = layer
        view.wantsLayer = true
        return view
    }

    func updateNSView(_ view: NSView, context: Context) {}
}
