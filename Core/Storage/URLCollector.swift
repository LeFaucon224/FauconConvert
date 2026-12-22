import Foundation

/// Accumule les URL glissées-déposées depuis plusieurs fournisseurs
/// asynchrones (NSItemProvider), protégé par un verrou.
final class URLCollector: @unchecked Sendable {
    private var items: [URL] = []
    private let lock = NSLock()

    func add(_ url: URL) {
        lock.lock()
        defer { lock.unlock() }
        items.append(url)
    }

    var urls: [URL] {
        lock.lock()
        defer { lock.unlock() }
        return items
    }
}
