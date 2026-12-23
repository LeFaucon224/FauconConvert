import SwiftUI
import UniformTypeIdentifiers

struct RemoveAudioView: View {
    @StateObject private var viewModel = RemoveAudioViewModel()
    @State private var isDropTargeted = false

    private var hasJobs: Bool { !viewModel.jobs.isEmpty }

    var body: some View {
        HStack(spacing: 0) {
            VStack(spacing: 0) {
                ScreenHeader(
                    title: "Retirer le son",
                    subtitle: subtitleText,
                    trailing: hasJobs ? AnyView(addButton) : nil
                )

                ScrollView {
                    VStack(spacing: 16) {
                        if let message = viewModel.errorMessage {
                            RemoveAudioErrorBanner(message: message)
                        }

                        ForEach(viewModel.jobs) { job in
                            RemoveAudioJobRow(
                                job: job,
                                onCancel: { viewModel.cancelJob(job.id) },
                                onRemove: { viewModel.removeJob(job.id) },
                                onReveal: viewModel.revealInFinder
                            )
                        }

                        if hasJobs {
                            MoreVideosDropZone(isTargeted: isDropTargeted, onChoose: viewModel.chooseVideos)
                                .onDrop(of: [.fileURL], isTargeted: $isDropTargeted, perform: handleDrop)
                        } else {
                            EmptyVideosDropZone(isProbing: viewModel.isProbing, onChoose: viewModel.chooseVideos)
                                .onDrop(of: [.fileURL], isTargeted: $isDropTargeted, perform: handleDrop)
                        }
                    }
                    .padding(28)
                }

                if hasJobs {
                    Divider()
                    bottomBar
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            if hasJobs {
                Divider()
                RemoveAudioSettingsPanel(nameSuffix: $viewModel.nameSuffix, alsoExtractMP3: $viewModel.alsoExtractMP3)
                    .frame(width: 280)
            }
        }
        .background(
            Group {
                Button("Ajouter des vidéos", action: viewModel.chooseVideos)
                    .keyboardShortcut("o", modifiers: .command)
                Button("Retirer le son", action: viewModel.removeAudioFromAll)
                    .keyboardShortcut(.return, modifiers: .command)
                    .disabled(!hasJobs)
                Button("Arrêter", action: viewModel.cancelAllJobs)
                    .keyboardShortcut(".", modifiers: .command)
                    .disabled(!hasJobs)
                Button("Retirer de la liste", action: viewModel.removeLastJob)
                    .keyboardShortcut(.delete, modifiers: [])
                    .disabled(!hasJobs)
            }
            .opacity(0)
        )
    }

    private var subtitleText: String {
        guard hasJobs else { return "Aucune vidéo pour le moment" }
        let totalBytes = viewModel.jobs.reduce(Int64(0)) { $0 + $1.source.fileSize }
        let sizeText = ByteCountFormatter.string(fromByteCount: totalBytes, countStyle: .file)
        let count = viewModel.jobs.count
        return "\(count) vidéo\(count > 1 ? "s" : ""), \(sizeText) au total"
    }

    private var addButton: some View {
        Button(action: viewModel.chooseVideos) {
            Text("Ajouter des vidéos")
                .font(.system(size: 13, weight: .medium))
                .foregroundColor(FCColor.text)
                .padding(.horizontal, 16)
                .padding(.vertical, 9)
                .background(RoundedRectangle(cornerRadius: FCRadius.button).strokeBorder(FCColor.fieldBorder))
        }
        .buttonStyle(.plain)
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

            Button(action: viewModel.removeAudioFromAll) {
                Text("Retirer le son")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 22)
                    .padding(.vertical, 12)
                    .background(RoundedRectangle(cornerRadius: FCRadius.button).fill(FCColor.blue))
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 28)
        .padding(.vertical, 16)
    }

    private func handleDrop(providers: [NSItemProvider]) -> Bool {
        let collector = URLCollector()
        let group = DispatchGroup()

        for provider in providers where provider.canLoadObject(ofClass: URL.self) {
            group.enter()
            _ = provider.loadObject(ofClass: URL.self) { url, _ in
                if let url { collector.add(url) }
                group.leave()
            }
        }

        group.notify(queue: .main) {
            let urls = collector.urls
            if !urls.isEmpty {
                viewModel.addVideos(from: urls)
            }
        }
        return true
    }
}

private struct RemoveAudioErrorBanner: View {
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
        .background(RoundedRectangle(cornerRadius: FCRadius.card).fill(FCColor.error.opacity(0.08)))
    }
}

private struct RemoveAudioJobRow: View {
    let job: ConversionJob
    let onCancel: () -> Void
    let onRemove: () -> Void
    let onReveal: (URL) -> Void

