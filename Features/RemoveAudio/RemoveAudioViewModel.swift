import AppKit
import UniformTypeIdentifiers

@MainActor
final class RemoveAudioViewModel: ObservableObject {
    @Published var jobs: [ConversionJob] = []
    @Published var nameSuffix = "_sans_son"
    @Published var alsoExtractMP3 = false
    @Published var errorMessage: String?
    @Published var isProbing = false

    private let ffprobe = FFprobeService()
    private let queue = JobQueue(maxConcurrent: AppSettings.shared.maxConcurrentConversions)
    private let audioQueue = JobQueue(maxConcurrent: 1)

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
        let suffix = nameSuffix

        Task {
            for url in videoURLs {
                do {
                    let file = try await Task.detached { try service.probe(url: url) }.value
                    jobs.append(ConversionJob(source: file, operation: .removeAudio(nameSuffix: suffix)))
                } catch {
                    continue
                }
            }
            isProbing = false
        }
    }

    func removeAudioFromAll() {
        for index in jobs.indices {
            guard isIdle(jobs[index].state) else { continue }
            // Le suffixe appliqué est celui affiché au moment de lancer, pas
            // celui qui était dans le champ quand la vidéo a été ajoutée.
            jobs[index].operation = .removeAudio(nameSuffix: nameSuffix)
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
    }

    /// ⌫ : retire la dernière vidéo ajoutée (pas de sélection sur cet écran).
    func removeLastJob() {
        guard let last = jobs.last else { return }
        removeJob(last.id)
    }

    /// ⌘. : arrête toutes les conversions actives.
    func cancelAllJobs() {
        for job in jobs where job.state?.isActive == true {
            cancelJob(job.id)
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
            if case .completed = jobs.first(where: { $0.id == jobID })?.state, alsoExtractMP3 {
                extractAudioAlongside(source: job.source)
            }
        }
    }

    /// « Garder aussi le son en MP3 » : lance une extraction audio en plus,
    /// sur une file séparée pour ne pas se mêler aux conversions vidéo.
    private func extractAudioAlongside(source: MediaFile) {
        guard source.hasAudio else { return }
        var preset = AudioOutputPreset()
        preset.format = .mp3
        preset.bitrateKbps = 192
        let audioJob = ConversionJob(source: source, operation: .extractAudio(preset, trimRange: nil))
        Task {
            let stream = await audioQueue.run(job: audioJob)
            for await _ in stream {}
        }
    }
}
