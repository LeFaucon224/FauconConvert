import AppKit
import SwiftUI

struct ConvertView: View {
    @StateObject private var viewModel = ConvertViewModel()

    var body: some View {
        HStack(spacing: 0) {
            VStack(spacing: 0) {
                ScreenHeader(
                    title: "Convertir",
                    subtitle: viewModel.probedFile == nil ? "Aucune vidéo pour le moment" : "1 vidéo",
                    trailing: viewModel.probedFile == nil ? nil : AnyView(addButton)
                )

                ScrollView {
                    VStack(spacing: 16) {
                        if let message = viewModel.errorMessage {
                            ErrorBanner(message: message)
                        }

                        if case .failed(let message) = viewModel.conversionState {
                            ErrorBanner(message: message, isCopyable: true)
                        }

                        if let file = viewModel.probedFile {
                            ProbedFileRow(file: file, state: viewModel.conversionState, onRemove: viewModel.reset)
                        } else {
                            EmptyDropZone(isProbing: viewModel.isProbing, onChooseVideos: viewModel.chooseVideo)
                        }
                    }
                    .padding(28)
                }

                if viewModel.probedFile != nil {
                    Divider()
                    bottomBar
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            if viewModel.probedFile != nil {
                Divider()
                OutputSettingsPanel(preset: $viewModel.preset, isLocked: viewModel.isConverting)
                    .frame(width: 280)
            }
        }
    }

    private var addButton: some View {
        Button(action: viewModel.chooseVideo) {
            Text("Ajouter des vidéos")
                .font(.system(size: 13, weight: .medium))
                .foregroundColor(FCColor.text)
                .padding(.horizontal, 16)
                .padding(.vertical, 9)
                .background(RoundedRectangle(cornerRadius: FCRadius.button).strokeBorder(FCColor.fieldBorder))
        }
        .buttonStyle(.plain)
        .disabled(viewModel.isConverting)
    }

    private var bottomBar: some View {
        HStack {
            HStack(spacing: 4) {
                Text("Enregistrer dans")
                    .foregroundColor(FCColor.textSecondary)
                Text("Films › Convertis")
                    .fontWeight(.semibold)
                    .foregroundColor(FCColor.text)
            }
            .font(FCFont.detail)

            Spacer()

            actionArea
        }
        .padding(.horizontal, 28)
        .padding(.vertical, 16)
    }

    @ViewBuilder
    private var actionArea: some View {
        switch viewModel.conversionState {
        case nil, .cancelled, .failed:
            Button(action: viewModel.convert) {
                Text("Convertir en \(viewModel.preset.format.title)")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 22)
                    .padding(.vertical, 12)
                    .background(RoundedRectangle(cornerRadius: FCRadius.button).fill(FCColor.blue))
            }
            .buttonStyle(.plain)

        case .waiting, .running:
            Button(action: viewModel.cancelConversion) {
                Text("Annuler")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(FCColor.text)
                    .padding(.horizontal, 22)
                    .padding(.vertical, 12)
                    .background(RoundedRectangle(cornerRadius: FCRadius.button).strokeBorder(FCColor.fieldBorder))
            }
            .buttonStyle(.plain)

        case .completed(let url):
            Button(action: { viewModel.revealInFinder(url) }) {
                Text("Afficher dans le Finder")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 22)
                    .padding(.vertical, 12)
                    .background(RoundedRectangle(cornerRadius: FCRadius.button).fill(FCColor.blue))
            }
            .buttonStyle(.plain)
        }
    }
}

private struct ErrorBanner: View {
    let message: String
    var isCopyable = false

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundColor(FCColor.error)
            Text(message)
                .font(FCFont.body)
                .foregroundColor(FCColor.text)
                .textSelection(.enabled)
            Spacer(minLength: 0)
            if isCopyable {
                Button(action: copyToPasteboard) {
                    Text("Copier")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(FCColor.text)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(RoundedRectangle(cornerRadius: FCRadius.button).strokeBorder(FCColor.fieldBorder))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: FCRadius.card).fill(FCColor.error.opacity(0.08)))
    }

    private func copyToPasteboard() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(message, forType: .string)
    }
}

private struct ProbedFileRow: View {
    let file: MediaFile
    let state: ConversionState?
    let onRemove: () -> Void

