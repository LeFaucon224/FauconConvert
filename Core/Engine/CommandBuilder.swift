import Foundation

/// Construit le tableau d'arguments FFmpeg pour une conversion, sans jamais
/// passer par un shell. Décide seul de la conversion directe (copie, sans
/// recompression) ou de la recompression, selon RG « conversion directe ».
enum CommandBuilder {
    struct Plan {
        let arguments: [String]
        let isDirectCopy: Bool
    }

    static func plan(for source: MediaFile, preset: OutputPreset, outputURL: URL) -> Plan {
        switch preset.format {
        case .mp4, .mov:
            return quickTimeFamilyPlan(source: source, preset: preset, outputURL: outputURL)
        case .mkv:
            return mkvPlan(source: source, preset: preset, outputURL: outputURL)
        case .webm:
            return webmPlan(source: source, preset: preset, outputURL: outputURL)
        case .avi:
            return aviPlan(source: source, preset: preset, outputURL: outputURL)
        case .gif:
            return gifPlan(source: source, outputURL: outputURL)
        }
    }

    private static let quickTimeCompatibleVideoCodecs: Set<String> = ["h264", "hevc"]
    private static let aacCodecs: Set<String> = ["aac"]
    private static let webmCompatibleVideoCodecs: Set<String> = ["vp8", "vp9"]
    private static let webmCompatibleAudioCodecs: Set<String> = ["opus", "vorbis"]

    /// « Utiliser la puce vidéo du Mac » (réglages) : lu directement dans
    /// UserDefaults pour rester utilisable depuis n'importe quel contexte
    /// (JobQueue est un acteur, pas isolé sur le fil principal comme AppSettings).
    private static var requireSoftwareEncoding: Bool {
        guard UserDefaults.standard.object(forKey: AppSettings.Keys.useHardwareAcceleration) != nil else { return false }
        return !UserDefaults.standard.bool(forKey: AppSettings.Keys.useHardwareAcceleration)
    }

    private static func videoToolboxArgs(codec: VideoCodecChoice) -> [String] {
        var args: [String]
        switch codec {
        case .h264:
            args = ["-c:v", "h264_videotoolbox", "-allow_sw", "1", "-pix_fmt", "yuv420p"]
        case .h265:
            args = ["-c:v", "hevc_videotoolbox", "-allow_sw", "1", "-pix_fmt", "yuv420p", "-tag:v", "hvc1"]
        }
        if requireSoftwareEncoding {
            args += ["-require_sw", "1"]
        }
        return args
    }

