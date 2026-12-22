import Foundation
import UniformTypeIdentifiers

/// Un dossier déposé est parcouru, sous-dossiers compris ; les fichiers non
/// vidéo sont ignorés.
enum VideoFileScanner {
    static let acceptedExtensions: Set<String> = [
        "mov", "mp4", "m4v", "mkv", "avi", "webm", "flv", "wmv", "3gp", "mpg", "mpeg", "ts",
    ]

    static var acceptedContentTypes: [UTType] {
        acceptedExtensions.sorted().map { UTType(filenameExtension: $0) ?? .data }
    }

    static func collectVideoFiles(from urls: [URL]) -> [URL] {
        let fileManager = FileManager.default
        var results: [URL] = []

        for url in urls {
            var isDirectory: ObjCBool = false
            guard fileManager.fileExists(atPath: url.path, isDirectory: &isDirectory) else { continue }

            if isDirectory.boolValue {
                let enumerator = fileManager.enumerator(
                    at: url,
                    includingPropertiesForKeys: [.isRegularFileKey],
                    options: [.skipsHiddenFiles, .skipsPackageDescendants]
                )
                while let fileURL = enumerator?.nextObject() as? URL {
                    if isAcceptedVideo(fileURL) {
                        results.append(fileURL.standardizedFileURL)
                    }
                }
            } else if isAcceptedVideo(url) {
                results.append(url.standardizedFileURL)
            }
        }

        return results
    }

    private static func isAcceptedVideo(_ url: URL) -> Bool {
        acceptedExtensions.contains(url.pathExtension.lowercased())
    }
}
