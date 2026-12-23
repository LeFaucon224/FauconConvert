import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct MergeView: View {
    @StateObject private var viewModel = MergeViewModel()
    @State private var isDropTargeted = false

    private var hasSources: Bool { !viewModel.sources.isEmpty }

    var body: some View {
        HStack(spacing: 0) {
            VStack(spacing: 0) {
                ScreenHeader(
                    title: "Fusionner",
                    subtitle: hasSources ? "\(viewModel.sources.count) vidéos deviennent une seule" : "Aucune vidéo pour le moment",
                    trailing: hasSources ? AnyView(addButton) : nil
                )

                ScrollView {
                    VStack(spacing: 16) {
                        if let message = viewModel.errorMessage {
                            MergeErrorBanner(message: message)
                        }

                        if hasSources {
                            List {
                                ForEach(Array(viewModel.sources.enumerated()), id: \.element.url) { index, source in
                                    MergeSourceRow(
                                        index: index,
                                        source: source,
                                        startTime: viewModel.startTime(at: index),
                                        onRemove: { viewModel.removeSource(at: index) }
                                    )
                                    .listRowInsets(EdgeInsets())
                                }
                                .onMove { offsets, newOffset in viewModel.move(fromOffsets: offsets, toOffset: newOffset) }
                            }
                            .listStyle(.plain)
                            .frame(height: CGFloat(viewModel.sources.count) * 96)
                            .disabled(viewModel.conversionState?.isActive == true)

                            MoreVideosDropZone(isTargeted: isDropTargeted, onChoose: viewModel.chooseVideos)
                                .onDrop(of: [.fileURL], isTargeted: $isDropTargeted, perform: handleDrop)
                        } else {
                            EmptyMergeDropZone(isProbing: viewModel.isProbing, onChoose: viewModel.chooseVideos)
                                .onDrop(of: [.fileURL], isTargeted: $isDropTargeted, perform: handleDrop)
                        }
                    }
                    .padding(28)
                }

                if hasSources {
                    Divider()
                    bottomBar
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            if hasSources {
                Divider()
                MergeSettingsPanel(
                    preset: $viewModel.preset,
                    mismatchedSize: viewModel.mismatchedSize,
                    isLocked: viewModel.conversionState?.isActive == true
                )
                .frame(width: 280)
            }
        }
        .background(
            Group {
                Button("Ajouter des vidéos", action: viewModel.chooseVideos)
                    .keyboardShortcut("o", modifiers: .command)
                Button("Fusionner", action: viewModel.merge)
                    .keyboardShortcut(.return, modifiers: .command)
                    .disabled(!viewModel.canStart)
                Button("Arrêter", action: viewModel.cancel)
                    .keyboardShortcut(".", modifiers: .command)
                    .disabled(!hasSources)
                Button("Retirer de la liste") { viewModel.removeSource(at: viewModel.sources.count - 1) }
                    .keyboardShortcut(.delete, modifiers: [])
                    .disabled(!hasSources)
            }
            .opacity(0)
        )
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

            Text("Durée totale : \(TimecodeFormatter.string(from: viewModel.totalDuration, alwaysShowHours: false))")
                .font(FCFont.detail)
                .foregroundColor(FCColor.textSecondary)
                .padding(.trailing, 12)

            actionArea
        }
        .padding(.horizontal, 28)
        .padding(.vertical, 16)
    }

    @ViewBuilder
    private var actionArea: some View {
        switch viewModel.conversionState {
        case nil, .cancelled, .failed:
            Button(action: viewModel.merge) {
                Text("Fusionner en \(viewModel.preset.format.title)")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 22)
                    .padding(.vertical, 12)
                    .background(RoundedRectangle(cornerRadius: FCRadius.button).fill(viewModel.canStart ? FCColor.blue : FCColor.textSecondary))
            }
            .buttonStyle(.plain)
            .disabled(!viewModel.canStart)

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

private struct MergeErrorBanner: View {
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

private struct MergeSourceRow: View {
    let index: Int
    let source: MediaFile
    let startTime: Double
    let onRemove: () -> Void

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: "line.3.horizontal")
                .foregroundColor(FCColor.textSecondary)

            Text("\(index + 1)")
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(FCColor.blue)
                .frame(width: 22, height: 22)
                .background(Circle().fill(FCColor.blueLight))

            RoundedRectangle(cornerRadius: 10)
                .fill(FCColor.blueLight)
                .frame(width: 64, height: 48)
                .overlay(Image(systemName: "film").foregroundColor(FCColor.blue))

            VStack(alignment: .leading, spacing: 4) {
                Text(source.name)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(FCColor.text)
                    .lineLimit(1)
                Text("\(source.durationText) · \(source.resolutionText) · \(source.fileSizeText)")
                    .font(FCFont.detail)
                    .foregroundColor(FCColor.textSecondary)
            }

            Spacer(minLength: 0)

            VStack(alignment: .trailing, spacing: 2) {
                Text(TimecodeFormatter.string(from: startTime))
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(FCColor.text)
                Text("début")
                    .font(FCFont.label)
                    .foregroundColor(FCColor.textSecondary)
            }

            Button(action: onRemove) {
                Image(systemName: "xmark.circle.fill").foregroundColor(FCColor.textSecondary)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Retirer \(source.name) de la fusion")
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: FCRadius.card)
                .fill(FCColor.centerBackground)
                .overlay(RoundedRectangle(cornerRadius: FCRadius.card).strokeBorder(FCColor.border))
        )
        .padding(.vertical, 4)
    }
}

private struct EmptyMergeDropZone: View {
    let isProbing: Bool
    let onChoose: () -> Void

    var body: some View {
        VStack(spacing: 18) {
            Spacer(minLength: 60)
            Image(systemName: "square.split.2x1")
                .font(.system(size: 48))
                .foregroundColor(FCColor.blue)
            Text("Glissez au moins deux vidéos ici")
                .font(.system(size: 24, weight: .bold))
                .foregroundColor(FCColor.text)
            Text("Elles seront assemblées dans l'ordre choisi.")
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
            Text("Déplacez les lignes pour changer l'ordre")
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

private struct MergeSettingsPanel: View {
    @Binding var preset: MergePreset
    let mismatchedSize: MediaFile?
    let isLocked: Bool

    private let columns = [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())]
    private let formats: [OutputFormat] = [.mp4, .mov, .mkv]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text("Format de sortie")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(FCColor.text)

                LazyVGrid(columns: columns, spacing: 10) {
                    ForEach(formats) { format in
                        SegmentedChoiceButton(
                            title: format.title,
                            isSelected: preset.format == format,
                            action: { preset.format = format }
                        )
                    }
                }

                if let mismatched = mismatchedSize {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Tailles différentes")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundColor(FCColor.text)
                        Text("\(mismatched.name) est en \(mismatched.resolutionText). Les vidéos seront recompressées en \(preset.resolution.title).")
                            .font(FCFont.detail)
                            .foregroundColor(FCColor.textSecondary)
                    }
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: FCRadius.card).fill(FCColor.blueLight))
                }

                labeled("Résolution") {
                    DropdownField(
                        options: VideoResolution.allCases.filter { $0 != .original }.map { ($0, $0.title) },
                        selection: $preset.resolution
                    )
                }

                labeled("Codec vidéo") {
                    DropdownField(
                        options: VideoCodecChoice.allCases.map { ($0, $0.title) },
                        selection: $preset.videoCodec
                    )
                }

                labeled("Nom") {
                    TextField("", text: $preset.outputName)
                        .textFieldStyle(.roundedBorder)
                        .foregroundColor(FCColor.text)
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
