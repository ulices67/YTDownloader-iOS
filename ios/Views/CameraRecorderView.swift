import AVFoundation
import SwiftUI

@MainActor
final class CameraRecorderModel: NSObject, ObservableObject {
    @Published var isRecording = false
    @Published var isUsingFrontCamera = false
    @Published var statusMessage: String?
    @Published var errorMessage: String?
    @Published var elapsedSeconds = 0

    let session = AVCaptureSession()
    private var movieOutput = AVCaptureMovieFileOutput()
    private var currentVideoInput: AVCaptureDeviceInput?
    private var timer: Timer?
    private var isConfigured = false

    func setupSession() {
        guard !isConfigured else { return }
        isConfigured = true

        session.beginConfiguration()
        session.sessionPreset = .high

        if let videoDevice = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back),
           let videoInput = try? AVCaptureDeviceInput(device: videoDevice),
           session.canAddInput(videoInput) {
            session.addInput(videoInput)
            currentVideoInput = videoInput
        }

        if let audioDevice = AVCaptureDevice.default(for: .audio),
           let audioInput = try? AVCaptureDeviceInput(device: audioDevice),
           session.canAddInput(audioInput) {
            session.addInput(audioInput)
        }

        if session.canAddOutput(movieOutput) {
            session.addOutput(movieOutput)
        }

        session.commitConfiguration()

        Task.detached { [session] in
            session.startRunning()
        }
    }

    func switchCamera() {
        guard !isRecording else { return }
        let newPosition: AVCaptureDevice.Position = isUsingFrontCamera ? .back : .front

        guard let newDevice = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: newPosition),
              let newInput = try? AVCaptureDeviceInput(device: newDevice) else {
            errorMessage = "No se pudo cambiar de cámara."
            return
        }

        session.beginConfiguration()
        if let currentVideoInput {
            session.removeInput(currentVideoInput)
        }
        if session.canAddInput(newInput) {
            session.addInput(newInput)
            currentVideoInput = newInput
            isUsingFrontCamera.toggle()
        } else if let currentVideoInput, session.canAddInput(currentVideoInput) {
            session.addInput(currentVideoInput)
        }
        session.commitConfiguration()
    }

    func toggleRecording() {
        if isRecording {
            movieOutput.stopRecording()
            timer?.invalidate()
            timer = nil
            isRecording = false
        } else {
            errorMessage = nil
            statusMessage = nil
            elapsedSeconds = 0

            let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            let filename = "Grabacion_\(Int(Date().timeIntervalSince1970)).mp4"
            let outputURL = docs.appendingPathComponent(filename)

            movieOutput.startRecording(to: outputURL, recordingDelegate: self)
            isRecording = true
            timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
                Task { @MainActor in
                    self?.elapsedSeconds += 1
                }
            }
        }
    }
}

extension CameraRecorderModel: AVCaptureFileOutputRecordingDelegate {
    nonisolated func fileOutput(
        _ output: AVCaptureFileOutput,
        didFinishRecordingTo outputFileURL: URL,
        from connections: [AVCaptureConnection],
        error: Error?
    ) {
        Task { @MainActor in
            if let error {
                self.errorMessage = "Error al guardar: \(error.localizedDescription)"
            } else {
                self.statusMessage = "Guardado en Biblioteca: \(outputFileURL.lastPathComponent)"
            }
        }
    }
}

struct CameraPreviewView: UIViewRepresentable {
    let session: AVCaptureSession

    func makeUIView(context: Context) -> PreviewUIView {
        let view = PreviewUIView()
        view.previewLayer.session = session
        view.previewLayer.videoGravity = .resizeAspectFill
        return view
    }

    func updateUIView(_ uiView: PreviewUIView, context: Context) {}

    final class PreviewUIView: UIView {
        override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
        var previewLayer: AVCaptureVideoPreviewLayer { layer as! AVCaptureVideoPreviewLayer }
    }
}

struct CameraRecorderView: View {
    @EnvironmentObject private var viewModel: DownloaderViewModel
    @StateObject private var recorder = CameraRecorderModel()

    var body: some View {
        NavigationStack {
            ZStack(alignment: .bottom) {
                CameraPreviewView(session: recorder.session)
                    .ignoresSafeArea(edges: .top)

                VStack(spacing: 12) {
                    if let status = recorder.statusMessage {
                        Text(status)
                            .font(.footnote.bold())
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(.ultraThinMaterial)
                            .clipShape(Capsule())
                    }

                    if let error = recorder.errorMessage {
                        Text(error)
                            .font(.footnote.bold())
                            .foregroundStyle(.red)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(.ultraThinMaterial)
                            .clipShape(Capsule())
                    }

                    if recorder.isRecording {
                        Text(String(format: "%02d:%02d", recorder.elapsedSeconds / 60, recorder.elapsedSeconds % 60))
                            .font(.headline.monospacedDigit())
                            .foregroundStyle(.white)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 6)
                            .background(Color.red)
                            .clipShape(Capsule())
                    }

                    HStack(spacing: 40) {
                        Button {
                            recorder.switchCamera()
                        } label: {
                            Image(systemName: "camera.rotate.fill")
                                .font(.title2)
                                .foregroundStyle(.white)
                                .padding(14)
                                .background(.ultraThinMaterial)
                                .clipShape(Circle())
                        }
                        .disabled(recorder.isRecording)

                        Button {
                            recorder.toggleRecording()
                            if !recorder.isRecording {
                                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                                    viewModel.loadDownloadedFiles()
                                }
                            }
                        } label: {
                            Circle()
                                .fill(recorder.isRecording ? Color.red : Color.white)
                                .frame(width: 68, height: 68)
                                .overlay(
                                    Circle()
                                        .stroke(Color.white, lineWidth: 4)
                                        .frame(width: 78, height: 78)
                                )
                        }
                    }
                    .padding(.bottom, 24)
                }
            }
            .navigationTitle("Grabar")
            .navigationBarTitleDisplayMode(.inline)
            .onAppear {
                recorder.setupSession()
            }
        }
    }
}
