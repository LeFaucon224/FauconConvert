import AppKit
import UniformTypeIdentifiers

@MainActor
final class CompressViewModel: ObservableObject {
    @Published var jobs: [ConversionJob] = []
    @Published var selection: Set<UUID> = []
    @Published var errorMessage: String?
    @Published var isProbing = false
    @Published var sharedPreset = CompressionPreset()

    private let ffprobe = FFprobeService()
    private let queue = JobQueue(maxConcurrent: AppSettings.shared.maxConcurrentConversions)

    func chooseVideos() {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = true
        panel.canChooseFiles = true
        panel.allowedContentTypes = VideoFileScanner.acceptedContentTypes

        guard panel.runModal() == .OK else { return }
        addVideos(from: panel.urls)
    }

    func addVideos(from urls: [URL]) {
        let videoURLs = VideoFileScanner.collectVideoFiles(from: urls)
        guard !videoURLs.isEmpty else {
            errorMessage = "Aucune vidéo trouvée parmi les éléments ajoutés."
            return
        }

        errorMessage = nil
        isProbing = true
        let service = ffprobe
        let preset = sharedPreset

        Task {
            for url in videoURLs {
                do {
                    let file = try await Task.detached { try service.probe(url: url) }.value
                    jobs.append(ConversionJob(source: file, operation: .compress(preset)))
                } catch {
                    continue
                }
            }
            isProbing = false
        }
    }

    func estimatedSize(for job: ConversionJob) -> Int64 {
        guard case .compress(let preset) = job.operation else { return job.source.fileSize }
        return CompressionEstimator.estimatedOutputSize(for: job.source, preset: preset)
    }

    func toggleSelection(_ id: UUID) {
        if selection.contains(id) {
            selection.remove(id)
        } else {
            selection.insert(id)
        }
    }

    func applyToTargets(_ mutate: (inout CompressionPreset) -> Void) {
        mutate(&sharedPreset)
        let targets = selection.isEmpty ? Set(jobs.map(\.id)) : selection
        for index in jobs.indices where targets.contains(jobs[index].id) {
            guard case .compress(var preset) = jobs[index].operation else { continue }
            mutate(&preset)
            jobs[index].operation = .compress(preset)
        }
    }

    func compressAll() {
        for index in jobs.indices {
            guard isIdle(jobs[index].state) else { continue }
            start(jobID: jobs[index].id)
        }
    }

    func cancelJob(_ id: UUID) {
        Task { await queue.cancel(jobID: id) }
    }

    func removeJob(_ id: UUID) {
        if let job = jobs.first(where: { $0.id == id }), job.state?.isActive == true {
            cancelJob(id)
        }
        jobs.removeAll { $0.id == id }
        selection.remove(id)
    }

    /// ⌫ : retire de la liste les vidéos sélectionnées (ou la dernière ajoutée, si rien n'est sélectionné).
    func removeSelectedJobs() {
        let targets = selection.isEmpty ? Set(jobs.suffix(1).map(\.id)) : selection
        for id in targets { removeJob(id) }
    }

    /// ⌘. : arrête les conversions sélectionnées (ou toutes les actives, si rien n'est sélectionné).
    func cancelSelectedJobs() {
        let targets = selection.isEmpty ? Set(jobs.map(\.id)) : selection
        for index in jobs.indices where targets.contains(jobs[index].id) && jobs[index].state?.isActive == true {
            cancelJob(jobs[index].id)
        }
    }

    func revealInFinder(_ url: URL) {
        NSWorkspace.shared.activateFileViewerSelecting([url])
    }

    private func isIdle(_ state: ConversionState?) -> Bool {
        switch state {
        case nil, .cancelled, .failed: return true
        case .waiting, .running, .paused, .completed: return false
        }
    }

    private func start(jobID: UUID) {
        guard let job = jobs.first(where: { $0.id == jobID }) else { return }
        Task {
            let stream = await queue.run(job: job)
            for await state in stream {
                if let index = jobs.firstIndex(where: { $0.id == jobID }) {
                    jobs[index].state = state
                }
            }
        }
    }
}
