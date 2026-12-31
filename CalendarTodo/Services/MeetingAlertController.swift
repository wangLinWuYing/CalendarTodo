import Foundation
import AppKit
import SwiftUI

enum MeetingAlertEvaluator {
    static func nextImminentEvent(
        events: [CalendarEvent],
        now: Date = Date(),
        leadMinutes: Int = 2,
        alertedIDs: Set<String> = [],
        onlyWithMeetingLink: Bool = false,
        customDomains: [String] = []
    ) -> CalendarEvent? {
        let lead = TimeInterval(max(1, leadMinutes) * 60)
        return events
            .filter { event in
                guard !event.isAllDay else { return false }
                guard !alertedIDs.contains(event.id) else { return false }
                let untilStart = event.startDate.timeIntervalSince(now)
                guard untilStart <= lead && untilStart >= -60 && event.endDate > now else { return false }
                if onlyWithMeetingLink && MeetingLinkExtractor.extract(from: event, customDomains: customDomains) == nil {
                    return false
                }
                return true
            }
            .sorted { $0.startDate < $1.startDate }
            .first
    }
}

private final class NonActivatingAlertPanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

final class MeetingAlertController {
    private var panel: NSPanel?
    private var checkTimer: Timer?
    private var autoDismissWorkItem: DispatchWorkItem?
    private var snoozeWorkItems: [String: DispatchWorkItem] = [:]
    private var alertedEventIDs: Set<String> = []
    private weak var vm: AppViewModel?
    private weak var settings: AppSettings?

    init(vm: AppViewModel, settings: AppSettings) {
        self.vm = vm
        self.settings = settings
        let timer = Timer(timeInterval: 20, repeats: true) { [weak self] _ in
            self?.checkUpcomingEvents()
        }
        RunLoop.main.add(timer, forMode: .common)
        checkTimer = timer
    }

    deinit {
        checkTimer?.invalidate()
        autoDismissWorkItem?.cancel()
        snoozeWorkItems.values.forEach { $0.cancel() }
        panel?.orderOut(nil)
    }

    func checkUpcomingEvents() {
        guard let vm, let settings, settings.meetingAlertEnabled else { return }
        guard let event = MeetingAlertEvaluator.nextImminentEvent(
            events: vm.visibleCalendarEvents,
            now: Date(),
            leadMinutes: settings.meetingAlertLeadMinutes,
            alertedIDs: alertedEventIDs,
            onlyWithMeetingLink: settings.meetingAlertOnlyWithLink,
            customDomains: settings.parsedCustomMeetingDomains
        ) else {
            return
        }
        alertedEventIDs.insert(event.id)
        showBanner(for: event)
    }

    func showBanner(for event: CalendarEvent) {
        dismiss()
        guard let screen = NSScreen.main ?? NSScreen.screens.first else { return }
        let width: CGFloat = 486
        let height: CGFloat = 78
        let sf = screen.visibleFrame
        let frame = NSRect(x: sf.midX - width / 2, y: sf.maxY - height - 16, width: width, height: height)

        let alertPanel = NonActivatingAlertPanel(
            contentRect: frame,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        alertPanel.level = .floating
        alertPanel.isOpaque = false
        alertPanel.backgroundColor = .clear
        alertPanel.hasShadow = true
        alertPanel.hidesOnDeactivate = false
        alertPanel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]

        let customDomains = settings?.parsedCustomMeetingDomains ?? []
        let link = MeetingLinkExtractor.extract(from: event, customDomains: customDomains)
        let view = MeetingAlertBannerView(
            event: event,
            meetingLink: link,
            onJoin: { [weak self] in
                if let url = link?.url {
                    NSWorkspace.shared.open(url)
                }
                self?.dismiss()
            },
            onShieldJoin: { [weak self] in
                let durationMins = max(15, Int(round(event.endDate.timeIntervalSince(event.startDate) / 60)))
                self?.settings?.meetingShieldUntil = max(event.endDate, Date().addingTimeInterval(30 * 60))
                SuiteBridge.postMeetingStarting(title: event.title, minutesUntilStart: 0, durationMinutes: durationMins)
                if let url = link?.url {
                    NSWorkspace.shared.open(url)
                }
                self?.dismiss()
            },
            onSnooze: { [weak self] in
                self?.snooze(event: event, minutes: 5)
            },
            onDismiss: { [weak self] in
                self?.dismiss()
            }
        )
        let hosting = NSHostingView(rootView: view)
        hosting.frame = NSRect(origin: .zero, size: alertPanel.contentLayoutRect.size)
        hosting.autoresizingMask = [.width, .height]
        alertPanel.contentView = hosting
        alertPanel.orderFrontRegardless()
        self.panel = alertPanel

        NSSound(named: NSSound.Name("Submarine"))?.play()

        let minsUntil = max(0, Int(ceil(event.startDate.timeIntervalSinceNow / 60)))
        let durationMins = max(15, Int(round(event.endDate.timeIntervalSince(event.startDate) / 60)))
        SuiteBridge.postMeetingStarting(title: event.title, minutesUntilStart: minsUntil, durationMinutes: durationMins)

        let dismissWork = DispatchWorkItem { [weak self] in self?.dismiss() }
        autoDismissWorkItem = dismissWork
        DispatchQueue.main.asyncAfter(deadline: .now() + 45, execute: dismissWork)
    }

