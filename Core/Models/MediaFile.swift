import Foundation

struct AudioTrackInfo: Equatable, Identifiable {
    var id: Int { index }
    let index: Int
    let codec: String
    let channels: Int
    let sampleRate: Int
    let language: String?
}

struct MediaFile: Equatable {
    let url: URL
    let fileSize: Int64
    let duration: TimeInterval
    let width: Int
    let height: Int
    let frameRate: Double
    let videoCodec: String?
    let audioTracks: [AudioTrackInfo]
    let isHDR: Bool
    let rotation: Int

    var name: String { url.lastPathComponent }
    var hasAudio: Bool { !audioTracks.isEmpty }

    var resolutionText: String {
        guard width > 0, height > 0 else { return "—" }
        return "\(width) × \(height)"
    }

    var durationText: String {
        let totalSeconds = Int(duration.rounded())
        let hours = totalSeconds / 3600
        let minutes = (totalSeconds % 3600) / 60
        let seconds = totalSeconds % 60
        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, minutes, seconds)
        }
        return String(format: "%d:%02d", minutes, seconds)
    }

    var fileSizeText: String {
        ByteCountFormatter.string(fromByteCount: fileSize, countStyle: .file)
    }
}
