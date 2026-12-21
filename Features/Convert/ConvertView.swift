import SwiftUI

struct ConvertView: View {
    var body: some View {
        VStack(spacing: 0) {
            ScreenHeader(title: "Convertir", subtitle: "Aucune vidéo pour le moment")

            ScrollView {
                EmptyDropZone()
                    .padding(28)
            }
        }
    }
}

private struct EmptyDropZone: View {
    var body: some View {
        VStack(spacing: 18) {
            Spacer(minLength: 60)

            ZStack {
                RoundedRectangle(cornerRadius: 14)
                    .fill(FCColor.blueLight)
                    .frame(width: 130, height: 90)
                    .offset(x: -16, y: 0)

                RoundedRectangle(cornerRadius: 16)
                    .fill(FCColor.blue)
                    .frame(width: 100, height: 100)
                    .overlay(
                        Image(systemName: "play.fill")
                            .font(.system(size: 34))
                            .foregroundColor(.white)
                    )
                    .offset(x: 16, y: 6)
            }
            .frame(height: 110)

            Text("Glissez vos vidéos ici")
                .font(.system(size: 24, weight: .bold))
                .foregroundColor(FCColor.text)

            Text("Un fichier, plusieurs ou un dossier entier. Vos vidéos restent\nsur ce Mac.")
                .font(FCFont.body)
                .foregroundColor(FCColor.textSecondary)
                .multilineTextAlignment(.center)

            Button(action: {}) {
                Text("Choisir des vidéos")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 22)
                    .padding(.vertical, 12)
                    .background(RoundedRectangle(cornerRadius: FCRadius.button).fill(FCColor.blue))
            }
            .buttonStyle(.plain)
            .padding(.top, 4)

            Text("MOV, MP4, M4V, MKV, AVI, WebM, FLV, WMV, 3GP, MPG, TS")
                .font(FCFont.detail)
                .foregroundColor(FCColor.textSecondary)
                .padding(.top, 8)

            Spacer(minLength: 60)
        }
        .frame(maxWidth: .infinity, minHeight: 560)
        .background(
            RoundedRectangle(cornerRadius: 14)
                .strokeBorder(FCColor.fieldBorder, style: StrokeStyle(lineWidth: 1.5, dash: [6, 5]))
        )
    }
}
