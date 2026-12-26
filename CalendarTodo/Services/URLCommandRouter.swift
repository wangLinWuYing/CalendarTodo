import Foundation

enum URLCommand: Equatable {
    case openTab(AppTab)
    case openSettings
    case openInsights
    case addTodo(rawText: String)
    case toggleTodo(id: UUID)
    case startFocus(id: UUID, minutes: Int)

    static func parse(_ url: URL) -> URLCommand? {
        guard url.scheme?.lowercased() == "calendartodo" else { return nil }
        let host = (url.host ?? "").lowercased()
        let components = URLComponents(url: url, resolvingAgainstBaseURL: false)
        let query = Dictionary(
            (components?.queryItems ?? []).compactMap { item -> (String, String)? in
                guard let value = item.value else { return nil }
                return (item.name.lowercased(), value)
            },
            uniquingKeysWith: { _, last in last }
        )

        switch host {
        case "today", "":
            return .openTab(.today)
        case "upcoming":
            return .openTab(.upcoming)
        case "todos":
            return .openTab(.todos)
        case "settings":
            return .openSettings
        case "insights":
            return .openInsights
        case "add":
            let text = (query["title"] ?? query["text"] ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            guard !text.isEmpty else { return .openTab(.todos) }
            return .addTodo(rawText: text)
        case "toggle":
            guard let idStr = query["id"], let uuid = UUID(uuidString: idStr) else { return nil }
            return .toggleTodo(id: uuid)
        case "focus":
            guard let idStr = query["id"], let uuid = UUID(uuidString: idStr) else { return nil }
            let minutes = Int(query["minutes"] ?? "") ?? 25
            return .startFocus(id: uuid, minutes: max(1, min(minutes, 120)))
        default:
            return nil
        }
    }
}
