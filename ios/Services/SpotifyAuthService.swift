import AuthenticationServices
import Foundation
import UIKit

@MainActor
final class SpotifyAuthService: NSObject, ASWebAuthenticationPresentationContextProviding {
    static let clientID = "74ce8f0ebbeb4ecdb05530fe591770d6"
    static let redirectURI = "ytdownloader://callback"

    func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
        UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap { $0.windows }
            .first { $0.isKeyWindow } ?? ASPresentationAnchor()
    }

    func authorize() async throws -> String {
        var components = URLComponents(string: "https://accounts.spotify.com/authorize")!
        components.queryItems = [
            URLQueryItem(name: "client_id", value: Self.clientID),
            URLQueryItem(name: "response_type", value: "token"),
            URLQueryItem(name: "redirect_uri", value: Self.redirectURI),
            URLQueryItem(name: "scope", value: "playlist-modify-public playlist-modify-private"),
            URLQueryItem(name: "show_dialog", value: "true")
        ]

        guard let authURL = components.url else {
            throw URLError(.badURL)
        }

        return try await withCheckedThrowingContinuation { continuation in
            let session = ASWebAuthenticationSession(
                url: authURL,
                callbackURLScheme: "ytdownloader"
            ) { callbackURL, error in
                if let error {
                    continuation.resume(throwing: error)
                    return
                }

                guard let callbackURL,
                      let fragment = callbackURL.fragment else {
                    continuation.resume(throwing: APIError.serverError("No se recibió el token de Spotify."))
                    return
                }

                let params = fragment
                    .split(separator: "&")
                    .reduce(into: [String: String]()) { dict, pair in
                        let parts = pair.split(separator: "=", maxSplits: 1)
                        if parts.count == 2 {
                            dict[String(parts[0])] = String(parts[1]).removingPercentEncoding
                        }
                    }

                if let token = params["access_token"], !token.isEmpty {
                    continuation.resume(returning: token)
                } else {
                    continuation.resume(throwing: APIError.serverError("Spotify no devolvió un access_token."))
                }
            }

            session.presentationContextProvider = self
            session.prefersEphemeralWebBrowserSession = false
            session.start()
        }
    }
}
