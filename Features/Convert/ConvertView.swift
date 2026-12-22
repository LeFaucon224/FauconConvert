import SwiftUI

struct ConvertView: View {
    @StateObject private var viewModel = ConvertViewModel()

    var body: some View {
        VStack(spacing: 0) {
            ScreenHeader(
                title: "Convertir",
                subtitle: viewModel.probedFile == nil ? "Aucune vidéo pour le moment" : "1 vidéo"
            )

            ScrollView {
                VStack(spacing: 16) {
                    if let message = viewModel.errorMessage {
                        ErrorBanner(message: message)
                    }

                    if let file = viewModel.probedFile {
                        ProbedFileCard(file: file, onRemove: viewModel.reset)
                    } else {
                        EmptyDropZone(isProbing: viewModel.isProbing, onChooseVideos: viewModel.chooseVideo)
                    }
                }
                .padding(28)
            }
        }
    }
}

private struct ErrorBanner: View {
    let message: String

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundColor(FCColor.error)
            Text(message)
                .font(FCFont.body)
                .foregroundColor(FCColor.text)
            Spacer(minLength: 0)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: FCRadius.card)
                .fill(FCColor.error.opacity(0.08))
        )
    }
}

private struct ProbedFileCard: View {
    let file: MediaFile
    let onRemove: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                Text(file.name)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(FCColor.text)
                    .lineLimit(1)
                Spacer()
                Button(action: onRemove) {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundColor(FCColor.textSecondary)
                }
                .buttonStyle(.plain)
            }

            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                InfoTile(label: "Durée", value: file.durationText)
                InfoTile(label: "Résolution", value: file.resolutionText)
                InfoTile(label: "Taille", value: file.fileSizeText)
                InfoTile(label: "Codec vidéo", value: file.videoCodec?.uppercased() ?? "—")
                InfoTile(label: "Son", value: file.hasAudio ? "\(file.audioTracks.count) piste(s)" : "Aucun son")
                InfoTile(label: "HDR", value: file.isHDR ? "Oui" : "Non")
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: FCRadius.card)
                .fill(FCColor.centerBackground)
                .overlay(RoundedRectangle(cornerRadius: FCRadius.card).strokeBorder(FCColor.border))
        )
    }
}

private struct InfoTile: View {
    let label: String
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label)
                .font(FCFont.label)
                .foregroundColor(FCColor.textSecondary)
            Text(value)
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(FCColor.text)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: FCRadius.button).fill(FCColor.blueLight))
    }
}

private struct EmptyDropZone: View {
    let isProbing: Bool
    let onChooseVideos: () -> Void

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

            Button(action: onChooseVideos) {
                HStack(spacing: 8) {
                    if isProbing {
                        ProgressView()
                            .scaleEffect(0.6)
                            .frame(width: 14, height: 14)
                    }
                    Text(isProbing ? "Analyse en cours…" : "Choisir des vidéos")
                        .font(.system(size: 14, weight: .semibold))
                }
                .foregroundColor(.white)
                .padding(.horizontal, 22)
                .padding(.vertical, 12)
                .background(RoundedRectangle(cornerRadius: FCRadius.button).fill(FCColor.blue))
            }
            .buttonStyle(.plain)
            .disabled(isProbing)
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
