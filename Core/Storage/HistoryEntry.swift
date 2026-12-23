import Foundation

enum HistoryState: String, Codable {
    case completed, failed, cancelled

    var title: String {
        switch self {
        case .completed: return "Terminé"
        case .failed: return "Échec"
        case .cancelled: return "Annulé"
        }
    }
}

/// Une ligne de l'historique (écran Historique). RG « ne jamais supprimer les
/// fichiers en effaçant l'historique » : ne contient que des informations,
/// jamais d'action destructive sur le disque.
struct HistoryEntry: Identifiable, Codable {
    let id: UUID
    let date: Date
    let fileName: String
    let operationLabel: String
    let sizeBefore: Int64
    let sizeAfter: Int64?
    let state: HistoryState
    let sourceURL: URL?
    let outputURL: URL?
    /// nil pour une fusion (plusieurs sources) : « Réessayer » n'est alors pas proposé.
    let operation: ConversionOperation?
    let errorMessage: String?
}