    private func snooze(event: CalendarEvent, minutes: Int) {
        dismiss()
        snoozeWorkItems[event.id]?.cancel()
        let work = DispatchWorkItem { [weak self] in
            guard let self else { return }
            self.snoozeWorkItems.removeValue(forKey: event.id)
            guard self.settings?.meetingAlertEnabled == true else { return }
            guard event.endDate > Date() else { return }
            if let vm = self.vm, !vm.visibleCalendarEvents.contains(where: { $0.id == event.id }) {
                return
            }
            self.showBanner(for: event)
        }
        snoozeWorkItems[event.id] = work
        DispatchQueue.main.asyncAfter(deadline: .now() + TimeInterval(minutes * 60), execute: work)
    }

    func dismiss() {
        autoDismissWorkItem?.cancel()
        autoDismissWorkItem = nil
        panel?.orderOut(nil)
        panel = nil
    }
}

struct MeetingAlertBannerView: View {
    let event: CalendarEvent
    let meetingLink: MeetingLink?
    let onJoin: () -> Void
    let onShieldJoin: () -> Void
    let onSnooze: () -> Void
    let onDismiss: () -> Void

    private var timingText: String {
        let diff = Int(ceil(event.startDate.timeIntervalSinceNow / 60))
        if diff <= 0 { return "会议即将开始" }
        return "\(diff) 分钟后开始"
    }

    var body: some View {
        HStack(spacing: 10) {
            ZStack {
                Circle()
                    .fill(Color.blue.opacity(0.16))
                    .frame(width: 38, height: 38)
                Image(systemName: meetingLink != nil ? "video.fill" : "bell.badge.fill")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(.blue)
            }

            VStack(alignment: .leading, spacing: 3) {
                Text(event.title)
                    .font(.system(size: 14, weight: .semibold))
                    .lineLimit(1)
                HStack(spacing: 5) {
                    Text(timingText)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(.blue)
                    if let provider = meetingLink?.provider {
                        Text("· \(provider)")
                            .font(.system(size: 12))
                            .foregroundColor(.secondary)
                    }
                }
            }

            Spacer(minLength: 4)

            Button(action: onSnooze) {
                Text("5m后")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(.secondary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 6)
                    .background(Color.primary.opacity(0.07), in: Capsule())
            }
            .buttonStyle(.plain)
            .help("5 分钟后再次提醒")

            Button(action: onShieldJoin) {
                Label("护盾入会", systemImage: "shield.lefthalf.filled")
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6.5)
                    .background(Color(red: 0.118, green: 0.549, blue: 0.463), in: Capsule())
            }
            .buttonStyle(.plain)
            .help("开启投屏防尴尬护盾：暂停剪贴板记录、临时屏蔽边缘侧栏滑出并进入会议")

            if meetingLink != nil {
                Button(action: onJoin) {
                    Text("入会")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(.white)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6.5)
                        .background(Color.blue, in: Capsule())
                }
                .buttonStyle(.plain)
            }

            Button(action: onDismiss) {
                Image(systemName: "xmark")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundColor(.secondary)
                    .frame(width: 24, height: 24)
                    .background(Color.primary.opacity(0.07), in: Circle())
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 18))
        .overlay(
            RoundedRectangle(cornerRadius: 18)
                .stroke(Color.blue.opacity(0.25), lineWidth: 1)
        )
    }
}
