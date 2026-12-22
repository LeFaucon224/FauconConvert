import Foundation

/// Calcule les dossiers et noms de sortie selon RG1 (dossier par défaut) et
/// RG2 (ne jamais écraser un fichier existant).
enum OutputNamer {
    static func defaultVideoOutputDirectory() -> URL {
        let movies = FileManager.default.urls(for: .moviesDirectory, in: .userDomainMask).first
            ?? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Movies")
        let directory = movies.appendingPathComponent("Convertis", isDirectory: true)
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory
    }

    static func defaultAudioOutputDirectory() -> URL {
        let music = FileManager.default.urls(for: .musicDirectory, in: .userDomainMask).first
            ?? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Music")
        let directory = music.appendingPathComponent("Extraits", isDirectory: true)
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory
    }

    /// Ajoute « (2) », « (3) »… si le nom existe déjà ; n'écrase jamais.
    static func availableURL(baseName: String, extension fileExtension: String, in directory: URL) -> URL {
        var candidate = directory.appendingPathComponent(baseName).appendingPathExtension(fileExtension)
        var counter = 2
        while FileManager.default.fileExists(atPath: candidate.path) {
            candidate = directory
                .appendingPathComponent("\(baseName) (\(counter))")
                .appendingPathExtension(fileExtension)
            counter += 1
        }
        return candidate
    }

    /// Garde l'extension finale (ex. mp4) : FFmpeg devine le format de sortie
    /// d'après l'extension du nom de fichier, un « .tmp » le ferait échouer
    /// (« Unable to choose an output format »).
    static func temporaryURL(for finalURL: URL) -> URL {
        let ext = finalURL.pathExtension
        let name = finalURL.deletingPathExtension().lastPathComponent
        return finalURL.deletingLastPathComponent()
            .appendingPathComponent(".\(name)-\(UUID().uuidString.prefix(8))")
            .appendingPathExtension(ext)
    }
}
