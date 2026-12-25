import AppKit
import SwiftUI

final class EdgePanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
}

class EdgePanelController {
    private var panel: NSPanel!
    private var globalMouseMonitor: Any?
    private var isVisible = false
    private var activeScreen: NSScreen?
    private var hideWorkItem: DispatchWorkItem?
    private let vm = AppViewModel()
    private let panelWidth: CGFloat = 360
    private let edgeHoverWidth: CGFloat = 16

    init() {
        setupPanel()
        setupMouseMonitor()
    }

    func toggleFromStatusItem() {
        hideWorkItem?.cancel()
        if isVisible {
            hidePanel()
        } else {
            showPanel(on: screenForPanel())
        }
    }

    func showFromLaunch() {
        hideWorkItem?.cancel()
        showPanel(on: screenForPanel())
    }

    private func setupPanel() {
        guard let screen = screenForPanel() else { return }
        let sf = screen.visibleFrame
        let height = panelHeight(for: screen)
        let offscreenFrame = NSRect(x: screen.frame.maxX + 1, y: sf.midY - height / 2,
                                    width: panelWidth, height: height)

        panel = EdgePanel(contentRect: offscreenFrame,
                          styleMask: [.borderless],
                          backing: .buffered, defer: false)
        panel.level = .floating
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]

        let root = ContentView().environmentObject(vm)
        let hosting = NSHostingView(rootView: root)
        hosting.frame = panel.contentView!.bounds
        hosting.autoresizingMask = [.width, .height]
        panel.contentView = hosting
    }

    private func setupMouseMonitor() {
        globalMouseMonitor = NSEvent.addGlobalMonitorForEvents(matching: .mouseMoved) { [weak self] _ in
            self?.handleMouseMoved()
        }
    }

    private func handleMouseMoved() {
        let mouse = NSEvent.mouseLocation
        guard let screen = screen(containing: mouse) ?? NSScreen.main else { return }
        let triggerX = screen.frame.maxX - edgeHoverWidth

        if mouse.x >= triggerX {
            hideWorkItem?.cancel()
            showPanel(on: screen)
        } else if isVisible {
            let expanded = panel.frame.insetBy(dx: -30, dy: -30)
            if !expanded.contains(mouse) {
                scheduleHide()
            } else {
                hideWorkItem?.cancel()
            }
        }
    }

    private func scheduleHide() {
        hideWorkItem?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.hidePanel() }
        hideWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4, execute: work)
    }

    private func showPanel(on targetScreen: NSScreen? = nil) {
        guard !isVisible else { return }
        guard let screen = targetScreen ?? screenForPanel() else { return }

        isVisible = true
        activeScreen = screen

        let sf = screen.visibleFrame
        let height = panelHeight(for: screen)
        let visibleFrame = NSRect(x: screen.frame.maxX - panelWidth - 12,
                                  y: sf.midY - height / 2,
                                  width: panelWidth, height: height)

        panel.setFrame(NSRect(x: screen.frame.maxX + 1, y: visibleFrame.origin.y,
                              width: panelWidth, height: height), display: false)
        panel.orderFrontRegardless()
        NSApp.activate(ignoringOtherApps: true)
        panel.makeKeyAndOrderFront(nil)

        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.28
            ctx.timingFunction = CAMediaTimingFunction(name: .easeOut)
            panel.animator().setFrame(visibleFrame, display: true)
        }
    }

    private func hidePanel() {
        guard isVisible else { return }
        isVisible = false
        NotificationCenter.default.post(name: .calendarTodoPanelWillHide, object: nil)

        guard let screen = activeScreen ?? screen(containing: panel.frame.origin) ?? screenForPanel() else {
            panel.orderOut(nil)
            activeScreen = nil
            return
        }
        let hiddenFrame = NSRect(x: screen.frame.maxX + 1, y: panel.frame.origin.y,
                                 width: panelWidth, height: panel.frame.height)

        NSAnimationContext.runAnimationGroup({ ctx in
            ctx.duration = 0.22
            ctx.timingFunction = CAMediaTimingFunction(name: .easeIn)
            panel.animator().setFrame(hiddenFrame, display: true)
        }, completionHandler: { [weak self] in
            guard let self, !self.isVisible else { return }
            self.panel.orderOut(nil)
            self.activeScreen = nil
        })
    }

    deinit {
        if let m = globalMouseMonitor { NSEvent.removeMonitor(m) }
    }

    private func panelHeight(for screen: NSScreen) -> CGFloat {
        min(max(screen.visibleFrame.height * 0.78, 640), 720)
    }

    private func screenForPanel() -> NSScreen? {
        screen(containing: NSEvent.mouseLocation) ?? NSScreen.main ?? NSScreen.screens.first
    }

    private func screen(containing point: NSPoint) -> NSScreen? {
        NSScreen.screens.first { $0.frame.contains(point) }
    }
}

extension Notification.Name {
    static let calendarTodoPanelWillHide = Notification.Name("CalendarTodoPanelWillHide")
    static let calendarTodoParentTapped = Notification.Name("CalendarTodoParentTapped")
}
