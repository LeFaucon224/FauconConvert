import SwiftUI

/// Écran provisoire pour les fonctions qui arrivent dans une étape suivante
/// du plan de développement (voir docs/CAHIER_DES_CHARGES.md).
struct PlaceholderView: View {
    let item: NavigationItem

    var body: some View {
        VStack(spacing: 0) {
            ScreenHeader(title: item.title, subtitle: "Bientôt disponible")

            VStack(spacing: 10) {
                Spacer()
                Image(systemName: item.symbolName)
                    .font(.system(size: 36))
                    .foregroundColor(FCColor.textSecondary)
                Text("Cet écran arrive à une prochaine étape.")
                    .font(FCFont.body)
                    .foregroundColor(FCColor.textSecondary)
                Spacer()
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}
