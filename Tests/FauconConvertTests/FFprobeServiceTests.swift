import Foundation
import Testing
@testable import FauconConvert

struct FFprobeServiceTests {
    @Test func parsesDurationResolutionAndCodec() throws {
        let file = try FFprobeService.parse(data: Self.sampleJSON, url: URL(fileURLWithPath: "/tmp/exemple.mov"))

        #expect(file.width == 1920)
        #expect(file.height == 1080)
        #expect(file.videoCodec == "h264")
        #expect(abs(file.duration - 12.345) < 0.01)
        #expect(file.fileSize == 2_048_000)
        #expect(abs(file.frameRate - 30.0) < 0.01)
    }

    @Test func parsesAudioTracks() throws {
        let file = try FFprobeService.parse(data: Self.sampleJSON, url: URL(fileURLWithPath: "/tmp/exemple.mov"))

        #expect(file.hasAudio)
        #expect(file.audioTracks.count == 1)
        #expect(file.audioTracks[0].codec == "aac")
        #expect(file.audioTracks[0].channels == 2)
        #expect(file.audioTracks[0].sampleRate == 48000)
    }

    @Test func detectsRotationFromTags() throws {
        let file = try FFprobeService.parse(data: Self.rotatedJSON, url: URL(fileURLWithPath: "/tmp/vertical.mov"))
        #expect(file.rotation == 90)
    }

    @Test func throwsOnInvalidOutput() {
        let invalid = Data("ce n'est pas du JSON".utf8)
        #expect(throws: FFprobeError.self) {
            try FFprobeService.parse(data: invalid, url: URL(fileURLWithPath: "/tmp/exemple.mov"))
        }
    }

    private static let sampleJSON = Data("""
    {
      "streams": [
        {
          "index": 0,
          "codec_name": "h264",
          "codec_type": "video",
          "width": 1920,
          "height": 1080,
          "avg_frame_rate": "30/1"
        },
        {
          "index": 1,
          "codec_name": "aac",
          "codec_type": "audio",
          "channels": 2,
          "sample_rate": "48000",
          "tags": { "language": "fra" }
        }
      ],
      "format": {
        "duration": "12.345000",
        "size": "2048000"
      }
    }
    """.utf8)

    private static let rotatedJSON = Data("""
    {
      "streams": [
        {
          "index": 0,
          "codec_name": "hevc",
          "codec_type": "video",
          "width": 1080,
          "height": 1920,
          "avg_frame_rate": "30/1",
          "tags": { "rotate": "90" }
        }
      ],
      "format": {
        "duration": "5.0",
        "size": "1024000"
      }
    }
    """.utf8)
}
