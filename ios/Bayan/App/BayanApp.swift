import SwiftUI
import UIKit

@main
struct BayanApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @State private var model = AppModel()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(model)
                .environment(model.settings)
                .environment(model.bookmarks)
                .environment(model.khatmah)
                .environment(model.player)
        }
    }
}

/// Owns the stores, in the order they depend on each other.
@MainActor
@Observable
final class AppModel {
    let settings: AppSettings
    let bookmarks: BookmarkStore
    let khatmah: KhatmahStore
    let player: RecitationPlayer

    /// The page the reader is open at, or nil on the home screen.
    var readerPage: ReaderDestination?

    struct ReaderDestination: Hashable {
        var page: Int
        var verse: VerseKey?
        /// Opens the verse's actions as soon as the reader appears.
        var showsActions = false
    }

    init() {
        let settings = AppSettings()
        LegacyImport.runIfNeeded(settings: settings)
        self.settings = settings
        bookmarks = BookmarkStore()
        khatmah = KhatmahStore()
        player = RecitationPlayer(settings: settings)
        #if DEBUG
        applyLaunchArguments()
        #endif
    }

    #if DEBUG
    /// Opens a screen straight away, for screenshots and UI checks:
    /// `-open_page 100`, `-open_verse 2:255`, `-open_screen khatmah`.
    var launchScreen: String?

    private func applyLaunchArguments() {
        let arguments = UserDefaults.standard
        if let verse = arguments.string(forKey: "open_verse").flatMap(VerseKey.init),
           let page = ContentStore.shared.pageNumber(of: verse) {
            readerPage = ReaderDestination(page: page, verse: verse, showsActions: true)
        } else if arguments.integer(forKey: "open_page") > 0 {
            openReader(page: arguments.integer(forKey: "open_page"))
        }
        launchScreen = arguments.string(forKey: "open_screen")
    }
    #endif

    func openReader(page: Int, verse: VerseKey? = nil) {
        readerPage = ReaderDestination(page: QuranIndex.clampPage(page), verse: verse)
    }

    /// quranapp://page/100 and quranapp://verse/2:255
    func open(_ url: URL) {
        let value = url.lastPathComponent
        switch url.host() {
        case "page":
            if let page = value.parsedNumber { openReader(page: page) }
        case "verse":
            if let verse = VerseKey(value), let page = ContentStore.shared.pageNumber(of: verse) {
                openReader(page: page, verse: verse)
            }
        default:
            break
        }
    }
}

struct RootView: View {
    @Environment(AppModel.self) private var model
    @Environment(AppSettings.self) private var settings
    @Environment(KhatmahStore.self) private var khatmah
    @Environment(\.colorScheme) private var systemScheme
    @Environment(\.scenePhase) private var scenePhase

    private var palette: Palette {
        .make(theme: settings.theme, isNight: settings.isNight(system: systemScheme))
    }

    private var preferredScheme: ColorScheme? {
        switch settings.appearance {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }

    var body: some View {
        @Bindable var model = model
        NavigationStack {
            HomeView()
                .navigationDestination(item: $model.readerPage) { destination in
                    ReaderView(destination: destination)
                }
        }
        .environment(\.palette, palette)
        .environment(\.layoutDirection, .rightToLeft)
        .environment(\.locale, Locale(identifier: "ar"))
        .preferredColorScheme(preferredScheme)
        .tint(palette.accent)
        .onOpenURL(perform: model.open)
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { khatmah.refresh() }
        }
    }
}

extension AppSettings {
    func isNight(system: ColorScheme) -> Bool {
        switch appearance {
        case .system: return system == .dark
        case .light: return false
        case .dark: return true
        }
    }
}

final class AppDelegate: NSObject, UIApplicationDelegate {
    /// Only the reader rotates on iPhone; iPad always does.
    static var allowsLandscape = false {
        didSet {
            guard oldValue != allowsLandscape, UIDevice.current.userInterfaceIdiom == .phone else { return }
            for case let scene as UIWindowScene in UIApplication.shared.connectedScenes {
                scene.keyWindow?.rootViewController?.setNeedsUpdateOfSupportedInterfaceOrientations()
                if !allowsLandscape { scene.requestGeometryUpdate(.iOS(interfaceOrientations: .portrait)) }
            }
        }
    }

    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        let appearance = UINavigationBar.appearance()
        if let title = UIFont(name: "Tajawal-Bold", size: 19) {
            appearance.titleTextAttributes = [.font: title]
        }
        return true
    }

    func application(
        _ application: UIApplication, supportedInterfaceOrientationsFor window: UIWindow?
    ) -> UIInterfaceOrientationMask {
        if UIDevice.current.userInterfaceIdiom == .pad { return .all }
        return Self.allowsLandscape ? .allButUpsideDown : .portrait
    }
}
