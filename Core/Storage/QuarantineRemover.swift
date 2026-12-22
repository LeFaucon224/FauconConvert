import Foundation

/// Un fichier téléchargé (donc tout le contenu du .app une fois copié depuis
/// le .dmg) porte l'attribut `com.apple.quarantine`. Sans abonnement Apple
/// Developer, les binaires de Contents/Helpers restent marqués ainsi même
/// après que l'utilisateur a autorisé l'ouverture de l'application, ce qui
/// empêche `Process` de les lancer. On retire cet attribut avant chaque
/// utilisation : sans effet s'il est déjà absent.
enum QuarantineRemover {
    static func clearQuarantine(at url: URL) {
        url.path.withCString { path in
            _ = removexattr(path, "com.apple.quarantine", 0)
        }
    }
}
