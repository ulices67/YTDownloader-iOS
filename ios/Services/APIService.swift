import Foundation

enum APIError: LocalizedError {
    case invalidServerURL
    case invalidResponse
    case serverError(String)
    case downloadFailed

    var errorDescription: String? {
        switch self {
        case .invalidServerURL:
            return "La URL del servidor no es válida. Revísala en Ajustes."
        case .invalidResponse:
            return "Respuesta inválida del servidor."
        case .serverError(let message):
            return message
        case .downloadFailed:
            return "No se pudo completar la descarga."
        }
    }
}

final class APIService: NSObject {
    private var progressHandler: ((Double) -> Void)?
    private var completionHandler: ((Result<URL, Error>) -> Void)?
    private var expectedFilename: String = "download"

    func checkHealth(baseURL: String) async throws -> Bool {
        guard let url = URL(string: "\(baseURL.trimmingCharacters(in: .whitespacesAndNewlines))/health") else {
            throw APIError.invalidServerURL
        }
        let (_, response) = try await URLSession.shared.data(from: url)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            throw APIError.invalidResponse
        }
        return true
    }

    func fetchVideoInfo(baseURL: String, youtubeURL: String) async throws -> VideoInfo {
        guard var components = URLComponents(string: "\(baseURL.trimmingCharacters(in: .whitespacesAndNewlines))/api/info") else {
            throw APIError.invalidServerURL
        }
        components.queryItems = [URLQueryItem(name: "url", value: youtubeURL)]
        guard let url = components.url else { throw APIError.invalidServerURL }

        let (data, response) = try await URLSession.shared.data(from: url)
        guard let http = response as? HTTPURLResponse else { throw APIError.invalidResponse }

        if !(200...299).contains(http.statusCode) {
            if let errObj = try? JSONDecoder().decode([String: String].self, from: data),
               let detail = errObj["detail"] {
                throw APIError.serverError(detail)
            }
            throw APIError.serverError("Error del servidor (código \(http.statusCode))")
        }

        return try JSONDecoder().decode(VideoInfo.self, from: data)
    }

    func addToSpotifyPlaylist(
        baseURL: String,
        token: String,
        playlistID: String,
        sourceURL: String,
        title: String
    ) async throws -> String {
        guard let url = URL(string: "\(baseURL.trimmingCharacters(in: .whitespacesAndNewlines))/api/spotify/add-to-playlist") else {
            throw APIError.invalidServerURL
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        let body: [String: String] = [
            "token": token,
            "playlist_id": playlistID,
            "source_url": sourceURL,
            "title": title
        ]
        request.httpBody = try JSONEncoder().encode(body)

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw APIError.invalidResponse }

        if !(200...299).contains(http.statusCode) {
            if let errObj = try? JSONDecoder().decode([String: String].self, from: data),
               let detail = errObj["detail"] {
                throw APIError.serverError(detail)
            }
            throw APIError.serverError("Error al agregar a Spotify (código \(http.statusCode))")
        }

        if let resObj = try? JSONDecoder().decode([String: String].self, from: data),
           let track = resObj["track"] {
            return track
        }
        return title
    }

    func downloadMedia(
        baseURL: String,
        youtubeURL: String,
        format: MediaFormat,
        quality: MediaQuality,
        suggestedTitle: String,
        onProgress: @escaping (Double) -> Void
    ) async throws -> URL {
        guard var components = URLComponents(string: "\(baseURL.trimmingCharacters(in: .whitespacesAndNewlines))/api/download") else {
            throw APIError.invalidServerURL
        }
        components.queryItems = [
            URLQueryItem(name: "url", value: youtubeURL),
            URLQueryItem(name: "format", value: format.rawValue),
            URLQueryItem(name: "quality", value: quality.rawValue)
        ]
        guard let url = components.url else { throw APIError.invalidServerURL }

        let sanitizedTitle = suggestedTitle
            .replacingOccurrences(of: "/", with: "-")
            .replacingOccurrences(of: ":", with: "-")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        self.expectedFilename = "\(sanitizedTitle.isEmpty ? "video" : sanitizedTitle).\(format.rawValue)"

        return try await withCheckedThrowingContinuation { continuation in
            self.progressHandler = onProgress
            self.completionHandler = { result in
                continuation.resume(with: result)
            }

            let config = URLSessionConfiguration.default
            config.timeoutIntervalForRequest = 300
            config.timeoutIntervalForResource = 600
            let session = URLSession(configuration: config, delegate: self, delegateQueue: nil)
            let task = session.downloadTask(with: url)
            task.resume()
        }
    }
}

extension APIService: URLSessionDownloadDelegate {
    func urlSession(
        _ session: URLSession,
        downloadTask: URLSessionDownloadTask,
        didWriteData bytesWritten: Int64,
        totalBytesWritten: Int64,
        totalBytesExpectedToWrite: Int64
    ) {
        guard totalBytesExpectedToWrite > 0 else { return }
        let progress = Double(totalBytesWritten) / Double(totalBytesExpectedToWrite)
        DispatchQueue.main.async {
            self.progressHandler?(min(max(progress, 0), 1))
        }
    }

    func urlSession(
        _ session: URLSession,
        downloadTask: URLSessionDownloadTask,
        didFinishDownloadingTo location: URL
    ) {
        guard let http = downloadTask.response as? HTTPURLResponse,
              (200...299).contains(http.statusCode) else {
            completionHandler?(.failure(APIError.downloadFailed))
            return
        }

        do {
            let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            var destination = docs.appendingPathComponent(expectedFilename)

            // Evitar sobrescribir archivos con el mismo nombre
            if FileManager.default.fileExists(atPath: destination.path) {
                let base = destination.deletingPathExtension().lastPathComponent
                let ext = destination.pathExtension
                let timestamp = Int(Date().timeIntervalSince1970)
                destination = docs.appendingPathComponent("\(base)_\(timestamp).\(ext)")
            }

            try FileManager.default.moveItem(at: location, to: destination)
            completionHandler?(.success(destination))
        } catch {
            completionHandler?(.failure(error))
        }
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        if let error {
            completionHandler?(.failure(error))
        }
    }
}
