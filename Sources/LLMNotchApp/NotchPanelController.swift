import AppKit
import Combine
import SwiftUI

@MainActor
final class NotchPanelController: NSWindowController, NSWindowDelegate {
    private let store: ReadySessionsStore
    private var cancellable: AnyCancellable?
    private var isUserHidden = false

    init(store: ReadySessionsStore) {
        self.store = store

        let contentView = NotchRootView().environmentObject(store)
        let hostingView = NSHostingView(rootView: contentView)

        let panel = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 420, height: 220),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )

        panel.isFloatingPanel = true
        panel.level = .statusBar
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        panel.ignoresMouseEvents = false
        panel.hidesOnDeactivate = false
        panel.isMovableByWindowBackground = true
        panel.titleVisibility = .hidden
        panel.titlebarAppearsTransparent = true
        panel.isReleasedWhenClosed = false
        panel.setFrameAutosaveName("LLMNotchPanel")
        panel.contentView = hostingView

        super.init(window: panel)

        panel.delegate = self
        positionWindow()

        cancellable = store.$readySessions.sink { [weak self] _ in
            self?.showIfNeeded()
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func showIfNeeded() {
        guard let window else { return }

        if !window.frameAutosaveName.isEmpty, UserDefaults.standard.string(forKey: "NSWindow Frame \(window.frameAutosaveName)") == nil {
            positionWindow()
        }

        if isUserHidden {
            window.orderOut(nil)
            return
        }

        if store.readyCount == 0 {
            window.orderOut(nil)
        } else {
            window.orderFrontRegardless()
        }
    }

    func windowDidChangeScreen(_ notification: Notification) {
        positionWindow()
    }

    func setUserHidden(_ hidden: Bool) {
        isUserHidden = hidden
        showIfNeeded()
    }

    private func positionWindow() {
        guard let window, let screen = NSScreen.main ?? NSScreen.screens.first else { return }

        let screenFrame = screen.frame
        let windowSize = window.frame.size
        let rightMargin: CGFloat = 24
        let x = screenFrame.maxX - windowSize.width - rightMargin
        let y = screenFrame.maxY - windowSize.height + 4

        window.setFrameOrigin(NSPoint(x: x, y: y))
    }
}
