import Foundation

enum ConversionState: Equatable {
    case waiting
    case running(progress: Double)
    case paused(progress: Double)
    case completed(outputURL: URL)
    case failed(message: String)
    case cancelled

    var isActive: Bool {
        switch self {
        case .waiting, .running, .paused: return true
        case .completed, .failed, .cancelled: return false
        }
    }
}

struct ConversionJob: Identifiable {
    let id = UUID()
    let source: MediaFile
    var preset: OutputPreset
    /// nil : jamais envoyée à la file. Une fois envoyée, queue.run() publie
    /// son premier état (.waiting) ; cette distinction évite d'envoyer deux
    /// fois la même tâche si l'utilisateur reclique sur « Convertir ».
    var state: ConversionState?
}
