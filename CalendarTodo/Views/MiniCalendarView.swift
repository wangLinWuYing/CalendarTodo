import SwiftUI

enum ChineseDayBadge: Equatable {
    case holiday
    case workday

    var label: String {
        switch self {
        case .holiday: return "休"
        case .workday: return "班"
        }
    }
}

struct ChineseCalendarInfo: Equatable {
    let subtitle: String
    let isFestival: Bool
    let badge: ChineseDayBadge?
}

enum ChineseCalendarHelper {
    private static let chineseCalendar = Calendar(identifier: .chinese)
    private static let gregorianCalendar: Calendar = {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone.current
        return cal
    }()

    private static let lunarMonths = [
        "正月", "二月", "三月", "四月", "五月", "六月",
        "七月", "八月", "九月", "十月", "冬月", "腊月"
    ]

    private static let lunarDays = [
        "初一", "初二", "初三", "初四", "初五", "初六", "初七", "初八", "初九", "初十",
        "十一", "十二", "十三", "十四", "十五", "十六", "十七", "十八", "十九", "二十",
        "廿一", "廿二", "廿三", "廿四", "廿五", "廿六", "廿七", "廿八", "廿九", "三十"
    ]

    /// Statutory China public holiday dates ("休") for 2025-2027 (yyyy-MM-dd).
    private static let statutoryHolidays: Set<String> = [
        // 2025
        "2025-01-01",
        "2025-01-28", "2025-01-29", "2025-01-30", "2025-01-31", "2025-02-01", "2025-02-02", "2025-02-03", "2025-02-04",
        "2025-04-04", "2025-04-05", "2025-04-06",
        "2025-05-01", "2025-05-02", "2025-05-03", "2025-05-04", "2025-05-05",
        "2025-05-31", "2025-06-01", "2025-06-02",
        "2025-10-01", "2025-10-02", "2025-10-03", "2025-10-04", "2025-10-05", "2025-10-06", "2025-10-07", "2025-10-08",
        // 2026
        "2026-01-01", "2026-01-02", "2026-01-03",
        "2026-02-15", "2026-02-16", "2026-02-17", "2026-02-18", "2026-02-19", "2026-02-20", "2026-02-21", "2026-02-22", "2026-02-23",
        "2026-04-04", "2026-04-05", "2026-04-06",
        "2026-05-01", "2026-05-02", "2026-05-03", "2026-05-04", "2026-05-05",
        "2026-06-19", "2026-06-20", "2026-06-21",
        "2026-09-25", "2026-09-26", "2026-09-27",
        "2026-10-01", "2026-10-02", "2026-10-03", "2026-10-04", "2026-10-05", "2026-10-06", "2026-10-07",
        // 2027
        "2027-01-01", "2027-01-02", "2027-01-03",
        "2027-02-05", "2027-02-06", "2027-02-07", "2027-02-08", "2027-02-09", "2027-02-10", "2027-02-11",
        "2027-04-03", "2027-04-04", "2027-04-05",
        "2027-05-01", "2027-05-02", "2027-05-03", "2027-05-04", "2027-05-05",
        "2027-06-09",
        "2027-09-15",
        "2027-10-01", "2027-10-02", "2027-10-03", "2027-10-04", "2027-10-05", "2027-10-06", "2027-10-07"
    ]

    /// Statutory China adjusted workday dates ("班") for 2025-2027 (yyyy-MM-dd).
    private static let adjustedWorkdays: Set<String> = [
        // 2025
        "2025-01-26", "2025-02-08", "2025-04-27", "2025-09-28", "2025-10-11",
        // 2026
        "2026-01-04", "2026-02-14", "2026-02-28", "2026-05-09", "2026-09-20", "2026-10-10",
        // 2027
        "2027-02-14", "2027-04-24", "2027-09-26", "2027-10-09"
    ]

    /// 21st-century (2000-2099) C-constants for the 24 Solar Terms, ordered Jan -> Dec (2 per month).
    private static let solarTermNames = [
        "小寒", "大寒", "立春", "雨水", "惊蛰", "春分",
        "清明", "谷雨", "立夏", "小满", "芒种", "夏至",
        "小暑", "大暑", "立秋", "处暑", "白露", "秋分",
        "寒露", "霜降", "立冬", "小雪", "大雪", "冬至"
    ]
    private static let solarTermC21: [Double] = [
        5.4055, 20.12, 3.87, 18.73, 5.63, 20.646,
        4.81, 20.1, 5.52, 21.04, 5.678, 21.37,
        7.108, 22.83, 7.5, 23.13, 7.646, 23.042,
        8.318, 23.438, 7.438, 22.36, 7.18, 21.94
    ]

