import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct ExtractAudioView: View {
    @StateObject private var viewModel = ExtractAudioViewModel()
    @State private var isDropTargeted = false

    var body: some View {
        HStack(spacing: 0) {
            VStack(spacing: 0) {
                ScreenHeader(
                    title: "Extraire le son",
                    subtitle: subtitleText,
                    trailing: viewModel.sourceFile == nil ? nil : AnyView(changeButton)
                )

                ScrollView {
                    VStack(spacing: 16) {
                        if let message = viewModel.errorMessage {
                            InlineErrorBanner(message: message)
                        }

                        if let file = viewModel.sourceFile {
                            if file.hasAudio {
                                content(for: file)
                            } else {
                                NoAudioNotice()
                            }
                        } else {
                            EmptyAudioDropZone(isProbing: viewModel.isProbing, onChoose: viewModel.chooseVideo)
                                .onDrop(of: [.fileURL], isTargeted: $isDropTargeted, perform: handleDrop)
                        }
                    }
                    .padding(28)
                }

                if viewModel.sourceFile != nil, viewModel.hasAudio {
                    Divider()
                    bottomBar
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            if viewModel.sourceFile != nil, viewModel.hasAudio {
                Divider()
                ExtractSettingsPanel(
                    preset: $viewModel.preset,
                    tracks: viewModel.sourceFile?.audioTracks ?? [],
                    isLocked: viewModel.conversionState?.isActive == true,
                    onTrackChange: viewModel.selectTrack
                )
                .frame(width: 280)
            }
        }
        .background(
            Group {
                Button("Choisir une vidéo", action: viewModel.chooseVideo)
                    .keyboardShortcut("o", modifiers: .command)
                Button("Extraire", action: viewModel.extract)
                    .keyboardShortcut(.return, modifiers: .command)
                    .disabled(viewModel.sourceFile == nil || !viewModel.hasAudio)
                Button("Arrêter", action: viewModel.cancel)
                    .keyboardShortcut(".", modifiers: .command)
                    .disabled(viewModel.sourceFile == nil)
                Button("Retirer", action: viewModel.reset)
                    .keyboardShortcut(.delete, modifiers: [])
                    .disabled(viewModel.sourceFile == nil)
            }
            .opacity(0)
        )
    }

    private var subtitleText: String {
        guard let file = viewModel.sourceFile else { return "Aucune vidéo pour le moment" }
        return "\(file.name) · \(file.durationText) · \(file.fileSizeText)"
    }

    private var changeButton: some View {
        Button(action: viewModel.chooseVideo) {
            Text("Changer de vidéo")
                .font(.system(size: 13, weight: .medium))
                .foregroundColor(FCColor.text)
                .padding(.horizontal, 16)
                .padding(.vertical, 9)
                .background(RoundedRectangle(cornerRadius: FCRadius.button).strokeBorder(FCColor.fieldBorder))
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private func content(for file: MediaFile) -> some View {
        RoundedRectangle(cornerRadius: 14)
            .fill(
                LinearGradient(
                    colors: [FCColor.blueLight, FCColor.blue.opacity(0.35)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
            .frame(minHeight: 340)
            .overlay(Image(systemName: "waveform").font(.system(size: 60)).foregroundColor(.white.opacity(0.85)))

        if viewModel.isGeneratingWaveform {
            ProgressView("Analyse du son…")
                .frame(maxWidth: .infinity)
                .padding(.vertical, 20)
        } else {
            VStack(spacing: 16) {
                HStack(spacing: 14) {
                    Text(timeText(viewModel.trimStart))
                        .font(FCFont.body)
                        .foregroundColor(FCColor.text)

                    Button(action: viewModel.togglePreview) {
                        Image(systemName: viewModel.isPreviewing ? "pause.fill" : "play.fill")
                            .foregroundColor(.white)
                            .frame(width: 44, height: 44)
                            .background(Circle().fill(FCColor.text))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(viewModel.isPreviewing ? "Mettre en pause l'aperçu" : "Écouter la partie sélectionnée")

                    Text(timeText(viewModel.trimEnd))
                        .font(FCFont.body)
                        .foregroundColor(FCColor.text)
                }
                .frame(maxWidth: .infinity)

                WaveformTrimView(
                    peaks: viewModel.waveformPeaks,
                    duration: file.duration,
                    trimStart: $viewModel.trimStart,
                    trimEnd: $viewModel.trimEnd
                )

                HStack {
                    Text("Début \(timeText(viewModel.trimStart))")
                        .font(FCFont.body)
                        .foregroundColor(FCColor.text)
                    Spacer()
                    Text(viewModel.keptDurationText)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(FCColor.blue)
                    Spacer()
                    Text("Fin \(timeText(viewModel.trimEnd))")
                        .font(FCFont.body)
                        .foregroundColor(FCColor.text)
                }
            }
        }
    }

    private func timeText(_ seconds: Double) -> String {
        let total = Int(seconds.rounded())
        return String(format: "%02d:%02d", total / 60, total % 60)
    }

    private var bottomBar: some View {
        HStack {
            HStack(spacing: 4) {
                Text("Enregistrer dans")
                    .foregroundColor(FCColor.textSecondary)
                Text("Musique › Extraits")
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
            Button(action: viewModel.extract) {
                Text("Extraire en \(viewModel.preset.format.title)")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 22)
                    .padding(.vertical, 12)
                    .background(RoundedRectangle(cornerRadius: FCRadius.button).fill(FCColor.blue))
            }
            .buttonStyle(.plain)

        case .waiting, .running, .paused:
            HStack(spacing: 12) {
                if case .running(let progress) = viewModel.conversionState {
                    Text("\(Int((progress * 100).rounded())) %")
                        .font(FCFont.detail)
                        .foregroundColor(FCColor.textSecondary)
                }
                Button(action: viewModel.cancel) {
                    Text("Annuler")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(FCColor.text)
                        .padding(.horizontal, 22)
                        .padding(.vertical, 12)
                        .background(RoundedRectangle(cornerRadius: FCRadius.button).strokeBorder(FCColor.fieldBorder))
                }
                .buttonStyle(.plain)
            }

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

    private func handleDrop(providers: [NSItemProvider]) -> Bool {
        guard let provider = providers.first(where: { $0.canLoadObject(ofClass: URL.self) }) else { return false }
        _ = provider.loadObject(ofClass: URL.self) { url, _ in
            guard let videoURL = VideoFileScanner.collectVideoFiles(from: [url].compactMap { $0 }).first else { return }
            DispatchQueue.main.async {
                viewModel.loadVideo(url: videoURL)
            }
        }
        return true
    }
}

private struct InlineErrorBanner: View {
    let message: String

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundColor(FCColor.error)
            Text(message)
                .font(FCFont.body)
                .foregroundColor(FCColor.text)
                .textSelection(.enabled)
            Spacer(minLength: 0)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: FCRadius.card).fill(FCColor.error.opacity(0.08)))
    }
}

private struct NoAudioNotice: View {
    var body: some View {
        VStack(spacing: 10) {
            Spacer()
            Image(systemName: "speaker.slash")
                .font(.system(size: 36))
                .foregroundColor(FCColor.textSecondary)
            Text("Cette vidéo n'a pas de son")
                .font(.system(size: 16, weight: .semibold))
                .foregroundColor(FCColor.text)
            Spacer()
        }
        .frame(maxWidth: .infinity, minHeight: 300)
    }
}

private struct EmptyAudioDropZone: View {
    let isProbing: Bool
    let onChoose: () -> Void

    var body: some View {
        VStack(spacing: 18) {
            Spacer(minLength: 60)
            Image(systemName: "music.note")
                .font(.system(size: 48))
                .foregroundColor(FCColor.blue)
            Text("Choisissez une vidéo pour en extraire le son")
                .font(.system(size: 18, weight: .semibold))
                .foregroundColor(FCColor.text)

            Button(action: onChoose) {
                HStack(spacing: 8) {
                    if isProbing {
                        ProgressView().scaleEffect(0.6).frame(width: 14, height: 14)
                    }
                    Text(isProbing ? "Analyse en cours…" : "Choisir une vidéo")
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

private struct ExtractSettingsPanel: View {
    @Binding var preset: AudioOutputPreset
    let tracks: [AudioTrackInfo]
    let isLocked: Bool
    let onTrackChange: (Int) -> Void

    private let columns = [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text("Format du son")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(FCColor.text)

                LazyVGrid(columns: columns, spacing: 10) {
                    ForEach(AudioOutputFormat.allCases) { format in
                        SegmentedChoiceButton(
                            title: format.title,
                            isSelected: preset.format == format,
                            action: { preset.format = format }
                        )
                    }
                }

                if preset.format.usesBitrate {
                    labeled("Qualité") {
                        DropdownField(
                            options: preset.format.bitrateOptions.map { ($0, "\($0) kb/s") },
                            selection: $preset.bitrateKbps
                        )
                    }
                } else if preset.format == .wav {
                    labeled("Qualité") {
                        DropdownField(
                            options: [(16, "PCM 16 bits"), (24, "PCM 24 bits")],
                            selection: $preset.bitDepth
                        )
                    }
                } else {
                    labeled("Qualité") {
                        Text("Sans perte")
                            .font(FCFont.body)
                            .foregroundColor(FCColor.textSecondary)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 7)
                    }
                }

                if tracks.count > 1 {
                    labeled("Piste") {
                        DropdownField(
                            options: tracks.enumerated().map { index, track in
                                (index, "Piste \(index + 1), \(track.channels >= 2 ? "stéréo" : "mono")")
                            },
                            selection: Binding(
                                get: { preset.trackIndex },
                                set: { onTrackChange($0) }
                            )
                        )
                    }
                }

                Text("Améliorer")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(FCColor.text)
                    .padding(.top, 4)

                Toggle("Équilibrer le volume", isOn: $preset.normalizeVolume)
                    .toggleStyle(.checkbox)
                Toggle("Fondu au début et à la fin", isOn: $preset.fadeInOut)
                    .toggleStyle(.checkbox)

                Spacer(minLength: 0)
            }
            .padding(20)
        }
        .background(FCColor.settingsBackground)
        .disabled(isLocked)
        .opacity(isLocked ? 0.6 : 1)
    }

    private func labeled<Content: View>(_ label: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label)
                .font(FCFont.body)
                .foregroundColor(FCColor.text)
            content()
        }
    }
}
