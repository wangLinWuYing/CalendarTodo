import AppKit
import SwiftUI

final class EdgePanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
}

class EdgePanelController {
    private var panel: NSPanel?
    private var globalMouseMonitor: Any?
    private var localMouseMonitor: Any?
    private var globalClickMonitor: Any?
    private var hideObserver: NSObjectProtocol?
    private var screenObserver: NSObjectProtocol?
    private var spaceObserver: NSObjectProtocol?
    private weak var statusAnchorButton: NSStatusBarButton?
    private var isVisible = false
    private var activeScreen: NSScreen?
    private var cachedScreens: [NSScreen] = []
    private var cachedFullscreenResult: (screenFrame: NSRect, isFullscreen: Bool, checkedAt: CFAbsoluteTime)?
    private var activeEdge: PanelEdge = .right
    private var activeStyle: WindowPresentationStyle = .edgeSidebar
    private var targetVisibleFrame: NSRect?
    private var animationToken = 0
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
        cachedScreens = NSScreen.screens
        screenObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.cachedScreens = NSScreen.screens
            self?.cachedFullscreenResult = nil
            self?.reclampVisiblePanelIfNeeded()
        }
        spaceObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.activeSpaceDidChangeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.cachedFullscreenResult = nil
        }
    }

    func setStatusAnchorButton(_ button: NSStatusBarButton?) {
        statusAnchorButton = button
    }

    private func cancelShowWorkItem() {
        showWorkItem?.cancel()
        showWorkItem = nil
    }

    private func cancelHideWorkItem() {
        hideWorkItem?.cancel()
        hideWorkItem = nil
    }

    private func hasActiveModalOrChildWindow(for panel: NSPanel) -> Bool {
        if panel.attachedSheet != nil || NSApp.modalWindow != nil {
            return true
        }
        if let children = panel.childWindows, !children.isEmpty {
            return true
        }
        return false
    }

    func toggleFromTrigger() {
        cancelShowWorkItem()
        cancelHideWorkItem()
        if isVisible {
            hidePanel()
        } else {
            showPanel(on: screenForPanel())
        }
    }

    func showFromLaunch() {
        cancelShowWorkItem()
        cancelHideWorkItem()
        showPanel(on: screenForPanel())
    }

    func showAndOpenSettings() {
        showFromLaunch()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
            NotificationCenter.default.post(name: .calendarTodoOpenSettings, object: nil)
        }
    }

    @discardableResult
    private func setupPanel() -> NSPanel {
        if let existing = panel { return existing }
        let initialFrame: NSRect
        if let screen = screenForPanel() {
            let sf = screen.visibleFrame
            let height = panelHeight(for: screen)
            let offscreenX = hiddenOriginX(for: screen, edge: settings.panelEdge)
            initialFrame = NSRect(x: offscreenX, y: sf.midY - height / 2, width: panelWidth, height: height)
        } else {
            initialFrame = NSRect(x: 0, y: 0, width: panelWidth, height: 640)
        }

        let created = EdgePanel(contentRect: initialFrame,
                                styleMask: [.borderless],
                                backing: .buffered, defer: false)
        created.level = .floating
        created.isOpaque = false
        created.backgroundColor = .clear
        created.hasShadow = true
        created.isMovable = false
        created.isMovableByWindowBackground = false
        created.minSize = NSSize(width: panelWidth, height: 360)
        created.maxSize = NSSize(width: panelWidth, height: 1200)
        created.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]

        let root = ContentView()
            .environmentObject(vm)
            .environmentObject(settings)
            .environmentObject(focusTimer)
            .frame(width: panelWidth)
        let hosting = NSHostingView(rootView: root)
        hosting.sizingOptions = []
        hosting.frame = NSRect(origin: .zero, size: created.contentLayoutRect.size)
        hosting.autoresizingMask = [.width, .height]
        created.contentView = hosting
        panel = created
        return created
    }

    private func setupMouseMonitor() {
        globalMouseMonitor = NSEvent.addGlobalMonitorForEvents(matching: .mouseMoved) { [weak self] _ in
            self?.handleMouseMoved()
        }
        localMouseMonitor = NSEvent.addLocalMonitorForEvents(matching: .mouseMoved) { [weak self] event in
            self?.handleMouseMoved()
            return event
        }
    }

    private func setupOutsideClickMonitor() {
        globalClickMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            guard let self, self.isVisible, self.activeStyle == .menuBarPopover, !self.settings.isPinned,
                  let panel = self.panel else {
                return
            }
            if self.hasActiveModalOrChildWindow(for: panel) { return }
            let mouse = NSEvent.mouseLocation
            // Do not dismiss on mouseDown over the status bar button itself (otherwise mouseUp immediately re-opens it).
            if let anchorFrame = self.statusAnchorButton?.window?.frame, anchorFrame.contains(mouse) {
                return
            }
            if !panel.frame.contains(mouse) {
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
            inEdgeZone = mouse.x >= screen.frame.maxX - edgeHoverWidth && !hasAdjacentScreen(on: .right, of: screen, atY: mouse.y)
        case .left:
            inEdgeZone = mouse.x <= screen.frame.minX + edgeHoverWidth && !hasAdjacentScreen(on: .left, of: screen, atY: mouse.y)
        }

        if inEdgeZone {
            guard settings.edgeTriggerEnabled else { return }
            if settings.isMeetingShieldActive { return }
            if settings.pauseEdgeInFullscreen && isFullscreenSpace(on: screen) {
                return
            }
            cancelHideWorkItem()
            scheduleShow(on: screen)
        } else {
            cancelShowWorkItem()
            if isVisible && !settings.isPinned, let panel {
                if hasActiveModalOrChildWindow(for: panel) {
                    cancelHideWorkItem()
                    return
                }
                let hitFrame = targetVisibleFrame ?? panel.frame
                let expanded = hitFrame.insetBy(dx: -30, dy: -30)
                if !expanded.contains(mouse) {
                    scheduleHide()
                } else {
                    cancelHideWorkItem()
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
        guard hideWorkItem == nil else { return }
        let work = DispatchWorkItem { [weak self] in
            self?.hideWorkItem = nil
            self?.hidePanel()
        }
        hideWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4, execute: work)
    }

    private func showPanel(on targetScreen: NSScreen? = nil) {
        guard let screen = targetScreen ?? activeScreen ?? screenForPanel() else { return }
        let panel = setupPanel()

        let edge = settings.panelEdge
        let style = settings.windowStyle
        let sf = screen.visibleFrame
        let height = panelHeight(for: screen)
        let finalFrame: NSRect = style == .menuBarPopover
            ? popoverFrame(for: screen, height: min(height, 640))
            : NSRect(
                x: visibleOriginX(for: screen, edge: edge),
                y: sf.midY - height / 2,
                width: panelWidth,
                height: height
            )

        if isVisible {
            activeScreen = screen
            activeEdge = edge
            activeStyle = style
            targetVisibleFrame = finalFrame
            if abs(panel.frame.origin.x - finalFrame.origin.x) > 1
                || abs(panel.frame.width - finalFrame.width) > 1
                || abs(panel.frame.height - finalFrame.height) > 1 {
                panel.setFrame(finalFrame, display: true)
            }
            panel.alphaValue = 1
            panel.orderFrontRegardless()
            NSApp.activate(ignoringOtherApps: true)
            panel.makeKeyAndOrderFront(nil)
            return
        }

        isVisible = true
        activeScreen = screen
        activeEdge = edge
        activeStyle = style
        targetVisibleFrame = finalFrame
        animationToken += 1
        let token = animationToken

        if style == .menuBarPopover {
            panel.alphaValue = 0
            panel.setFrame(NSRect(x: finalFrame.origin.x, y: finalFrame.origin.y + 8, width: finalFrame.width, height: finalFrame.height), display: false)
            panel.orderFrontRegardless()
            NSApp.activate(ignoringOtherApps: true)
            panel.makeKeyAndOrderFront(nil)

            NSAnimationContext.runAnimationGroup({ ctx in
                ctx.duration = 0.2
                ctx.timingFunction = CAMediaTimingFunction(name: .easeOut)
                panel.animator().alphaValue = 1
                panel.animator().setFrame(finalFrame, display: true)
            }, completionHandler: { [weak self] in
                guard let self, self.isVisible, self.animationToken == token else { return }
                panel.alphaValue = 1
                panel.setFrame(finalFrame, display: true)
            })
            return
        }

        let startX = hiddenOriginX(for: screen, edge: edge)

        panel.alphaValue = 1
        panel.setFrame(NSRect(x: startX, y: finalFrame.origin.y,
                              width: panelWidth, height: height), display: false)
        panel.orderFrontRegardless()
        NSApp.activate(ignoringOtherApps: true)
        panel.makeKeyAndOrderFront(nil)

        NSAnimationContext.runAnimationGroup({ ctx in
            ctx.duration = 0.28
            ctx.timingFunction = CAMediaTimingFunction(name: .easeOut)
            panel.animator().setFrame(finalFrame, display: true)
        }, completionHandler: { [weak self] in
            guard let self, self.isVisible, self.animationToken == token else { return }
            panel.alphaValue = 1
            panel.setFrame(finalFrame, display: true)
        })
    }

    private func reclampVisiblePanelIfNeeded() {
        guard isVisible, let panel else { return }
        guard let screen = activeScreen.flatMap({ s in NSScreen.screens.first(where: { $0.frame == s.frame }) }) ?? screenForPanel() else {
            return
        }
        let sf = screen.visibleFrame
        let height = panelHeight(for: screen)
        let finalFrame: NSRect = activeStyle == .menuBarPopover
            ? popoverFrame(for: screen, height: min(height, 640))
            : NSRect(x: visibleOriginX(for: screen, edge: activeEdge), y: sf.midY - height / 2, width: panelWidth, height: height)
        activeScreen = screen
        targetVisibleFrame = finalFrame
        panel.setFrame(finalFrame, display: true)
    }

    private func hidePanel() {
        cancelShowWorkItem()
        cancelHideWorkItem()
        guard isVisible, let panel else { return }
        isVisible = false
        targetVisibleFrame = nil
        animationToken += 1
        let token = animationToken
        NotificationCenter.default.post(name: .calendarTodoPanelWillHide, object: nil)

        if activeStyle == .menuBarPopover {
            NSAnimationContext.runAnimationGroup({ ctx in
                ctx.duration = 0.16
                ctx.timingFunction = CAMediaTimingFunction(name: .easeIn)
                panel.animator().alphaValue = 0
            }, completionHandler: { [weak self] in
                guard let self, !self.isVisible, self.animationToken == token else { return }
                panel.orderOut(nil)
                panel.alphaValue = 1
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
        let fadeOut = hasAdjacentScreen(on: activeEdge, of: screen, atY: panel.frame.midY)

        NSAnimationContext.runAnimationGroup({ ctx in
            ctx.duration = 0.22
            ctx.timingFunction = CAMediaTimingFunction(name: .easeIn)
            panel.animator().setFrame(hiddenFrame, display: true)
            if fadeOut {
                panel.animator().alphaValue = 0
            }
        }, completionHandler: { [weak self] in
            guard let self, !self.isVisible, self.animationToken == token else { return }
            panel.orderOut(nil)
            panel.alphaValue = 1
            self.activeScreen = nil
        })
    }

    deinit {
        if let m = globalMouseMonitor { NSEvent.removeMonitor(m) }
        if let l = localMouseMonitor { NSEvent.removeMonitor(l) }
        if let c = globalClickMonitor { NSEvent.removeMonitor(c) }
        if let hideObserver { NotificationCenter.default.removeObserver(hideObserver) }
        if let screenObserver { NotificationCenter.default.removeObserver(screenObserver) }
        if let spaceObserver { NSWorkspace.shared.notificationCenter.removeObserver(spaceObserver) }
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
        let sf = screen.visibleFrame
        switch edge {
        case .right:
            return max(sf.minX + 12, sf.maxX - panelWidth - 12)
        case .left:
            return min(sf.minX + 12, sf.maxX - panelWidth - 12)
        }
    }

    private func hiddenOriginX(for screen: NSScreen, edge: PanelEdge) -> CGFloat {
        switch edge {
        case .right: return screen.frame.maxX + 1
        case .left: return screen.frame.minX - panelWidth - 1
        }
    }

    private func hasAdjacentScreen(on edge: PanelEdge, of screen: NSScreen, atY y: CGFloat) -> Bool {
        let screens = cachedScreens.isEmpty ? NSScreen.screens : cachedScreens
        return screens.contains { other in
            guard other !== screen else { return false }
            let verticalOverlap = y >= other.frame.minY && y <= other.frame.maxY
            guard verticalOverlap else { return false }
            switch edge {
            case .right: return abs(other.frame.minX - screen.frame.maxX) <= 2
            case .left: return abs(other.frame.maxX - screen.frame.minX) <= 2
            }
        }
    }

    private func isFullscreenSpace(on screen: NSScreen) -> Bool {
        // Avoid false positives when macOS "Auto-hide menu bar" is enabled: check for an actual full-screen window.
        let topInset = screen.frame.maxY - screen.visibleFrame.maxY
        guard topInset < 2 else { return false }

        let now = CFAbsoluteTimeGetCurrent()
        if let cached = cachedFullscreenResult,
           cached.screenFrame == screen.frame,
           now - cached.checkedAt < 0.5 {
            return cached.isFullscreen
        }

        var result = false
        if let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] {
            let screens = cachedScreens.isEmpty ? NSScreen.screens : cachedScreens
            let primaryHeight = screens.first?.frame.height ?? screen.frame.height
            let screenTopLeftY = primaryHeight - screen.frame.maxY
            let targetRect = CGRect(x: screen.frame.minX, y: screenTopLeftY, width: screen.frame.width, height: screen.frame.height)
            for info in list {
                guard let layer = info[kCGWindowLayer as String] as? Int, layer == 0,
                      let boundsDict = info[kCGWindowBounds as String] as? NSDictionary,
                      let bounds = CGRect(dictionaryRepresentation: boundsDict) else {
                    continue
                }
                if abs(bounds.minX - targetRect.minX) <= 2,
                   abs(bounds.minY - targetRect.minY) <= 2,
                   abs(bounds.width - targetRect.width) <= 2,
                   abs(bounds.height - targetRect.height) <= 2 {
                    result = true
                    break
                }
            }
        }
        cachedFullscreenResult = (screen.frame, result, now)
        return result
    }

    private func panelHeight(for screen: NSScreen) -> CGFloat {
        let maxAvailable = max(360, screen.visibleFrame.height - 16)
        return min(max(screen.visibleFrame.height * 0.78, min(640, maxAvailable)), min(720, maxAvailable))
    }

    private func screenForPanel() -> NSScreen? {
        screen(containing: NSEvent.mouseLocation) ?? NSScreen.main ?? (cachedScreens.first ?? NSScreen.screens.first)
    }

    private func screen(containing point: NSPoint) -> NSScreen? {
        let screens = cachedScreens.isEmpty ? NSScreen.screens : cachedScreens
        return screens.first { $0.frame.contains(point) }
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
