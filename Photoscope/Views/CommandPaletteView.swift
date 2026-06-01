//
//  CommandPaletteView.swift
//  Photoscope
//

import SwiftUI

struct CommandPaletteCommand: Identifiable {
    let id = UUID()
    let title: String
    let subtitle: String
    let shortcut: String?
    let isEnabled: Bool
    let perform: () -> Void
}

struct CommandPaletteView: View {
    let commands: [CommandPaletteCommand]
    let onDismiss: () -> Void

    @State private var query = ""
    @State private var selectedIndex = 0
    @FocusState private var searchFocused: Bool

    private var filteredCommands: [CommandPaletteCommand] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return commands }

        return commands.filter { command in
            command.title.localizedCaseInsensitiveContains(trimmed)
            || command.subtitle.localizedCaseInsensitiveContains(trimmed)
            || (command.shortcut?.localizedCaseInsensitiveContains(trimmed) ?? false)
        }
    }

    var body: some View {
        ZStack {
            Color.black.opacity(0.36)
                .ignoresSafeArea()
                .onTapGesture(perform: onDismiss)

            VStack(spacing: 0) {
                HStack(spacing: 12) {
                    Image(systemName: "command")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(PhotoscopeTheme.textSecondary)

                    TextField("Type a command...", text: $query)
                        .textFieldStyle(.plain)
                        .font(.system(size: 20, weight: .medium, design: .rounded))
                        .focused($searchFocused)
                        .onSubmit(runSelectedCommand)

                    Text("ESC")
                        .font(.system(size: 11, weight: .bold, design: .rounded))
                        .foregroundStyle(PhotoscopeTheme.textSecondary)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 4)
                        .background(PhotoscopeTheme.panelFill.opacity(0.9), in: RoundedRectangle(cornerRadius: 6))
                }
                .padding(18)
                .background(PhotoscopeTheme.windowBase.opacity(0.96))

                Divider()
                    .overlay(PhotoscopeTheme.hairline)

                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(spacing: 4) {
                            if filteredCommands.isEmpty {
                                emptyState
                            } else {
                                ForEach(Array(filteredCommands.enumerated()), id: \.element.id) { index, command in
                                    commandRow(command, isSelected: index == selectedIndex)
                                        .id(command.id)
                                        .onTapGesture {
                                            selectedIndex = index
                                            runSelectedCommand()
                                        }
                                }
                            }
                        }
                        .padding(10)
                    }
                    .frame(maxHeight: 420)
                    .onChange(of: selectedIndex) { _, newValue in
                        guard filteredCommands.indices.contains(newValue) else { return }
                        proxy.scrollTo(filteredCommands[newValue].id, anchor: .center)
                    }
                }

                Divider()
                    .overlay(PhotoscopeTheme.hairline)

                HStack(spacing: 14) {
                    footerHint("Return", "Run")
                    footerHint("Up/Down", "Select")
                    Spacer()
                    Text("\(filteredCommands.count) commands")
                        .foregroundStyle(PhotoscopeTheme.textSecondary)
                }
                .font(.system(size: 12, weight: .medium, design: .rounded))
                .padding(.horizontal, 16)
                .padding(.vertical, 11)
                .background(PhotoscopeTheme.windowBase.opacity(0.92))
            }
            .frame(width: 560)
            .background(PhotoscopeTheme.panelFill.opacity(0.98), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(PhotoscopeTheme.hairline.opacity(0.9), lineWidth: 1)
            )
            .shadow(color: .black.opacity(0.35), radius: 28, y: 18)
            .padding(.horizontal, 24)
        }
        .onAppear { searchFocused = true }
        .onChange(of: query) { _, _ in selectedIndex = 0 }
        .onChange(of: filteredCommands.count) { _, count in
            selectedIndex = min(selectedIndex, max(count - 1, 0))
        }
        .onMoveCommand(perform: moveSelection)
        .background(
            Button("Dismiss Command Palette", action: onDismiss)
                .keyboardShortcut(.cancelAction)
                .opacity(0)
                .frame(width: 0, height: 0)
        )
    }

    private var emptyState: some View {
        VStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 24, weight: .semibold))
                .foregroundStyle(PhotoscopeTheme.textSecondary)
            Text("No commands found")
                .font(.system(size: 14, weight: .semibold, design: .rounded))
                .foregroundStyle(PhotoscopeTheme.textPrimary)
            Text("Try a workflow verb like import, export, rating, or adjustments.")
                .font(.system(size: 12, design: .rounded))
                .foregroundStyle(PhotoscopeTheme.textSecondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 36)
    }

    private func commandRow(_ command: CommandPaletteCommand, isSelected: Bool) -> some View {
        HStack(spacing: 12) {
            Image(systemName: command.isEnabled ? "bolt.fill" : "minus.circle")
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(command.isEnabled ? PhotoscopeTheme.accent : PhotoscopeTheme.textSecondary.opacity(0.55))
                .frame(width: 20)

            VStack(alignment: .leading, spacing: 3) {
                Text(command.title)
                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                    .foregroundStyle(command.isEnabled ? PhotoscopeTheme.textPrimary : PhotoscopeTheme.textSecondary)

                Text(command.subtitle)
                    .font(.system(size: 12, design: .rounded))
                    .foregroundStyle(PhotoscopeTheme.textSecondary)
                    .lineLimit(1)
            }

            Spacer()

            if let shortcut = command.shortcut {
                Text(shortcut)
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .foregroundStyle(command.isEnabled ? PhotoscopeTheme.textSecondary : PhotoscopeTheme.textSecondary.opacity(0.55))
                    .padding(.horizontal, 7)
                    .padding(.vertical, 4)
                    .background(PhotoscopeTheme.windowBase.opacity(0.76), in: RoundedRectangle(cornerRadius: 6))
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(rowBackground(isSelected: isSelected, isEnabled: command.isEnabled))
        .opacity(command.isEnabled ? 1 : 0.58)
        .contentShape(Rectangle())
    }

    private func rowBackground(isSelected: Bool, isEnabled: Bool) -> some ShapeStyle {
        if isSelected && isEnabled {
            return AnyShapeStyle(PhotoscopeTheme.accent.opacity(0.18))
        }
        if isSelected {
            return AnyShapeStyle(PhotoscopeTheme.hairline.opacity(0.45))
        }
        return AnyShapeStyle(Color.clear)
    }

    private func footerHint(_ key: String, _ label: String) -> some View {
        HStack(spacing: 6) {
            Text(key)
                .font(.system(size: 11, weight: .bold, design: .rounded))
                .foregroundStyle(PhotoscopeTheme.textPrimary)
                .padding(.horizontal, 7)
                .padding(.vertical, 4)
                .background(PhotoscopeTheme.panelFill.opacity(0.92), in: RoundedRectangle(cornerRadius: 6))
            Text(label)
                .foregroundStyle(PhotoscopeTheme.textSecondary)
        }
    }

    private func moveSelection(_ direction: MoveCommandDirection) {
        guard !filteredCommands.isEmpty else { return }

        switch direction {
        case .up:
            selectedIndex = max(selectedIndex - 1, 0)
        case .down:
            selectedIndex = min(selectedIndex + 1, filteredCommands.count - 1)
        default:
            break
        }
    }

    private func runSelectedCommand() {
        guard filteredCommands.indices.contains(selectedIndex) else { return }
        let command = filteredCommands[selectedIndex]
        guard command.isEnabled else { return }

        onDismiss()
        command.perform()
    }
}
