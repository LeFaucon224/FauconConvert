import Foundation

/// Sépare l'interface de FFmpeg : l'interface ajoute des tâches ici et
/// observe leur état, le moteur (FFmpegRunner) s'exécute dans des processus
/// séparés. Une étape suivante du plan ajoutera plusieurs conversions à la fois.
actor JobQueue {
    private var runners: [UUID: FFmpegRunner] = [:]

    func run(job: ConversionJob) -> AsyncStream<ConversionState> {
        AsyncStream { continuation in
            continuation.yield(.waiting)
            Task {
                await self.execute(job: job, continuation: continuation)
            }
        }
    }

    func cancel(jobID: UUID) {
        runners[jobID]?.cancel()
    }

    private func execute(job: ConversionJob, continuation: AsyncStream<ConversionState>.Continuation) async {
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

        let activity = ProcessInfo.processInfo.beginActivity(
            options: [.idleSystemSleepDisabled, .userInitiated],
            reason: "Conversion vidéo en cours"
        )
        defer { ProcessInfo.processInfo.endActivity(activity) }

        continuation.yield(.running(progress: 0))

        do {
            try await runner.run(arguments: plan.arguments, totalDuration: job.source.duration) { fraction in
                continuation.yield(.running(progress: fraction))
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

        runners[job.id] = nil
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
