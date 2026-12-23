import SwiftUI
import UniformTypeIdentifiers

struct CompressView: View {
    @StateObject private var viewModel = CompressViewModel()
    @State private var isDropTargeted = false
    @State private var targetMegabytesText = "500"

    private var hasJobs: Bool { !viewModel.jobs.isEmpty }

    var body: some View {
        HStack(spacing: 0) {
            VStack(spacing: 0) {
                ScreenHeader(
                    title: "Compresser",
                    subtitle: subtitleText,
                    trailing: hasJobs ? AnyView(addButton) : nil
                )

                ScrollView {
                    VStack(spacing: 16) {
                        if let message = viewModel.errorMessage {
                            CompressErrorBanner(message: message)
                        }

                        ForEach(viewModel.jobs) { job in
                            CompressJobRow(
                                job: job,
                                estimatedSize: viewModel.estimatedSize(for: job),
                                isSelected: viewModel.selection.contains(job.id),
                                onSelect: { viewModel.toggleSelection(job.id) },
                                onCancel: { viewModel.cancelJob(job.id) },
                                onRemove: { viewModel.removeJob(job.id) },
                                onReveal: viewModel.revealInFinder
                            )
                        }

                        if hasJobs {
                            MoreVideosDropZone(isTargeted: isDropTargeted, onChoose: viewModel.chooseVideos)
                                .onDrop(of: [.fileURL], isTargeted: $isDropTargeted, perform: handleDrop)
                        } else {
                            EmptyCompressDropZone(isProbing: viewModel.isProbing, onChoose: viewModel.chooseVideos)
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
                CompressSettingsPanel(
                    preset: presetBinding,
                    targetMegabytesText: $targetMegabytesText,
                    isLocked: isAnyJobActive
                )
                .frame(width: 280)
            }
        }
        .background(
            Group {
                Button("Ajouter des vidéos", action: viewModel.chooseVideos)
                    .keyboardShortcut("o", modifiers: .command)
                Button("Compresser", action: viewModel.compressAll)
                    .keyboardShortcut(.return, modifiers: .command)
                    .disabled(!hasJobs)
                Button("Arrêter", action: viewModel.cancelSelectedJobs)
                    .keyboardShortcut(".", modifiers: .command)
                    .disabled(!hasJobs)
                Button("Retirer de la liste", action: viewModel.removeSelectedJobs)
                    .keyboardShortcut(.delete, modifiers: [])
                    .disabled(!hasJobs)
            }
            .opacity(0)
        )
    }

    private var presetBinding: Binding<CompressionPreset> {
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

            Text("Environ \(totalEstimatedSizeText) après compression")
                .font(FCFont.detail)
                .foregroundColor(FCColor.textSecondary)
                .padding(.trailing, 12)

            Button(action: viewModel.compressAll) {
                Text("Compresser \(viewModel.jobs.count) vidéo\(viewModel.jobs.count > 1 ? "s" : "")")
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

    private var totalEstimatedSizeText: String {
        let total = viewModel.jobs.reduce(Int64(0)) { $0 + viewModel.estimatedSize(for: $1) }
        return ByteCountFormatter.string(fromByteCount: total, countStyle: .file)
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

private struct CompressErrorBanner: View {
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

private struct CompressJobRow: View {
    let job: ConversionJob
    let estimatedSize: Int64
    let isSelected: Bool
    let onSelect: () -> Void
    let onCancel: () -> Void
    let onRemove: () -> Void
    let onReveal: (URL) -> Void

    var body: some View {
        HStack(spacing: 14) {
            RoundedRectangle(cornerRadius: 10)
                .fill(FCColor.blueLight)
                .frame(width: 64, height: 48)
                .overlay(Image(systemName: "arrow.down.right.and.arrow.up.left").foregroundColor(FCColor.blue))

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
                if job.state == nil || job.state == .waiting {
                    Text("\(job.source.fileSizeText) → \(estimatedSizeText)")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(FCColor.text)
                    Text("\(reductionPercentText) de moins")
                        .font(FCFont.detail)
                        .foregroundColor(FCColor.success)
                } else {
                    statusLabel
                }
            }

            trailingControl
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

    private var estimatedSizeText: String {
        ByteCountFormatter.string(fromByteCount: estimatedSize, countStyle: .file)
    }

    private var reductionPercentText: String {
        guard job.source.fileSize > 0 else { return "0 %" }
        let percent = Int((1 - Double(estimatedSize) / Double(job.source.fileSize)) * 100)
        return "\(max(percent, 0)) %"
    }

    @ViewBuilder
    private var statusLabel: some View {
        switch job.state {
        case .running(let progress):
            Text("\(Int((progress * 100).rounded())) %").font(.system(size: 13, weight: .semibold)).foregroundColor(FCColor.blue)
        case .completed:
            Text("Terminé").font(.system(size: 13, weight: .semibold)).foregroundColor(FCColor.success)
        case .failed:
            Text("Échec").font(.system(size: 13, weight: .semibold)).foregroundColor(FCColor.error)
        case .cancelled:
            Text("Annulé").font(FCFont.detail).foregroundColor(FCColor.textSecondary)
        default:
            EmptyView()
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
                Image(systemName: "xmark.circle.fill").foregroundColor(FCColor.textSecondary)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Retirer de la liste")
        }
    }
}

private struct EmptyCompressDropZone: View {
    let isProbing: Bool
    let onChoose: () -> Void

    var body: some View {
        VStack(spacing: 18) {
            Spacer(minLength: 60)
            Image(systemName: "arrow.down.right.and.arrow.up.left")
                .font(.system(size: 48))
                .foregroundColor(FCColor.blue)
            Text("Glissez vos vidéos ici")
                .font(.system(size: 24, weight: .bold))
                .foregroundColor(FCColor.text)
            Text("Pour réduire leur taille sans trop perdre en qualité.")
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
            Text("La taille finale est une estimation")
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

private struct CompressSettingsPanel: View {
    @Binding var preset: CompressionPreset
    @Binding var targetMegabytesText: String
    let isLocked: Bool

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text("Niveau")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(FCColor.text)

                VStack(spacing: 10) {
                    ForEach(CompressionLevel.allCases) { level in
                        LevelCard(
                            level: level,
                            isSelected: preset.level == level,
                            action: { preset.selectLevel(level) }
                        )
                    }
                }

                Text("Ou une taille maximale")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(FCColor.text)
                    .padding(.top, 4)

                labeled("Par vidéo") {
                    HStack {
                        TextField("", text: $targetMegabytesText, onCommit: commitTargetSize)
                            .textFieldStyle(.plain)
                            .foregroundColor(FCColor.text)
                            .onSubmit(commitTargetSize)
                        Text("Mo")
                            .font(FCFont.body)
                            .foregroundColor(FCColor.textSecondary)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .background(
                        RoundedRectangle(cornerRadius: FCRadius.button)
                            .fill(FCColor.centerBackground)
                            .overlay(
                                RoundedRectangle(cornerRadius: FCRadius.button)
                                    .strokeBorder(preset.targetMegabytes != nil ? FCColor.blue : FCColor.fieldBorder)
                            )
                    )
                }

                labeled("Résolution") {
                    DropdownField(
                        options: VideoResolution.allCases.map { ($0, $0.title) },
                        selection: $preset.resolution
                    )
                }

                labeled("Codec vidéo") {
                    DropdownField(
                        options: VideoCodecChoice.allCases.map { ($0, $0.title) },
                        selection: $preset.videoCodec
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

    private func commitTargetSize() {
        guard let value = Int(targetMegabytesText), value > 0 else { return }
        preset.selectTargetMegabytes(value)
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

private struct LevelCard: View {
    let level: CompressionLevel
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 2) {
                Text(level.title)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(FCColor.text)
                Text(level.detail)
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
