import Foundation

/// Nom provisoire du logiciel. À changer ici uniquement.
enum AppInfo {
    static let displayName = "Faucon Convert"
    static let publisherName = "LeFaucon"
    static let publisherTagline = "Studio d'applications · Guinée"
    static let founderName = "Alexandre Nyankoye Haomou"
    static let feedbackEmail = "alexandrehaomou999@gmail.com"

    static var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"
    }
}