    /// Returns the Chinese 24 Solar Term name for `date` if it falls on one (2000-2099).
    static func solarTerm(year: Int, month: Int, day: Int) -> String? {
        guard (2000...2099).contains(year), (1...12).contains(month) else { return nil }
        let y = year % 100
        let leapAdjust = (y - 1) / 4
        let firstIdx = (month - 1) * 2
        for offset in 0...1 {
            let idx = firstIdx + offset
            let c = solarTermC21[idx]
            let l = (month == 1 || month == 2) ? leapAdjust : (y / 4)
            let termDay = Int(Double(y) * 0.2422 + c) - l
            if day == termDay {
                return solarTermNames[idx]
            }
        }
        return nil
    }

    /// Returns a warm countdown to the next major Chinese festival within 90 days (e.g. "距春节 48 天").
    static func nextFestivalCountdown(from date: Date = Date(), calendar: Calendar = gregorianCalendar) -> String? {
        let majorFestivals: Set<String> = ["元旦", "春节", "元宵", "清明", "劳动", "端午", "中秋", "国庆"]
        let start = calendar.startOfDay(for: date)
        for offset in 1...90 {
            guard let candidate = calendar.date(byAdding: .day, value: offset, to: start) else { continue }
            let candidateInfo = info(for: candidate, calendar: calendar)
            if candidateInfo.isFestival && majorFestivals.contains(candidateInfo.subtitle) {
                return "距\(candidateInfo.subtitle) \(offset) 天"
            }
        }
        return nil
    }

    /// Short Chinese lunar + solar term label for the porcelain daily-card desktop widget.
    static func widgetLunarLabel(for date: Date = Date(), calendar: Calendar = gregorianCalendar) -> String {
        var lCal = chineseCalendar
        lCal.timeZone = calendar.timeZone
        let lComps = lCal.dateComponents([.month, .day, .isLeapMonth], from: date)
        let lMonth = lComps.month ?? 1
        let lDay = lComps.day ?? 1
        let isLeap = lComps.isLeapMonth ?? false
        let monthStr = (isLeap ? "闰" : "") + (lMonth >= 1 && lMonth <= lunarMonths.count ? lunarMonths[lMonth - 1] : "")
        let dayStr = (lDay >= 1 && lDay <= lunarDays.count) ? lunarDays[lDay - 1] : ""
        let gComps = calendar.dateComponents([.year, .month, .day], from: date)
        if let term = solarTerm(year: gComps.year ?? 2026, month: gComps.month ?? 1, day: gComps.day ?? 1) {
            return "\(monthStr)\(dayStr) · \(term)"
        }
        return "农历 \(monthStr)\(dayStr)"
    }

    /// Concise Chinese lunar + solar term / holiday summary for today's banner.
    static func todayBannerText(for date: Date = Date(), calendar: Calendar = gregorianCalendar) -> String {
        var lCal = chineseCalendar
        lCal.timeZone = calendar.timeZone
        let lComps = lCal.dateComponents([.month, .day, .isLeapMonth], from: date)
        let lMonth = lComps.month ?? 1
        let lDay = lComps.day ?? 1
        let isLeap = lComps.isLeapMonth ?? false
        let monthStr = (isLeap ? "闰" : "") + (lMonth >= 1 && lMonth <= lunarMonths.count ? lunarMonths[lMonth - 1] : "")
        let dayStr = (lDay >= 1 && lDay <= lunarDays.count) ? lunarDays[lDay - 1] : ""
        let gComps = calendar.dateComponents([.year, .month, .day], from: date)
        var parts = ["农历 \(monthStr)\(dayStr)"]
        if let term = solarTerm(year: gComps.year ?? 2026, month: gComps.month ?? 1, day: gComps.day ?? 1) {
            parts.append("今日\(term)")
        }
        let info = info(for: date, calendar: calendar)
        if let badge = info.badge {
            parts.append(badge == .holiday ? "法定节假日" : "调休工作日")
        } else if let countdown = nextFestivalCountdown(from: date, calendar: calendar) {
            parts.append(countdown)
        }
        return parts.joined(separator: " · ")
    }

