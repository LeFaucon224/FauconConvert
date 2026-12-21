import SwiftUI

struct ScreenHeader: View {
    let title: String
    let subtitle: String
    var trailing: AnyView? = nil

    var body: some View {
        VStack(spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .font(FCFont.title)
                        .foregroundColor(FCColor.text)
                    Text(subtitle)
                        .font(FCFont.subtitle)
                        .foregroundColor(FCColor.textSecondary)
                }
                Spacer()
                if let trailing {
                    trailing
                }
            }
            .padding(.horizontal, 28)
            .padding(.top, 24)
            .padding(.bottom, 18)

            Divider()
        }
    }
}
