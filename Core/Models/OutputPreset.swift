import Foundation

enum OutputFormat: String, CaseIterable, Identifiable, Hashable {
    case mp4, mov, mkv, webm, avi, gif

    var id: String { rawValue }
    var title: String { rawValue.uppercased() }
    var fileExtension: String { rawValue }

    /// Pour l'instant, seul MP4 est pris en charge (étape 3). Les autres
    /// formats arrivent à l'étape 5 du plan de développement.
    var isImplemented: Bool { self == .mp4 }
}

enum VideoResolution: String, CaseIterable, Identifiable, Hashable {
    case original, uhd4K, fullHD, hd, sd

    var id: String { rawValue }

    var title: String {
        switch self {
        case .original: return "Comme l'original"
        case .uhd4K: return "4K"
        case .fullHD: return "1080p"
        case .hd: return "720p"
        case .sd: return "480p"
        }
    }

    /// Hauteur cible en pixels, ou nil pour garder la taille d'origine.
    var targetHeight: Int? {
        switch self {
        case .original: return nil
        case .uhd4K: return 2160
        case .fullHD: return 1080
        case .hd: return 720
        case .sd: return 480
        }
    }
}

enum VideoCodecChoice: String, CaseIterable, Identifiable, Hashable {
    case h264, h265

    var id: String { rawValue }
    var title: String { self == .h264 ? "H.264" : "H.265" }
}

struct OutputPreset: Equatable {
    var format: OutputFormat = .mp4
    var resolution: VideoResolution = .original
    var videoCodec: VideoCodecChoice = .h264
    /// Correspond à la case « Conversion directe » de la maquette. Quand elle
    /// est cochée, la résolution et le codec choisis ne s'appliquent pas :
    /// le format de sortie accepte les codecs d'origine tel quel (RG « conversion directe »).
    var useDirectCopyWhenPossible = true
}
