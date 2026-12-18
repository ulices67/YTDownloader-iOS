import SwiftUI

struct ContentView: View {
    var body: some View {
        TabView {
            DownloadView()
                .tabItem {
                    Label("Descargar", systemImage: "arrow.down.circle.fill")
                }

            LibraryView()
                .tabItem {
                    Label("Biblioteca", systemImage: "folder.fill")
                }

            CameraRecorderView()
                .tabItem {
                    Label("Grabar", systemImage: "video.fill")
                }

            SettingsView()
                .tabItem {
                    Label("Ajustes", systemImage: "gearshape.fill")
                }
        }
        .tint(.red)
    }
}
