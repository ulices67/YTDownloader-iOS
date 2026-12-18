import AVKit
import SwiftUI

struct LibraryView: View {
    @EnvironmentObject private var viewModel: DownloaderViewModel
    @State private var selectedFile: DownloadedFile?

    var body: some View {
        NavigationStack {
            Group {
                if viewModel.downloadedFiles.isEmpty {
                    ContentUnavailableView(
                        "Sin descargas",
                        systemImage: "tray",
                        description: Text("Los archivos MP3 y MP4 que descargues aparecerán aquí y en la app Archivos.")
                    )
                } else {
                    List {
                        ForEach(viewModel.downloadedFiles) { file in
                            HStack(spacing: 12) {
                                Image(systemName: file.format.systemImage)
                                    .font(.title2)
                                    .foregroundStyle(.red)
                                    .frame(width: 36, height: 36)
                                    .background(Color.red.opacity(0.12))
                                    .clipShape(RoundedRectangle(cornerRadius: 8))

                                VStack(alignment: .leading, spacing: 4) {
                                    Text(file.name)
                                        .font(.headline)
                                        .lineLimit(1)
                                    Text("\(file.format.rawValue.uppercased()) • \(file.formattedSize)")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }

                                Spacer()

                                ShareLink(item: file.fileURL) {
                                    Image(systemName: "square.and.arrow.up")
                                        .font(.body)
                                }
                                .buttonStyle(.borderless)
                            }
                            .contentShape(Rectangle())
                            .onTapGesture {
                                selectedFile = file
                            }
                        }
                        .onDelete { offsets in
                            for index in offsets {
                                viewModel.deleteFile(viewModel.downloadedFiles[index])
                            }
                        }
                    }
                }
            }
            .navigationTitle("Biblioteca")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        viewModel.loadDownloadedFiles()
                    } label: {
                        Image(systemName: "arrow.clockwise")
                    }
                }
            }
            .sheet(item: $selectedFile) { file in
                MediaPlayerSheet(file: file)
            }
        }
    }
}

struct MediaPlayerSheet: View {
    let file: DownloadedFile
    @State private var player: AVPlayer?

    var body: some View {
        NavigationStack {
            VStack {
                if let player {
                    VideoPlayer(player: player)
                        .ignoresSafeArea(edges: .bottom)
                } else {
                    ProgressView()
                }
            }
            .navigationTitle(file.name)
            .navigationBarTitleDisplayMode(.inline)
            .onAppear {
                try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .default)
                try? AVAudioSession.sharedInstance().setActive(true)
                let avPlayer = AVPlayer(url: file.fileURL)
                avPlayer.audiovisualBackgroundPlaybackPolicy = .continuesIfPossible
                self.player = avPlayer
                avPlayer.play()
            }
            .onDisappear {
                player?.pause()
            }
        }
    }
}
