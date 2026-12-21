import SwiftUI

struct AboutView: View {
    var body: some View {
        VStack(spacing: 0) {
            ScreenHeader(title: "À propos", subtitle: "\(AppInfo.displayName), version \(AppInfo.version)")

            ScrollView {
                VStack(spacing: 16) {
                    publisherCard
                    infoCard(title: "Une idée pour améliorer le logiciel ?") {
                        HStack(spacing: 4) {
                            Text("Écrivez à")
                                .foregroundColor(FCColor.text)
                            Text(AppInfo.feedbackEmail)
                                .foregroundColor(FCColor.blue)
                                .underline()
                        }
                        .font(FCFont.body)
                    }
                    infoCard(title: "Vie privée") {
                        Text("Vos vidéos restent sur ce Mac. Le logiciel n'envoie aucune donnée.")
                            .font(FCFont.body)
                            .foregroundColor(FCColor.text)
                    }
                    infoCard(title: "Logiciels utilisés") {
                        VStack(alignment: .leading, spacing: 14) {
                            Text("\(AppInfo.displayName) utilise FFmpeg, sous licence LGPL 2.1 ou ultérieure.")
                                .font(FCFont.body)
                                .foregroundColor(FCColor.text)
                            HStack(spacing: 10) {
                                secondaryButton("Lire la licence")
                                secondaryButton("Code source de FFmpeg")
                            }
                        }
                    }
                }
                .padding(28)
            }
        }
    }

    private var publisherCard: some View {
        HStack(spacing: 20) {
            Image("LeFauconLogo")
                .resizable()
                .aspectRatio(contentMode: .fill)
                .frame(width: 84, height: 84)
                .clipShape(RoundedRectangle(cornerRadius: 16))
                .overlay(
                    RoundedRectangle(cornerRadius: 16)
                        .strokeBorder(Color(hex: 0xE9A23B), lineWidth: 1.5)
                )

            VStack(alignment: .leading, spacing: 6) {
                Text(AppInfo.publisherName)
                    .font(.system(size: 26, weight: .bold))
                    .foregroundColor(.white)
                Text(AppInfo.publisherTagline)
                    .font(FCFont.body)
                    .foregroundColor(.white.opacity(0.7))
                Text("Fondateur : ")
                    .foregroundColor(.white.opacity(0.85))
                + Text(AppInfo.founderName)
                    .fontWeight(.semibold)
                    .foregroundColor(.white)
            }
            .font(FCFont.body)

            Spacer(minLength: 0)
        }
        .padding(24)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: FCRadius.card).fill(Color(hex: 0x0E1C40)))
    }

    private func infoCard<Content: View>(title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.system(size: 15, weight: .semibold))
                .foregroundColor(FCColor.text)
            content()
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: FCRadius.card)
                .fill(FCColor.centerBackground)
                .overlay(RoundedRectangle(cornerRadius: FCRadius.card).strokeBorder(FCColor.border))
        )
    }

    private func secondaryButton(_ title: String) -> some View {
        Button(action: {}) {
            Text(title)
                .font(.system(size: 13, weight: .medium))
                .foregroundColor(FCColor.text)
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(
                    RoundedRectangle(cornerRadius: FCRadius.button)
                        .strokeBorder(FCColor.fieldBorder)
                )
        }
        .buttonStyle(.plain)
    }
}
