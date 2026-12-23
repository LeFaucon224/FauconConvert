import AVFoundation
import AppKit

/// Extrait une image de la vidéo à un instant donné, pour l'aperçu en direct
/// pendant le découpage (RG « aperçu du découpage »).
enum VideoFrameGrabber {
    /// Synchrone : à appeler depuis une tâche détachée, jamais sur le fil
    /// principal. Recrée l'asset à chaque appel pour ne faire traverser la
    /// frontière de concurrence qu'à des types Sendable (URL, Double).
    static func frame(from url: URL, at time: Double) -> NSImage? {
        let asset = AVURLAsset(url: url)
        let generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true
        generator.requestedTimeToleranceBefore = .zero
        generator.requestedTimeToleranceAfter = .zero
        generator.maximumSize = CGSize(width: 960, height: 960)

        let cmTime = CMTime(seconds: max(time, 0), preferredTimescale: 600)
        guard let cgImage = try? generator.copyCGImage(at: cmTime, actualTime: nil) else { return nil }
        return NSImage(cgImage: cgImage, size: .zero)
    }
}
