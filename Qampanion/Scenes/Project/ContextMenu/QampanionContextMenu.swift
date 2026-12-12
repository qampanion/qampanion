//
//  QampanionContextMenu.swift
//  Qampanion
//
//  Created by Vladimir Pchelyakov on 09.12.2026.
//

import Sparkle
import SwiftUI

struct QampanionContextMenu: Commands {
    // MARK: SwiftUI Properties

    @Environment(\.openWindow)
    private var openWindow

    @Environment(\.openURL)
    private var openURL

    @FocusedValue(\.isProjectProcessing)
    private var isProjectProcessing: Bool?

    @FocusedValue(\.isProjectWindowActive)
    private var isProjectWindowActive: Bool?

    @FocusedValue(\.closeProjectWindow)
    private var closeProjectWindow: (() -> Void)?

    // MARK: Computed Properties

    var body: some Commands {
        CommandGroup(replacing: .appSettings) {
            Button {
                ActionNotificationType.push(with: .openSettingsRequested)
            } label: {
                Label("Menu.Settings.Title", systemImage: SFSymbol.menuSettings.name)
            }
            .keyboardShortcut(",", modifiers: .command)
            .disabled(isProjectWindowActive != true)

            Divider()

            Button {
                DependencyManager.shared.resolve(SPUStandardUpdaterController.self)?.checkForUpdates(nil)
            } label: {
                Label("Menu.Help.CheckForUpdates", systemImage: SFSymbol.menuCheckUpdates.name)
            }
            .keyboardShortcut("u", modifiers: .command)
            .disabled(DependencyManager.shared.resolve(SPUStandardUpdaterController.self) == nil)
        }

        CommandGroup(replacing: .newItem) {
            Button {
                openWindow(id: WindowType.welcome.rawValue)
            } label: {
                Label("Menu.File.OpenProject", systemImage: SFSymbol.menuOpenProject.name)
            }
            .keyboardShortcut("o", modifiers: .command)

            Button {
                closeProjectWindow?()
            } label: {
                Label("Menu.File.CloseProject", systemImage: SFSymbol.menuCloseProject.name)
            }
            .keyboardShortcut("w", modifiers: .command)
            .disabled(isProjectWindowActive != true)
        }

        CommandGroup(replacing: .sidebar) {
            Button {
                ActionNotificationType.push(with: .toggleConsoleRequested)
            } label: {
                Label("Menu.View.ToggleConsole", systemImage: SFSymbol.menuToggleConsole.name)
            }
            .keyboardShortcut("y", modifiers: .command)
            .disabled(isProjectWindowActive != true)

            Divider()
        }

        CommandMenu("Menu.Project.Title") {
            Button {
                ActionNotificationType.push(with: .runProjectRequested)
            } label: {
                Label("Menu.Project.Run", systemImage: SFSymbol.launch.name)
            }
            .keyboardShortcut("r", modifiers: .command)
            .disabled(isProjectWindowActive != true || isProjectProcessing == true)

            Button {
                ActionNotificationType.push(with: .stopProjectRequested)
            } label: {
                Label("Menu.Project.Stop", systemImage: SFSymbol.stop.name)
            }
            .keyboardShortcut(".", modifiers: .command)
            .disabled(isProjectWindowActive != true || isProjectProcessing != true)
        }

        CommandGroup(replacing: .help) {
            Button("Menu.Help.Documentation") {
                if let url = URL(string: "https://qampanion.com/docs") {
                    openURL(url)
                }
            }
        }
    }
}
