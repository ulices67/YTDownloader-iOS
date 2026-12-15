import SwiftUI

struct DownloadView: View {
    @EnvironmentObject private var viewModel: DownloaderViewModel

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    // Input de URL
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text("Enlace de YouTube o Spotify")
                                .font(.headline)
                            Spacer()
                            if viewModel.isSpotifyLink {
                                Label("Spotify", systemImage: "music.note.list")
                                    .font(.caption.bold())
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 4)
                                    .background(Color.green.opacity(0.18))
                                    .foregroundStyle(.green)
                                    .clipShape(Capsule())
                            }
                        }

                        HStack(spacing: 8) {
                            TextField("YouTube o open.spotify.com/track/...", text: $viewModel.urlInput)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                                .keyboardType(.URL)
                                .padding(12)
                                .background(Color(.secondarySystemBackground))
                                .clipShape(RoundedRectangle(cornerRadius: 12))

                            Button {
                                viewModel.pasteFromClipboard()
                            } label: {
                                Image(systemName: "doc.on.clipboard")
                                    .font(.title3)
                                    .padding(12)
                                    .background(Color(.secondarySystemBackground))
                                    .clipShape(RoundedRectangle(cornerRadius: 12))
                            }
                            .accessibilityLabel("Pegar enlace")
                        }

                        Button {
                            Task { await viewModel.fetchInfo() }
                        } label: {
                            HStack {
                                if viewModel.isFetchingInfo {
                                    ProgressView()
                                        .tint(.white)
                                } else {
                                    Image(systemName: "magnifyingglass")
                                }
                                Text(viewModel.isFetchingInfo ? "Buscando..." : "Obtener información")
                                    .fontWeight(.semibold)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(Color.primary)
                            .foregroundStyle(Color(.systemBackground))
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                        }
                        .disabled(viewModel.isFetchingInfo || viewModel.isDownloading)
                    }

                    // Tarjeta de vista previa del video
                    if let info = viewModel.videoInfo {
                        VStack(alignment: .leading, spacing: 12) {
                            if let thumbStr = info.thumbnail, let thumbURL = URL(string: thumbStr) {
                                AsyncImage(url: thumbURL) { image in
                                    image
                                        .resizable()
                                        .aspectRatio(16/9, contentMode: .fill)
                                } placeholder: {
                                    Rectangle()
                                        .fill(Color(.tertiarySystemFill))
                                        .aspectRatio(16/9, contentMode: .fit)
                                        .overlay(ProgressView())
                                }
                                .clipShape(RoundedRectangle(cornerRadius: 12))
                            }

                            Text(info.title)
                                .font(.headline)
                                .lineLimit(2)

                            HStack {
                                if let uploader = info.uploader {
                                    Label(uploader, systemImage: "person.circle")
                                }
                                Spacer()
                                Label(info.formattedDuration, systemImage: "clock")
                            }
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        }
                        .padding()
                        .background(Color(.secondarySystemBackground))
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                    }

                    // Selector de formato y calidad
                    VStack(alignment: .leading, spacing: 14) {
                        Text("Formato")
                            .font(.headline)

                        Picker("Formato", selection: $viewModel.selectedFormat) {
                            ForEach(MediaFormat.allCases) { format in
                                Label(format.displayName, systemImage: format.systemImage)
                                    .tag(format)
                            }
                        }
                        .pickerStyle(.segmented)

                        HStack {
                            Text("Calidad")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                            Spacer()
                            Picker("Calidad", selection: $viewModel.selectedQuality) {
                                ForEach(MediaQuality.options(for: viewModel.selectedFormat)) { quality in
                                    Text(quality.label).tag(quality)
                                }
                            }
                            .pickerStyle(.menu)
                        }
                    }
                    .padding()
                    .background(Color(.secondarySystemBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 16))

                    // Botón de descarga y progreso
                    VStack(spacing: 12) {
                        Button {
                            Task { await viewModel.startDownload() }
                        } label: {
                            HStack {
                                if viewModel.isDownloading {
                                    ProgressView()
                                        .tint(.white)
                                } else {
                                    Image(systemName: "arrow.down.to.line.circle.fill")
                                }
                                Text(viewModel.isDownloading ? "Descargando..." : "Descargar \(viewModel.selectedFormat.rawValue.uppercased())")
                                    .fontWeight(.bold)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 15)
                            .background(Color.red)
                            .foregroundStyle(.white)
                            .clipShape(RoundedRectangle(cornerRadius: 14))
                        }
                        .disabled(viewModel.isDownloading || viewModel.urlInput.trimmingCharacters(in: .whitespaces).isEmpty)

                        if viewModel.isDownloading {
                            ProgressView(value: viewModel.downloadProgress)
                                .tint(.red)
                        }

                        if let status = viewModel.statusMessage {
                            Text(status)
                                .font(.footnote)
                                .foregroundStyle(.green)
                                .multilineTextAlignment(.center)
                        }

                        if let error = viewModel.errorMessage {
                            Text(error)
                                .font(.footnote)
                                .foregroundStyle(.red)
                                .multilineTextAlignment(.center)
                        }
                    }
                }
                .padding()
            }
            .navigationTitle("YT Downloader")
        }
    }
}
