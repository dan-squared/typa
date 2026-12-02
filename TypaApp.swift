import SwiftUI
import SwiftData
#if os(macOS)
import AppKit
#endif

@main
struct TypaApp: App {
    enum WindowMetrics {
        static let onboardingDefaultWidth: CGFloat = 520
        static let onboardingDefaultHeight: CGFloat = 620
        static let onboardingMinimumWidth: CGFloat = 520
        static let onboardingMinimumHeight: CGFloat = 620
        static let primaryDefaultWidth: CGFloat = 860
        static let primaryDefaultHeight: CGFloat = 620
        static let primaryMinimumWidth: CGFloat = 860
        static let primaryMinimumHeight: CGFloat = 620
        static let settingsDefaultWidth: CGFloat = 760
        static let settingsDefaultHeight: CGFloat = 700
    }

    @State private var appState: AppState
    @StateObject private var updaterViewModel = UpdaterViewModel()
    private let sharedModelContainer: ModelContainer

    init() {
        // Disable macOS window restoration so the app always opens
        // to the typing practice interface regardless of which windows
        // were visible when the user last quit.
        UserDefaults.standard.set(false, forKey: "NSQuitAlwaysKeepsWindows")
        #if os(macOS)
        NSWindow.allowsAutomaticWindowTabbing = false
        #endif

        #if DEBUG
        DevelopmentLaunchReset.performOnceBeforeBootstrap()
        #endif

        let initialAppState = AppState()
        let bootstrap = Self.makeHistoryStoreBootstrap()
        if let notice = bootstrap.notice {
            initialAppState.historyStoreNotice = notice
        }

        _appState = State(initialValue: initialAppState)
        sharedModelContainer = bootstrap.container
    }

    var body: some Scene {
        Window(AppIdentity.displayName, id: "primary") {
            AppSceneRoot(appState: appState) {
                PrimaryWindowRootView(appState: appState)
                    .withDesignSystem()
            }
            .preferredColorScheme(appState.theme.colorScheme())
            .containerBackground(.clear, for: .window)
        }
        .defaultSize(
            width: WindowMetrics.primaryDefaultWidth,
            height: WindowMetrics.primaryDefaultHeight
        )
        .defaultLaunchBehavior(.presented)
        .restorationBehavior(.disabled)
        .windowResizability(.contentMinSize)
        .commands {
            CommandGroup(replacing: .appInfo) {
                Button("About Typa") {
                    AppAboutPresenter.present()
                }
            }
        }
        .commands {
            CommandGroup(after: .appInfo) {
                Button("Check for Updates…") {
                    updaterViewModel.checkForUpdates()
                }
                .disabled(!updaterViewModel.canCheckForUpdates)
            }
        }
        .modelContainer(sharedModelContainer)
        .commands {
            CommandMenu("Type Test") {
                Button("Restart") {
                    appState.shouldRestart = true
                }
                .keyboardShortcut("r", modifiers: .command)
            }
        }

        Window("Profile", id: "history") {
            AppSceneRoot(appState: appState) {
                ProfileWindowRootView(appState: appState)
                    .withDesignSystem()
            }
            .preferredColorScheme(appState.theme.colorScheme())
            .modelContainer(sharedModelContainer)
        }
        .defaultSize(width: 960, height: 740)
        .defaultLaunchBehavior(.suppressed)
        .restorationBehavior(.disabled)

        Settings {
            AppSceneRoot(appState: appState) {
                SettingsView(appState: appState)
                    .environmentObject(updaterViewModel)
                    .withDesignSystem()
            }
            .preferredColorScheme(appState.theme.colorScheme())
            .modelContainer(sharedModelContainer)
        }
        .defaultSize(
            width: WindowMetrics.settingsDefaultWidth,
            height: WindowMetrics.settingsDefaultHeight
        )
        .restorationBehavior(.disabled)
    }
}

private extension TypaApp {
    struct HistoryStoreBootstrap {
        var container: ModelContainer
        var notice: AppInfrastructureNotice?
    }

