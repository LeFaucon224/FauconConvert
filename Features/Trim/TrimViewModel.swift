import AppKit
import AVFoundation
import UniformTypeIdentifiers

@MainActor
final class TrimViewModel: ObservableObject {
    @Published var sourceFile: MediaFile?
    @Published var trimStart: Double = 0
    @Published var trimEnd: Double = 0
    @Published var cutType: TrimCutType = .fast
    @Published var format: OutputFormat = .mp4
    @Published var isProbing = false
    @Published var errorMessage: String?
    @Published var conversionState: ConversionState?
    @Published var previewImage: NSImage?

    private let ffprobe = FFprobeService()
    private let queue = JobQueue(maxConcurrent: AppSettings.shared.maxConcurrentConversions)
    private var currentJobID: UUID?

    init() {
        format = AppSettings.shared.defaultOutputFormat
    }

    private var previewSourceURL: URL?
    private var isGeneratingPreview = false
    private var pendingPreviewTime: Double?

    /// Met à jour l'aperçu vidéo pour qu'il suive la position du début ou de
    /// la fin pendant qu'on les déplace. Les demandes sont fusionnées : une
    /// seule extraction d'image à la fois, toujours la plus récente demandée.
    func updatePreview(at time: Double) {
        guard previewSourceURL != nil else { return }
        pendingPreviewTime = time
        guard !isGeneratingPreview else { return }
        generateNextPreview()
    }

    private func generateNextPreview() {
        guard let time = pendingPreviewTime, let url = previewSourceURL else { return }
        pendingPreviewTime = nil
        isGeneratingPreview = true

        Task.detached {
            let image = VideoFrameGrabber.frame(from: url, at: time)
            await MainActor.run { [weak self] in
                guard let self else { return }
                if let image { self.previewImage = image }
                self.isGeneratingPreview = false
                self.generateNextPreview()
            }
        }
    }

    func chooseVideo() {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        panel.canChooseFiles = true
        panel.allowedContentTypes = VideoFileScanner.acceptedContentTypes

        guard panel.runModal() == .OK, let url = panel.url else { return }
        load(url: url)
    }

    func loadVideo(url: URL) {
        load(url: url)
    }

    func reset() {
        if let id = currentJobID, conversionState?.isActive == true {
            Task { await queue.cancel(jobID: id) }
        }
        sourceFile = nil
        conversionState = nil
        currentJobID = nil
        errorMessage = nil
        previewImage = nil
        previewSourceURL = nil
        pendingPreviewTime = nil
    }

    func trim() {
        guard let file = sourceFile, trimEnd > trimStart else { return }
        errorMessage = nil
        let preset = TrimPreset(range: trimStart...trimEnd, cutType: cutType, format: format)
        let job = ConversionJob(source: file, operation: .trim(preset))
        currentJobID = job.id

        Task {
            let stream = await queue.run(job: job)
            for await state in stream {
                conversionState = state
            }
        }
    }

    func cancel() {
        guard let id = currentJobID else { return }
        Task { await queue.cancel(jobID: id) }
    }

    func revealInFinder(_ url: URL) {
        NSWorkspace.shared.activateFileViewerSelecting([url])
    }

    private func load(url: URL) {
        errorMessage = nil
        isProbing = true
        let service = ffprobe

        Task {
            do {
                let file = try await Task.detached { try service.probe(url: url) }.value
                sourceFile = file
                trimStart = 0
                trimEnd = file.duration
                conversionState = nil
                previewImage = nil
                previewSourceURL = url
                updatePreview(at: 0)
            } catch FFprobeError.binaryNotFound {
                errorMessage = "FFmpeg n'est pas encore inclus dans cette version de test."
            } catch {
                errorMessage = "Ce fichier est illisible ou incomplet."
            }
            isProbing = false
        }
    }
}
