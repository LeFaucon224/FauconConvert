import AppKit
import AVFoundation
import UniformTypeIdentifiers

@MainActor
final class ExtractAudioViewModel: ObservableObject {
    @Published var sourceFile: MediaFile?
    @Published var preset = AudioOutputPreset()
    @Published var trimStart: Double = 0
    @Published var trimEnd: Double = 0
    @Published var waveformPeaks: [Float] = []
    @Published var isProbing = false
    @Published var isGeneratingWaveform = false
    @Published var isPreviewing = false
    @Published var errorMessage: String?
    @Published var conversionState: ConversionState?

    private let ffprobe = FFprobeService()
    private let queue = JobQueue(maxConcurrent: AppSettings.shared.maxConcurrentConversions)
    private var currentJobID: UUID?
    private var previewPlayer: AVPlayer?
    private var previewEndObserver: Any?

    var hasAudio: Bool { sourceFile?.hasAudio == true }

    var keptDurationText: String {
        let seconds = max(trimEnd - trimStart, 0)
        let minutes = Int(seconds) / 60
        let remaining = Int(seconds) % 60
        if minutes > 0 {
            return "\(minutes) min \(remaining) s gardées"
        }
        return "\(remaining) s gardées"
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
        stopPreview()
        if let id = currentJobID, conversionState?.isActive == true {
            Task { await queue.cancel(jobID: id) }
        }
        sourceFile = nil
        waveformPeaks = []
        conversionState = nil
        currentJobID = nil
        errorMessage = nil
        preset = AudioOutputPreset()
    }

    func extract() {
        guard let file = sourceFile, trimEnd > trimStart else { return }
        errorMessage = nil
        let job = ConversionJob(source: file, operation: .extractAudio(preset, trimRange: trimStart...trimEnd))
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

    func selectTrack(_ index: Int) {
        guard let file = sourceFile else { return }
        preset.trackIndex = index
        Task { await generateWaveform(for: file) }
    }

    func revealInFinder(_ url: URL) {
        NSWorkspace.shared.activateFileViewerSelecting([url])
    }

    /// Joue la partie sélectionnée, et s'arrête toute seule à la fin.
    func togglePreview() {
        if isPreviewing {
            stopPreview()
            return
        }
        guard let file = sourceFile else { return }
        let player = AVPlayer(url: file.url)
        previewPlayer = player
        player.seek(to: CMTime(seconds: trimStart, preferredTimescale: 600))
        player.play()
        isPreviewing = true

        previewEndObserver = player.addBoundaryTimeObserver(
            forTimes: [NSValue(time: CMTime(seconds: trimEnd, preferredTimescale: 600))],
            queue: .main
        ) { [weak self] in
            self?.stopPreview()
        }
    }

    private func stopPreview() {
        previewPlayer?.pause()
        if let observer = previewEndObserver {
            previewPlayer?.removeTimeObserver(observer)
        }
        previewEndObserver = nil
        previewPlayer = nil
        isPreviewing = false
    }

    private func load(url: URL) {
        stopPreview()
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
                preset.trackIndex = 0
                if file.hasAudio {
                    await generateWaveform(for: file)
                }
            } catch FFprobeError.binaryNotFound {
                errorMessage = "FFmpeg n'est pas encore inclus dans cette version de test."
            } catch {
                errorMessage = "Ce fichier est illisible ou incomplet."
            }
            isProbing = false
        }
    }

    private func generateWaveform(for file: MediaFile) async {
        isGeneratingWaveform = true
        let url = file.url
        let trackIndex = preset.trackIndex
        waveformPeaks = (try? await Task.detached { try WaveformGenerator.peaks(for: url, trackIndex: trackIndex) }.value) ?? []
        isGeneratingWaveform = false
    }
}
