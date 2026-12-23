import Foundation
import Testing
@testable import FauconConvert

struct ConversionOperationTests {
    private func makeFile(name: String = "Clip.mov") -> MediaFile {
        MediaFile(
            url: URL(fileURLWithPath: "/tmp/\(name)"),
            fileSize: 1_000_000,
            duration: 30,
            width: 1920,
            height: 1080,
            frameRate: 30,
            videoCodec: "h264",
            audioTracks: [AudioTrackInfo(index: 1, codec: "aac", channels: 2, sampleRate: 48000, language: nil)],
            isHDR: false,
            rotation: 0
        )
    }

    @Test func convertKeepsTheBaseNameAndUsesThePresetFormat() {
        let operation = ConversionOperation.convert(OutputPreset(format: .mkv))
        let file = makeFile()
        #expect(operation.baseName(for: file) == "Clip")
        #expect(operation.fileExtension(for: file) == "mkv")
    }

    @Test func removeAudioAppendsTheSuffixAndKeepsTheSourceExtension() {
        let operation = ConversionOperation.removeAudio(nameSuffix: "_sans_son")
        let file = makeFile(name: "Match.MP4")
        #expect(operation.baseName(for: file) == "Match_sans_son")
        #expect(operation.fileExtension(for: file) == "mp4")
    }

    @Test func extractAudioUsesTheAudioPresetFormat() {
        var preset = AudioOutputPreset()
        preset.format = .flac
        let operation = ConversionOperation.extractAudio(preset, trimRange: nil)
        let file = makeFile()
        #expect(operation.fileExtension(for: file) == "flac")
        #expect(operation.baseName(for: file) == "Clip")
    }

    /// L'historique enregistre et relit une opération (pour « Réessayer ») :
    /// il faut que l'aller-retour JSON soit fidèle, trimRange compris.
    @Test func operationSurvivesACodableRoundTrip() throws {
        let original = ConversionOperation.extractAudio(AudioOutputPreset(), trimRange: 2.5...9)
        let data = try JSONEncoder().encode(original)
        let decoded = try JSONDecoder().decode(ConversionOperation.self, from: data)
        let file = makeFile()
        #expect(decoded.fileExtension(for: file) == original.fileExtension(for: file))
        if case .extractAudio(_, let range) = decoded {
            #expect(range == 2.5...9)
        } else {
            Issue.record("Le cas décodé n'est pas .extractAudio")
        }
    }

    @Test func historyLabelDescribesTheOperation() {
        let file = makeFile()
        #expect(ConversionOperation.convert(OutputPreset(format: .webm)).historyLabel(for: file) == "MOV vers WebM")
        #expect(ConversionOperation.compress(CompressionPreset()).historyLabel(for: file) == "Compression")
        #expect(ConversionOperation.trim(TrimPreset(range: 0...1)).historyLabel(for: file) == "Découpe")
    }
}
