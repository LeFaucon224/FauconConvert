import Foundation

/// Réglages de l'utilisateur, enregistrés tout de suite dans UserDefaults.
@MainActor
final class AppSettings: ObservableObject {
    static let shared = AppSettings()

    enum Keys {
        static let convertedVideosDirectory = "convertedVideosDirectoryBookmark"
        static let extractedAudioDirectory = "extractedAudioDirectoryBookmark"
        static let defaultOutputFormat = "defaultOutputFormat"
        static let maxConcurrentConversions = "maxConcurrentConversions"
        static let useDirectCopyWhenPossible = "useDirectCopyWhenPossible"
        static let useHardwareAcceleration = "useHardwareAcceleration"
        static let showNotificationOnCompletion = "showNotificationOnCompletion"
        static let openFolderOnCompletion = "openFolderOnCompletion"
        static let keepHistory = "keepHistory"
    }

    @Published var convertedVideosDirectory: URL { didSet { saveDirectory(convertedVideosDirectory, key: Keys.convertedVideosDirectory) } }
    @Published var extractedAudioDirectory: URL { didSet { saveDirectory(extractedAudioDirectory, key: Keys.extractedAudioDirectory) } }
    @Published var defaultOutputFormat: OutputFormat { didSet { defaults.set(defaultOutputFormat.rawValue, forKey: Keys.defaultOutputFormat) } }
    @Published var maxConcurrentConversions: Int { didSet { defaults.set(maxConcurrentConversions, forKey: Keys.maxConcurrentConversions) } }
    @Published var useDirectCopyWhenPossible: Bool { didSet { defaults.set(useDirectCopyWhenPossible, forKey: Keys.useDirectCopyWhenPossible) } }
    @Published var useHardwareAcceleration: Bool { didSet { defaults.set(useHardwareAcceleration, forKey: Keys.useHardwareAcceleration) } }
    @Published var showNotificationOnCompletion: Bool { didSet { defaults.set(showNotificationOnCompletion, forKey: Keys.showNotificationOnCompletion) } }
    @Published var openFolderOnCompletion: Bool { didSet { defaults.set(openFolderOnCompletion, forKey: Keys.openFolderOnCompletion) } }
    @Published var keepHistory: Bool { didSet { defaults.set(keepHistory, forKey: Keys.keepHistory) } }

    private let defaults = UserDefaults.standard

    private init() {
        convertedVideosDirectory = Self.loadDirectory(key: Keys.convertedVideosDirectory)
            ?? OutputNamer.defaultMoviesConvertisDirectory()
        extractedAudioDirectory = Self.loadDirectory(key: Keys.extractedAudioDirectory)
            ?? OutputNamer.defaultMusicExtraitsDirectory()
        defaultOutputFormat = UserDefaults.standard.string(forKey: Keys.defaultOutputFormat)
            .flatMap(OutputFormat.init(rawValue:)) ?? .mp4
        let storedConcurrency = UserDefaults.standard.object(forKey: Keys.maxConcurrentConversions) as? Int
        maxConcurrentConversions = storedConcurrency ?? JobQueue.defaultConcurrency()
        useDirectCopyWhenPossible = UserDefaults.standard.object(forKey: Keys.useDirectCopyWhenPossible) as? Bool ?? true
        useHardwareAcceleration = UserDefaults.standard.object(forKey: Keys.useHardwareAcceleration) as? Bool ?? true
        showNotificationOnCompletion = UserDefaults.standard.object(forKey: Keys.showNotificationOnCompletion) as? Bool ?? true
        openFolderOnCompletion = UserDefaults.standard.object(forKey: Keys.openFolderOnCompletion) as? Bool ?? false
        keepHistory = UserDefaults.standard.object(forKey: Keys.keepHistory) as? Bool ?? true
    }

    /// L'app n'étant pas sandboxée, un signet ordinaire suffit (pas besoin de
    /// portée de sécurité) : il survit même si le dossier est déplacé.
    private func saveDirectory(_ url: URL, key: String) {
        let bookmark = try? url.bookmarkData()
        defaults.set(bookmark, forKey: key)
    }

    private static func loadDirectory(key: String) -> URL? {
        guard let bookmark = UserDefaults.standard.data(forKey: key) else { return nil }
        var isStale = false
        return try? URL(resolvingBookmarkData: bookmark, bookmarkDataIsStale: &isStale)
    }
}
