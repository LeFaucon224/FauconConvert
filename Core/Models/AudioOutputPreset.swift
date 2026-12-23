import Foundation

enum AudioOutputFormat: String, CaseIterable, Identifiable, Hashable, Codable {
    // Ordre de la grille 2 colonnes de la maquette : MP3/M4A/WAV, FLAC/AAC/OGG.
    case mp3, m4a, wav, flac, aac, ogg

    var id: String { rawValue }
    var title: String { rawValue.uppercased() }
    var fileExtension: String { rawValue }

    var usesBitrate: Bool {
        switch self {
        case .mp3, .m4a, .aac, .ogg: return true
        case .wav, .flac: return false
        }
    }

    var bitrateOptions: [Int] {
        switch self {
        case .mp3, .ogg: return [128, 192, 320]
        case .m4a, .aac: return [128, 256]
        case .wav, .flac: return []
        }
    }
}

struct AudioOutputPreset: Equatable, Codable {
    var format: AudioOutputFormat = .mp3
    var bitrateKbps = 320
    var bitDepth = 16
    var trackIndex = 0
    var normalizeVolume = true
    var fadeInOut = false
}