    var body: some View {
        HStack(spacing: 14) {
            RoundedRectangle(cornerRadius: 10)
                .fill(FCColor.blueLight)
                .frame(width: 64, height: 48)
                .overlay(Image(systemName: "film").foregroundColor(FCColor.blue))

            VStack(alignment: .leading, spacing: 4) {
                Text(file.name)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(FCColor.text)
                    .lineLimit(1)
                Text("\(file.durationText) · \(file.resolutionText) · \(file.fileSizeText)")
                    .font(FCFont.detail)
                    .foregroundColor(FCColor.textSecondary)

                if case .running(let progress) = state {
                    ProgressView(value: progress)
                        .frame(maxWidth: 260)
                }
            }

            Spacer(minLength: 0)

            VStack(alignment: .trailing, spacing: 6) {
                statusLabel
                if state == nil {
                    Button(action: onRemove) {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundColor(FCColor.textSecondary)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: FCRadius.card)
                .fill(FCColor.centerBackground)
                .overlay(RoundedRectangle(cornerRadius: FCRadius.card).strokeBorder(FCColor.border))
        )
    }

    @ViewBuilder
    private var statusLabel: some View {
        switch state {
        case nil:
            Text("En attente").font(FCFont.detail).foregroundColor(FCColor.textSecondary)
        case .waiting:
            Text("En attente").font(FCFont.detail).foregroundColor(FCColor.textSecondary)
        case .running(let progress):
            Text("\(Int((progress * 100).rounded())) %")
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(FCColor.blue)
        case .completed:
            Text("Terminé").font(.system(size: 13, weight: .semibold)).foregroundColor(FCColor.success)
        case .failed:
            Text("Échec").font(.system(size: 13, weight: .semibold)).foregroundColor(FCColor.error)
        case .cancelled:
            Text("Annulé").font(FCFont.detail).foregroundColor(FCColor.textSecondary)
        }
    }
}

private struct OutputSettingsPanel: View {
    @Binding var preset: OutputPreset
    let isLocked: Bool

    private let columns = [GridItem(.flexible()), GridItem(.flexible())]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text("Format de sortie")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(FCColor.text)

                LazyVGrid(columns: columns, spacing: 10) {
                    ForEach(OutputFormat.allCases) { format in
                        FormatButton(
                            format: format,
                            isSelected: preset.format == format,
                            action: { preset.format = format }
                        )
                    }
                }

                Toggle(isOn: $preset.useDirectCopyWhenPossible) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Conversion directe")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundColor(FCColor.text)
                        Text("Change seulement le format quand c'est possible : très rapide, qualité intacte.")
                            .font(FCFont.detail)
                            .foregroundColor(FCColor.textSecondary)
                    }
                }
                .toggleStyle(.checkbox)
                .padding(14)
                .background(RoundedRectangle(cornerRadius: FCRadius.card).fill(FCColor.blueLight))
                .disabled(isLocked)

                VStack(alignment: .leading, spacing: 12) {
                    labeledPicker("Résolution") {
                        DropdownField(
                            options: VideoResolution.allCases.map { ($0, $0.title) },
                            selection: $preset.resolution
                        )
                    }

                    labeledPicker("Codec vidéo") {
                        DropdownField(
                            options: VideoCodecChoice.allCases.map { ($0, $0.title) },
                            selection: $preset.videoCodec
                        )
                    }
                }
                .opacity(preset.useDirectCopyWhenPossible ? 0.4 : 1)
                .disabled(preset.useDirectCopyWhenPossible || isLocked)

                Spacer(minLength: 0)
            }
            .padding(20)
        }
        .background(FCColor.settingsBackground)
    }

    private func labeledPicker<Content: View>(_ label: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label)
                .font(FCFont.body)
                .foregroundColor(FCColor.text)
            content()
        }
    }
}

/// Remplace Picker(.menu) : sur certains réglages, son texte sélectionné ne
/// s'affichait pas (menu déroulant vide). Ce menu personnalisé affiche
/// toujours le libellé choisi, dans un style qui suit la charte graphique.
private struct DropdownField<Value: Hashable>: View {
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

private struct FormatButton: View {
    let format: OutputFormat
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(format.title)
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(isSelected ? .white : FCColor.text)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10)
                .opacity(format.isImplemented ? 1 : 0.4)
                .background(
                    RoundedRectangle(cornerRadius: FCRadius.button)
                        .fill(isSelected ? FCColor.blue : FCColor.centerBackground)
                        .overlay(RoundedRectangle(cornerRadius: FCRadius.button).strokeBorder(FCColor.fieldBorder))
                )
        }
        .buttonStyle(.plain)
        .disabled(!format.isImplemented)
        .help(format.isImplemented ? "" : "Ce format arrive à une prochaine étape")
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
