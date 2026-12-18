import SwiftUI

struct ContentView: View {
    var body: some View {
        TabView {
            DownloadView()
                .tabItem {
                    Label("Descargar", systemImage: "arrow.down.circle.fill")
                }
        }
        .tint(.red)
    }
}