    static func info(for date: Date, calendar: Calendar = gregorianCalendar) -> ChineseCalendarInfo {
        let gComps = calendar.dateComponents([.year, .month, .day], from: date)
        let year = gComps.year ?? 2026
        let month = gComps.month ?? 1
        let day = gComps.day ?? 1
        let key = String(format: "%04d-%02d-%02d", year, month, day)

        let badge: ChineseDayBadge?
        if statutoryHolidays.contains(key) {
            badge = .holiday
        } else if adjustedWorkdays.contains(key) {
            badge = .workday
        } else {
            badge = nil
        }

        var lCal = chineseCalendar
        lCal.timeZone = calendar.timeZone
        let lComps = lCal.dateComponents([.month, .day, .isLeapMonth], from: date)
        let lMonth = lComps.month ?? 1
        let lDay = lComps.day ?? 1
        let isLeap = lComps.isLeapMonth ?? false

        // 1. Check Lunar New Year's Eve (tomorrow is 1st month, 1st day)
        if let tomorrow = calendar.date(byAdding: .day, value: 1, to: date) {
            let tComps = lCal.dateComponents([.month, .day, .isLeapMonth], from: tomorrow)
            if tComps.month == 1 && tComps.day == 1 && (tComps.isLeapMonth ?? false) == false {
                return ChineseCalendarInfo(subtitle: "除夕", isFestival: true, badge: badge)
            }
        }

        // 2. Traditional lunar festivals (non-leap month)
        if !isLeap {
            switch (lMonth, lDay) {
            case (1, 1): return ChineseCalendarInfo(subtitle: "春节", isFestival: true, badge: badge)
            case (1, 15): return ChineseCalendarInfo(subtitle: "元宵", isFestival: true, badge: badge)
            case (5, 5): return ChineseCalendarInfo(subtitle: "端午", isFestival: true, badge: badge)
            case (7, 7): return ChineseCalendarInfo(subtitle: "七夕", isFestival: true, badge: badge)
            case (8, 15): return ChineseCalendarInfo(subtitle: "中秋", isFestival: true, badge: badge)
            case (9, 9): return ChineseCalendarInfo(subtitle: "重阳", isFestival: true, badge: badge)
            case (12, 8): return ChineseCalendarInfo(subtitle: "腊八", isFestival: true, badge: badge)
            default: break
            }
        }

        // 3. Major Gregorian festivals
        switch (month, day) {
        case (1, 1): return ChineseCalendarInfo(subtitle: "元旦", isFestival: true, badge: badge)
        case (5, 1): return ChineseCalendarInfo(subtitle: "劳动", isFestival: true, badge: badge)
        case (10, 1): return ChineseCalendarInfo(subtitle: "国庆", isFestival: true, badge: badge)
        default: break
        }

        // 4. 24 Solar Terms (covers 清明, 立春, 夏至, 冬至, etc.)
        if let term = solarTerm(year: year, month: month, day: day) {
            return ChineseCalendarInfo(subtitle: term, isFestival: true, badge: badge)
        }

        // 4. First day of lunar month displays month name; otherwise lunar day
        if lDay == 1, lMonth >= 1, lMonth <= lunarMonths.count {
            let prefix = isLeap ? "闰" : ""
            return ChineseCalendarInfo(subtitle: prefix + lunarMonths[lMonth - 1], isFestival: false, badge: badge)
        }
        let dayText = (lDay >= 1 && lDay <= lunarDays.count) ? lunarDays[lDay - 1] : ""
        return ChineseCalendarInfo(subtitle: dayText, isFestival: false, badge: badge)
    }
}

struct MiniCalendarView: View {
    @EnvironmentObject var vm: AppViewModel
    @EnvironmentObject var settings: AppSettings
    @Binding var selectedDate: Date?
    @State private var displayMonth: Date = Date()

    private let calendar = Calendar.current
    private let weekdays = ["日", "一", "二", "三", "四", "五", "六"]

