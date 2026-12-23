import AppKit
import Foundation

/// Sépare l'interface de FFmpeg : l'interface ajoute des tâches ici et
/// observe leur état, le moteur (FFmpegRunner) s'exécute dans des processus
/// séparés. RG6 : 1 à 4 conversions en même temps (1 par défaut sur Mac
/// Intel, 2 sur Apple Silicon). RG7 : l'échec d'une vidéo n'arrête pas les
/// autres, chaque tâche a son propre processus et son propre résultat.
actor JobQueue {
    private struct PendingJob {
        let job: ConversionJob
        let continuation: AsyncStream<ConversionState>.Continuation
    }

    private var maxConcurrent: Int
    private var activeJobIDs: Set<UUID> = []
    private var pendingQueue: [PendingJob] = []
    private var runners: [UUID: FFmpegRunner] = [:]
    private var continuations: [UUID: AsyncStream<ConversionState>.Continuation] = [:]
    private var lastProgress: [UUID: Double] = [:]
    private var pausedJobIDs: Set<UUID> = []

    init(maxConcurrent: Int = JobQueue.defaultConcurrency()) {
        self.maxConcurrent = max(1, min(4, maxConcurrent))
    }

    static func defaultConcurrency() -> Int {
        #if arch(arm64)
        return 2
        #else
        return 1
        #endif
    }

    func setMaxConcurrent(_ value: Int) {
        maxConcurrent = max(1, min(4, value))
        startPendingIfPossible()
    }

    func run(job: ConversionJob) -> AsyncStream<ConversionState> {
        AsyncStream { continuation in
            continuation.yield(.waiting)
            pendingQueue.append(PendingJob(job: job, continuation: continuation))
            startPendingIfPossible()
        }
    }

    func cancel(jobID: UUID) {
        if let runner = runners[jobID] {
            runner.cancel()
            return
        }
        if let index = pendingQueue.firstIndex(where: { $0.job.id == jobID }) {
            let removed = pendingQueue.remove(at: index)
            removed.continuation.yield(.cancelled)
            removed.continuation.finish()
        }
    }

    func pause(jobID: UUID) {
        guard let runner = runners[jobID] else { return }
        pausedJobIDs.insert(jobID)
        runner.pause()
        continuations[jobID]?.yield(.paused(progress: lastProgress[jobID] ?? 0))
    }

    func resume(jobID: UUID) {
        guard let runner = runners[jobID] else { return }
        pausedJobIDs.remove(jobID)
        runner.resume()
        continuations[jobID]?.yield(.running(progress: lastProgress[jobID] ?? 0))
    }

    private func startPendingIfPossible() {
        while activeJobIDs.count < maxConcurrent, !pendingQueue.isEmpty {
            let next = pendingQueue.removeFirst()
            activeJobIDs.insert(next.job.id)
            Task {
                await self.runAndCleanup(next)
            }
        }
    }

    private func runAndCleanup(_ pending: PendingJob) async {
        await execute(job: pending.job, continuation: pending.continuation)
        activeJobIDs.remove(pending.job.id)
        startPendingIfPossible()
    }

    nonisolated private func reportProgress(jobID: UUID, fraction: Double) {
        Task { await self.recordProgress(jobID: jobID, fraction: fraction) }
    }

    private func recordProgress(jobID: UUID, fraction: Double) {
        lastProgress[jobID] = fraction
        guard !pausedJobIDs.contains(jobID) else { return }
        continuations[jobID]?.yield(.running(progress: fraction))
    }

    private func execute(job: ConversionJob, continuation: AsyncStream<ConversionState>.Continuation) async {
        continuations[job.id] = continuation
        defer {
            continuations[job.id] = nil
            lastProgress[job.id] = nil
            pausedJobIDs.remove(job.id)
        }

        let outputDirectory = await job.operation.outputDirectory
        let finalURL = OutputNamer.availableURL(
            baseName: job.operation.baseName(for: job.source),
            extension: job.operation.fileExtension(for: job.source),
            in: outputDirectory
        )
        let tempURL = OutputNamer.temporaryURL(for: finalURL)

        guard hasEnoughSpace(for: job.source.fileSize, at: outputDirectory) else {
            continuation.yield(.failed(message: "Il manque de la place sur le disque. Libérez de la place ou changez de dossier."))
            continuation.finish()
            return
        }

        let plan = job.operation.plan(for: job.source, outputURL: tempURL)

        let runner = FFmpegRunner()
        runners[job.id] = runner
        defer { runners[job.id] = nil }

        let activity = ProcessInfo.processInfo.beginActivity(
            options: [.idleSystemSleepDisabled, .userInitiated],
            reason: "Conversion vidéo en cours"
        )
        defer { ProcessInfo.processInfo.endActivity(activity) }

        continuation.yield(.running(progress: 0))

        do {
            let jobID = job.id
            try await runner.run(arguments: plan.arguments, totalDuration: job.source.duration) { [weak self] fraction in
                self?.reportProgress(jobID: jobID, fraction: fraction)
            }
            try FileManager.default.moveItem(at: tempURL, to: finalURL)
            copyCreationDate(from: job.source.url, to: finalURL)
            continuation.yield(.completed(outputURL: finalURL))
            await recordHistory(for: job, state: .completed, outputURL: finalURL, errorMessage: nil)
        } catch FFmpegRunnerError.cancelled {
            try? FileManager.default.removeItem(at: tempURL)
            continuation.yield(.cancelled)
            await recordHistory(for: job, state: .cancelled, outputURL: nil, errorMessage: nil)
        } catch FFmpegRunnerError.binaryNotFound {
            try? FileManager.default.removeItem(at: tempURL)
            let message = "FFmpeg n'est pas encore inclus dans cette version de test."
            continuation.yield(.failed(message: message))
            await recordHistory(for: job, state: .failed, outputURL: nil, errorMessage: message)
        } catch FFmpegRunnerError.failed(let detail) {
            try? FileManager.default.removeItem(at: tempURL)
            let summary = "La conversion a échoué. Réessayez avec un autre codec."
            let relevantLines = detail
                .split(separator: "\n")
                .filter { !$0.isEmpty }
                .suffix(5)
                .joined(separator: "\n")
            let message = "\(summary)\n\nDétails : \(relevantLines.isEmpty ? detail : relevantLines)"
            continuation.yield(.failed(message: message))
            await recordHistory(for: job, state: .failed, outputURL: nil, errorMessage: message)
        } catch {
            try? FileManager.default.removeItem(at: tempURL)
            let message = "La conversion a échoué. Réessayez avec un autre codec.\n\nDétails : \(error.localizedDescription)"
            continuation.yield(.failed(message: message))
            await recordHistory(for: job, state: .failed, outputURL: nil, errorMessage: message)
        }

        continuation.finish()
    }

    private func recordHistory(for job: ConversionJob, state: HistoryState, outputURL: URL?, errorMessage: String?) async {
        let entry = HistoryEntry(
            id: UUID(),
            date: Date(),
            fileName: job.source.name,
            operationLabel: job.operation.historyLabel(for: job.source),
            sizeBefore: job.source.fileSize,
            sizeAfter: outputURL.flatMap(fileSize(at:)),
            state: state,
            sourceURL: job.source.url,
            outputURL: outputURL,
            operation: job.operation,
            errorMessage: errorMessage
        )
        await HistoryStore.shared.record(entry)

        guard state == .completed else { return }
        await MainActor.run {
            if AppSettings.shared.showNotificationOnCompletion {
                NotificationService.notifyCompletion(
                    title: "Conversion terminée",
                    body: "\(job.source.name) · \(job.operation.historyLabel(for: job.source))"
                )
            }
            if AppSettings.shared.openFolderOnCompletion, let outputURL {
                NSWorkspace.shared.activateFileViewerSelecting([outputURL])
            }
        }
    }

    private func fileSize(at url: URL) -> Int64? {
        try? FileManager.default.attributesOfItem(atPath: url.path)[.size] as? Int64
    }

    private func hasEnoughSpace(for sourceSize: Int64, at url: URL) -> Bool {
        guard let values = try? url.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey]),
              let available = values.volumeAvailableCapacityForImportantUsage else {
            return true
        }
        return available > sourceSize
    }

    private func copyCreationDate(from sourceURL: URL, to destinationURL: URL) {
        guard let values = try? sourceURL.resourceValues(forKeys: [.creationDateKey]),
              let creationDate = values.creationDate else { return }
        var destination = destinationURL
        var resourceValues = URLResourceValues()
        resourceValues.creationDate = creationDate
        try? destination.setResourceValues(resourceValues)
    }
}
