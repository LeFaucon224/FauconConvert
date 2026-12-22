import SwiftUI

/// Un bouton de grille (format de sortie, etc.) : plein en bleu quand choisi.
struct SegmentedChoiceButton: View {
    let title: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(isSelected ? .white : FCColor.text)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10)
                .background(
                    RoundedRectangle(cornerRadius: FCRadius.button)
                        .fill(isSelected ? FCColor.blue : FCColor.centerBackground)
                        .overlay(RoundedRectangle(cornerRadius: FCRadius.button).strokeBorder(FCColor.fieldBorder))
                )
        }
        .buttonStyle(.plain)
    }
}
