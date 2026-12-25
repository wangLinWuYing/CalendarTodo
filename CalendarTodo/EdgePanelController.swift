import AppKit
import SwiftUI

final class EdgePanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
}

class EdgePanelController {
    private var panel: NSPanel!
    private var globalMouseMonitor: Any?
    private var globalClickMonitor: Any?
    private var hideObserver: NSObjectProtocol?
    private weak var statusAnchorButton: NSStatusBarButton?
    private var isVisible = false
    private var activeScreen: NSScreen?
    private var activeEdge: PanelEdge = .right
    private var showWorkItem: DispatchWorkItem?
    private var hideWorkItem: DispatchWorkItem?
    private let vm: AppViewModel
    private let settings: AppSettings
    private let focusTimer: FocusTimerManager
    private let panelWidth: CGFloat = 360
    private let edgeHoverWidth: CGFloat = 16

    init(vm: AppViewModel, settings: AppSettings, focusTimer: FocusTimerManager) {
        self.vm = vm
        self.settings = settings
        self.focusTimer = focusTimer
        setupPanel()
        setupMouseMonitor()
        setupOutsideClickMonitor()
        hideObserver = NotificationCenter.default.addObserver(
            forName: .calendarTodoRequestHidePanel,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.hidePanel()
        }
    }

    func setStatusAnchorButton(_ button: NSStatusBarButton?) {
        statusAnchorButton = button
    }

    func toggleFromTrigger() {
        showWorkItem?.cancel()
        hideWorkItem?.cancel()
        if isVisible {
            hidePanel()
        } else {
            showPanel(on: screenForPanel())
        }
    }

    func showFromLaunch() {
        showWorkItem?.cancel()
        hideWorkItem?.cancel()
        showPanel(on: screenForPanel())
    }