    /// MP4 et MOV : même famille de conteneur (H.264 ou H.265, AAC).
    private static func quickTimeFamilyPlan(source: MediaFile, preset: OutputPreset, outputURL: URL) -> Plan {
        let path = outputURL.path
        let videoIsCompatible = quickTimeCompatibleVideoCodecs.contains(source.videoCodec ?? "")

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

        args += videoToolboxArgs(codec: preset.videoCodec)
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

    /// MKV accepte presque n'importe quel codec : la copie directe est donc
    /// toujours possible, quelle que soit la vidéo d'origine.
    private static func mkvPlan(source: MediaFile, preset: OutputPreset, outputURL: URL) -> Plan {
        let path = outputURL.path

        if preset.useDirectCopyWhenPossible {
            var args = ["-y", "-i", source.url.path, "-map", "0:v:0"]
            if source.hasAudio {
                args += ["-map", "0:a?"]
            }
            args += ["-c", "copy", path]
            return Plan(arguments: args, isDirectCopy: true)
        }

        var args = ["-y", "-i", source.url.path, "-map", "0:v:0"]
        if source.hasAudio {
            args += ["-map", "0:a?"]
        }

        let targetHeight = effectiveHeight(source: source, resolution: preset.resolution)
        args += videoToolboxArgs(codec: preset.videoCodec)
        args += ["-b:v", bitrate(forHeight: targetHeight)]

        if let scale = scaleFilter(source: source, resolution: preset.resolution) {
            args += ["-vf", scale]
        }
        if source.hasAudio {
            args += ["-c:a", "aac_at", "-b:a", "256k"]
        }
        args += [path]
        return Plan(arguments: args, isDirectCopy: false)
    }

    /// WebM : VP9 et Opus uniquement.
    private static func webmPlan(source: MediaFile, preset: OutputPreset, outputURL: URL) -> Plan {
        let path = outputURL.path
        let videoIsCompatible = webmCompatibleVideoCodecs.contains(source.videoCodec ?? "")

        if preset.useDirectCopyWhenPossible && videoIsCompatible {
            var args = ["-y", "-i", source.url.path, "-map", "0:v:0"]
            let audioIsCompatible = !source.hasAudio || source.audioTracks.allSatisfy { webmCompatibleAudioCodecs.contains($0.codec) }

            if source.hasAudio {
                args += ["-map", "0:a?"]
            }
            if audioIsCompatible {
                args += ["-c", "copy"]
            } else {
                args += ["-c:v", "copy", "-c:a", "libopus", "-b:a", "128k"]
            }
            args += [path]
            return Plan(arguments: args, isDirectCopy: true)
        }

        var args = ["-y", "-i", source.url.path, "-map", "0:v:0"]
        if source.hasAudio {
            args += ["-map", "0:a?"]
        }
        args += ["-c:v", "libvpx-vp9", "-crf", "32", "-b:v", "0", "-row-mt", "1"]
        if let scale = scaleFilter(source: source, resolution: preset.resolution) {
            args += ["-vf", scale]
        }
        if source.hasAudio {
            args += ["-c:a", "libopus", "-b:a", "128k"]
        }
        args += [path]
        return Plan(arguments: args, isDirectCopy: false)
    }

    /// AVI : MPEG-4 et MP3, pour les anciens lecteurs.
    private static func aviPlan(source: MediaFile, preset: OutputPreset, outputURL: URL) -> Plan {
        let path = outputURL.path
        let videoIsCompatible = source.videoCodec == "mpeg4"

        if preset.useDirectCopyWhenPossible && videoIsCompatible {
            var args = ["-y", "-i", source.url.path, "-map", "0:v:0"]
            let audioIsCompatible = !source.hasAudio || source.audioTracks.allSatisfy { $0.codec == "mp3" }

            if source.hasAudio {
                args += ["-map", "0:a?"]
            }
            if audioIsCompatible {
                args += ["-c", "copy"]
            } else {
                args += ["-c:v", "copy", "-c:a", "libmp3lame", "-b:a", "192k"]
            }
            args += [path]
            return Plan(arguments: args, isDirectCopy: true)
        }

        var args = ["-y", "-i", source.url.path, "-map", "0:v:0"]
        if source.hasAudio {
            args += ["-map", "0:a?"]
        }
        args += ["-c:v", "mpeg4", "-q:v", "4"]
        if let scale = scaleFilter(source: source, resolution: preset.resolution) {
            args += ["-vf", scale]
        }
        if source.hasAudio {
            args += ["-c:a", "libmp3lame", "-b:a", "192k"]
        }
        args += [path]
        return Plan(arguments: args, isDirectCopy: false)
    }

    /// GIF : palette de 256 couleurs, jamais de son.
    private static func gifPlan(source: MediaFile, outputURL: URL) -> Plan {
        let filter = "fps=12,scale=480:-1:flags=lanczos,split[a][b];[a]palettegen[p];[b][p]paletteuse"
        let args = ["-y", "-i", source.url.path, "-vf", filter, "-an", outputURL.path]
        return Plan(arguments: args, isDirectCopy: false)
    }

    /// Retirer le son : crée une copie muette, sans jamais recompresser
    /// l'image (le conteneur de sortie est toujours celui d'origine).
    static func removeAudioPlan(for source: MediaFile, outputURL: URL) -> Plan {
        let args = ["-y", "-i", source.url.path, "-map", "0:v:0", "-c", "copy", "-an", outputURL.path]
        return Plan(arguments: args, isDirectCopy: true)
    }

    /// Extraire le son : la piste choisie, éventuellement découpée, avec
    /// équilibrage du volume et fondu facultatifs.
    static func audioPlan(
        for source: MediaFile,
        preset: AudioOutputPreset,
        trimRange: ClosedRange<Double>?,
        outputURL: URL
    ) -> Plan {
        var args = ["-y"]
        if let range = trimRange {
            args += ["-ss", String(range.lowerBound)]
        }
        args += ["-i", source.url.path]
        if let range = trimRange {
            args += ["-t", String(range.upperBound - range.lowerBound)]
        }
        args += ["-vn", "-map", "0:a:\(preset.trackIndex)"]

        var filters: [String] = []
        if preset.normalizeVolume {
            filters.append("loudnorm=I=-16:TP=-1.5:LRA=11")
        }
        if preset.fadeInOut {
            let duration = (trimRange.map { $0.upperBound - $0.lowerBound }) ?? source.duration
            let fadeOutStart = max(duration - 2, 0)
            filters.append("afade=t=in:st=0:d=2")
            filters.append("afade=t=out:st=\(fadeOutStart):d=2")
        }
        if !filters.isEmpty {
            args += ["-af", filters.joined(separator: ",")]
            args += ["-ar", "48000"]
        }

        switch preset.format {
        case .mp3:
            args += ["-c:a", "libmp3lame", "-b:a", "\(preset.bitrateKbps)k"]
        case .m4a, .aac:
            args += ["-c:a", "aac_at", "-b:a", "\(preset.bitrateKbps)k"]
        case .wav:
            args += ["-c:a", preset.bitDepth >= 24 ? "pcm_s24le" : "pcm_s16le"]
        case .flac:
            args += ["-c:a", "flac"]
        case .ogg:
            args += ["-c:a", "libvorbis", "-b:a", "\(preset.bitrateKbps)k"]
        }
        args += [outputURL.path]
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

    /// Compresser : un niveau (Légère/Équilibrée/Forte) ou une taille
    /// maximale, convertis en débit vidéo visé par CompressionEstimator. Le
    /// conteneur de sortie reste celui d'origine.
    static func compressPlan(for source: MediaFile, preset: CompressionPreset, outputURL: URL) -> Plan {
        let path = outputURL.path
        let bitrateBits = CompressionEstimator.targetVideoBitrateBitsPerSecond(for: source, preset: preset)
        let bitrateString = "\(Int(bitrateBits))"

        var args = ["-y", "-i", source.url.path, "-map", "0:v:0"]
        if source.hasAudio {
            args += ["-map", "0:a?"]
        }

        args += videoToolboxArgs(codec: preset.videoCodec)
        args += ["-b:v", bitrateString]

        if let scale = scaleFilter(source: source, resolution: preset.resolution) {
            args += ["-vf", scale]
        }
        if source.hasAudio {
            args += ["-c:a", "aac_at", "-b:a", "256k"]
        }
        args += ["-movflags", "+faststart", path]
        return Plan(arguments: args, isDirectCopy: false)
    }

    /// Découper : rapide (coupe à l'image clé, sans recompression) ou
    /// précise (recompression pour une coupe à l'image exacte).
    static func trimPlan(for source: MediaFile, preset: TrimPreset, outputURL: URL) -> Plan {
        let path = outputURL.path
        let start = String(preset.range.lowerBound)
        let end = String(preset.range.upperBound)

        switch preset.cutType {
        case .fast:
            let args = ["-y", "-ss", start, "-to", end, "-i", source.url.path, "-map", "0", "-c", "copy", path]
            return Plan(arguments: args, isDirectCopy: true)

        case .precise:
            var args = ["-y", "-i", source.url.path, "-ss", start, "-to", end, "-map", "0:v:0"]
            if source.hasAudio {
                args += ["-map", "0:a?"]
            }
            let targetHeight = effectiveHeight(source: source, resolution: .original)
            args += videoToolboxArgs(codec: .h264) + ["-b:v", bitrate(forHeight: targetHeight)]
            if source.hasAudio {
                args += ["-c:a", "aac_at", "-b:a", "256k"]
            }
            args += ["-movflags", "+faststart", path]
            return Plan(arguments: args, isDirectCopy: false)
        }
    }

    /// Fusionner : assemblage direct (concat demuxer) si même codec, taille
    /// et cadence, sinon recompression à la taille de la première vidéo
    /// (avec bandes noires si besoin) via un filtre concat.
    static func mergePlan(sources: [MediaFile], preset: MergePreset, outputURL: URL, concatListURL: URL) -> Plan {
        let path = outputURL.path

        if MergeCompatibility.canConcatenateDirectly(sources) {
            let listContent = sources.map { "file '\($0.url.path.replacingOccurrences(of: "'", with: "'\\''"))'" }
                .joined(separator: "\n")
            try? listContent.write(to: concatListURL, atomically: true, encoding: .utf8)
            let args = ["-y", "-f", "concat", "-safe", "0", "-i", concatListURL.path, "-c", "copy", path]
            return Plan(arguments: args, isDirectCopy: true)
        }

        let targetHeight = preset.resolution.targetHeight ?? sources.first?.height ?? 1080
        let targetWidth = evenWidth(forHeight: targetHeight, matching: sources.first)

        var args = ["-y"]
        for source in sources {
            args += ["-i", source.url.path]
        }

        var filterParts: [String] = []
        var concatInputs = ""
        for (index, source) in sources.enumerated() {
            filterParts.append(
                "[\(index):v]scale=\(targetWidth):\(targetHeight):force_original_aspect_ratio=decrease," +
                    "pad=\(targetWidth):\(targetHeight):(ow-iw)/2:(oh-ih)/2,setsar=1[v\(index)]"
            )
            concatInputs += "[v\(index)]"
            if source.hasAudio {
                concatInputs += "[\(index):a]"
            } else {
                filterParts.append(
                    "anullsrc=channel_layout=stereo:sample_rate=48000:d=\(source.duration)[silence\(index)]"
                )
                concatInputs += "[silence\(index)]"
            }
        }
        filterParts.append("\(concatInputs)concat=n=\(sources.count):v=1:a=1[outv][outa]")

        args += ["-filter_complex", filterParts.joined(separator: ";")]
        args += ["-map", "[outv]", "-map", "[outa]"]

        args += videoToolboxArgs(codec: preset.videoCodec)
        args += ["-b:v", bitrate(forHeight: targetHeight), "-c:a", "aac_at", "-b:a", "256k"]
        args += ["-movflags", "+faststart", path]
        return Plan(arguments: args, isDirectCopy: false)
    }

    private static func evenWidth(forHeight height: Int, matching source: MediaFile?) -> Int {
        guard let source, source.height > 0 else { return height * 16 / 9 }
        let ratio = Double(source.width) / Double(source.height)
        let width = Int((Double(height) * ratio).rounded())
        return width % 2 == 0 ? width : width + 1
    }
}
