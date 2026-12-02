import SwiftUI
import Combine
#if canImport(Sparkle)
import Sparkle
#endif

@MainActor
final class UpdaterViewModel: ObservableObject {
    @Published var canCheckForUpdates = false

    #if canImport(Sparkle)
    private let updaterController: SPUStandardUpdaterController
    private var cancellable: AnyCancellable?

    var updater: SPUUpdater {
        updaterController.updater
    }
    #endif

    init() {
        #if canImport(Sparkle)
        updaterController = SPUStandardUpdaterController(
            startingUpdater: true,
            updaterDelegate: nil,
            userDriverDelegate: nil
        )
        canCheckForUpdates = updaterController.updater.canCheckForUpdates
        cancellable = updaterController.updater
            .publisher(for: \.canCheckForUpdates)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] value in
                self?.canCheckForUpdates = value
            }
        #endif
    }

    func checkForUpdates() {
        #if canImport(Sparkle)
        updaterController.checkForUpdates(nil)
        #endif
    }
}
