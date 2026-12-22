import Foundation
import Testing
@testable import FauconConvert

struct CompressionEstimatorTests {
    private func makeFile(fileSize: Int64 = 1_800_000_000, duration: Double = 300) -> MediaFile {
        MediaFile(
            url: URL(fileURLWithPath: "/tmp/source.mov"),
            fileSize: fileSize,
            duration: duration,
            width: 1920,
            height: 1080,
            frameRate: 30,
            videoCodec: "h264",
            audioTracks: [AudioTrackInfo(index: 1, codec: "aac", channels: 2, sampleRate: 48000, language: nil)],
            isHDR: false,
            rotation: 0
        )
    }

    @Test func balancedLevelKeepsThirtyPercentOfTheSize() {
        var preset = CompressionPreset()
        preset.selectLevel(.balanced)
        let file = makeFile()
        let estimated = CompressionEstimator.estimatedOutputSize(for: file, preset: preset)
        #expect(estimated == Int64(Double(file.fileSize) * 0.30))
    }

    @Test func targetMegabytesOverridesTheLevel() {
        var preset = CompressionPreset()
        preset.selectTargetMegabytes(500)
        #expect(preset.level == nil)
        let estimated = CompressionEstimator.estimatedOutputSize(for: makeFile(), preset: preset)
        #expect(estimated == 500_000_000)
    }

    @Test func selectingALevelClearsTheTargetSize() {
        var preset = CompressionPreset()
        preset.selectTargetMegabytes(500)
        preset.selectLevel(.light)
        #expect(preset.targetMegabytes == nil)
    }

    @Test func veryLowTargetSizeIsFlaggedAsTooDegraded() {
        var preset = CompressionPreset()
        preset.selectTargetMegabytes(1)
        let degraded = CompressionEstimator.isLikelyTooDegraded(for: makeFile(duration: 600), preset: preset)
        #expect(degraded)
    }

    @Test func comfortableTargetSizeIsNotFlagged() {
        var preset = CompressionPreset()
        preset.selectLevel(.light)
        let degraded = CompressionEstimator.isLikelyTooDegraded(for: makeFile(), preset: preset)
        #expect(!degraded)
    }
}
