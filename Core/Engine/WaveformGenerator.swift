import Foundation

enum WaveformError: Error {
    case binaryNotFound
    case decodingFailed
}

/// Décode une piste son en PCM basse résolution (8 kHz, mono) via FFmpeg,
/// puis calcule une amplitude par petite tranche pour dessiner la forme
/// d'onde sans garder tout l'audio en mémoire à pleine qualité.
enum WaveformGenerator {
    static func peaks(for url: URL, trackIndex: Int, sampleCount: Int = 200) throws -> [Float] {
        let binaryURL = FFmpegRunner.defaultBinaryURL()
        guard FileManager.default.fileExists(atPath: binaryURL.path) else {
            throw WaveformError.binaryNotFound
        }
        QuarantineRemover.clearQuarantine(at: binaryURL)

        let process = Process()
        process.executableURL = binaryURL
        process.arguments = [
            "-v", "error",
            "-i", url.path,
            "-map", "0:a:\(trackIndex)",
            "-ac", "1",
            "-ar", "8000",
            "-f", "s16le",
            "pipe:1",
        ]

        let outputPipe = Pipe()
        process.standardOutput = outputPipe
        process.standardError = Pipe()

        try process.run()
        let data = outputPipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()

        guard process.terminationStatus == 0, !data.isEmpty else {
            throw WaveformError.decodingFailed
        }

        return try peaks(fromPCM16Data: data, sampleCount: sampleCount)
    }

    /// Partie pure, testable sans FFmpeg : réduit des échantillons PCM 16
    /// bits (entrelacement mono) en `sampleCount` amplitudes maximales.
    static func peaks(fromPCM16Data data: Data, sampleCount: Int) throws -> [Float] {
        let sampleStride = MemoryLayout<Int16>.size
        let totalSamples = data.count / sampleStride
        guard totalSamples > 0, sampleCount > 0 else { throw WaveformError.decodingFailed }

        let samplesPerBucket = max(1, totalSamples / sampleCount)
        var result: [Float] = []
        result.reserveCapacity(sampleCount)

        // Int32 pour éviter un débordement : abs(Int16.min) ne tient pas sur 16 bits.
        let fullScale = Float(Int32(Int16.max) + 1)
        data.withUnsafeBytes { (rawBuffer: UnsafeRawBufferPointer) in
            let samples = rawBuffer.bindMemory(to: Int16.self)
            var index = 0
            while index < totalSamples, result.count < sampleCount {
                let end = min(index + samplesPerBucket, totalSamples)
                var peak: Int32 = 0
                for i in index..<end {
                    peak = max(peak, abs(Int32(samples[i])))
                }
                result.append(Float(peak) / fullScale)
                index = end
            }
        }

        return result
    }
}
