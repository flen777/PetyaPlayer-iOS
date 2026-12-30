import SwiftUI

@main
struct PetyaPlayerApp: App {
    @StateObject private var viewModel: DotDeckViewModel

    init() {
        let container = AppContainer()
        _viewModel = StateObject(wrappedValue: DotDeckViewModel(container: container))
    }

    var body: some Scene {
        WindowGroup {
            DotDeckAppView(viewModel: viewModel)
                .preferredColorScheme(.dark)
                .onOpenURL { url in
                    viewModel.handleDeepLink(url)
                }
        }
    }
}