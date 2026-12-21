import Foundation

enum NavigationGroup: String, CaseIterable, Hashable {
    case video = "Vidéo"
    case audio = "Son"
    case library = "Bibliothèque"
}

enum NavigationItem: String, CaseIterable, Identifiable, Hashable {
    case convert
    case compress
    case trim
    case merge
    case extractAudio
    case removeAudio
    case history
    case settings

    var id: String { rawValue }

    var group: NavigationGroup {
        switch self {
        case .convert, .compress, .trim, .merge: return .video
        case .extractAudio, .removeAudio: return .audio
        case .history, .settings: return .library
        }
    }

    var title: String {
        switch self {
        case .convert: return "Convertir"
        case .compress: return "Compresser"
        case .trim: return "Découper"
        case .merge: return "Fusionner"
        case .extractAudio: return "Extraire le son"
        case .removeAudio: return "Retirer le son"
        case .history: return "Historique"
        case .settings: return "Réglages"
        }
    }

    var symbolName: String {
        switch self {
        case .convert: return "arrow.left.arrow.right"
        case .compress: return "arrow.down.right.and.arrow.up.left"
        case .trim: return "scissors"
        case .merge: return "square.split.2x1"
        case .extractAudio: return "music.note"
        case .removeAudio: return "speaker.slash"
        case .history: return "clock"
        case .settings: return "slider.horizontal.3"
        }
    }
}
