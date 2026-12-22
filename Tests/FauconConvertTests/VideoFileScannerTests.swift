import Foundation
import Testing
@testable import FauconConvert

struct VideoFileScannerTests {
    @Test func collectsASingleVideoFile() throws {
        let directory = try makeTempDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }

        let videoURL = directory.appendingPathComponent("Clip.mov")
        FileManager.default.createFile(atPath: videoURL.path, contents: nil)

        let results = VideoFileScanner.collectVideoFiles(from: [videoURL])
        #expect(results == [videoURL])
    }

    @Test func ignoresNonVideoFiles() throws {
        let directory = try makeTempDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }

        let videoURL = directory.appendingPathComponent("Clip.mp4")
        let textURL = directory.appendingPathComponent("Notes.txt")
        FileManager.default.createFile(atPath: videoURL.path, contents: nil)
        FileManager.default.createFile(atPath: textURL.path, contents: nil)

        let results = VideoFileScanner.collectVideoFiles(from: [directory])
        #expect(results == [videoURL])
    }

    @Test func scansSubfoldersRecursively() throws {
        let directory = try makeTempDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }

        let subfolder = directory.appendingPathComponent("Sous-dossier")
        try FileManager.default.createDirectory(at: subfolder, withIntermediateDirectories: true)

        let topVideo = directory.appendingPathComponent("Haut.mp4")
        let nestedVideo = subfolder.appendingPathComponent("Imbriqué.mov")
        FileManager.default.createFile(atPath: topVideo.path, contents: nil)
        FileManager.default.createFile(atPath: nestedVideo.path, contents: nil)

        let results = Set(VideoFileScanner.collectVideoFiles(from: [directory]))
        #expect(results == Set([topVideo, nestedVideo]))
    }

    @Test func matchesExtensionsCaseInsensitively() throws {
        let directory = try makeTempDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }

        let videoURL = directory.appendingPathComponent("Clip.MP4")
        FileManager.default.createFile(atPath: videoURL.path, contents: nil)

        let results = VideoFileScanner.collectVideoFiles(from: [videoURL])
        #expect(results == [videoURL])
    }

    private func makeTempDirectory() throws -> URL {
        // /var est un lien symbolique vers /private/var : sans résoudre ce
        // lien ici, les chemins renvoyés par FileManager.enumerator (qui,
        // lui, résout le lien) ne correspondraient jamais littéralement.
        let directory = FileManager.default.temporaryDirectory
            .resolvingSymlinksInPath()
            .appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory
    }
}
