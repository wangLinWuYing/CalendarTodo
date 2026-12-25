import Foundation
import AppKit
import SwiftUI

enum MeetingAlertEvaluator {
    static func nextImminentEvent(
        events: [CalendarEvent],
        now: Date = Date(),
        leadMinutes: Int = 2,
        alertedIDs: Set<String> = []
    ) -> CalendarEvent? {
        let lead = TimeInterval(max(1, leadMinutes) * 60)
        return events
            .filter { event in
                guard !event.isAllDay else { return false }
                guard !alertedIDs.contains(event.id) else { return false }
                let untilStart = event.startDate.timeIntervalSince(now)
                // Alert from `lead` seconds before start up to 60s after start
                return untilStart <= lead && untilStart >= -60 && event.endDate > now
            }
            .sorted { $0.startDate < $1.startDate }
            .first
    }
}

final class MeetingAlertController {
    private var panel: NSPanel?
    private var checkTimer: Timer?
    private var autoDismissWorkItem: DispatchWorkItem?
    private var alertedEventIDs: Set<String> = []
    private weak var vm: AppViewModel?
    private weak var settings: AppSettings?

    init(vm: AppViewModel, settings: AppSettings) {
        self.vm = vm
        self.settings = settings
        checkTimer = Timer.scheduledTimer(withTimeInterval: 20, repeats: true) { [weak self] _ in
            self?.checkUpcomingEvents()
        }
    }

    deinit {
        checkTimer?.invalidate()
        autoDismissWorkItem?.cancel()
        panel?.orderOut(nil)
    }

    func checkUpcomingEvents() {
        guard let vm, let settings, settings.meetingAlertEnabled else { return }
        guard let event = MeetingAlertEvaluator.nextImminentEvent(
            events: vm.visibleCalendarEvents,
            now: Date(),
            leadMinutes: settings.meetingAlertLeadMinutes,
            alertedIDs: alertedEventIDs
        ) else {
            return
        }
        alertedEventIDs.insert(event.id)
        showBanner(for: event)
    }

    func showBanner(for event: CalendarEvent) {
        dismiss()
        guard let screen = NSScreen.main ?? NSScreen.screens.first else { return }
        let width: CGFloat = 390
        let height: CGFloat = 78
        let sf = screen.visibleFrame
        let frame = NSRect(x: sf.midX - width / 2, y: sf.maxY - height - 16, width: width, height: height)

        let alertPanel = EdgePanel(
            contentRect: frame,
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        alertPanel.level = .floating
        alertPanel.isOpaque = false
        alertPanel.backgroundColor = .clear
        alertPanel.hasShadow = true
        alertPanel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]

        let link = MeetingLinkExtractor.extract(from: event)
        let view = MeetingAlertBannerView(
            event: event,
            meetingLink: link,
            onJoin: { [weak self] in
                if let url = link?.url {
                    NSWorkspace.shared.open(url)
                }
                self?.dismiss()
            },
            onDismiss: { [weak self] in
                self?.dismiss()
            }
        )
        let hosting = NSHostingView(rootView: view)
        hosting.frame = alertPanel.contentView!.bounds
        hosting.autoresizingMask = [.width, .height]
        alertPanel.contentView = hosting
        alertPanel.orderFrontRegardless()
        self.panel = alertPanel

        NSSound(named: NSSound.Name("Submarine"))?.play()

        let dismissWork = DispatchWorkItem { [weak self] in self?.dismiss() }
        autoDismissWorkItem = dismissWork
        DispatchQueue.main.asyncAfter(deadline: .now() + 45, execute: dismissWork)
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
    let onDismiss: () -> Void

    private var timingText: String {
        let diff = Int(ceil(event.startDate.timeIntervalSinceNow / 60))
        if diff <= 0 { return "会议即将开始" }
        return "\(diff) 分钟后开始"
    }

    var body: some View {
        HStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(Color.blue.opacity(0.16))
                    .frame(width: 40, height: 40)
                Image(systemName: meetingLink != nil ? "video.fill" : "bell.badge.fill")
                    .font(.system(size: 16, weight: .semibold))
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

            if meetingLink != nil {
                Button(action: onJoin) {
                    Text("立即入会")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(.white)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(Color.blue, in: Capsule())
                }
                .buttonStyle(.plain)
            }

            Button(action: onDismiss) {
                Image(systemName: "xmark")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(.secondary)
                    .frame(width: 26, height: 26)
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
