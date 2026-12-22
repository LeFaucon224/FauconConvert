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

        let outputDirectory = OutputNamer.defaultVideoOutputDirectory()
        let baseName = (job.source.name as NSString).deletingPathExtension
        let finalURL = OutputNamer.availableURL(
            baseName: baseName,
            extension: job.preset.format.fileExtension,
            in: outputDirectory
        )
        let tempURL = OutputNamer.temporaryURL(for: finalURL)

        guard hasEnoughSpace(for: job.source.fileSize, at: outputDirectory) else {
            continuation.yield(.failed(message: "Il manque de la place sur le disque. Libérez de la place ou changez de dossier."))
            continuation.finish()
            return
        }

        let plan: CommandBuilder.Plan
        do {
            plan = try CommandBuilder.plan(for: job.source, preset: job.preset, outputURL: tempURL)
        } catch {
            continuation.yield(.failed(message: "Ce format n'est pas encore pris en charge."))
            continuation.finish()
            return
        }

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
        } catch FFmpegRunnerError.cancelled {
            try? FileManager.default.removeItem(at: tempURL)
            continuation.yield(.cancelled)
        } catch FFmpegRunnerError.binaryNotFound {
            try? FileManager.default.removeItem(at: tempURL)
            continuation.yield(.failed(message: "FFmpeg n'est pas encore inclus dans cette version de test."))
        } catch FFmpegRunnerError.failed(let detail) {
            try? FileManager.default.removeItem(at: tempURL)
            let summary = "La conversion a échoué. Réessayez avec un autre codec."
            let relevantLines = detail
                .split(separator: "\n")
                .filter { !$0.isEmpty }
                .suffix(5)
                .joined(separator: "\n")
            continuation.yield(.failed(message: "\(summary)\n\nDétails : \(relevantLines.isEmpty ? detail : relevantLines)"))
        } catch {
            try? FileManager.default.removeItem(at: tempURL)
            continuation.yield(.failed(message: "La conversion a échoué. Réessayez avec un autre codec.\n\nDétails : \(error.localizedDescription)"))
        }

        continuation.finish()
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
