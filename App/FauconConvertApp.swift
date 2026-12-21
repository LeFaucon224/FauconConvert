import SwiftUI

@main
struct FauconConvertApp: App {
    var body: some Scene {
        WindowGroup {
            RootView()
                .frame(
                    minWidth: 1040, idealWidth: 1280, maxWidth: .infinity,
                    minHeight: 680, idealHeight: 800, maxHeight: .infinity
                )
        }
        .windowStyle(.titleBar)
        .windowToolbarStyle(.unified)
        .commands {
            CommandGroup(replacing: .appInfo) {
                Button("À propos de \(AppInfo.displayName)") {
                    NotificationCenter.default.post(name: .showAbout, object: nil)
                }
            }
        }
    }
}

extension Notification.Name {
    static let showAbout = Notification.Name("FauconConvert.showAbout")
}
