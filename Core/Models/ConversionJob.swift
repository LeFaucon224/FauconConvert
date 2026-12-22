import Foundation

enum ConversionState: Equatable {
    case waiting
    case running(progress: Double)
    case completed(outputURL: URL)
    case failed(message: String)
    case cancelled
}

struct ConversionJob: Identifiable {
    let id = UUID()
    let source: MediaFile
    var preset: OutputPreset
    var state: ConversionState = .waiting
}
