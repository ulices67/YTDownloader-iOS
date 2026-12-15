import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var viewModel: DownloaderViewModel
    @State private var connectionStatus: String?
    @State private var isTesting = false
    @State private var spotifyAuthStatus: String?
    private let spotifyAuth = SpotifyAuthService()

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("http://192.168.1.100:8000", text: $viewModel.serverBaseURL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .keyboardType(.URL)

                    Button {
                        Task {
                            isTesting = true
                            let ok = await viewModel.testConnection()
                            connectionStatus = ok ? "Conectado correctamente" : "No se pudo conectar al servidor"
                            isTesting = false
                        }
                    } label: {
                        HStack {
                            Text("Probar conexión")
                            Spacer()
                            if isTesting {
                                ProgressView()
                            }
                        }
                    }

                    if let connectionStatus {
                        Text(connectionStatus)
                            .font(.footnote)
                            .foregroundStyle(connectionStatus.contains("correctamente") ? .green : .red)
                    }
                } header: {
                    Text("Servidor Backend (yt-dlp)")
                } footer: {
                    Text("Usa la IP local de tu PC o Mac donde corre el servidor Python (puerto 8000), por ejemplo: http://192.168.1.15:8000")
                }

                Section {
                    Toggle("Agregar cada descarga a Spotify", isOn: $viewModel.spotifyAutoAdd)

                    TextField("Enlace o ID de la Playlist", text: $viewModel.spotifyPlaylistID)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()

                    SecureField("Spotify Access Token (OAuth)", text: $viewModel.spotifyAccessToken)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()

                    Button {
                        Task {
                            do {
                                let token = try await spotifyAuth.authorize()
                                viewModel.spotifyAccessToken = token
                                spotifyAuthStatus = "Conectado con Spotify"
                            } catch {
                                spotifyAuthStatus = "Error: \(error.localizedDescription)"
                            }
                        }
                    } label: {
                        Label("Conectar con Spotify", systemImage: "person.badge.key.fill")
                            .foregroundStyle(.green)
                    }

                    if let spotifyAuthStatus {
                        Text(spotifyAuthStatus)
                            .font(.footnote)
                            .foregroundStyle(spotifyAuthStatus.contains("Conectado") ? .green : .red)
                    }
                } header: {
                    Text("Playlist de Spotify")
                } footer: {
                    Text("Pega el enlace de tu playlist de Spotify y un Access Token con permisos playlist-modify-public / playlist-modify-private.")
                }

                Section("Acerca de") {
                    LabeledContent("Versión", value: "1.0.0")
                    LabeledContent("Archivos guardados", value: "\(viewModel.downloadedFiles.count)")
                }
            }
            .navigationTitle("Ajustes")
        }
    }
}
