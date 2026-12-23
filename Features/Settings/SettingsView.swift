import AppKit
import SwiftUI

struct SettingsView: View {
    @ObservedObject private var settings = AppSettings.shared

    var body: some View {
        VStack(spacing: 0) {
            ScreenHeader(title: "Réglages", subtitle: "Les changements sont enregistrés tout de suite")

            ScrollView {
                VStack(spacing: 16) {
                    foldersCard
                    conversionCard
                    endOfJobCard
                    generalCard
                }
                .padding(28)
            }
        }
    }

    private var foldersCard: some View {
        card("Dossiers") {
            directoryRow(
                label: "Vidéos converties",
                path: displayPath(settings.convertedVideosDirectory),
                action: chooseConvertedVideosDirectory
            )
            Divider()
            directoryRow(
                label: "Sons extraits",
                path: displayPath(settings.extractedAudioDirectory),
                action: chooseExtractedAudioDirectory
            )
        }
    }

    private var conversionCard: some View {
        card("Conversion") {
            HStack {
                Text("Format par défaut").font(FCFont.body).foregroundColor(FCColor.text)
                Spacer()
                DropdownField(
                    options: OutputFormat.allCases.map { ($0, $0.title) },
                    selection: $settings.defaultOutputFormat
                )
                .frame(width: 160)
            }
            Divider()
            HStack {
                Text("Conversions en même temps").font(FCFont.body).foregroundColor(FCColor.text)
                Spacer()
                DropdownField(
                    options: [1, 2, 3, 4].map { ($0, "\($0)") },
                    selection: $settings.maxConcurrentConversions
                )
                .frame(width: 160)
            }
            Divider()
            Toggle("Utiliser la conversion directe quand c'est possible", isOn: $settings.useDirectCopyWhenPossible)
                .toggleStyle(.checkbox)
            Toggle("Utiliser la puce vidéo du Mac", isOn: $settings.useHardwareAcceleration)
                .toggleStyle(.checkbox)
        }
    }

    private var endOfJobCard: some View {
        card("À la fin") {
            Toggle("Afficher une notification", isOn: $settings.showNotificationOnCompletion)
                .toggleStyle(.checkbox)
            Toggle("Ouvrir le dossier dans le Finder", isOn: $settings.openFolderOnCompletion)
                .toggleStyle(.checkbox)
            Toggle("Garder l'historique", isOn: $settings.keepHistory)
                .toggleStyle(.checkbox)
        }
    }

    private var generalCard: some View {
        card("Général") {
            HStack {
                Text("Langue").font(FCFont.body).foregroundColor(FCColor.text)
                Spacer()
                DropdownField(options: [("fr", "Français")], selection: .constant("fr"))
                    .frame(width: 160)
                    .disabled(true)
            }
        }
    }

    private func directoryRow(label: String, path: String, action: @escaping () -> Void) -> some View {
        HStack {
            Text(label).font(FCFont.body).foregroundColor(FCColor.text)
            Spacer()
            Text(path)
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(FCColor.text)
            Button(action: action) {
                Text("Changer")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(FCColor.text)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(RoundedRectangle(cornerRadius: FCRadius.button).strokeBorder(FCColor.fieldBorder))
            }
            .buttonStyle(.plain)
        }
    }

    private func displayPath(_ url: URL) -> String {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        var path = url.path
        if path.hasPrefix(home) {
            path = String(path.dropFirst(home.count))
            if path.hasPrefix("/") { path.removeFirst() }
        }
        return path.replacingOccurrences(of: "/", with: " › ")
    }

    private func chooseConvertedVideosDirectory() {
        chooseDirectory { settings.convertedVideosDirectory = $0 }
    }

    private func chooseExtractedAudioDirectory() {
        chooseDirectory { settings.extractedAudioDirectory = $0 }
    }

    private func chooseDirectory(apply: (URL) -> Void) {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        guard panel.runModal() == .OK, let url = panel.url else { return }
        apply(url)
    }

    private func card<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 14) {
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
}