    static func applicationSupportHistoryStoreURL() throws -> URL {
        let appSupportURL = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let bundleID = Bundle.main.bundleIdentifier ?? AppIdentity.bundleIdentifier
        let directoryURL = appSupportURL.appendingPathComponent(bundleID, isDirectory: true)

        try FileManager.default.createDirectory(at: directoryURL, withIntermediateDirectories: true)
        return directoryURL.appendingPathComponent("TypingHistory.store")
    }

    static func temporaryHistoryStoreURL() -> URL {
        FileManager.default.temporaryDirectory
            .appendingPathComponent(AppIdentity.historyDirectoryName, isDirectory: true)
            .appendingPathComponent("TypingHistory.store")
    }

    static func makeHistoryStoreBootstrap() -> HistoryStoreBootstrap {
        if let storeURL = try? applicationSupportHistoryStoreURL() {
            do {
                return HistoryStoreBootstrap(
                    container: try makePersistentHistoryContainer(storeURL: storeURL),
                    notice: nil
                )
            } catch {
                let backedUp = quarantineStoreFiles(at: storeURL)
                let backupNote = AppInfrastructureNotice(
                    source: .history,
                    kind: .warning,
                    title: "History Reset",
                    message: backedUp
                        ? "Previous history could not be opened and was backed up before starting fresh."
                        : "Previous history could not be opened and was reset for this launch."
                )

                do {
                    return HistoryStoreBootstrap(
                        container: try makePersistentHistoryContainer(storeURL: storeURL),
                        notice: backupNote
                    )
                } catch {
                    return makeTemporaryOrInMemoryBootstrap(
                        notice: AppInfrastructureNotice(
                            source: .history,
                            kind: .warning,
                            title: "History Unavailable",
                            message: "Persistent history is unavailable. Falling back to temporary local storage for this launch."
                        )
                    )
                }
            }
        }

        return makeTemporaryOrInMemoryBootstrap(
            notice: AppInfrastructureNotice(
                source: .history,
                kind: .warning,
                title: "History Unavailable",
                message: "Application Support could not be prepared. Falling back to temporary local storage for this launch."
            )
        )
    }

    static func makeTemporaryOrInMemoryBootstrap(notice: AppInfrastructureNotice) -> HistoryStoreBootstrap {
        let storeURL = temporaryHistoryStoreURL()
        try? FileManager.default.createDirectory(
            at: storeURL.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )

        do {
            return HistoryStoreBootstrap(
                container: try makePersistentHistoryContainer(storeURL: storeURL),
                notice: notice
            )
        } catch {
            removeStoreFiles(at: storeURL)

            do {
                return HistoryStoreBootstrap(
                    container: try makePersistentHistoryContainer(storeURL: storeURL),
                    notice: notice
                )
            } catch {
                do {
                    return HistoryStoreBootstrap(
                        container: try makeInMemoryHistoryContainer(),
                        notice: AppInfrastructureNotice(
                            source: .history,
                            kind: .error,
                            title: "History Unavailable",
                            message: "Persistent storage is unavailable. History will only be kept in memory for this launch."
                        )
                    )
                } catch {
                    return HistoryStoreBootstrap(
                        container: emergencyInMemoryHistoryContainer(),
                        notice: AppInfrastructureNotice(
                            source: .history,
                            kind: .error,
                            title: "Storage Unavailable",
                            message: "Local storage initialization failed repeatedly. Using an emergency in-memory store for this launch."
                        )
                    )
                }
            }
        }
    }

    static func makePersistentHistoryContainer(storeURL: URL) throws -> ModelContainer {
        let schema = Schema(versionedSchema: TypaSchemaV1.self)
        let configuration = ModelConfiguration(schema: schema, url: storeURL)
        return try ModelContainer(
            for: TypingResult.self,
            migrationPlan: TypaSchemaMigrationPlan.self,
            configurations: configuration
        )
    }

    static func makeInMemoryHistoryContainer() throws -> ModelContainer {
        let schema = Schema(versionedSchema: TypaSchemaV1.self)
        let configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        return try ModelContainer(
            for: TypingResult.self,
            migrationPlan: TypaSchemaMigrationPlan.self,
            configurations: configuration
        )
    }

    static func emergencyInMemoryHistoryContainer() -> ModelContainer {
        do {
            return try makeInMemoryHistoryContainer()
        } catch {
            fatalError("Emergency in-memory history container initialization failed: \(error.localizedDescription)")
        }
    }

