import Foundation

/// Calcule la taille visée et le débit vidéo correspondant, pour afficher une
/// estimation avant de lancer et pour construire la commande FFmpeg.
/// Taille visée : débit vidéo = (taille × 8 ÷ durée) − débit du son, avec 3 % de marge.
enum CompressionEstimator {
    private static let assumedAudioBitrateBitsPerSecond = 256_000.0
    private static let minimumVideoBitrateBitsPerSecond = 150_000.0

    static func estimatedOutputSize(for source: MediaFile, preset: CompressionPreset) -> Int64 {
        if let megabytes = preset.targetMegabytes {
            return Int64(megabytes) * 1_000_000
        }
        if let level = preset.level {
            let fraction = Double(100 - level.reductionPercent) / 100
            return Int64(Double(source.fileSize) * fraction)
        }
        return source.fileSize
    }

    static func targetVideoBitrateBitsPerSecond(for source: MediaFile, preset: CompressionPreset) -> Double {
        let targetBytes = estimatedOutputSize(for: source, preset: preset)
        let targetBits = Double(targetBytes) * 8
        let audioBits = source.hasAudio ? assumedAudioBitrateBitsPerSecond : 0
        let duration = max(source.duration, 1)
        let rawBitrate = (targetBits / duration) - audioBits
        let withMargin = rawBitrate * 0.97
        return max(withMargin, minimumVideoBitrateBitsPerSecond)
    }

    /// Repère si la taille demandée donnerait une image trop dégradée (peu de
    /// bits par pixel), pour proposer une résolution plus basse.
    static func isLikelyTooDegraded(for source: MediaFile, preset: CompressionPreset) -> Bool {
        guard source.width > 0, source.height > 0, source.frameRate > 0 else { return false }
        let bitrate = targetVideoBitrateBitsPerSecond(for: source, preset: preset)
        let pixelsPerSecond = Double(source.width * source.height) * source.frameRate
        let bitsPerPixel = bitrate / pixelsPerSecond
        return bitsPerPixel < 0.03
    }
}
