import Foundation
import Testing
@testable import FauconConvert

struct WaveformGeneratorTests {
    private func pcmData(from samples: [Int16]) -> Data {
        samples.withUnsafeBufferPointer { Data(buffer: $0) }
    }

    @Test func computesPeaksForSimpleSamples() throws {
        let samples: [Int16] = [0, 100, -200, 300, -50, 10]
        let peaks = try WaveformGenerator.peaks(fromPCM16Data: pcmData(from: samples), sampleCount: 3)
        #expect(peaks.count == 3)
        #expect(abs(peaks[0] - Float(100) / Float(Int32(Int16.max) + 1)) < 0.0001)
        #expect(abs(peaks[1] - Float(300) / Float(Int32(Int16.max) + 1)) < 0.0001)
    }

    @Test func doesNotOverflowOnTheMinimumInt16Value() throws {
        // abs(Int16.min) ne tient pas sur 16 bits : vérifie que ça ne plante pas.
        let samples: [Int16] = [Int16.min, 0, Int16.max]
        let peaks = try WaveformGenerator.peaks(fromPCM16Data: pcmData(from: samples), sampleCount: 3)
        #expect(peaks.allSatisfy { $0 >= 0 && $0 <= 1 })
    }

    @Test func throwsOnEmptyData() {
        #expect(throws: WaveformError.self) {
            try WaveformGenerator.peaks(fromPCM16Data: Data(), sampleCount: 10)
        }
    }

    @Test func neverReturnsMoreBucketsThanRequested() throws {
        let samples = [Int16](repeating: 1000, count: 1000)
        let peaks = try WaveformGenerator.peaks(fromPCM16Data: pcmData(from: samples), sampleCount: 50)
        #expect(peaks.count == 50)
    }
}
