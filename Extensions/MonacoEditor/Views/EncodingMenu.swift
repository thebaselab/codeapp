//
//  EncodingMenu.swift
//  Code
//
//  Created by Ken Chung on 1/12/2022.
//

import SwiftUI

struct EncodingMenu: View {

    @EnvironmentObject var App: MainApp

    private let encodingOptions = AVAILABLE_ENCODING.map { encoding in
        MenuButtonView.Option(
            value: encoding, title: encoding.name, iconSystemName: "textformat")
    }

    var body: some View {
        Group {
            if let editor = (App.activeEditor as? TextEditorInstance) {
                MenuButtonView(
                    options: [],
                    onSelect: { _ in },
                    title: (AVAILABLE_ENCODING.first {
                        $0.encoding == editor.encoding
                    })?.name ?? editor.encoding.description,
                    iconName: nil,
                    menuTitle: nil,
                    submenus: [
                        .init(
                            title: "file.reopen_with_encoding", options: encodingOptions,
                            onSelect: {
                                App.reloadCurrentFileWithEncoding(encoding: $0.encoding)
                            }),
                        .init(
                            title: "file.save_with_encoding", options: encodingOptions,
                            onSelect: {
                                App.saveCurrentFileWithEncoding(encoding: $0.encoding)
                            }),
                    ]
                )
            } else {
                EmptyView()
            }
        }.fixedSize()
    }
}
