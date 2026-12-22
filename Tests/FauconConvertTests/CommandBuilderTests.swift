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

    @Test func directCopyWhenCodecsAreCompatible() {
        let plan = CommandBuilder.plan(for: makeFile(), preset: OutputPreset(), outputURL: output)
        #expect(plan.isDirectCopy)
        #expect(plan.arguments.contains("copy"))
        #expect(!plan.arguments.contains("h264_videotoolbox"))
    }

    @Test func reencodesAudioOnlyWhenAudioIsIncompatible() {
        let file = makeFile(audioCodec: "pcm_s16le")
        let plan = CommandBuilder.plan(for: file, preset: OutputPreset(), outputURL: output)
        #expect(plan.isDirectCopy)
        #expect(plan.arguments.contains("aac_at"))
        #expect(plan.arguments.contains("copy"))
        #expect(!plan.arguments.contains("h264_videotoolbox"))
    }

    @Test func recompressesWhenDirectCopyIsDisabled() {
        var preset = OutputPreset()
        preset.useDirectCopyWhenPossible = false
        let plan = CommandBuilder.plan(for: makeFile(), preset: preset, outputURL: output)
        #expect(!plan.isDirectCopy)
        #expect(plan.arguments.contains("h264_videotoolbox"))
    }

    @Test func recompressesWhenSourceCodecIsIncompatible() {
        let file = makeFile(codec: "mpeg4")
        let plan = CommandBuilder.plan(for: file, preset: OutputPreset(), outputURL: output)
        #expect(!plan.isDirectCopy)
    }

    @Test func tagsHEVCForQuickTimeCompatibility() {
        let file = makeFile(codec: "hevc")
        let plan = CommandBuilder.plan(for: file, preset: OutputPreset(), outputURL: output)
        #expect(plan.arguments.contains("hvc1"))
    }

    @Test func neverUpscalesBeyondOriginalSize() {
        var preset = OutputPreset()
        preset.useDirectCopyWhenPossible = false
        preset.resolution = .uhd4K
        let file = makeFile(width: 1280, height: 720)
        let plan = CommandBuilder.plan(for: file, preset: preset, outputURL: output)
        #expect(!plan.arguments.contains(where: { $0.hasPrefix("scale=") }))
    }

    @Test func downscalesWhenResolutionIsLower() {
        var preset = OutputPreset()
        preset.useDirectCopyWhenPossible = false
        preset.resolution = .hd
        let plan = CommandBuilder.plan(for: makeFile(), preset: preset, outputURL: output)
        #expect(plan.arguments.contains("scale=-2:720"))
    }

    @Test func movUsesTheSameRulesAsMP4() {
        var preset = OutputPreset(format: .mov)
        let plan = CommandBuilder.plan(for: makeFile(), preset: preset, outputURL: output)
        #expect(plan.isDirectCopy)
        preset.useDirectCopyWhenPossible = false
        let recompressed = CommandBuilder.plan(for: makeFile(), preset: preset, outputURL: output)
        #expect(recompressed.arguments.contains("h264_videotoolbox"))
    }

    @Test func mkvAlwaysAllowsDirectCopyWhateverTheSourceCodec() {
        let file = makeFile(codec: "mpeg4", audioCodec: "mp3")
        let plan = CommandBuilder.plan(for: file, preset: OutputPreset(format: .mkv), outputURL: output)
        #expect(plan.isDirectCopy)
        #expect(plan.arguments.contains("copy"))
    }

    @Test func webmDirectCopyOnlyWhenAlreadyVP9Opus() {
        let incompatible = CommandBuilder.plan(for: makeFile(codec: "h264"), preset: OutputPreset(format: .webm), outputURL: output)
        #expect(!incompatible.isDirectCopy)
        #expect(incompatible.arguments.contains("libvpx-vp9"))
        #expect(incompatible.arguments.contains("libopus"))

        let compatibleFile = makeFile(codec: "vp9", audioCodec: "opus")
        let compatible = CommandBuilder.plan(for: compatibleFile, preset: OutputPreset(format: .webm), outputURL: output)
        #expect(compatible.isDirectCopy)
    }

    @Test func aviUsesMPEG4AndMP3WhenRecompressing() {
        let plan = CommandBuilder.plan(for: makeFile(codec: "h264"), preset: OutputPreset(format: .avi), outputURL: output)
        #expect(!plan.isDirectCopy)
        #expect(plan.arguments.contains("mpeg4"))
        #expect(plan.arguments.contains("libmp3lame"))
    }

    @Test func gifHasNoAudioAndUsesAPalette() {
        let plan = CommandBuilder.plan(for: makeFile(), preset: OutputPreset(format: .gif), outputURL: output)
        #expect(plan.arguments.contains("-an"))
        #expect(plan.arguments.contains(where: { $0.contains("palettegen") }))
    }

    @Test func removeAudioAlwaysCopiesTheImage() {
        let plan = CommandBuilder.removeAudioPlan(for: makeFile(), outputURL: output)
        #expect(plan.isDirectCopy)
        #expect(plan.arguments.contains("copy"))
        #expect(plan.arguments.contains("-an"))
        #expect(!plan.arguments.contains(where: { $0.contains("videotoolbox") }))
    }

    @Test func audioPlanSelectsTheChosenTrack() {
        var preset = AudioOutputPreset()
        preset.trackIndex = 2
        let plan = CommandBuilder.audioPlan(for: makeFile(), preset: preset, trimRange: nil, outputURL: output)
        #expect(plan.arguments.contains("0:a:2"))
        #expect(plan.arguments.contains("-vn"))
    }

    @Test func audioPlanAppliesTrimAsStartAndDuration() {
        let plan = CommandBuilder.audioPlan(for: makeFile(), preset: AudioOutputPreset(), trimRange: 10...25, outputURL: output)
        #expect(plan.arguments.contains("10.0"))
        #expect(plan.arguments.contains("15.0"))
    }

    @Test func audioPlanUsesTheRightEncoderPerFormat() {
        var preset = AudioOutputPreset()
        preset.format = .flac
        let plan = CommandBuilder.audioPlan(for: makeFile(), preset: preset, trimRange: nil, outputURL: output)
        #expect(plan.arguments.contains("flac"))
        #expect(!plan.arguments.contains("-b:a"))
    }

    @Test func audioPlanSkipsFiltersWhenNormalizeAndFadeAreOff() {
        var preset = AudioOutputPreset()
        preset.normalizeVolume = false
        preset.fadeInOut = false
        let plan = CommandBuilder.audioPlan(for: makeFile(), preset: preset, trimRange: nil, outputURL: output)
        #expect(!plan.arguments.contains("-af"))
    }

    @Test func compressPlanUsesTheComputedBitrate() {
        var preset = CompressionPreset()
        preset.selectLevel(.balanced)
        preset.videoCodec = .h265
        let file = makeFile(width: 1920, height: 1080)
        let plan = CommandBuilder.compressPlan(for: file, preset: preset, outputURL: output)
        let expectedBitrate = Int(CompressionEstimator.targetVideoBitrateBitsPerSecond(for: file, preset: preset))
        #expect(plan.arguments.contains("\(expectedBitrate)"))
        #expect(plan.arguments.contains("hevc_videotoolbox"))
        #expect(plan.arguments.contains("yuv420p"))
    }

    @Test func fastTrimCopiesWithoutRecompressing() {
        let preset = TrimPreset(range: 5...15, cutType: .fast)
        let plan = CommandBuilder.trimPlan(for: makeFile(), preset: preset, outputURL: output)
        #expect(plan.isDirectCopy)
        #expect(plan.arguments.contains("copy"))
        #expect(plan.arguments.contains("5.0"))
        #expect(plan.arguments.contains("15.0"))
    }

    @Test func preciseTrimRecompresses() {
        let preset = TrimPreset(range: 5...15, cutType: .precise)
        let plan = CommandBuilder.trimPlan(for: makeFile(), preset: preset, outputURL: output)
        #expect(!plan.isDirectCopy)
        #expect(plan.arguments.contains("h264_videotoolbox"))
    }

    @Test func mergeConcatenatesDirectlyWhenSourcesMatch() throws {
        let sources = [makeFile(), makeFile()]
        let listURL = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".txt")
        defer { try? FileManager.default.removeItem(at: listURL) }
        let plan = CommandBuilder.mergePlan(sources: sources, preset: MergePreset(), outputURL: output, concatListURL: listURL)
        #expect(plan.isDirectCopy)
        #expect(plan.arguments.contains("concat"))
        #expect(FileManager.default.fileExists(atPath: listURL.path))
    }

    @Test func mergeRecompressesWithFilterGraphWhenSizesDiffer() throws {
        let sources = [makeFile(height: 1080), makeFile(height: 720)]
        let listURL = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".txt")
        defer { try? FileManager.default.removeItem(at: listURL) }
        let plan = CommandBuilder.mergePlan(sources: sources, preset: MergePreset(), outputURL: output, concatListURL: listURL)
        #expect(!plan.isDirectCopy)
        #expect(plan.arguments.contains("-filter_complex"))
        #expect(plan.arguments.contains(where: { $0.contains("concat=n=2") }))
    }
}
