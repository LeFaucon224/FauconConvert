import Foundation

struct MergePreset: Equatable {
    var format: OutputFormat = .mp4
    var resolution: VideoResolution = .fullHD
    var videoCodec: VideoCodecChoice = .h264
    var outputName: String = "Fusion"
}

enum MergeCompatibility {
    /// Même codec, même taille, même cadence : assemblage direct possible.
    static func canConcatenateDirectly(_ sources: [MediaFile]) -> Bool {
        guard let first = sources.first else { return false }
        return sources.allSatisfy {
            $0.videoCodec == first.videoCodec &&
                $0.width == first.width &&
                $0.height == first.height &&
                abs($0.frameRate - first.frameRate) < 0.1
        }
    }

    /// La vidéo (parmi plusieurs) dont la résolution diffère de la première, s'il y en a une.
    static func firstMismatchedSize(_ sources: [MediaFile]) -> MediaFile? {
        guard let first = sources.first else { return nil }
        return sources.first { $0.width != first.width || $0.height != first.height }
    }
}
