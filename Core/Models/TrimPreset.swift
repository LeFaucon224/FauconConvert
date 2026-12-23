import Foundation

enum TrimCutType: String, CaseIterable, Identifiable, Hashable, Codable {
    case fast, precise

    var id: String { rawValue }

    var title: String {
        switch self {
        case .fast: return "Rapide, sans perte"
        case .precise: return "Précise"
        }
    }

    var detail: String {
        switch self {
        case .fast: return "Coupe à l'image clé la plus proche"
        case .precise: return "Coupe à l'image exacte, plus lente"
        }
    }
}

struct TrimPreset: Equatable, Codable {
    var range: ClosedRange<Double>
    var cutType: TrimCutType = .fast
    var format: OutputFormat = .mp4
}
