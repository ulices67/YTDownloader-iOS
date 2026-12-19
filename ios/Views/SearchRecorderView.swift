import AVFoundation
import Photos
import SwiftUI
import UIKit

@MainActor
final class SearchRecorderModel: NSObject, ObservableObject, AVCaptureFileOutputRecordingDelegate {
    @Published var isRecording = false
    @Published var isUsingFrontCamera = false
    @Published var statusMessage: String?
    @Published var errorMessage: String?
    @Published var elapsedSeconds = 0
    @Published var capturedImage: UIImage?

    let session = AVCaptureSession()
    private var movieOutput = AVCaptureMovieFileOutput()
    private var photoOutput: AVCapturePhotoOutput?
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

        if let videoDeviceFront = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .front),
           let videoInputFront = try? AVCaptureDeviceInput(device: videoDeviceFront),
           session.canAddInput(videoInputFront) {
            session.addInput(videoInputFront)
            currentVideoInput = videoInputFront
        }

        if let audioDevice = AVCaptureDevice.default(for: .audio),
           let audioInput = try? AVCaptureDeviceInput(device: audioDevice),
           session.canAddInput(audioInput) {
            session.addInput(audioInput)
        }

        if session.canAddOutput(movieOutput) {
            session.addOutput(movieOutput)
        }

        // Add photo output if not nil
        photoOutput = AVCapturePhotoOutput()
        if let photoOutput = photoOutput, session.canAddOutput(photoOutput) {
            session.addOutput(photoOutput)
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

    func capturePhoto() {
        guard let photoOutput = photoOutput else { return }
        let settings = AVCapturePhotoSettings()
        photoOutput.capturePhoto(with: settings, delegate: self)
    }

    // MARK: - AVCaptureFileOutputRecordingDelegate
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

// Extension to conform photo capture delegate
extension SearchRecorderModel: AVCapturePhotoCaptureDelegate {
    nonisolated func photoOutput(
        _ output: AVCapturePhotoOutput,
        didFinishProcessingPhoto photo: AVCapturePhoto,
        error: Error?
    ) {
        let photoData = photo.fileDataRepresentation()
        Task { @MainActor in
            if let error {
                self.errorMessage = "Error al capturar foto: \(error.localizedDescription)"
            } else if let data = photoData, let image = UIImage(data: data) {
                self.capturedImage = image
                // Save to photo library
                UIImageWriteToSavedPhotosAlbum(image, nil, nil, nil)
            }
        }
    }
}

struct LibraryItem: Identifiable {
    let id = UUID()
    let url: URL
    let filename: String
}

struct RecorderLibraryView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var recordedFiles: [LibraryItem] = []
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            List {
                if let errorMessage {
                    Text(errorMessage)
                        .foregroundStyle(.red)
                }
                if recordedFiles.isEmpty {
                    Text("No hay grabaciones aún.")
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(recordedFiles) { item in
                        VStack(alignment: .leading) {
                            Text(item.filename)
                                .font(.subheadline)
                            Button("Reproducir") {
                                // placeholder: open player
                            }
                            .foregroundStyle(.blue)
                        }
                    }
                }
            }
            .navigationTitle("Librería de grabaciones")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cerrar") { dismiss() }
                }
            }
            .onAppear { loadRecordings() }
        }
    }

    private func loadRecordings() {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        do {
            let contents = try FileManager.default.contentsOfDirectory(at: docs, includingPropertiesForKeys: nil, options: .skipsHiddenFiles)
            let mp4URLs = contents.filter { $0.pathExtension == "mp4" }
            recordedFiles = mp4URLs.map { LibraryItem(url: $0, filename: $0.lastPathComponent) }
        } catch {
            errorMessage = "No se pudieron cargar las grabaciones: \(error.localizedDescription)"
        }
    }
}

struct SearchRecorderView: View {
    @EnvironmentObject private var viewModel: DownloaderViewModel
    @Environment(\.dismiss) private var dismiss
    @StateObject private var recorder = SearchRecorderModel()
    @State private var showingLibrary = false
    @State private var showingPhoto = false

    var body: some View {
        NavigationStack {
            ZStack(alignment: .bottom) {
                Color.black
                    .ignoresSafeArea(.all)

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

                    // Additional action bar
                    HStack(spacing: 30) {
                        Button("Ver biblioteca") {
                            showingLibrary = true
                        }
                        .font(.subheadline)
                        .foregroundStyle(.primary)

                        Button("Tomar foto") {
                            recorder.capturePhoto()
                            showingPhoto = true
                        }
                        .font(.subheadline)
                        .foregroundStyle(.primary)

                        Button("Menú principal") {
                            dismiss()
                        }
                        .font(.subheadline)
                        .foregroundStyle(.primary)
                    }
                }
            }
            .navigationTitle("Grabar")
            .navigationBarTitleDisplayMode(.inline)
            .onAppear {
                recorder.setupSession()
            }
            .sheet(isPresented: $showingLibrary) {
                RecorderLibraryView()
            }
            .sheet(isPresented: $showingPhoto) {
                if let img = recorder.capturedImage {
                    Image(uiImage: img)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(.black)
                        .ignoresSafeArea()
                        .onTapGesture { showingPhoto = false }
                }
            }
        }
    }
}