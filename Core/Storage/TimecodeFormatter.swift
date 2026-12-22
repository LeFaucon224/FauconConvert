import Foundation

/// Convertit entre secondes et le format hh:mm:ss (ou mm:ss si moins d'une heure).
enum TimecodeFormatter {
    static func string(from seconds: Double, alwaysShowHours: Bool = false) -> String {
        let total = Int(seconds.rounded())
        let hours = total / 3600
        let minutes = (total % 3600) / 60
        let secs = total % 60
        if hours > 0 || alwaysShowHours {
            return String(format: "%02d:%02d:%02d", hours, minutes, secs)
        }
        return String(format: "%02d:%02d", minutes, secs)
    }

    /// Accepte "hh:mm:ss", "mm:ss" ou un nombre de secondes brut.
    static func seconds(from text: String) -> Double? {
        let parts = text.split(separator: ":").map(String.init)
        switch parts.count {
        case 3:
            guard let h = Double(parts[0]), let m = Double(parts[1]), let s = Double(parts[2]) else { return nil }
            return h * 3600 + m * 60 + s
        case 2:
            guard let m = Double(parts[0]), let s = Double(parts[1]) else { return nil }
            return m * 60 + s
        case 1:
            return Double(parts[0])
        default:
            return nil
        }
    }
}
