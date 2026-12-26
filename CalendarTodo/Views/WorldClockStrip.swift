import Foundation
import SwiftUI

struct WorldClockEntry: Identifiable, Equatable {
    let id: String
    let city: String
    let timeText: String
    let dayBadge: String
}

enum WorldClockFormatter {
    static let availableCities: [(id: String, zh: String, en: String)] = [
        ("America/Los_Angeles", "旧金山", "SF"),
        ("America/New_York", "纽约", "NYC"),
        ("Europe/London", "伦敦", "LON"),
        ("Europe/Berlin", "柏林", "BER"),
        ("Asia/Tokyo", "东京", "TYO"),
        ("Asia/Singapore", "新加坡", "SIN"),
        ("Australia/Sydney", "悉尼", "SYD")
    ]

    static func entries(
        timeZoneIDs: [String],
        referenceDate: Date = Date(),
        localTimeZone: TimeZone = .current,
        language: AppLanguage = .zh
    ) -> [WorldClockEntry] {
        var localCal = Calendar(identifier: .gregorian)
        localCal.timeZone = localTimeZone
        let localDay = localCal.component(.day, from: referenceDate)

        return timeZoneIDs.compactMap { tzID in
            guard let tz = TimeZone(identifier: tzID) else { return nil }
            let tf = DateFormatter()
            tf.timeZone = tz
            tf.dateFormat = "HH:mm"

            var targetCal = Calendar(identifier: .gregorian)
            targetCal.timeZone = tz
            let targetDay = targetCal.component(.day, from: referenceDate)

            let badge: String
            if targetDay == localDay {
                badge = ""
            } else if targetCal.startOfDay(for: referenceDate) > localCal.startOfDay(for: referenceDate) {
                badge = "+1d"
            } else {
                badge = "-1d"
            }

            let preset = availableCities.first(where: { $0.id == tzID })
            let city = preset.map { language.isEnglish ? $0.en : $0.zh }
                ?? tzID.split(separator: "/").last.map(String.init)
                ?? tzID

            return WorldClockEntry(id: tzID, city: city, timeText: tf.string(from: referenceDate), dayBadge: badge)
        }
    }
}

struct WorldClockStrip: View {
    @EnvironmentObject var settings: AppSettings

    var body: some View {
        TimelineView(.periodic(from: .now, by: 30)) { context in
            let items = WorldClockFormatter.entries(
                timeZoneIDs: settings.worldClockTimeZoneIDs,
                referenceDate: context.date,
                language: settings.language
            )
            if !items.isEmpty {
                HStack(spacing: 6) {
                    ForEach(items) { item in
                        VStack(spacing: 2) {
                            HStack(spacing: 2) {
                                Text(item.city)
                                    .font(.system(size: 10, weight: .medium))
                                    .foregroundColor(.secondary)
                                if !item.dayBadge.isEmpty {
                                    Text(item.dayBadge)
                                        .font(.system(size: 8, weight: .semibold))
                                        .foregroundColor(.orange)
                                }
                            }
                            Text(item.timeText)
                                .font(.system(size: 12, weight: .semibold, design: .monospaced))
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                        .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 10))
                    }
                }
            }
        }
    }
}
