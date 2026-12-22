import SwiftUI

/// Remplace Picker(.menu) : sur certains réglages, son texte sélectionné ne
/// s'affichait pas (menu déroulant vide). Ce menu personnalisé affiche
/// toujours le libellé choisi, dans un style qui suit la charte graphique.
struct DropdownField<Value: Hashable>: View {
    let options: [(Value, String)]
    @Binding var selection: Value

    private var selectedTitle: String {
        options.first(where: { $0.0 == selection })?.1 ?? ""
    }

    var body: some View {
        Menu {
            ForEach(options, id: \.0) { option in
                Button(option.1) { selection = option.0 }
            }
        } label: {
            HStack {
                Text(selectedTitle)
                    .font(FCFont.body)
                    .foregroundColor(FCColor.text)
                Spacer(minLength: 8)
                Image(systemName: "chevron.up.chevron.down")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundColor(FCColor.textSecondary)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(
                RoundedRectangle(cornerRadius: FCRadius.button)
                    .fill(FCColor.centerBackground)
                    .overlay(RoundedRectangle(cornerRadius: FCRadius.button).strokeBorder(FCColor.fieldBorder))
            )
        }
        .menuStyle(.borderlessButton)
    }
}
