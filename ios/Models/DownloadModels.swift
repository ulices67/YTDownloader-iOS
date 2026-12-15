import Foundation

enum MediaFormat: String, CaseIterable, Identifiable, Codable {
    case mp3 = "mp3"
    case mp4 = "mp4"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .mp3: return "MP3 (Audio)"
        case .mp4: return "MP4 (Video)"
        }
    }

    var systemImage: String {
        switch self {
        case .mp3: return "music.note"
        case .mp4: return "film"
        }
    }
}

enum MediaQuality: String, CaseIterable, Identifiable, Codable {
    // Video qualities
    case q1080p = "1080"
    case q720p = "720"
    case q480p = "480"
    // Audio bitrates
    case a320 = "320"
    case a192 = "192"
    case a128 = "128"

    var id: String { rawValue }

    var label: String {
        switch self {
        case .q1080p: return "1080p (Full HD)"
        case .q720p: return "720p (HD)"
        case .q480p: return "480p (SD)"
        case .a320: return "320 kbps (Alta)"
        case .a192: return "192 kbps (Media)"
        case .a128: return "128 kbps (Ligera)"
        }
    }

    static func options(for format: MediaFormat) -> [MediaQuality] {
        switch format {
        case .mp4: return [.q1080p, .q720p, .q480p]
        case .mp3: return [.a320, .a192, .a128]
        }
    }
}

struct VideoInfo: Codable, Equatable {
    let title: String
    let uploader: String?
    let duration: Int?
    let thumbnail: String?

    var formattedDuration: String {
        guard let duration else { return "--:--" }
        let minutes = duration / 60
        let seconds = duration % 60
        return String(format: "%d:%02d", minutes, seconds)
    }
}

struct DownloadedFile: Identifiable, Hashable {
    let id = UUID()
    let fileURL: URL
    let name: String
    let format: MediaFormat
    let fileSizeBytes: Int64
    let createdAt: Date

    var formattedSize: String {
        ByteCountFormatter.string(fromByteCount: fileSizeBytes, countStyle: .file)
    }
}
