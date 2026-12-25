import AppKit

class AppDelegate: NSObject, NSApplicationDelegate {
    var panelController: EdgePanelController?
    var statusItem: NSStatusItem?
    private lazy var statusMenu: NSMenu = {
        let menu = NSMenu()
        let toggleItem = NSMenuItem(title: "打开面板", action: #selector(showPanel), keyEquivalent: "")
        toggleItem.target = self
        menu.addItem(toggleItem)
        menu.addItem(.separator())
        let quitItem = NSMenuItem(title: "退出", action: #selector(quit), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)
        return menu
    }()

    func applicationDidFinishLaunching(_ notification: Notification) {
        guard ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] == nil else {
            return
        }
        NSApp.setActivationPolicy(.accessory)

        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let btn = statusItem?.button {
            btn.image = NSImage(systemSymbolName: "calendar.badge.clock", accessibilityDescription: "CalendarTodo")
            btn.image?.isTemplate = true
            btn.toolTip = "CalendarTodo"
            btn.target = self
            btn.action = #selector(statusItemClicked(_:))
            btn.sendAction(on: [.leftMouseUp, .rightMouseUp])
        }

        panelController = EdgePanelController()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { [weak self] in
            NSApp.activate(ignoringOtherApps: true)
            self?.panelController?.showFromLaunch()
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        NSApp.activate(ignoringOtherApps: true)
        panelController?.showFromLaunch()
        return true
    }

    @objc private func statusItemClicked(_ sender: NSStatusBarButton) {
        guard NSApp.currentEvent?.type != .rightMouseUp else {
            statusMenu.popUp(positioning: nil,
                             at: NSPoint(x: 0, y: sender.bounds.height + 4),
                             in: sender)
            return
        }
        togglePanel()
    }

    @objc private func showPanel() {
        panelController?.showFromLaunch()
    }

    @objc private func togglePanel() {
        panelController?.toggleFromStatusItem()
    }

    @objc private func quit() {
        NSApp.terminate(nil)
    }
}