    var body: some View {
        VStack(spacing: 10) {
            HStack {
                Button(action: prevMonth) {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(.secondary)
                        .frame(width: 26, height: 26)
                        .background(Color.primary.opacity(0.06), in: Circle())
                }
                .buttonStyle(.plain)

                Spacer()

                Text(monthTitle)
                    .font(.system(size: 13, weight: .semibold))

                if let selectedDate, !calendar.isDateInToday(selectedDate) {
                    Button("今天") {
                        withAnimation(.easeInOut(duration: 0.16)) {
                            displayMonth = Date()
                            self.selectedDate = Date()
                        }
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(.accentColor)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Color.accentColor.opacity(0.12), in: Capsule())
                }

                Spacer()

                Button(action: nextMonth) {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(.secondary)
                        .frame(width: 26, height: 26)
                        .background(Color.primary.opacity(0.06), in: Circle())
                }
                .buttonStyle(.plain)
            }

            HStack(spacing: 0) {
                ForEach(weekdays, id: \.self) { day in
                    Text(day)
                        .font(.system(size: 10, weight: .medium))
                        .foregroundColor(.secondary)
                        .frame(maxWidth: .infinity)
                }
            }

            let days = generateDays()
            let showLunar = settings.showChineseCalendar && !settings.language.isEnglish
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 0), count: 7), spacing: 4) {
                ForEach(days, id: \.self) { date in
                    let isSelected = selectedDate.map { calendar.isDate(date, inSameDayAs: $0) } ?? false
                    let isToday = calendar.isDateInToday(date)
                    let inMonth = calendar.isDate(date, equalTo: displayMonth, toGranularity: .month)
                    let hasEvents = vm.hasEvents(on: date)
                    let hasTodos = vm.hasTodos(on: date)
                    let cnInfo = showLunar ? ChineseCalendarHelper.info(for: date, calendar: calendar) : nil

                    Button(action: {
                        withAnimation(.easeInOut(duration: 0.15)) {
                            if isSelected {
                                selectedDate = nil
                            } else {
                                selectedDate = date
                            }
                        }
                    }) {
                        VStack(spacing: 1) {
                            ZStack(alignment: .topTrailing) {
                                ZStack {
                                    if isSelected {
                                        Circle().fill(Color.accentColor).frame(width: 25, height: 25)
                                    } else if isToday {
                                        Circle().stroke(Color.accentColor, lineWidth: 1.2).frame(width: 25, height: 25)
                                    }
                                    Text("\(calendar.component(.day, from: date))")
                                        .font(.system(size: 12, weight: isToday || isSelected ? .semibold : .regular))
                                        .foregroundColor(isSelected ? .white : (inMonth ? .primary : .secondary.opacity(0.35)))
                                }
                                .frame(width: 28, height: 25)

                                if let badge = cnInfo?.badge, inMonth {
                                    Text(badge.label)
                                        .font(.system(size: 7.5, weight: .bold))
                                        .foregroundColor(badge == .holiday ? Color(red: 0.12, green: 0.55, blue: 0.46) : Color(red: 0.87, green: 0.42, blue: 0.15))
                                        .offset(x: 4, y: -2)
                                }
                            }

                            if let cnInfo {
                                Text(cnInfo.subtitle)
                                    .font(.system(size: 8, weight: cnInfo.isFestival ? .medium : .regular))
                                    .foregroundColor(
                                        !inMonth
                                            ? .secondary.opacity(0.28)
                                            : (cnInfo.isFestival ? Color(red: 0.78, green: 0.24, blue: 0.18) : .secondary.opacity(0.75))
                                    )
                                    .lineLimit(1)
                            }

                            HStack(spacing: 2) {
                                if hasEvents {
                                    Circle().fill(Color.blue).frame(width: 3.5, height: 3.5)
                                }
                                if hasTodos {
                                    Circle().fill(Color.green).frame(width: 3.5, height: 3.5)
                                }
                            }
                            .frame(height: 4)
                        }
                        .frame(maxWidth: .infinity, minHeight: showLunar ? 44 : 34)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(12)
        .background(Color.primary.opacity(0.035), in: RoundedRectangle(cornerRadius: 16))
    }

    private var monthTitle: String {
        CachedFormatters.yearMonthZH(displayMonth)
    }

    private func prevMonth() {
        withAnimation(.easeInOut(duration: 0.18)) {
            displayMonth = calendar.date(byAdding: .month, value: -1, to: displayMonth) ?? displayMonth
        }
    }

    private func nextMonth() {
        withAnimation(.easeInOut(duration: 0.18)) {
            displayMonth = calendar.date(byAdding: .month, value: 1, to: displayMonth) ?? displayMonth
        }
    }

    private func generateDays() -> [Date] {
        guard let monthStart = calendar.date(from: calendar.dateComponents([.year, .month], from: displayMonth)),
              let monthRange = calendar.range(of: .day, in: .month, for: monthStart) else { return [] }

        let firstWeekday = calendar.component(.weekday, from: monthStart) - 1
        var days: [Date] = []

        for i in stride(from: firstWeekday - 1, through: 0, by: -1) {
            if let d = calendar.date(byAdding: .day, value: -i - 1, to: monthStart) {
                days.append(d)
            }
        }
        for i in 0..<monthRange.count {
            if let d = calendar.date(byAdding: .day, value: i, to: monthStart) {
                days.append(d)
            }
        }
        let targetCount = days.count <= 35 ? 35 : 42
        let remaining = targetCount - days.count
        if remaining > 0, let last = days.last {
            for i in 1...remaining {
                if let d = calendar.date(byAdding: .day, value: i, to: last) {
                    days.append(d)
                }
            }
        }
        return days
    }
}
