import Foundation

/// Construit le tableau d'arguments FFmpeg pour une conversion, sans jamais
/// passer par un shell. Décide seul de la conversion directe (copie, sans
/// recompression) ou de la recompression, selon RG « conversion directe ».
enum CommandBuilder {
    struct Plan {
        let arguments: [String]
        let isDirectCopy: Bool
    }

    enum BuilderError: Error {
        case unsupportedFormat
    }

    static func plan(for source: MediaFile, preset: OutputPreset, outputURL: URL) throws -> Plan {
        switch preset.format {
        case .mp4:
            return mp4Plan(source: source, preset: preset, outputURL: outputURL)
        case .mov, .mkv, .webm, .avi, .gif:
            throw BuilderError.unsupportedFormat
        }
    }

    private static let mp4CompatibleVideoCodecs: Set<String> = ["h264", "hevc"]
    private static let aacCodecs: Set<String> = ["aac"]

    private static func mp4Plan(source: MediaFile, preset: OutputPreset, outputURL: URL) -> Plan {
        let path = outputURL.path
        let videoIsCompatible = mp4CompatibleVideoCodecs.contains(source.videoCodec ?? "")

        if preset.useDirectCopyWhenPossible && videoIsCompatible {
            var args = ["-y", "-i", source.url.path, "-map", "0:v:0"]
            let audioIsCompatible = !source.hasAudio || source.audioTracks.allSatisfy { aacCodecs.contains($0.codec) }

            if source.hasAudio {
                args += ["-map", "0:a?"]
            }
            if audioIsCompatible {
                args += ["-c", "copy"]
            } else {
                args += ["-c:v", "copy", "-c:a", "aac_at", "-b:a", "256k"]
            }
            if source.videoCodec == "hevc" {
                args += ["-tag:v", "hvc1"]
            }
            args += ["-movflags", "+faststart", path]
            return Plan(arguments: args, isDirectCopy: true)
        }

        var args = ["-y", "-i", source.url.path, "-map", "0:v:0"]
        if source.hasAudio {
            args += ["-map", "0:a?"]
        }

        let targetHeight = effectiveHeight(source: source, resolution: preset.resolution)

        switch preset.videoCodec {
        case .h264:
            args += ["-c:v", "h264_videotoolbox", "-allow_sw", "1", "-pix_fmt", "yuv420p"]
        case .h265:
            args += ["-c:v", "hevc_videotoolbox", "-allow_sw", "1", "-tag:v", "hvc1"]
        }
        args += ["-b:v", bitrate(forHeight: targetHeight)]

        if let scale = scaleFilter(source: source, resolution: preset.resolution) {
            args += ["-vf", scale]
        }
        if source.hasAudio {
            args += ["-c:a", "aac_at", "-b:a", "256k"]
        }
        args += ["-movflags", "+faststart", path]
        return Plan(arguments: args, isDirectCopy: false)
    }

    /// L'image n'est jamais agrandie au-delà de sa taille d'origine.
    private static func scaleFilter(source: MediaFile, resolution: VideoResolution) -> String? {
        guard let targetHeight = resolution.targetHeight, source.height > targetHeight else { return nil }
        return "scale=-2:\(targetHeight)"
    }

    private static func effectiveHeight(source: MediaFile, resolution: VideoResolution) -> Int {
        guard let targetHeight = resolution.targetHeight, source.height > targetHeight else {
            return source.height > 0 ? source.height : 1080
        }
        return targetHeight
    }

    private static func bitrate(forHeight height: Int) -> String {
        switch height {
        case 2161...: return "35M"
        case 1081...2160: return "16M"
        case 721...1080: return "8M"
        case 481...720: return "5M"
        default: return "2500k"
        }
    }
}
