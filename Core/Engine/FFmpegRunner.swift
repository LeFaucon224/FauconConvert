import Foundation

enum FFmpegRunnerError: Error {
    case binaryNotFound
    case cancelled
    case failed(String)
}

/// Lance un processus FFmpeg (jamais via un shell), lit sa progression via
/// `-progress pipe:1 -nostats`, et sait l'arrêter : SIGTERM puis SIGKILL
/// après 3 secondes si besoin.
final class FFmpegRunner: @unchecked Sendable {
    static func defaultBinaryURL() -> URL {
        Bundle.main.bundleURL.appendingPathComponent("Contents/Helpers/ffmpeg")
    }

    private let binaryURL: URL
    private let process = Process()
    private let lock = NSLock()
    private var cancelled = false

    init(binaryURL: URL = FFmpegRunner.defaultBinaryURL()) {
        self.binaryURL = binaryURL
    }

    func run(arguments: [String], totalDuration: TimeInterval, onProgress: @escaping @Sendable (Double) -> Void) async throws {
        guard FileManager.default.fileExists(atPath: binaryURL.path) else {
            throw FFmpegRunnerError.binaryNotFound
        }

        process.executableURL = binaryURL
        process.arguments = arguments + ["-progress", "pipe:1", "-nostats"]

        let progressPipe = Pipe()
        let errorPipe = Pipe()
        process.standardOutput = progressPipe
        process.standardError = errorPipe

        var buffer = ""
        progressPipe.fileHandleForReading.readabilityHandler = { handle in
            let data = handle.availableData
            guard !data.isEmpty, let chunk = String(data: data, encoding: .utf8) else { return }
            buffer += chunk
            while let newline = buffer.firstIndex(of: "\n") {
                let line = String(buffer[buffer.startIndex..<newline])
                buffer.removeSubrange(buffer.startIndex...newline)
                guard line.hasPrefix("out_time_us=") else { continue }
                let value = line.dropFirst("out_time_us=".count)
                guard let micros = Double(value), totalDuration > 0 else { continue }
                let fraction = min(max(micros / 1_000_000 / totalDuration, 0), 1)
                onProgress(fraction)
            }
        }

        try process.run()

        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            process.terminationHandler = { _ in continuation.resume() }
        }
        progressPipe.fileHandleForReading.readabilityHandler = nil

        let wasCancelled = lock.withLock { cancelled }
        if wasCancelled {
            throw FFmpegRunnerError.cancelled
        }

        guard process.terminationStatus == 0 else {
            let errorData = errorPipe.fileHandleForReading.readDataToEndOfFile()
            let message = String(data: errorData, encoding: .utf8) ?? "erreur inconnue"
            throw FFmpegRunnerError.failed(message)
        }
    }

    /// SIGTERM, puis SIGKILL après 3 secondes si le processus ne s'est pas arrêté.
    func cancel() {
        lock.withLock { cancelled = true }
        guard process.isRunning else { return }
        process.terminate()
        let pid = process.processIdentifier
        DispatchQueue.global().asyncAfter(deadline: .now() + 3) { [weak process] in
            guard let process, process.isRunning else { return }
            kill(pid, SIGKILL)
        }
    }
}

private extension NSLock {
    func withLock<T>(_ body: () -> T) -> T {
        lock()
        defer { unlock() }
        return body()
    }
}
