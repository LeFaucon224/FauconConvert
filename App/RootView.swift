import SwiftUI

struct RootView: View {
    @State private var selection: NavigationItem = .convert
    @State private var showingAbout = false

    var body: some View {
        HStack(spacing: 0) {
            SidebarView(selection: $selection, onAboutTapped: { showingAbout = true })

            Divider()

            Group {
                if showingAbout {
                    AboutView()
                } else {
                    content(for: selection)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(FCColor.centerBackground)
        }
        .onChange(of: selection) { _ in
            showingAbout = false
        }
        .onReceive(NotificationCenter.default.publisher(for: .showAbout)) { _ in
            showingAbout = true
        }
        .onReceive(NotificationCenter.default.publisher(for: .showSettings)) { _ in
            showingAbout = false
            selection = .settings
        }
    }

    @ViewBuilder
    private func content(for item: NavigationItem) -> some View {
        switch item {
        case .convert: ConvertView()
        case .compress: CompressView()
        case .trim: TrimView()
        case .merge: MergeView()
        case .extractAudio: ExtractAudioView()
        case .removeAudio: RemoveAudioView()
        case .history: HistoryView()
        case .settings: SettingsView()
        }
    }
}
