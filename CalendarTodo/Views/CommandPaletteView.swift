import Foundation
import SwiftUI

struct PaletteAction: Identifiable, Equatable {
    let id: String
    let title: String
    let subtitle: String
    let icon: String
    let shortcut: String
    let keywords: [String]
}

enum CommandPaletteMatcher {
    static func filter(_ actions: [PaletteAction], query: String) -> [PaletteAction] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !trimmed.isEmpty else { return actions }
        let terms = trimmed.split(whereSeparator: \.isWhitespace).map(String.init)
        return actions.filter { action in
            let haystack = ([action.title, action.subtitle] + action.keywords).joined(separator: " ").lowercased()
            return terms.allSatisfy { haystack.contains($0) }
        }
    }
}

struct CommandPaletteView: View {
    @EnvironmentObject var settings: AppSettings
    @Binding var isPresented: Bool
    let actions: [PaletteAction]
    let onExecute: (String) -> Void

    @State private var query = ""
    @State private var selectedIndex = 0
    @FocusState private var inputFocused: Bool

    private var filtered: [PaletteAction] {
        CommandPaletteMatcher.filter(actions, query: query)
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Image(systemName: "command")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(.accentColor)
                TextField(L10n.t("输入命令或关键词…", "Type a command…", language: settings.language), text: $query)
                    .textFieldStyle(.plain)
                    .font(.system(size: 14))
                    .focused($inputFocused)
                    .onSubmit { executeSelected() }
                if !query.isEmpty {
                    Button(action: { query = "" }) {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 12))
                            .foregroundColor(.secondary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)

            Divider().opacity(0.15)

            ScrollView(.vertical, showsIndicators: false) {
                VStack(spacing: 4) {
                    if filtered.isEmpty {
                        EmptyState(
                            icon: "magnifyingglass",
                            text: L10n.t("没有匹配的命令", "No matching commands", language: settings.language)
                        )
                        .padding(.bottom, 20)
                    } else {
                        ForEach(Array(filtered.enumerated()), id: \.element.id) { index, action in
                            Button(action: {
                                isPresented = false
                                onExecute(action.id)
                            }) {
                                HStack(spacing: 10) {
                                    Image(systemName: action.icon)
                                        .font(.system(size: 12, weight: .semibold))
                                        .foregroundColor(index == selectedIndex ? .white : .accentColor)
                                        .frame(width: 26, height: 26)
                                        .background(
                                            (index == selectedIndex ? Color.white.opacity(0.22) : Color.accentColor.opacity(0.12)),
                                            in: RoundedRectangle(cornerRadius: 7)
                                        )

                                    VStack(alignment: .leading, spacing: 1) {
                                        Text(action.title)
                                            .font(.system(size: 13, weight: .medium))
                                            .foregroundColor(index == selectedIndex ? .white : .primary)
                                        if !action.subtitle.isEmpty {
                                            Text(action.subtitle)
                                                .font(.system(size: 10))
                                                .foregroundColor(index == selectedIndex ? .white.opacity(0.8) : .secondary)
                                        }
                                    }

                                    Spacer()

                                    if !action.shortcut.isEmpty {
                                        Text(action.shortcut)
                                            .font(.system(size: 10, weight: .medium, design: .monospaced))
                                            .foregroundColor(index == selectedIndex ? .white.opacity(0.9) : .secondary)
                                            .padding(.horizontal, 6)
                                            .padding(.vertical, 2)
                                            .background(
                                                (index == selectedIndex ? Color.white.opacity(0.18) : Color.primary.opacity(0.06)),
                                                in: RoundedRectangle(cornerRadius: 5)
                                            )
                                    }
                                }
                                .padding(.horizontal, 10)
                                .padding(.vertical, 7)
                                .background(
                                    index == selectedIndex ? Color.accentColor : Color.clear,
                                    in: RoundedRectangle(cornerRadius: 10)
                                )
                                .contentShape(RoundedRectangle(cornerRadius: 10))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .padding(8)
            }
            .frame(maxHeight: 280)
        }
        .frame(width: 326)
        .onAppear {
            selectedIndex = 0
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { inputFocused = true }
        }
        .onChange(of: query) { _, _ in selectedIndex = 0 }
        .onKeyPress(.upArrow) {
            guard !filtered.isEmpty else { return .ignored }
            selectedIndex = (selectedIndex - 1 + filtered.count) % filtered.count
            return .handled
        }
        .onKeyPress(.downArrow) {
            guard !filtered.isEmpty else { return .ignored }
            selectedIndex = (selectedIndex + 1) % filtered.count
            return .handled
        }
        .onKeyPress(.escape) {
            isPresented = false
            return .handled
        }
    }

    private func executeSelected() {
        guard filtered.indices.contains(selectedIndex) else { return }
        let chosen = filtered[selectedIndex]
        isPresented = false
        onExecute(chosen.id)
    }
}
