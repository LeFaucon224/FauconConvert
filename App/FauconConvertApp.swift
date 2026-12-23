import SwiftUI

@main
struct FauconConvertApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var convertViewModel = ConvertViewModel()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(convertViewModel)
                .preferredColorScheme(.light)
                .frame(
                    minWidth: 1040, idealWidth: 1280, maxWidth: .infinity,
                    minHeight: 680, idealHeight: 800, maxHeight: .infinity
                )
                .onAppear {
                    appDelegate.onOpenFiles = { urls in
                        convertViewModel.addVideos(from: urls)
                    }
                    NotificationService.requestAuthorizationIfNeeded()
                }
        }
        .windowStyle(.titleBar)
        .windowToolbarStyle(.unified)
        .commands {
            CommandGroup(replacing: .appInfo) {
                Button("À propos de \(AppInfo.displayName)") {
                    NotificationCenter.default.post(name: .showAbout, object: nil)
                }
            }
            CommandGroup(replacing: .appSettings) {
                Button("Réglages…") {
                    NotificationCenter.default.post(name: .showSettings, object: nil)
                }
                .keyboardShortcut(",", modifiers: .command)
            }
        }
    }
}

extension Notification.Name {
    static let showAbout = Notification.Name("FauconConvert.showAbout")
    static let showSettings = Notification.Name("FauconConvert.showSettings")
}
