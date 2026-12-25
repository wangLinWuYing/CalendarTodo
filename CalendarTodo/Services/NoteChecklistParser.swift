import Foundation

struct ChecklistEntry: Identifiable, Equatable {
    let lineIndex: Int
    let text: String
    let isChecked: Bool

    var id: Int { lineIndex }
}

enum NoteChecklistParser {
    static func parse(_ notes: String) -> [ChecklistEntry] {
        let lines = notes.components(separatedBy: .newlines)
        var result: [ChecklistEntry] = []
        for (idx, raw) in lines.enumerated() {
            let trimmed = raw.trimmingCharacters(in: .whitespaces)
            if trimmed.hasPrefix("- [ ] ") || trimmed.hasPrefix("* [ ] ") {
                let text = String(trimmed.dropFirst(6)).trimmingCharacters(in: .whitespaces)
                if !text.isEmpty {
                    result.append(ChecklistEntry(lineIndex: idx, text: text, isChecked: false))
                }
            } else if trimmed.hasPrefix("- [x] ") || trimmed.hasPrefix("- [X] ")
                        || trimmed.hasPrefix("* [x] ") || trimmed.hasPrefix("* [X] ") {
                let text = String(trimmed.dropFirst(6)).trimmingCharacters(in: .whitespaces)
                if !text.isEmpty {
                    result.append(ChecklistEntry(lineIndex: idx, text: text, isChecked: true))
                }
            }
        }
        return result
    }

    static func plainNotes(excludingChecklistFrom notes: String) -> String {
        let lines = notes.components(separatedBy: .newlines)
        let kept = lines.filter { line in
            let t = line.trimmingCharacters(in: .whitespaces)
            return !(t.hasPrefix("- [ ] ") || t.hasPrefix("* [ ] ")
                     || t.hasPrefix("- [x] ") || t.hasPrefix("- [X] ")
                     || t.hasPrefix("* [x] ") || t.hasPrefix("* [X] "))
        }
        return kept.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func toggling(lineIndex: Int, in notes: String) -> String {
        var lines = notes.components(separatedBy: .newlines)
        guard lines.indices.contains(lineIndex) else { return notes }
        let line = lines[lineIndex]
        if let range = line.range(of: "[ ]") {
            lines[lineIndex] = line.replacingCharacters(in: range, with: "[x]")
        } else if let range = line.range(of: "[x]") {
            lines[lineIndex] = line.replacingCharacters(in: range, with: "[ ]")
        } else if let range = line.range(of: "[X]") {
            lines[lineIndex] = line.replacingCharacters(in: range, with: "[ ]")
        }
        return lines.joined(separator: "\n")
    }
}
