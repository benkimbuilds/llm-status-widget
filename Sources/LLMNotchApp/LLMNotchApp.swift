import AppKit
import SwiftUI

@main
struct LLMNotchApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        MenuBarExtra("LLMNotch", systemImage: "menubar.dock.rectangle") {
            MenuBarStatusView(model: appDelegate.model)
        }
        .menuBarExtraStyle(.menu)
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let model = AppModel()

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)

        let panelController = NotchPanelController(store: model.store)
        model.attach(panelController: panelController)
        panelController.showIfNeeded()
        model.start()
    }

    func applicationWillTerminate(_ notification: Notification) {
        model.stop()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }
}

@MainActor
final class AppModel: ObservableObject {
    let store = ReadySessionsStore()
    @Published private(set) var isHidden = false

    private var panelController: NotchPanelController?

    func attach(panelController: NotchPanelController) {
        self.panelController = panelController
    }

    func start() {
        store.start()
    }

    func stop() {
        store.stop()
    }

    func hidePanel() {
        isHidden = true
        panelController?.setUserHidden(true)
    }

    func showPanel() {
        isHidden = false
        panelController?.setUserHidden(false)
    }
}
