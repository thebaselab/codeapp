//
//  LocalExecutionExtension.swift
//  Code
//
//  Created by Ken Chung on 19/11/2022.
//

import Foundation

private let EXTENSION_ID = "LOCAL_EXECUTION"

private let LOCAL_EXECUTION_COMMANDS = [
    "py": ["python3 -u {url}"],
    "js": ["node {url}"],
    "c": ["clang {url}", "wasm a.out"],
    "cpp": ["clang++ {url}", "wasm a.out"],
    "php": ["php {url}"],
    "java": [
        "javac {url}",
        "java -classpath \"{url_parent}\" \"{last_path_component_without_extension}\"",
    ],
]

// Build products, relative to the directory the compiler writes them to
private let COMPILED_OUTPUTS = ["c": "a.out", "cpp": "a.out"]

class LocalExecutionExtension: CodeAppExtension {
    override func onInitialize(app: MainApp, contribution: CodeAppExtension.Contribution) {
        let toolbarItem = ToolbarItem(
            extenionID: EXTENSION_ID,
            icon: "play",
            onClick: {
                Task {
                    await self.runCodeLocally(app: app)
                }
            },
            shortCut: .init("r", modifiers: [.command]),
            panelToFocusOnTap: "TERMINAL",
            shouldDisplay: { app in
                guard let activeTextEditor = app.activeTextEditor else { return false }
                return activeTextEditor.url.isFileURL
                    && LOCAL_EXECUTION_COMMANDS[activeTextEditor.languageIdentifier] != nil
            }
        )
        contribution.toolBar.registerItem(item: toolbarItem)
    }

    @MainActor
    private func runCodeLocally(app: MainApp) async {

        guard let activeTerminal = app.terminalManager.activeTerminal else {
            app.notificationManager.showErrorMessage("Cannot run: no active terminal.")
            return
        }

        guard let executor = activeTerminal.executor else {
            app.notificationManager.showErrorMessage(
                "Cannot run: terminal '\(activeTerminal.name)' has no executor.")
            return
        }

        guard !executor.isBusy else {
            app.notificationManager.showWarningMessage(
                "Cannot run: terminal '\(activeTerminal.name)' executor is \(executor.state.displayName) (expected idle)."
            )
            return
        }

        guard let activeTextEditor = app.activeTextEditor else {
            return
        }

        guard let commands = LOCAL_EXECUTION_COMMANDS[activeTextEditor.languageIdentifier] else {
            return
        }

        await app.saveCurrentFile()

        // Another tap may have started a run while the file was being saved
        guard !executor.isBusy else { return }

        // Otherwise the previous build runs again when the compiler reports an error
        if let output = COMPILED_OUTPUTS[activeTextEditor.languageIdentifier] {
            try? FileManager.default.removeItem(
                at: executor.currentWorkingDirectory.appendingPathComponent(output))
        }

        let sanitizedUrl = activeTextEditor.url.path.replacingOccurrences(of: " ", with: #"\ "#)
        let urlParent = activeTextEditor.url.deletingLastPathComponent().path
        let lastPathComponentWithoutExtension = activeTextEditor.url.deletingPathExtension()
            .lastPathComponent
            .replacingOccurrences(of: " ", with: #"\ "#)
        let parsedCommands = commands.map {
            $0
                .replacingOccurrences(of: "{url}", with: sanitizedUrl)
                .replacingOccurrences(of: "{url_parent}", with: urlParent)
                .replacingOccurrences(
                    of: "{last_path_component_without_extension}",
                    with: lastPathComponentWithoutExtension)
        }

        if app.terminalOptions.value.shouldShowCompilerPath {
            activeTerminal.executeScript(
                "localEcho.println(`\(parsedCommands.joined(separator: " && "))`);readLine('');")
        } else {
            let commandName =
                parsedCommands.first?.components(separatedBy: " ").first
                ?? activeTextEditor.languageIdentifier
            activeTerminal.executeScript("localEcho.println(`\(commandName)`);readLine('');")
        }
        executor.evaluateCommands(parsedCommands)
    }
}
