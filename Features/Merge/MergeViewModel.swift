import AppKit
import UniformTypeIdentifiers

@MainActor
final class MergeViewModel: ObservableObject {
    @Published var sources: [MediaFile] = []
    @Published var preset = MergePreset()
    @Published var isProbing = false
    @Published var errorMessage: String?
    @Published var conversionState: ConversionState?

    private let ffprobe = FFprobeService()
    private var runner: FFmpegRunner?

    init() {
        preset.format = AppSettings.shared.defaultOutputFormat
    }

    var canStart: Bool { sources.count >= 2 }
    var canConcatenateDirectly: Bool { MergeCompatibility.canConcatenateDirectly(sources) }
    var mismatchedSize: MediaFile? { MergeCompatibility.firstMismatchedSize(sources) }
    var totalDuration: Double { sources.reduce(0) { $0 + $1.duration } }

    func startTime(at index: Int) -> Double {
        sources.prefix(index).reduce(0) { $0 + $1.duration }
    }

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

        Task {
            for url in videoURLs {
                do {
                    let file = try await Task.detached { try service.probe(url: url) }.value
                    sources.append(file)
                } catch {
                    continue
                }
            }
            if preset.outputName.isEmpty, let first = sources.first {
                preset.outputName = (first.name as NSString).deletingPathExtension
            }
            isProbing = false
        }
    }

    func move(fromOffsets: IndexSet, toOffset: Int) {
        sources.move(fromOffsets: fromOffsets, toOffset: toOffset)
    }

    func removeSource(at index: Int) {
        guard sources.indices.contains(index) else { return }
        sources.remove(at: index)
    }

    func revealInFinder(_ url: URL) {
        NSWorkspace.shared.activateFileViewerSelecting([url])
    }

    func merge() {
        guard canStart else { return }
        errorMessage = nil
        conversionState = .waiting

        let currentSources = sources
        let currentPreset = preset
        let runner = FFmpegRunner()
        self.runner = runner

        Task {
            let outputDirectory = OutputNamer.defaultVideoOutputDirectory()
            let baseName = currentPreset.outputName.isEmpty ? "Fusion" : currentPreset.outputName
            let finalURL = OutputNamer.availableURL(
                baseName: baseName,
                extension: currentPreset.format.fileExtension,
                in: outputDirectory
            )
            let tempURL = OutputNamer.temporaryURL(for: finalURL)
            let concatListURL = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".txt")
            defer { try? FileManager.default.removeItem(at: concatListURL) }

            let plan = CommandBuilder.mergePlan(
                sources: currentSources,
                preset: currentPreset,
                outputURL: tempURL,
                concatListURL: concatListURL
            )
            let totalDuration = currentSources.reduce(0) { $0 + $1.duration }

            let activity = ProcessInfo.processInfo.beginActivity(
                options: [.idleSystemSleepDisabled, .userInitiated],
                reason: "Fusion de vidéos en cours"
            )
            defer { ProcessInfo.processInfo.endActivity(activity) }

            conversionState = .running(progress: 0)

            do {
                try await runner.run(arguments: plan.arguments, totalDuration: totalDuration) { fraction in
                    Task { @MainActor in self.conversionState = .running(progress: fraction) }
                }
                try FileManager.default.moveItem(at: tempURL, to: finalURL)
                conversionState = .completed(outputURL: finalURL)
                recordHistory(state: .completed, sources: currentSources, outputURL: finalURL, errorMessage: nil)
                if AppSettings.shared.showNotificationOnCompletion {
                    NotificationService.notifyCompletion(
                        title: "Fusion terminée",
                        body: finalURL.lastPathComponent
                    )
                }
                if AppSettings.shared.openFolderOnCompletion {
                    NSWorkspace.shared.activateFileViewerSelecting([finalURL])
                }
            } catch FFmpegRunnerError.cancelled {
                try? FileManager.default.removeItem(at: tempURL)
                conversionState = .cancelled
                recordHistory(state: .cancelled, sources: currentSources, outputURL: nil, errorMessage: nil)
            } catch FFmpegRunnerError.binaryNotFound {
                try? FileManager.default.removeItem(at: tempURL)
                let message = "FFmpeg n'est pas encore inclus dans cette version de test."
                conversionState = .failed(message: message)
                recordHistory(state: .failed, sources: currentSources, outputURL: nil, errorMessage: message)
            } catch FFmpegRunnerError.failed(let detail) {
                try? FileManager.default.removeItem(at: tempURL)
                let summary = "La fusion a échoué. Réessayez avec un autre format."
                let relevantLines = detail.split(separator: "\n").filter { !$0.isEmpty }.suffix(5).joined(separator: "\n")
                let message = "\(summary)\n\nDétails : \(relevantLines.isEmpty ? detail : relevantLines)"
                conversionState = .failed(message: message)
                recordHistory(state: .failed, sources: currentSources, outputURL: nil, errorMessage: message)
            } catch {
                let message = "La fusion a échoué.\n\nDétails : \(error.localizedDescription)"
                try? FileManager.default.removeItem(at: tempURL)
                conversionState = .failed(message: message)
                recordHistory(state: .failed, sources: currentSources, outputURL: nil, errorMessage: message)
            }
        }
    }

    /// Pas d'opération « refaire » proposée pour une fusion : il faudrait
    /// re-choisir les N vidéos sources dans le bon ordre.
    private func recordHistory(state: HistoryState, sources: [MediaFile], outputURL: URL?, errorMessage: String?) {
        let totalBefore = sources.reduce(Int64(0)) { $0 + $1.fileSize }
        let sizeAfter = outputURL.flatMap { try? FileManager.default.attributesOfItem(atPath: $0.path)[.size] as? Int64 }
        let entry = HistoryEntry(
            id: UUID(),
            date: Date(),
            fileName: preset.outputName.isEmpty ? "Fusion" : preset.outputName,
            operationLabel: "Fusion de \(sources.count) vidéos",
            sizeBefore: totalBefore,
            sizeAfter: sizeAfter,
            state: state,
            sourceURL: nil,
            outputURL: outputURL,
            operation: nil,
            errorMessage: errorMessage
        )
        HistoryStore.shared.record(entry)
    }

    func cancel() {
        runner?.cancel()
    }
}