    func showAndOpenSettings() {
        showFromLaunch()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
            NotificationCenter.default.post(name: .calendarTodoOpenSettings, object: nil)
        }
    }

    private func setupPanel() {
        guard let screen = screenForPanel() else { return }
        let sf = screen.visibleFrame
        let height = panelHeight(for: screen)
        let offscreenX = hiddenOriginX(for: screen, edge: settings.panelEdge)
        let offscreenFrame = NSRect(x: offscreenX, y: sf.midY - height / 2,
                                    width: panelWidth, height: height)

        panel = EdgePanel(contentRect: offscreenFrame,
                          styleMask: [.borderless],
                          backing: .buffered, defer: false)
        panel.level = .floating
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]

        let root = ContentView()
            .environmentObject(vm)
            .environmentObject(settings)
            .environmentObject(focusTimer)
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

    private func setupOutsideClickMonitor() {
        globalClickMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            guard let self, self.isVisible, self.settings.windowStyle == .menuBarPopover, !self.settings.isPinned else {
                return
            }
            let mouse = NSEvent.mouseLocation
            if !self.panel.frame.contains(mouse) {
                self.hidePanel()
            }
        }
    }

    private func handleMouseMoved() {
        guard settings.windowStyle == .edgeSidebar else { return }
        let mouse = NSEvent.mouseLocation
        guard let screen = screen(containing: mouse) ?? NSScreen.main else { return }

        let inEdgeZone: Bool
        switch settings.panelEdge {
        case .right:
            inEdgeZone = mouse.x >= screen.frame.maxX - edgeHoverWidth
        case .left:
            inEdgeZone = mouse.x <= screen.frame.minX + edgeHoverWidth
        }

        if inEdgeZone {
            guard settings.edgeTriggerEnabled else { return }
            if settings.pauseEdgeInFullscreen && isFullscreenSpace(on: screen) {
                return
            }
            hideWorkItem?.cancel()
            scheduleShow(on: screen)
        } else {
            showWorkItem?.cancel()
            if isVisible && !settings.isPinned {
                let expanded = panel.frame.insetBy(dx: -30, dy: -30)
                if !expanded.contains(mouse) {
                    scheduleHide()
                } else {
                    hideWorkItem?.cancel()
                }
            }
        }
    }

    private func scheduleShow(on screen: NSScreen) {
        guard !isVisible else { return }
        let delay = settings.edgeHoverDelayMs / 1000.0
        if delay <= 0 {
            showPanel(on: screen)
            return
        }
        guard showWorkItem == nil else { return }
        let work = DispatchWorkItem { [weak self] in
            self?.showWorkItem = nil
            self?.showPanel(on: screen)
        }
        showWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: work)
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

        let edge = settings.panelEdge
        isVisible = true
        activeScreen = screen
        activeEdge = edge

        let sf = screen.visibleFrame
        let height = panelHeight(for: screen)

        if settings.windowStyle == .menuBarPopover {
            let popFrame = popoverFrame(for: screen, height: min(height, 640))
            panel.alphaValue = 0
            panel.setFrame(NSRect(x: popFrame.origin.x, y: popFrame.origin.y + 8, width: popFrame.width, height: popFrame.height), display: false)
            panel.orderFrontRegardless()
            NSApp.activate(ignoringOtherApps: true)
            panel.makeKeyAndOrderFront(nil)

            NSAnimationContext.runAnimationGroup { ctx in
                ctx.duration = 0.2
                ctx.timingFunction = CAMediaTimingFunction(name: .easeOut)
                panel.animator().alphaValue = 1
                panel.animator().setFrame(popFrame, display: true)
            }
            return
        }

        let visibleFrame = NSRect(x: visibleOriginX(for: screen, edge: edge),
                                  y: sf.midY - height / 2,
                                  width: panelWidth, height: height)
        let startX = hiddenOriginX(for: screen, edge: edge)

        panel.alphaValue = 1
        panel.setFrame(NSRect(x: startX, y: visibleFrame.origin.y,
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
        showWorkItem?.cancel()
        showWorkItem = nil
        guard isVisible else { return }
        isVisible = false
        NotificationCenter.default.post(name: .calendarTodoPanelWillHide, object: nil)

        if settings.windowStyle == .menuBarPopover {
            NSAnimationContext.runAnimationGroup({ ctx in
                ctx.duration = 0.16
                ctx.timingFunction = CAMediaTimingFunction(name: .easeIn)
                panel.animator().alphaValue = 0
            }, completionHandler: { [weak self] in
                guard let self, !self.isVisible else { return }
                self.panel.orderOut(nil)
                self.panel.alphaValue = 1
                self.activeScreen = nil
            })
            return
        }

        guard let screen = activeScreen ?? screen(containing: panel.frame.origin) ?? screenForPanel() else {
            panel.orderOut(nil)
            activeScreen = nil
            return
        }
        let hiddenFrame = NSRect(x: hiddenOriginX(for: screen, edge: activeEdge),
                                 y: panel.frame.origin.y,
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
        if let c = globalClickMonitor { NSEvent.removeMonitor(c) }
        if let hideObserver { NotificationCenter.default.removeObserver(hideObserver) }
        showWorkItem?.cancel()
        hideWorkItem?.cancel()
    }

    private func popoverFrame(for screen: NSScreen, height: CGFloat) -> NSRect {
        let sf = screen.visibleFrame
        var originX = sf.maxX - panelWidth - 12
        if let btnWindow = statusAnchorButton?.window {
            let anchorMidX = btnWindow.frame.midX
            originX = min(max(anchorMidX - panelWidth / 2, sf.minX + 12), sf.maxX - panelWidth - 12)
        }
        let originY = sf.maxY - height - 8
        return NSRect(x: originX, y: originY, width: panelWidth, height: height)
    }

    private func visibleOriginX(for screen: NSScreen, edge: PanelEdge) -> CGFloat {
        switch edge {
        case .right: return screen.frame.maxX - panelWidth - 12
        case .left: return screen.frame.minX + 12
        }
    }

    private func hiddenOriginX(for screen: NSScreen, edge: PanelEdge) -> CGFloat {
        switch edge {
        case .right: return screen.frame.maxX + 1
        case .left: return screen.frame.minX - panelWidth - 1
        }
    }

    private func isFullscreenSpace(on screen: NSScreen) -> Bool {
        // In a native macOS fullscreen space, the menu bar is hidden so visibleFrame reaches the top of frame.
        let topInset = screen.frame.maxY - screen.visibleFrame.maxY
        return topInset < 2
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
    static let calendarTodoRequestHidePanel = Notification.Name("CalendarTodoRequestHidePanel")
    static let calendarTodoOpenSettings = Notification.Name("CalendarTodoOpenSettings")
    static let calendarTodoOpenNewTodo = Notification.Name("CalendarTodoOpenNewTodo")
    static let calendarTodoFocusSearch = Notification.Name("CalendarTodoFocusSearch")
    static let calendarTodoSelectTab = Notification.Name("CalendarTodoSelectTab")
    static let calendarTodoOpenInsights = Notification.Name("CalendarTodoOpenInsights")
}