    static func quarantineStoreFiles(at storeURL: URL) -> Bool {
        let fm = FileManager.default
        let formatter = ISO8601DateFormatter()
        let stamp = formatter.string(from: Date()).replacingOccurrences(of: ":", with: "-")
        let backupDir = storeURL
            .deletingLastPathComponent()
            .appendingPathComponent("Backups", isDirectory: true)
            .appendingPathComponent("History-\(stamp)", isDirectory: true)

        do {
            try fm.createDirectory(at: backupDir, withIntermediateDirectories: true)
            var movedAny = false
            for suffix in ["", "-wal", "-shm"] {
                let source = URL(fileURLWithPath: storeURL.path + suffix)
                guard fm.fileExists(atPath: source.path) else { continue }
                let dest = backupDir.appendingPathComponent(source.lastPathComponent)
                try fm.moveItem(at: source, to: dest)
                movedAny = true
            }
            return movedAny
        } catch {
            removeStoreFiles(at: storeURL)
            return false
        }
    }

    static func removeStoreFiles(at storeURL: URL) {
        let fileManager = FileManager.default
        let relatedURLs = [
            storeURL,
            storeURL.appendingPathExtension("shm"),
            storeURL.appendingPathExtension("wal")
        ]

        for url in relatedURLs where fileManager.fileExists(atPath: url.path) {
            try? fileManager.removeItem(at: url)
        }
    }
}

#if DEBUG
private enum DevelopmentLaunchReset {
    private static var hasPerformedReset = false

    static func performOnceBeforeBootstrap() {
        guard !hasPerformedReset else { return }
        hasPerformedReset = true
        let storeURL = (try? TypaApp.applicationSupportHistoryStoreURL()) ?? TypaApp.temporaryHistoryStoreURL()
        performIfRequested(storeURL: storeURL)
    }

    static func performIfRequested(storeURL: URL) {
        guard shouldResetOnLaunch else { return }
        clearUserDefaults()
        removeStoreFiles(at: storeURL)
    }

    private static var shouldResetOnLaunch: Bool {
        if ProcessInfo.processInfo.environment[AppIdentity.debugResetEnvironmentKey] == "1" {
            return true
        }

        return UserDefaults.standard.bool(forKey: AppIdentity.debugResetDefaultsKey)
    }

    private static func clearUserDefaults() {
        guard let bundleID = Bundle.main.bundleIdentifier else { return }
        UserDefaults.standard.removePersistentDomain(forName: bundleID)
        UserDefaults.standard.synchronize()
    }

    private static func removeStoreFiles(at storeURL: URL) {
        TypaApp.removeStoreFiles(at: storeURL)
        let fileManager = FileManager.default
        let relatedURLs = [storeURL, storeURL.appendingPathExtension("shm"), storeURL.appendingPathExtension("wal")]
        for url in relatedURLs where fileManager.fileExists(atPath: url.path) {
            assertionFailure("Failed to remove development store at \(url.path).")
        }
    }
}
#endif

private struct PrimaryWindowRootView: View {
    @Bindable var appState: AppState
    @AppStorage(AppIdentity.onboardingLaunchKey) private var hasLaunchedBefore = false
    @State private var hasCompletedOnboardingForSession = false

    private var showsOnboarding: Bool {
        !hasLaunchedBefore && !hasCompletedOnboardingForSession
    }

    private var windowChromePhase: WindowChromePhase {
        showsOnboarding ? .immersive : .standard
    }

    private var minimumWindowSize: CGSize {
        if showsOnboarding {
            return CGSize(
                width: TypaApp.WindowMetrics.onboardingMinimumWidth,
                height: TypaApp.WindowMetrics.onboardingMinimumHeight
            )
        }

        return CGSize(
            width: TypaApp.WindowMetrics.primaryMinimumWidth,
            height: TypaApp.WindowMetrics.primaryMinimumHeight
        )
    }

