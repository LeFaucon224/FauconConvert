import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct ConvertView: View {
    @EnvironmentObject private var viewModel: ConvertViewModel
    @State private var isDropTargeted = false

    private var hasJobs: Bool { !viewModel.jobs.isEmpty }

    var body: some View {
        HStack(spacing: 0) {
            VStack(spacing: 0) {
                ScreenHeader(
                    title: "Convertir",
                    subtitle: subtitleText,
                    trailing: hasJobs ? AnyView(addButton) : nil
                )

                ScrollView {
                    VStack(spacing: 16) {
                        if let message = viewModel.errorMessage {
                            ErrorBanner(message: message)
                        }

                        ForEach(viewModel.jobs) { job in
                            JobRow(
                                job: job,
                                isSelected: viewModel.selection.contains(job.id),
                                onSelect: { viewModel.toggleSelection(job.id) },
                                onCancel: { viewModel.cancelJob(job.id) },
                                onPause: { viewModel.pauseJob(job.id) },
                                onResume: { viewModel.resumeJob(job.id) },
                                onRemove: { viewModel.removeJob(job.id) },
                                onReveal: viewModel.revealInFinder
                            )
                        }

                        if hasJobs {
                            MoreDropZone(isTargeted: isDropTargeted, onChooseVideos: viewModel.chooseVideos)
                                .onDrop(of: [.fileURL], isTargeted: $isDropTargeted, perform: handleDrop)
                        } else {
                            EmptyDropZone(isProbing: viewModel.isProbing, onChooseVideos: viewModel.chooseVideos)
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
                OutputSettingsPanel(preset: presetBinding, isLocked: isAnyJobActive)
                    .frame(width: 280)
            }
        }
    }

    private var presetBinding: Binding<OutputPreset> {
        Binding(
            get: { viewModel.sharedPreset },
            set: { newValue in viewModel.applyToTargets { $0 = newValue } }
        )
    }

    private var isAnyJobActive: Bool {
        viewModel.jobs.contains { $0.state?.isActive == true }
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

            Button(action: viewModel.convertAll) {
                Text("Convertir en \(viewModel.sharedPreset.format.title)")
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

/// Accumule les URL glissées-déposées depuis plusieurs fournisseurs
/// asynchrones, protégé par un verrou.
private final class URLCollector: @unchecked Sendable {
    private var items: [URL] = []
    private let lock = NSLock()

    func add(_ url: URL) {
        lock.lock()
        defer { lock.unlock() }
        items.append(url)
    }

    var urls: [URL] {
        lock.lock()
        defer { lock.unlock() }
        return items
    }
}

private struct ErrorBanner: View {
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

private struct JobRow: View {
    let job: ConversionJob
    let isSelected: Bool
    let onSelect: () -> Void
    let onCancel: () -> Void
    let onPause: () -> Void
    let onResume: () -> Void
    let onRemove: () -> Void
    let onReveal: (URL) -> Void

    var body: some View {
        HStack(spacing: 14) {
            RoundedRectangle(cornerRadius: 10)
                .fill(FCColor.blueLight)
                .frame(width: 64, height: 48)
                .overlay(Image(systemName: "film").foregroundColor(FCColor.blue))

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
                } else if case .paused(let progress) = job.state {
                    ProgressView(value: progress).frame(maxWidth: 260).opacity(0.5)
                } else if case .failed(let message) = job.state {
                    FailureDetail(message: message)
                }
            }

            Spacer(minLength: 0)

            HStack(spacing: 10) {
                statusLabel
                controls
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: FCRadius.card)
                .fill(FCColor.centerBackground)
                .overlay(
                    RoundedRectangle(cornerRadius: FCRadius.card)
                        .strokeBorder(isSelected ? FCColor.blue : FCColor.border, lineWidth: isSelected ? 2 : 1)
                )
        )
        .contentShape(Rectangle())
        .onTapGesture(perform: onSelect)
    }

    @ViewBuilder
    private var statusLabel: some View {
        switch job.state {
        case nil, .waiting:
            Text("En attente").font(FCFont.detail).foregroundColor(FCColor.textSecondary)
        case .running(let progress):
            Text("\(Int((progress * 100).rounded())) %")
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(FCColor.blue)
        case .paused:
            Text("En pause").font(.system(size: 13, weight: .semibold)).foregroundColor(FCColor.textSecondary)
        case .completed:
            Text("Terminé").font(.system(size: 13, weight: .semibold)).foregroundColor(FCColor.success)
        case .failed:
            Text("Échec").font(.system(size: 13, weight: .semibold)).foregroundColor(FCColor.error)
        case .cancelled:
            Text("Annulé").font(FCFont.detail).foregroundColor(FCColor.textSecondary)
        }
    }

    @ViewBuilder
    private var controls: some View {
        switch job.state {
        case .running:
            iconButton("pause.fill", action: onPause)
            iconButton("xmark", action: onCancel)
        case .paused:
            iconButton("play.fill", action: onResume)
            iconButton("xmark", action: onCancel)
        case .waiting:
            iconButton("xmark", action: onCancel)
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
            iconButton("xmark.circle.fill", action: onRemove)
        }
    }

    private func iconButton(_ systemName: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(FCColor.textSecondary)
                .frame(width: 26, height: 26)
                .background(Circle().fill(FCColor.blueLight))
        }
        .buttonStyle(.plain)
    }
}

private struct FailureDetail: View {
    let message: String

    var body: some View {
        HStack(spacing: 6) {
            Text(message)
                .font(FCFont.detail)
                .foregroundColor(FCColor.error)
                .lineLimit(1)
            Button(action: copyToPasteboard) {
                Image(systemName: "doc.on.doc")
                    .font(.system(size: 10))
                    .foregroundColor(FCColor.textSecondary)
            }
            .buttonStyle(.plain)
            .help("Copier le détail technique")
        }
    }

    private func copyToPasteboard() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(message, forType: .string)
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

private struct MoreDropZone: View {
    let isTargeted: Bool
    let onChooseVideos: () -> Void

    var body: some View {
        VStack(spacing: 6) {
            Text("Glissez d'autres vidéos ou un dossier entier ici")
                .font(.system(size: 15, weight: .semibold))
                .foregroundColor(FCColor.text)
            Text("MOV, MP4, M4V, MKV, AVI, WebM, FLV, WMV, 3GP, MPG, TS")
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
        .onTapGesture(perform: onChooseVideos)
    }
}
