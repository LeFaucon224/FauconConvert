import Foundation

enum OutputFormat: String, CaseIterable, Identifiable, Hashable, Codable {
    // L'ordre correspond à la grille 2 colonnes de la maquette :
    // MP4/MKV, WebM/MOV, AVI/GIF.
    case mp4, mkv, webm, mov, avi, gif

    var id: String { rawValue }
    var title: String { self == .webm ? "WebM" : rawValue.uppercased() }
    var fileExtension: String { rawValue }
}

enum VideoResolution: String, CaseIterable, Identifiable, Hashable, Codable {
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

enum VideoCodecChoice: String, CaseIterable, Identifiable, Hashable, Codable {
    case h264, h265

    var id: String { rawValue }
    var title: String { self == .h264 ? "H.264" : "H.265" }
}

struct OutputPreset: Equatable, Codable {
    var format: OutputFormat = .mp4
    var resolution: VideoResolution = .original
    var videoCodec: VideoCodecChoice = .h264
    /// Correspond à la case « Conversion directe » de la maquette. Quand elle
    /// est cochée, la résolution et le codec choisis ne s'appliquent pas :
    /// le format de sortie accepte les codecs d'origine tel quel (RG « conversion directe »).
    var useDirectCopyWhenPossible = true
}
