import SwiftUI

@main
struct MultiCLIPipelineApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    @StateObject private var store = AppStore()
    @State private var projectRoot: String? = AppConfig.projectRoot

    var body: some Scene {
        WindowGroup {
            Group {
                if projectRoot != nil {
                    ContentView()
                        .environmentObject(store)
                        .onAppear {
                            BackendManager.shared.start()
                        }
                } else {
                    SetupView(projectRoot: $projectRoot)
                        .onChange(of: projectRoot) { _, newValue in
                            if newValue != nil {
                                BackendManager.shared.start()
                            }
                        }
                }
            }
            .frame(minWidth: 900, minHeight: 600)
        }
        .windowStyle(.titleBar)
        .defaultSize(width: 1100, height: 720)
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationWillTerminate(_ notification: Notification) {
        BackendManager.shared.stop()
    }
}
