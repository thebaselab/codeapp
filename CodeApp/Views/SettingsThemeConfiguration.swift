//
//  SettingsThemeConfiguration.swift
//  Code
//
//  Created by Ken Chung on 19/3/2021.
//

import SwiftUI

struct SettingsThemeConfiguration: View {

    @EnvironmentObject var App: MainApp
    @EnvironmentObject var themeManager: ThemeManager
    @State private var showsFileImporter = false
    @State private var errorMessage: String? = nil

    private func onImport(result: Result<URL, Error>) {
        do {
            let theme = try themeManager.importTheme(from: result.get())
            themeManager.setTheme(theme: theme)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func onDelete(theme: Theme) {
        do {
            try themeManager.removeImportedTheme(theme)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    var themeSection: some View {
        List {
            Section("Dark Themes") {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 20) {

                        ForEach(
                            themeManager.themes
                                .filter { $0.name == "Dark+" }
                                + themeManager.themes
                                .filter { $0.isDark }
                                .filter { $0.name != "Dark+" }
                                .sorted { $0.name < $1.name },
                            id: \.id
                        ) { item in
                            ThemePreview(item: item, onDelete: onDelete)
                                .environmentObject(App)
                        }

                    }
                    .frame(height: 150)
                }
            }.listRowBackground(Color.clear)

            Section("Light Themes") {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 20) {
                        ForEach(
                            themeManager.themes
                                .filter { $0.name == "Light+" }
                                + themeManager.themes
                                .filter { !$0.isDark }
                                .filter { $0.name != "Light+" }
                                .sorted { $0.name < $1.name },
                            id: \.id
                        ) { item in
                            ThemePreview(item: item, onDelete: onDelete)
                                .environmentObject(App)
                        }
                    }
                    .frame(height: 150)
                }
            }.listRowBackground(Color.clear)

            Section(
                content: {
                    Button("settings.themes.import") {
                        showsFileImporter = true
                    }
                }, footer: { Text("settings.themes.import.notes") })
        }
        .navigationTitle("Themes")
        .fileImporter(
            isPresented: $showsFileImporter, allowedContentTypes: [.json, .text, .data],
            onCompletion: onImport
        )
        .alert(
            errorMessage ?? "",
            isPresented: Binding(
                get: { errorMessage != nil },
                set: { if !$0 { errorMessage = nil } })
        ) {}
    }

    var body: some View {
        themeSection.background(Color(id: "sideBar.background"))
    }
}

struct ThemePreview: View {

    @EnvironmentObject var App: MainApp
    @EnvironmentObject var themeManager: ThemeManager

    var item: Theme
    let onDelete: (Theme) -> Void

    @AppStorage("editorLightTheme") var selectedLightTheme: String = "Light+"
    @AppStorage("editorDarkTheme") var selectedTheme: String = "Dark+"

    var body: some View {
        VStack {
            VStack(spacing: 0) {
                HStack(spacing: 0) {
                    Rectangle()
                        .fill(item.preview.1)
                        .aspectRatio(1 / 11, contentMode: .fit)

                    Rectangle()
                        .fill(item.preview.3)
                        .aspectRatio(4 / 11, contentMode: .fit)

                    Rectangle()
                        .fill(item.preview.0)
                }
                Rectangle()
                    .fill(item.preview.2)
                    .aspectRatio(16 / 1, contentMode: .fit)
            }
            .if(
                (item.isDark && (item.name == selectedTheme))
                    || (!item.isDark && (item.name == selectedLightTheme))
            ) {
                $0.overlay(
                    RoundedRectangle(cornerRadius: 10)
                        .stroke(Color.blue, lineWidth: 6)
                )
            }
            .aspectRatio(4 / 3, contentMode: .fit)
            .cornerRadius(10)

            Text(item.name)
                .font(.system(size: 16, weight: .regular))
        }.onTapGesture {
            themeManager.setTheme(theme: item)
        }
        .if(item.isImported) {
            $0.contextMenu {
                Button(role: .destructive) {
                    onDelete(item)
                } label: {
                    Label("common.delete", systemImage: "trash")
                }
            }
        }
    }
}
