import Foundation

enum CompressionLevel: String, CaseIterable, Identifiable, Hashable, Codable {
    case light, balanced, strong

    var id: String { rawValue }

    var title: String {
        switch self {
        case .light: return "Légère"
        case .balanced: return "Équilibrée"
        case .strong: return "Forte"
        }
    }

    var detail: String {
        switch self {
        case .light: return "Presque la même image, \(reductionPercent) % de moins"
        case .balanced: return "Bonne image, \(reductionPercent) % de moins"
        case .strong: return "Pour envoyer par message, \(reductionPercent) % de moins"
        }
    }

    var reductionPercent: Int {
        switch self {
        case .light: return 40
        case .balanced: return 70
        case .strong: return 85
        }
    }
}

struct CompressionPreset: Equatable, Codable {
    /// L'un ou l'autre : un niveau, ou une taille maximale par vidéo (en Mo).
    var level: CompressionLevel? = .balanced
    var targetMegabytes: Int?
    var resolution: VideoResolution = .original
    var videoCodec: VideoCodecChoice = .h264

    mutating func selectLevel(_ level: CompressionLevel) {
        self.level = level
        targetMegabytes = nil
    }

    mutating func selectTargetMegabytes(_ megabytes: Int?) {
        targetMegabytes = megabytes
        level = nil
    }
}
