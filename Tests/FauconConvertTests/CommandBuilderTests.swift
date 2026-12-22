import Foundation
import Testing
@testable import FauconConvert

struct CommandBuilderTests {
    private func makeFile(
        codec: String = "h264",
        audioCodec: String? = "aac",
        width: Int = 1920,
        height: Int = 1080
    ) -> MediaFile {
        let audioTracks: [AudioTrackInfo] = audioCodec.map {
            [AudioTrackInfo(index: 1, codec: $0, channels: 2, sampleRate: 48000, language: nil)]
        } ?? []
        return MediaFile(
            url: URL(fileURLWithPath: "/tmp/source.mov"),
            fileSize: 10_000_000,
            duration: 12,
            width: width,
            height: height,
            frameRate: 30,
            videoCodec: codec,
            audioTracks: audioTracks,
            isHDR: false,
            rotation: 0
        )
    }

    private let output = URL(fileURLWithPath: "/tmp/out.mp4")

    @Test func directCopyWhenCodecsAreCompatible() throws {
        let plan = try CommandBuilder.plan(for: makeFile(), preset: OutputPreset(), outputURL: output)
        #expect(plan.isDirectCopy)
        #expect(plan.arguments.contains("copy"))
        #expect(!plan.arguments.contains("h264_videotoolbox"))
    }

    @Test func reencodesAudioOnlyWhenAudioIsIncompatible() throws {
        let file = makeFile(audioCodec: "pcm_s16le")
        let plan = try CommandBuilder.plan(for: file, preset: OutputPreset(), outputURL: output)
        #expect(plan.isDirectCopy)
        #expect(plan.arguments.contains("aac_at"))
        #expect(plan.arguments.contains("copy"))
        #expect(!plan.arguments.contains("h264_videotoolbox"))
    }

    @Test func recompressesWhenDirectCopyIsDisabled() throws {
        var preset = OutputPreset()
        preset.useDirectCopyWhenPossible = false
        let plan = try CommandBuilder.plan(for: makeFile(), preset: preset, outputURL: output)
        #expect(!plan.isDirectCopy)
        #expect(plan.arguments.contains("h264_videotoolbox"))
    }

    @Test func recompressesWhenSourceCodecIsIncompatible() throws {
        let file = makeFile(codec: "mpeg4")
        let plan = try CommandBuilder.plan(for: file, preset: OutputPreset(), outputURL: output)
        #expect(!plan.isDirectCopy)
    }

    @Test func tagsHEVCForQuickTimeCompatibility() throws {
        let file = makeFile(codec: "hevc")
        let plan = try CommandBuilder.plan(for: file, preset: OutputPreset(), outputURL: output)
        #expect(plan.arguments.contains("hvc1"))
    }

    @Test func neverUpscalesBeyondOriginalSize() throws {
        var preset = OutputPreset()
        preset.useDirectCopyWhenPossible = false
        preset.resolution = .uhd4K
        let file = makeFile(width: 1280, height: 720)
        let plan = try CommandBuilder.plan(for: file, preset: preset, outputURL: output)
        #expect(!plan.arguments.contains(where: { $0.hasPrefix("scale=") }))
    }

    @Test func downscalesWhenResolutionIsLower() throws {
        var preset = OutputPreset()
        preset.useDirectCopyWhenPossible = false
        preset.resolution = .hd
        let plan = try CommandBuilder.plan(for: makeFile(), preset: preset, outputURL: output)
        #expect(plan.arguments.contains("scale=-2:720"))
    }

    @Test func unsupportedFormatsThrow() {
        #expect(throws: CommandBuilder.BuilderError.self) {
            try CommandBuilder.plan(for: makeFile(), preset: OutputPreset(format: .mkv), outputURL: output)
        }
    }
}
