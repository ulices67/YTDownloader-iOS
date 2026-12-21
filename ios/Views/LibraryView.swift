import SwiftUI

struct LibraryItem: Identifiable {
    let id = UUID()
    let url: URL
    let filename: String
}

struct LibraryView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var recordedFiles: [LibraryItem] = []

    var body: some View {
        NavigationStack {
            List {
                if recordedFiles.isEmpty {
                    Text("No hay grabaciones aún.")
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(recordedFiles) { item in
                        HStack {
                            VStack(alignment: .leading) {
                                Text(item.filename)
                                    .font(.subheadline)
                                Button("Reproducir") {
                                    // placeholder: open player
                                }
                                .foregroundStyle(.blue)
                            }
                            Spacer()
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
        let privateFolder = docs.appendingPathComponent("PrivateVideos", isDirectory: true)
        let fm = FileManager.default
        if fm.fileExists(atPath: privateFolder.path) {
            do {
                let contents = try fm.contentsOfDirectory(at: privateFolder,
                                                          includingPropertiesForKeys: nil,
                                                          options: .skipsHiddenFiles)
                let mp4URLs = contents.filter { $0.pathExtension == "mp4" }
                recordedFiles = mp4URLs.map { LibraryItem(url: $0, filename: $0.lastPathComponent) }
            } catch {
                recordedFiles = []
            }
        } else {
            recordedFiles = []
        }
    }
}