    var body: some View {
        HStack(spacing: 14) {
            RoundedRectangle(cornerRadius: 10)
                .fill(FCColor.blueLight)
                .frame(width: 64, height: 48)
                .overlay(Image(systemName: "speaker.slash").foregroundColor(FCColor.blue))

            VStack(alignment: .leading, spacing: 4) {
                Text(job.source.name)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(FCColor.text)
                    .lineLimit(1)
                Text("\(job.source.durationText) · \(job.source.resolutionText) · \(job.source.fileSizeText)")
                    .font(FCFont.detail)
                    .foregroundColor(FCColor.textSecondary)
                if case .running(let progress) = job.state {
                    ProgressView(value: progress).frame(maxWidth: 260)
                }
            }

            Spacer(minLength: 0)

            VStack(alignment: .trailing, spacing: 4) {
                Text("Copie muette")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(FCColor.text)
                statusLabel
            }

            trailingControl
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
        switch job.state {
        case nil, .waiting:
            Text("En attente").font(FCFont.detail).foregroundColor(FCColor.textSecondary)
        case .running(let progress):
            Text("\(Int((progress * 100).rounded())) %").font(FCFont.detail).foregroundColor(FCColor.blue)
        case .paused:
            Text("En pause").font(FCFont.detail).foregroundColor(FCColor.textSecondary)
        case .completed:
            Text("Terminé").font(FCFont.detail).foregroundColor(FCColor.success)
        case .failed:
            Text("Échec").font(FCFont.detail).foregroundColor(FCColor.error)
        case .cancelled:
            Text("Annulé").font(FCFont.detail).foregroundColor(FCColor.textSecondary)
        }
    }

    @ViewBuilder
    private var trailingControl: some View {
        switch job.state {
        case .waiting, .running, .paused:
            Button(action: onCancel) {
                Image(systemName: "xmark")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(FCColor.textSecondary)
                    .frame(width: 26, height: 26)
                    .background(Circle().fill(FCColor.blueLight))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Annuler")
        case .completed(let url):
            Button(action: { onReveal(url) }) {
                Text("Afficher")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(FCColor.text)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(RoundedRectangle(cornerRadius: FCRadius.button).strokeBorder(FCColor.fieldBorder))
            }
            .buttonStyle(.plain)
        case nil, .failed, .cancelled:
            Button(action: onRemove) {
                Image(systemName: "xmark.circle.fill")
                    .foregroundColor(FCColor.textSecondary)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Retirer de la liste")
        }
    }
}

private struct EmptyVideosDropZone: View {
    let isProbing: Bool
    let onChoose: () -> Void

    var body: some View {
        VStack(spacing: 18) {
            Spacer(minLength: 60)
            Image(systemName: "speaker.slash")
                .font(.system(size: 48))
                .foregroundColor(FCColor.blue)
            Text("Glissez vos vidéos ici")
                .font(.system(size: 24, weight: .bold))
                .foregroundColor(FCColor.text)
            Text("Les vidéos d'origine gardent leur son.")
                .font(FCFont.body)
                .foregroundColor(FCColor.textSecondary)

            Button(action: onChoose) {
                HStack(spacing: 8) {
                    if isProbing {
                        ProgressView().scaleEffect(0.6).frame(width: 14, height: 14)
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
            Spacer(minLength: 60)
        }
        .frame(maxWidth: .infinity, minHeight: 500)
        .background(
            RoundedRectangle(cornerRadius: 14)
                .strokeBorder(FCColor.fieldBorder, style: StrokeStyle(lineWidth: 1.5, dash: [6, 5]))
        )
    }
}

private struct MoreVideosDropZone: View {
    let isTargeted: Bool
    let onChoose: () -> Void

    var body: some View {
        VStack(spacing: 6) {
            Text("Glissez d'autres vidéos ici")
                .font(.system(size: 15, weight: .semibold))
                .foregroundColor(FCColor.text)
            Text("Les vidéos d'origine gardent leur son")
                .font(FCFont.detail)
                .foregroundColor(FCColor.textSecondary)
        }
        .frame(maxWidth: .infinity, minHeight: 110)
        .background(
            RoundedRectangle(cornerRadius: 14)
                .fill(isTargeted ? FCColor.blueLight : Color.clear)
                .overlay(
                    RoundedRectangle(cornerRadius: 14)
                        .strokeBorder(FCColor.fieldBorder, style: StrokeStyle(lineWidth: 1.5, dash: [6, 5]))
                )
        )
        .onTapGesture(perform: onChoose)
    }
}

private struct RemoveAudioSettingsPanel: View {
    @Binding var nameSuffix: String
    @Binding var alsoExtractMP3: Bool

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Image intacte")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(FCColor.text)
                    Text("La vidéo est copiée sans recompression. Seul le son est enlevé.")
                        .font(FCFont.detail)
                        .foregroundColor(FCColor.textSecondary)
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: FCRadius.card).fill(FCColor.blueLight))

                VStack(alignment: .leading, spacing: 6) {
                    Text("Format")
                        .font(FCFont.body)
                        .foregroundColor(FCColor.text)
                    DropdownField(options: [(0, "Comme l'original")], selection: .constant(0))
                    Text("Retirer le son ne recompresse jamais l'image : le conteneur reste celui d'origine.")
                        .font(FCFont.label)
                        .foregroundColor(FCColor.textSecondary)
                }

                VStack(alignment: .leading, spacing: 6) {
                    Text("Ajouter au nom")
                        .font(FCFont.body)
                        .foregroundColor(FCColor.text)
                    TextField("", text: $nameSuffix)
                        .textFieldStyle(.roundedBorder)
                        .foregroundColor(FCColor.text)
                }

                Toggle("Garder aussi le son en MP3", isOn: $alsoExtractMP3)
                    .toggleStyle(.checkbox)

                Spacer(minLength: 0)
            }
            .padding(20)
        }
        .background(FCColor.settingsBackground)
    }
}
