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

/// Ce que doit faire une tâche : convertir une vidéo, lui retirer le son,
/// ou en extraire le son. Chacune sait où écrire son résultat et comment
/// construire la commande FFmpeg.
enum ConversionOperation: Codable {
    case convert(OutputPreset)
    /// Garde toujours le conteneur d'origine (jamais de recompression de l'image).
    case removeAudio(nameSuffix: String)
    case extractAudio(AudioOutputPreset, trimRange: ClosedRange<Double>?)
    case compress(CompressionPreset)
    case trim(TrimPreset)

    var outputDirectory: URL {
        get async {
            switch self {
            case .convert, .removeAudio, .compress, .trim:
                return await OutputNamer.defaultVideoOutputDirectory()
            case .extractAudio:
                return await OutputNamer.defaultAudioOutputDirectory()
            }
        }
    }

    /// Texte affiché dans la colonne « Opération » de l'historique.
    func historyLabel(for source: MediaFile) -> String {
        switch self {
        case .convert(let preset):
            return "\(source.url.pathExtension.uppercased()) vers \(preset.format.title)"
        case .removeAudio:
            return "Son retiré"
        case .extractAudio:
            return "Son extrait"
        case .compress:
            return "Compression"
        case .trim:
            return "Découpe"
        }
    }

    func fileExtension(for source: MediaFile) -> String {
        switch self {
        case .convert(let preset): return preset.format.fileExtension
        case .removeAudio: return source.url.pathExtension.lowercased()
        case .extractAudio(let preset, _): return preset.format.fileExtension
        case .compress: return source.url.pathExtension.lowercased()
        case .trim(let preset): return preset.format.fileExtension
        }
    }

    func baseName(for source: MediaFile) -> String {
        let name = (source.name as NSString).deletingPathExtension
        if case .removeAudio(let suffix) = self {
            return name + suffix
        }
        return name
    }

    func plan(for source: MediaFile, outputURL: URL) -> CommandBuilder.Plan {
        switch self {
        case .convert(let preset):
            return CommandBuilder.plan(for: source, preset: preset, outputURL: outputURL)
        case .removeAudio:
            return CommandBuilder.removeAudioPlan(for: source, outputURL: outputURL)
        case .extractAudio(let preset, let trimRange):
            return CommandBuilder.audioPlan(for: source, preset: preset, trimRange: trimRange, outputURL: outputURL)
        case .compress(let preset):
            return CommandBuilder.compressPlan(for: source, preset: preset, outputURL: outputURL)
        case .trim(let preset):
            return CommandBuilder.trimPlan(for: source, preset: preset, outputURL: outputURL)
        }
    }
}

struct ConversionJob: Identifiable {
    let id = UUID()
    let source: MediaFile
    var operation: ConversionOperation
    /// nil : jamais envoyée à la file. Une fois envoyée, queue.run() publie
    /// son premier état (.waiting) ; cette distinction évite d'envoyer deux
    /// fois la même tâche si l'utilisateur reclique sur « Convertir ».
    var state: ConversionState?
}
