import AppKit
import UniformTypeIdentifiers

@MainActor
final class ConvertViewModel: ObservableObject {
    @Published var probedFile: MediaFile?
    @Published var errorMessage: String?
    @Published var isProbing = false

    private let ffprobe = FFprobeService()

    private static let acceptedExtensions = [
        "mov", "mp4", "m4v", "mkv", "avi", "webm", "flv", "wmv", "3gp", "mpg", "ts",
    ]

    func chooseVideo() {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        panel.canChooseFiles = true
        panel.allowedContentTypes = Self.acceptedExtensions.map { UTType(filenameExtension: $0) ?? .data }

        guard panel.runModal() == .OK, let url = panel.url else { return }
        probe(url: url)
    }

    func reset() {
        probedFile = nil
        errorMessage = nil
    }

    private func probe(url: URL) {
        errorMessage = nil
        isProbing = true
        let service = ffprobe

        Task {
            do {
                let file = try await Task.detached { try service.probe(url: url) }.value
                probedFile = file
            } catch FFprobeError.binaryNotFound {
                errorMessage = "FFmpeg n'est pas encore inclus dans cette version de test."
            } catch {
                errorMessage = "Ce fichier est illisible ou incomplet."
            }
            isProbing = false
        }
    }
}
