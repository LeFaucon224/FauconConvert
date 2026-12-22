import Foundation

enum FFprobeError: Error {
    case binaryNotFound
    case processFailed(String)
    case invalidOutput
}

/// Lance ffprobe (jamais via un shell, toujours un tableau d'arguments) pour
/// lire la durée, les codecs, la taille et les pistes son d'une vidéo.
final class FFprobeService: Sendable {
    private let binaryURL: URL

    init(binaryURL: URL = FFprobeService.defaultBinaryURL()) {
        self.binaryURL = binaryURL
    }

    static func defaultBinaryURL() -> URL {
        Bundle.main.bundleURL.appendingPathComponent("Contents/Helpers/ffprobe")
    }

    func probe(url: URL) throws -> MediaFile {
        guard FileManager.default.fileExists(atPath: binaryURL.path) else {
            throw FFprobeError.binaryNotFound
        }
        QuarantineRemover.clearQuarantine(at: binaryURL)

        let process = Process()
        process.executableURL = binaryURL
        process.arguments = [
            "-v", "error",
            "-print_format", "json",
            "-show_format",
            "-show_streams",
            url.path,
        ]

        let outputPipe = Pipe()
        let errorPipe = Pipe()
        process.standardOutput = outputPipe
        process.standardError = errorPipe

        try process.run()
        let outputData = outputPipe.fileHandleForReading.readDataToEndOfFile()
        let errorData = errorPipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()

        guard process.terminationStatus == 0 else {
            let message = String(data: errorData, encoding: .utf8) ?? "erreur inconnue"
            throw FFprobeError.processFailed(message)
        }

        return try Self.parse(data: outputData, url: url)
    }

    static func parse(data: Data, url: URL) throws -> MediaFile {
        let output: ProbeOutput
        do {
            output = try JSONDecoder().decode(ProbeOutput.self, from: data)
        } catch {
            throw FFprobeError.invalidOutput
        }

        guard let videoStream = output.streams.first(where: { $0.codecType == "video" }) else {
            throw FFprobeError.invalidOutput
        }

        let audioTracks = output.streams
            .filter { $0.codecType == "audio" }
            .map { stream in
                AudioTrackInfo(
                    index: stream.index,
                    codec: stream.codecName ?? "inconnu",
                    channels: stream.channels ?? 0,
                    sampleRate: Int(stream.sampleRate ?? "") ?? 0,
                    language: stream.tags?["language"]
                )
            }

        return MediaFile(
            url: url,
            fileSize: Int64(output.format.size ?? "") ?? 0,
            duration: Double(output.format.duration ?? "") ?? 0,
            width: videoStream.width ?? 0,
            height: videoStream.height ?? 0,
            frameRate: parseFrameRate(videoStream.avgFrameRate),
            videoCodec: videoStream.codecName,
            audioTracks: audioTracks,
            isHDR: isHDR(videoStream),
            rotation: rotation(of: videoStream)
        )
    }

    private static func parseFrameRate(_ value: String?) -> Double {
        guard let value, let slashIndex = value.firstIndex(of: "/") else { return 0 }
        let numerator = Double(value[value.startIndex..<slashIndex]) ?? 0
        let denominator = Double(value[value.index(after: slashIndex)...]) ?? 1
        guard denominator != 0 else { return 0 }
        return numerator / denominator
    }

    private static func rotation(of stream: ProbeStream) -> Int {
        if let tagRotate = stream.tags?["rotate"], let value = Int(tagRotate) {
            return value
        }
        if let rotation = stream.sideDataList?.compactMap(\.rotation).first {
            return Int(rotation.rounded())
        }
        return 0
    }

    private static func isHDR(_ stream: ProbeStream) -> Bool {
        let hdrTransfers: Set<String> = ["smpte2084", "arib-std-b67"]
        guard let transfer = stream.colorTransfer else { return false }
        return hdrTransfers.contains(transfer)
    }
}

private struct ProbeOutput: Decodable {
    let streams: [ProbeStream]
    let format: ProbeFormat
}

private struct ProbeFormat: Decodable {
    let duration: String?
    let size: String?
}

private struct ProbeStream: Decodable {
    let index: Int
    let codecName: String?
    let codecType: String?
    let width: Int?
    let height: Int?
    let avgFrameRate: String?
    let channels: Int?
    let sampleRate: String?
    let colorTransfer: String?
    let tags: [String: String]?
    let sideDataList: [SideData]?

    enum CodingKeys: String, CodingKey {
        case index
        case codecName = "codec_name"
        case codecType = "codec_type"
        case width, height
        case avgFrameRate = "avg_frame_rate"
        case channels
        case sampleRate = "sample_rate"
        case colorTransfer = "color_transfer"
        case tags
        case sideDataList = "side_data_list"
    }
}

private struct SideData: Decodable {
    let rotation: Double?

    enum CodingKeys: String, CodingKey {
        case rotation
    }
}
