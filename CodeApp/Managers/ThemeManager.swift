//
//  ThemeManager.swift
//  Code
//
//  Created by Ken Chung on 6/12/2022.
//

import SwiftUI

enum ThemeImportError: String, LocalizedError {
    case invalidTheme = "errors.theme.invalid"
    case nameTaken = "errors.theme.name_taken"

    var errorDescription: String? {
        NSLocalizedString(self.rawValue, comment: "")
    }
}

class ThemeManager: ObservableObject {

    @AppStorage("editorLightTheme") var selectedLightTheme: String = "Light+"
    @AppStorage("editorDarkTheme") var selectedTheme: String = "Dark+"
    @AppStorage("preferredColorScheme") var preferredColorScheme: Int = 0

    var colorSchemePreference: ColorScheme? {
        preferredColorScheme == 1 ? .dark : preferredColorScheme == 2 ? .light : nil
    }

    @Published var themes: [Theme] = []
    @Published var currentTheme: Theme? = nil

    static var lightTheme: Theme? = nil
    static var darkTheme: Theme? = nil

    init() {
        loadThemes()
    }

    /// Converts a VS Code theme to the format of the built-in ones.
    /// Theme files may contain comments and trailing commas, and often leave out the name or type.
    static func normalizedTheme(from data: Data, fallbackName: String) throws -> [String: Any] {
        guard
            var theme = try? JSONSerialization.jsonObject(with: data, options: .json5Allowed)
                as? [String: Any],
            let allColors = theme["colors"] as? [String: Any],
            theme["tokenColors"] is [[String: Any]]
        else {
            throw ThemeImportError.invalidTheme
        }
        let colors = allColors.compactMapValues { $0 as? String }
        guard let background = colors["editor.background"] else {
            throw ThemeImportError.invalidTheme
        }
        if (theme["name"] as? String)?.isEmpty ?? true {
            theme["name"] = fallbackName
        }
        // Anything else is either missing or one of the high contrast types
        if !["dark", "light"].contains(theme["type"] as? String) {
            var (red, green, blue): (CGFloat, CGFloat, CGFloat) = (0, 0, 0)
            UIColor(Color(hexString: background)).getRed(
                &red, green: &green, blue: &blue, alpha: nil)
            let brightness = 0.299 * red + 0.587 * green + 0.114 * blue
            theme["type"] = brightness < 0.5 ? "dark" : "light"
        }
        // Parts of the window without a color of their own would keep the one of the default theme
        let fallbacks = ["activityBar.background", "statusBar.background", "sideBar.background"]
            .reduce(into: [String: String]()) { $0[$1] = background }
        theme["colors"] = fallbacks.merging(colors) { _, new in new }
        return theme
    }

    @discardableResult
    func importTheme(from url: URL) throws -> Theme {
        let isSecurityScoped = url.startAccessingSecurityScopedResource()
        defer {
            if isSecurityScoped { url.stopAccessingSecurityScopedResource() }
        }
        let dictionary = try ThemeManager.normalizedTheme(
            from: Data(contentsOf: url),
            fallbackName: url.deletingPathExtension().lastPathComponent)
        let name = dictionary["name"] as? String ?? ""
        let existing = themes.first { $0.name == name }
        guard existing?.isImported ?? true else {
            throw ThemeImportError.nameTaken
        }

        try FileManager.default.createDirectory(
            at: Resources.importedThemes, withIntermediateDirectories: true)
        let destination =
            existing?.url
            ?? Resources.importedThemes.appendingPathComponent("\(UUID().uuidString).json")
        try JSONSerialization.data(withJSONObject: dictionary).write(
            to: destination, options: .atomic)

        guard let theme = ThemeManager.readTheme(at: destination) else {
            throw ThemeImportError.invalidTheme
        }
        themes = themes.filter { $0.name != name } + [theme]
        return theme
    }

    func removeImportedTheme(_ theme: Theme) throws {
        guard theme.isImported else { return }
        try FileManager.default.removeItem(at: theme.url)
        themes.removeAll { $0.id == theme.id }

        let isSelected = theme.name == (theme.isDark ? selectedTheme : selectedLightTheme)
        let defaultName = theme.isDark ? "Dark+" : "Light+"
        if isSelected, let defaultTheme = themes.first(where: { $0.name == defaultName }) {
            setTheme(theme: defaultTheme)
        }
    }

    func setTheme(theme: Theme) {
        if theme.isDark {
            ThemeManager.darkTheme = theme
            selectedTheme = theme.name
        } else {
            ThemeManager.lightTheme = theme
            selectedLightTheme = theme.name
        }
        currentTheme = theme

        let notification = Notification(
            name: Notification.Name("theme.updated")
        )
        NotificationCenter.default.post(notification)
    }

    private static func readTheme(at url: URL) -> Theme? {
        guard let data = try? Data(contentsOf: url),
            let jsonArray = try? JSONSerialization.jsonObject(
                with: data, options: .allowFragments) as? [String: Any],
            let name = jsonArray["name"] as? String,
            let type = jsonArray["type"] as? String,
            let colorArray = jsonArray["colors"] as? [String: String]
        else {
            print("READ ERROR: \(url)")
            return nil
        }
        let previewColors = [
            "editor.background", "activityBar.background", "statusBar.background",
            "sideBar.background",
        ]
        let preview = previewColors.map { Color.init(hexString: colorArray[$0] ?? $0) }
        let result = (preview[0], preview[1], preview[2], preview[3])
        return Theme(name: name, url: url, isDark: type == "dark", preview: result)
    }

    private func loadThemes() {
        let builtInThemes = try! FileManager.default.contentsOfDirectory(
            at: Resources.themes, includingPropertiesForKeys: nil)
        // The directory only exists once a theme has been imported
        let importedThemes =
            (try? FileManager.default.contentsOfDirectory(
                at: Resources.importedThemes, includingPropertiesForKeys: nil)) ?? []

        themes = (builtInThemes + importedThemes).compactMap(ThemeManager.readTheme)

        for theme in themes {
            if theme.isDark && theme.name == selectedTheme {
                ThemeManager.darkTheme = theme
                currentTheme = theme
            }
            if !theme.isDark && theme.name == selectedLightTheme {
                ThemeManager.lightTheme = theme
                currentTheme = theme
            }
        }
    }
}
