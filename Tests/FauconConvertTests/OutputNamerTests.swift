import Foundation
import Testing
@testable import FauconConvert

struct OutputNamerTests {
    @Test func doesNotRenameWhenNoCollision() throws {
        let directory = try makeTempDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }

        let url = OutputNamer.availableURL(baseName: "Video", extension: "mp4", in: directory)
        #expect(url.lastPathComponent == "Video.mp4")
    }

    @Test func appendsCounterOnCollision() throws {
        let directory = try makeTempDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }

        FileManager.default.createFile(atPath: directory.appendingPathComponent("Video.mp4").path, contents: nil)
        FileManager.default.createFile(atPath: directory.appendingPathComponent("Video (2).mp4").path, contents: nil)

        let url = OutputNamer.availableURL(baseName: "Video", extension: "mp4", in: directory)
        #expect(url.lastPathComponent == "Video (3).mp4")
    }

    @Test func temporaryURLKeepsTheFinalExtension() {
        let finalURL = URL(fileURLWithPath: "/tmp/Convertis/Video.mp4")
        let tempURL = OutputNamer.temporaryURL(for: finalURL)
        #expect(tempURL.pathExtension == "mp4")
        #expect(tempURL.lastPathComponent.hasPrefix("."))
    }

    private func makeTempDirectory() throws -> URL {
        let directory = FileManager.default.temporaryDirectory
            .resolvingSymlinksInPath()
            .appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory
    }
}
