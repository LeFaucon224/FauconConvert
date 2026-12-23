import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct TrimView: View {
    @StateObject private var viewModel = TrimViewModel()
    @State private var isDropTargeted = false
    @State private var startText = ""
    @State private var endText = ""

    var body: some View {
        HStack(spacing: 0) {
            VStack(spacing: 0) {
                ScreenHeader(
                    title: "Découper",
                    subtitle: subtitleText,
                    trailing: viewModel.sourceFile == nil ? nil : AnyView(changeButton)
                )

                ScrollView {
                    VStack(spacing: 16) {
                        if let message = viewModel.errorMessage {
                            TrimErrorBanner(message: message)
                        }

                        if let file = viewModel.sourceFile {
                            content(for: file)
                        } else {
                            EmptyTrimDropZone(isProbing: viewModel.isProbing, onChoose: viewModel.chooseVideo)
                                .onDrop(of: [.fileURL], isTargeted: $isDropTargeted, perform: handleDrop)
                        }
                    }
                    .padding(28)
                }

                if viewModel.sourceFile != nil {
                    Divider()
                    bottomBar
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            if viewModel.sourceFile != nil {
                Divider()
                TrimSettingsPanel(
                    startText: $startText,
                    endText: $endText,
                    cutType: $viewModel.cutType,
                    format: $viewModel.format,
                    isLocked: viewModel.conversionState?.isActive == true,
                    onCommitStart: commitStart,
                    onCommitEnd: commitEnd
                )
                .frame(width: 280)
            }
        }
        .background(
            Group {
                Button("Choisir une vidéo", action: viewModel.chooseVideo)
                    .keyboardShortcut("o", modifiers: .command)
                Button("Découper", action: viewModel.trim)
                    .keyboardShortcut(.return, modifiers: .command)
                    .disabled(viewModel.sourceFile == nil)
                Button("Arrêter", action: viewModel.cancel)
                    .keyboardShortcut(".", modifiers: .command)
                    .disabled(viewModel.sourceFile == nil)
                Button("Retirer", action: viewModel.reset)
                    .keyboardShortcut(.delete, modifiers: [])
                    .disabled(viewModel.sourceFile == nil)
            }
            .opacity(0)
        )
        .onChange(of: viewModel.trimStart) { newValue in
            syncTextFields()
            viewModel.updatePreview(at: newValue)
        }
        .onChange(of: viewModel.trimEnd) { newValue in
            syncTextFields()
            viewModel.updatePreview(at: newValue)
        }
    }

    private var subtitleText: String {
        guard let file = viewModel.sourceFile else { return "Aucune vidéo pour le moment" }
        return "\(file.name) · \(file.durationText) · \(file.resolutionText)"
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
        Group {
            if let image = viewModel.previewImage {
                Image(nsImage: image)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(maxWidth: .infinity, minHeight: 340, maxHeight: 340)
                    .background(Color.black)
            } else {
                LinearGradient(
                    colors: [Color(hex: 0x6FA8DC), Color(hex: 0x1F3B57)],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .frame(minHeight: 340)
                .overlay(Image(systemName: "scissors").font(.system(size: 54)).foregroundColor(.white.opacity(0.85)))
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 14))

        VStack(spacing: 16) {
            HStack(spacing: 14) {
                Text(TimecodeFormatter.string(from: viewModel.trimStart))
                    .font(FCFont.body)
                    .foregroundColor(FCColor.text)

                Image(systemName: "play.fill")
                    .foregroundColor(.white)
                    .frame(width: 44, height: 44)
                    .background(Circle().fill(FCColor.text))

                Text(TimecodeFormatter.string(from: viewModel.trimEnd))
                    .font(FCFont.body)
                    .foregroundColor(FCColor.text)
            }
            .frame(maxWidth: .infinity)

            WaveformTrimView(
                peaks: Array(repeating: Float(1.0), count: 48),
                duration: file.duration,
                trimStart: $viewModel.trimStart,
                trimEnd: $viewModel.trimEnd
            )

            HStack {
                Text("Début \(TimecodeFormatter.string(from: viewModel.trimStart))")
                    .font(FCFont.body)
                    .foregroundColor(FCColor.text)
                Spacer()
                Text(keptDurationText)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(FCColor.blue)
                Spacer()
                Text("Fin \(TimecodeFormatter.string(from: viewModel.trimEnd))")
                    .font(FCFont.body)
                    .foregroundColor(FCColor.text)
            }
        }
        .onAppear(perform: syncTextFields)
    }

    private var keptDurationText: String {
        let seconds = max(viewModel.trimEnd - viewModel.trimStart, 0)
        let minutes = Int(seconds) / 60
        let remaining = Int(seconds) % 60
        if minutes > 0 {
            return "\(minutes) min \(remaining) s gardées"
        }
        return "\(remaining) s gardées"
    }

    private func syncTextFields() {
        startText = TimecodeFormatter.string(from: viewModel.trimStart, alwaysShowHours: true)
        endText = TimecodeFormatter.string(from: viewModel.trimEnd, alwaysShowHours: true)
    }

    private func commitStart() {
        guard let seconds = TimecodeFormatter.seconds(from: startText) else { syncTextFields(); return }
        viewModel.trimStart = min(max(seconds, 0), viewModel.trimEnd - 0.5)
        syncTextFields()
    }

    private func commitEnd() {
        guard let seconds = TimecodeFormatter.seconds(from: endText), let file = viewModel.sourceFile else { syncTextFields(); return }
        viewModel.trimEnd = max(min(seconds, file.duration), viewModel.trimStart + 0.5)
        syncTextFields()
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
            Button(action: viewModel.trim) {
                Text("Découper la vidéo")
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

private struct TrimErrorBanner: View {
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

private struct EmptyTrimDropZone: View {
    let isProbing: Bool
    let onChoose: () -> Void

    var body: some View {
        VStack(spacing: 18) {
            Spacer(minLength: 60)
            Image(systemName: "scissors")
                .font(.system(size: 48))
                .foregroundColor(FCColor.blue)
            Text("Choisissez une vidéo à découper")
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

private struct TrimSettingsPanel: View {
    @Binding var startText: String
    @Binding var endText: String
    @Binding var cutType: TrimCutType
    @Binding var format: OutputFormat
    let isLocked: Bool
    let onCommitStart: () -> Void
    let onCommitEnd: () -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text("Partie à garder")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(FCColor.text)

                labeled("Début") {
                    TextField("", text: $startText, onCommit: onCommitStart)
                        .textFieldStyle(.roundedBorder)
                        .foregroundColor(FCColor.text)
                        .onSubmit(onCommitStart)
                }
                labeled("Fin") {
                    TextField("", text: $endText, onCommit: onCommitEnd)
                        .textFieldStyle(.roundedBorder)
                        .foregroundColor(FCColor.text)
                        .onSubmit(onCommitEnd)
                }

                Text("Type de coupe")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(FCColor.text)
                    .padding(.top, 4)

                VStack(spacing: 10) {
                    ForEach(TrimCutType.allCases) { type in
                        CutTypeCard(type: type, isSelected: cutType == type, action: { cutType = type })
                    }
                }

                labeled("Format") {
                    DropdownField(
                        options: OutputFormat.allCases.map { ($0, $0.title) },
                        selection: $format
                    )
                }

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

private struct CutTypeCard: View {
    let type: TrimCutType
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 2) {
                Text(type.title)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(FCColor.text)
                Text(type.detail)
                    .font(FCFont.detail)
                    .foregroundColor(FCColor.textSecondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(14)
            .background(
                RoundedRectangle(cornerRadius: FCRadius.card)
                    .fill(isSelected ? FCColor.blueLight : FCColor.centerBackground)
                    .overlay(
                        RoundedRectangle(cornerRadius: FCRadius.card)
                            .strokeBorder(isSelected ? FCColor.blue : FCColor.border, lineWidth: isSelected ? 2 : 1)
                    )
            )
        }
        .buttonStyle(.plain)
    }
}
