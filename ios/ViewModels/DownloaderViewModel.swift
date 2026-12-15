import Foundation
import SwiftUI
import UIKit

@MainActor
final class DownloaderViewModel: ObservableObject {
    @AppStorage("serverBaseURL") var serverBaseURL: String = "http://192.168.1.100:8000"
    @AppStorage("spotifyAutoAdd") var spotifyAutoAdd: Bool = false
    @AppStorage("spotifyPlaylistID") var spotifyPlaylistID: String = ""
    @AppStorage("spotifyAccessToken") var spotifyAccessToken: String = ""

    @Published var urlInput: String = ""
    @Published var selectedFormat: MediaFormat = .mp3 {
        didSet {
            selectedQuality = MediaQuality.options(for: selectedFormat).first ?? .a192
        }
    }
    @Published var selectedQuality: MediaQuality = .a320

    @Published var videoInfo: VideoInfo?
    @Published var isFetchingInfo: Bool = false
    @Published var isDownloading: Bool = false
    @Published var downloadProgress: Double = 0.0
    @Published var statusMessage: String?
    @Published var errorMessage: String?

    @Published var downloadedFiles: [DownloadedFile] = []

    private let api = APIService()

    var isSpotifyLink: Bool {
        let lower = urlInput.lowercased()
        return lower.contains("open.spotify.com") || lower.contains("spotify.link")
    }

    init() {
        loadDownloadedFiles()
    }

    func pasteFromClipboard() {
        if let text = UIPasteboard.general.string {
            urlInput = text.trimmingCharacters(in: .whitespacesAndNewlines)
        }
    }

    func fetchInfo() async {
        let trimmed = urlInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            errorMessage = "Pega un enlace de YouTube o Spotify primero."
            return
        }

        errorMessage = nil
        statusMessage = nil
        isFetchingInfo = true
        defer { isFetchingInfo = false }

        do {
            videoInfo = try await api.fetchVideoInfo(baseURL: serverBaseURL, youtubeURL: trimmed)
        } catch {
            videoInfo = nil
            errorMessage = error.localizedDescription
        }
    }

    func startDownload() async {
        let trimmed = urlInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            errorMessage = "Pega un enlace de YouTube o Spotify primero."
            return
        }

        errorMessage = nil
        statusMessage = "Preparando descarga en el servidor..."
        isDownloading = true
        downloadProgress = 0.0

        defer {
            isDownloading = false
        }

        do {
            let title = videoInfo?.title ?? "youtube_media"
            let savedURL = try await api.downloadMedia(
                baseURL: serverBaseURL,
                youtubeURL: trimmed,
                format: selectedFormat,
                quality: selectedQuality,
                suggestedTitle: title
            ) { [weak self] progress in
                Task { @MainActor in
                    self?.downloadProgress = progress
                    self?.statusMessage = "Descargando... \(Int(progress * 100))%"
                }
            }

            statusMessage = "Guardado: \(savedURL.lastPathComponent)"
            loadDownloadedFiles()

            if spotifyAutoAdd,
               !spotifyAccessToken.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
               !spotifyPlaylistID.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                do {
                    let addedTrack = try await api.addToSpotifyPlaylist(
                        baseURL: serverBaseURL,
                        token: spotifyAccessToken,
                        playlistID: spotifyPlaylistID,
                        sourceURL: trimmed,
                        title: title
                    )
                    statusMessage = "Guardado y agregado a Spotify: \(addedTrack)"
                } catch {
                    errorMessage = "Descargado, pero falló Spotify: \(error.localizedDescription)"
                }
            }
        } catch {
            statusMessage = nil
            errorMessage = error.localizedDescription
        }
    }

    func loadDownloadedFiles() {
        let fm = FileManager.default
        let docs = fm.urls(for: .documentDirectory, in: .userDomainMask)[0]

        guard let urls = try? fm.contentsOfDirectory(
            at: docs,
            includingPropertiesForKeys: [.fileSizeKey, .creationDateKey],
            options: [.skipsHiddenFiles]
        ) else {
            downloadedFiles = []
            return
        }

        let items: [DownloadedFile] = urls.compactMap { url in
            let ext = url.pathExtension.lowercased()
            guard let format = MediaFormat(rawValue: ext) else { return nil }
            let values = try? url.resourceValues(forKeys: [.fileSizeKey, .creationDateKey])
            let size = Int64(values?.fileSize ?? 0)
            let created = values?.creationDate ?? Date()
            return DownloadedFile(
                fileURL: url,
                name: url.deletingPathExtension().lastPathComponent,
                format: format,
                fileSizeBytes: size,
                createdAt: created
            )
        }

        downloadedFiles = items.sorted { $0.createdAt > $1.createdAt }
    }

    func deleteFile(_ file: DownloadedFile) {
        try? FileManager.default.removeItem(at: file.fileURL)
        loadDownloadedFiles()
    }

    func testConnection() async -> Bool {
        do {
            return try await api.checkHealth(baseURL: serverBaseURL)
        } catch {
            return false
        }
    }
}
