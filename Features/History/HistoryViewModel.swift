import AppKit

@MainActor
final class HistoryViewModel: ObservableObject {
    @Published var retryingIDs: Set<UUID> = []
    @Published var retryErrors: [UUID: String] = [:]

    private let store = HistoryStore.shared
    private let ffprobe = FFprobeService()
    private let retryQueue = JobQueue(maxConcurrent: 1)

    var entries: [HistoryEntry] { store.entries }

    /// Groupe les lignes par jour, dans l'ordre d'affichage de la maquette
    /// (« Aujourd'hui », « Hier », puis les dates, du plus récent au plus ancien).
    var groupedEntries: [(title: String, entries: [HistoryEntry])] {
        let calendar = Calendar.current
        let groups = Dictionary(grouping: entries) { entry -> Date in
            calendar.startOfDay(for: entry.date)
        }
        return groups.keys.sorted(by: >).map { day in
            (title: dayTitle(for: day, calendar: calendar), entries: groups[day] ?? [])
        }
    }

    private func dayTitle(for day: Date, calendar: Calendar) -> String {
        if calendar.isDateInToday(day) { return "Aujourd'hui" }
        if calendar.isDateInYesterday(day) { return "Hier" }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "fr_FR")
        formatter.dateFormat = "d MMMM yyyy"
        return formatter.string(from: day)
    }

    func revealInFinder(_ url: URL) {
        NSWorkspace.shared.activateFileViewerSelecting([url])
    }

    func removeEntry(_ id: UUID) {
        store.remove(id: id)
    }

    func clearAll() {
        store.clear()
    }

    func canRetry(_ entry: HistoryEntry) -> Bool {
        entry.state == .failed && entry.operation != nil && entry.sourceURL != nil
    }

    func retry(_ entry: HistoryEntry) {
        guard canRetry(entry), let sourceURL = entry.sourceURL, let operation = entry.operation else { return }
        retryErrors[entry.id] = nil
        retryingIDs.insert(entry.id)
        let service = ffprobe

        Task {
            defer { retryingIDs.remove(entry.id) }
            do {
                let file = try await Task.detached { try service.probe(url: sourceURL) }.value
                let job = ConversionJob(source: file, operation: operation)
                let stream = await retryQueue.run(job: job)
                for await _ in stream {}
            } catch {
                retryErrors[entry.id] = "Ce fichier est illisible, incomplet ou a été déplacé."
            }
        }
    }
}