    var body: some View {
        ZStack {
            ContentView(appState: appState)
                .withDesignSystem()
                .opacity(showsOnboarding ? 0 : 1)
                .allowsHitTesting(!showsOnboarding)

            if showsOnboarding {
                OnboardingIntroView(
                    onWindowReveal: {},
                    onBeginFinish: {},
                    onFinish: {
                        hasCompletedOnboardingForSession = true
                        hasLaunchedBefore = true
                    }
                )
                .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.6), value: showsOnboarding)
        .frame(minWidth: minimumWindowSize.width, minHeight: minimumWindowSize.height)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .ignoresSafeArea()
        .background(
            WindowAccessor(
                phase: windowChromePhase,
                minimumWindowSize: NSSize(
                    width: minimumWindowSize.width,
                    height: minimumWindowSize.height
                )
            )
        )
        #if os(macOS)
        .onAppear {
            // Ensure the primary (typing practice) window is always the
            // frontmost key window on launch, even if macOS restored a
            // secondary window from a previous session.
            DispatchQueue.main.async {
                if let primaryWindow = NSApp.windows.first(where: { $0.identifier?.rawValue.contains("primary") ?? false }) {
                    primaryWindow.makeKeyAndOrderFront(nil)
                } else {
                    NSApp.windows.first?.makeKeyAndOrderFront(nil)
                }
                NSApp.activate(ignoringOtherApps: false)
            }
        }
        #endif
    }
}

private struct ProfileWindowRootView: View {
    @Bindable var appState: AppState

    var body: some View {
        AdaptiveAnalysisView(appState: appState)
            .onAppear {
                _ = appState.consumeProfileWindowOpenIntent()
            }
    }
}

private struct AppSceneRoot<Content: View>: View {
    let appState: AppState
    @Environment(\.modelContext) private var modelContext
    @ViewBuilder let content: () -> Content

    var body: some View {
        content()
            .overlay(alignment: .topTrailing) {
                if let notice = appState.infrastructureNotice {
                    CompactInfrastructureNotice(notice: notice) {
                        appState.dismissInfrastructureNotice()
                    }
                    .padding(.top, 12)
                    .padding(.trailing, 12)
                }
            }
            .task {
                appState.loadTrainingHistoryIfNeeded(from: modelContext.container)
            }
    }
}

#if os(macOS)
private enum AppAboutPresenter {
    static func present() {
        let description = "Adaptive typing practice\nfor calm, measurable improvement."
        let options: [NSApplication.AboutPanelOptionKey: Any] = [
            .applicationName: AppIdentity.displayName,
            .credits: NSAttributedString(
                string: description,
                attributes: [
                    .font: NSFont.systemFont(ofSize: 14, weight: .medium),
                    .paragraphStyle: centeredParagraphStyle(),
                    .foregroundColor: NSColor.secondaryLabelColor
                ]
            )
        ]
        NSApp.orderFrontStandardAboutPanel(options: options)
        NSApp.activate(ignoringOtherApps: true)
    }

    private static func centeredParagraphStyle() -> NSParagraphStyle {
        let style = NSMutableParagraphStyle()
        style.alignment = .center
        style.lineSpacing = 3
        return style
    }
}
#endif

private struct CompactInfrastructureNotice: View {
    @Environment(\.ds) private var ds
    let notice: AppInfrastructureNotice
    let onDismiss: () -> Void

    private var tint: Color {
        switch notice.kind {
        case .warning:
            return ds.warning
        case .error:
            return ds.error
        }
    }

    private var symbolName: String {
        switch notice.kind {
        case .warning:
            return "exclamationmark.triangle.fill"
        case .error:
            return "xmark.octagon.fill"
        }
    }

    var body: some View {
        HStack(alignment: .center, spacing: 14) {
            VStack(alignment: .leading, spacing: 4) {
                Text(notice.title)
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundStyle(ds.primaryText)
                Text(notice.message)
                    .font(.system(size: 11, weight: .regular))
                    .foregroundStyle(ds.secondaryText)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Image(systemName: symbolName)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(tint)
                .frame(width: 24, height: 24)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .frame(maxWidth: 300, alignment: .leading)
        .background(SubtleMessageBackground(cornerRadius: CornerRadius.large))
        .shadow(color: ds.shadowColor.opacity(0.9), radius: 14, y: 8)
        .onTapGesture {
            onDismiss()
        }
    }
}
