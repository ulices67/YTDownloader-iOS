import SwiftUI

@main
struct YTDownloaderApp: App {
    @StateObject private var viewModel = DownloaderViewModel()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(viewModel)
        }
    }
}
