import AppKit
import UniformTypeIdentifiers

@MainActor
final class ConvertViewModel: ObservableObject {
    @Published var probedFile: MediaFile?
    @Published var errorMessage: String?
    @Published var isProbing = false
    @Published var preset = OutputPreset()
    @Published var conversionState: ConversionState?

    private let ffprobe = FFprobeService()
    private let queue = JobQueue()
    private var currentJobID: UUID?

    private static let acceptedExtensions = [
        "mov", "mp4", "m4v", "mkv", "avi", "webm", "flv", "wmv", "3gp", "mpg", "ts",
    ]

    var isConverting: Bool {
        switch conversionState {
        case .waiting, .running: return true
        default: return false
        }
    }

    func chooseVideo() {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        panel.canChooseFiles = true
        panel.allowedContentTypes = Self.acceptedExtensions.map { UTType(filenameExtension: $0) ?? .data }

        guard panel.runModal() == .OK, let url = panel.url else { return }
        probe(url: url)
    }

    func reset() {
        if isConverting, let id = currentJobID {
            Task { await queue.cancel(jobID: id) }
        }
        probedFile = nil
        errorMessage = nil
        conversionState = nil
        currentJobID = nil
    }

    func convert() {
        guard let file = probedFile else { return }
        errorMessage = nil
        let job = ConversionJob(source: file, preset: preset)
        currentJobID = job.id

        Task {
            let stream = await queue.run(job: job)
            for await state in stream {
                conversionState = state
            }
        }
    }

    func cancelConversion() {
        guard let id = currentJobID else { return }
        Task { await queue.cancel(jobID: id) }
    }

    func revealInFinder(_ url: URL) {
        NSWorkspace.shared.activateFileViewerSelecting([url])
    }

    private func probe(url: URL) {
        errorMessage = nil
        isProbing = true
        let service = ffprobe

        Task {
            do {
                let file = try await Task.detached { try service.probe(url: url) }.value
                probedFile = file
                conversionState = nil
            } catch FFprobeError.binaryNotFound {
                errorMessage = "FFmpeg n'est pas encore inclus dans cette version de test."
            } catch {
                errorMessage = "Ce fichier est illisible ou incomplet."
            }
            isProbing = false
        }
    }
}
