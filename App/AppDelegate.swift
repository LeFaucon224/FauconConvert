import AppKit

/// Reçoit les fichiers ouverts depuis le Finder (« Ouvrir avec »).
final class AppDelegate: NSObject, NSApplicationDelegate {
    var onOpenFiles: (([URL]) -> Void)?

    func application(_ application: NSApplication, open urls: [URL]) {
        onOpenFiles?(urls)
    }
}
