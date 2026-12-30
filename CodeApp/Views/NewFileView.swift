//
//  NewFileView.swift
//  Code App
//
//  Created by Ken Chung on 5/12/2020.
//

import SwiftUI

struct NewFileView: View {

    @EnvironmentObject var App: MainApp

    @State var targetUrl: String
    @State private var name = ""
    @State private var directoryPickerIsPresented: Bool = false
    @FocusState private var filenameFieldIsFocused: Bool

    @Environment(\.presentationMode) var presentationMode

    var isTargetLocalUrl: Bool {
        targetUrl.hasPrefix("file://")
    }

    func checkNameValidity() -> Bool {
        if name.contains(":") || name.contains("/") {
            return false
        } else {
            return true
        }
    }

    /// Prefer the name the user typed over the one of the template, completing the extension if needed
    static func templateFileName(typedName: String, defaultName: String) -> String {
        guard !typedName.isEmpty else { return defaultName }
        guard (typedName as NSString).pathExtension.isEmpty else { return typedName }
        return "\(typedName).\((defaultName as NSString).pathExtension)"
    }

    func createNewFile(lang: Int, useTemplate: Bool = true) async throws {
        var content = ""
        var fileName = name

        if useTemplate && !checkNameValidity() {
            filenameFieldIsFocused = true
            return
        }

        if !useTemplate && (!checkNameValidity() || name.isEmpty) {
            filenameFieldIsFocused = true
            return
        }

        switch lang {
        case 0:
            fileName = "default.py"
            content = """
                # Created on \(UIDevice.current.name).

                print ('Hello World!')

                """
        case 1:
            fileName = "default.js"
            content = """
                // Created on \(UIDevice.current.name).

                console.log("Hello, World!")
                """
        case 3:
            fileName = "default.cpp"
            content = """
                // Created on \(UIDevice.current.name).

                #include <iostream>
                using namespace std;

                int main() {
                    cout << "Hello World!";
                    return 0;
                }
                """
        case 2:
            fileName = "default.c"
            content = """
                // Created on \(UIDevice.current.name).

                #include <stdio.h>

                int main() {
                   setbuf(stdout, NULL);
                   printf("Hello, World!");
                   return 0;
                }
                """
        case 4:
            fileName = "default.php"
            content = """
                // Created on \(UIDevice.current.name).

                <?php
                echo "Hello world!\n"
                ?>
                """
        case 62:
            fileName = "Main.java"
            content = """
                // Created on \(UIDevice.current.name).

                class Main {
                    public static void main(String[] args) {
                        System.out.println("Hello, World!");
                    }
                }
                """
        case 83:
            fileName = "default.swift"
            content = """
                // Created on \(UIDevice.current.name).

                import Swift
                print("Hello, World!")
                """
        case 100:
            name = "default.fsx"
            content = """
                // Created on \(UIDevice.current.name).

                printfn "Hello, World!"
                """
        case -2:
            fileName = "index.html"
            content = """
                <!doctype html>
                <html>
                  <head>
                    <title>Title</title>
                    <meta charset="utf-8">
                  </head>
                  <body>
                    <h1>Hello, World</h1>
                  </body>
                </html>
                """
        case -3:
            fileName = "style.css"
            content = """
                /* Applies to the entire body of the HTML document (except where overridden by more specific
                selectors). */
                body {
                  margin: 25px;
                  background-color: rgb(240,240,240);
                  font-family: arial, sans-serif;
                  font-size: 14px;
                }

                /* Applies to all <h1>...</h1> elements. */
                h1 {
                  font-size: 35px;
                  font-weight: normal;
                  margin-top: 5px;
                }

                /* Applies to all elements with <... class="someclass"> specified. */
                .someclass { color: red; }

                /* Applies to the element with <... id="someid"> specified. */
                #someid { color: green; }
                """
        default:
            break
        }

        if useTemplate {
            fileName = NewFileView.templateFileName(typedName: name, defaultName: fileName)
            if lang == 62 {
                // The class has to be named after the file
                let className = (fileName as NSString).deletingPathExtension
                if className.range(of: "^[A-Za-z_][A-Za-z0-9_]*$", options: .regularExpression)
                    != nil
                {
                    content = content.replacingOccurrences(
                        of: "class Main ", with: "class \(className) ")
                }
            }
        }

        do {
            guard let targetURL = URL(string: targetUrl)?.appendingPathComponent(fileName) else {
                throw WorkSpaceStorage.FSError.UnableToFindASuitableName
            }
            let destinationURL = try await App.workSpaceStorage.urlWithSuffixIfExistingFileExist(
                url: targetURL)

            try await App.workSpaceStorage.write(
                at: destinationURL, content: content.data(using: .utf8)!, atomically: true,
                overwrite: true
            )
            try await App.openFile(url: destinationURL)
            self.presentationMode.wrappedValue.dismiss()
        } catch {
            App.notificationManager.showErrorMessage(error.localizedDescription)
        }
    }

    struct LanguageTemplateMapping {
        let code: Int
        let name: String
    }

    let languageMapping: [LanguageTemplateMapping] = [
        .init(code: 0, name: "Python"),
        .init(code: 1, name: "JavaScript"),
        .init(code: 2, name: "C"),
        .init(code: 3, name: "C++"),
        .init(code: 4, name: "PHP"),
        .init(code: 62, name: "Java"),
        .init(code: 83, name: "Swift"),
        .init(code: 100, name: "F#"),
        .init(code: -2, name: "HTML"),
        .init(code: -3, name: "CSS"),
    ]

    var body: some View {
        VStack(alignment: .leading) {
            NavigationView {
                Form {
                    Section(header: Text(NSLocalizedString("Templates", comment: ""))) {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack {
                                ForEach(languageMapping, id: \.code) { language in
                                    Text(language.name)
                                        .onTapGesture {
                                            Task {
                                                try await createNewFile(lang: language.code)
                                            }
                                        }
                                        .padding()
                                        .background(Color.init("B3_A"))
                                        .cornerRadius(10)
                                }
                            }
                        }
                    }

                    Section(header: Text(NSLocalizedString("Custom", comment: ""))) {
                        HStack {
                            FileIcon(url: name, iconSize: 14)
                                .frame(width: 16)
                                .fixedSize()
                            TextField(
                                "example.py", text: $name,
                                onCommit: {
                                    Task {
                                        try await createNewFile(lang: -1, useTemplate: false)
                                    }
                                }
                            )
                            .autocapitalization(.none)
                            .disableAutocorrection(true)
                            .focused($filenameFieldIsFocused)

                            Spacer()
                            Button(action: {
                                Task {
                                    try await createNewFile(lang: -1, useTemplate: false)
                                }
                            }) {
                                Text(NSLocalizedString("Add File", comment: ""))
                            }

                        }

                    }

                    if !checkNameValidity() && name != "" {
                        Text("File name '\(name)' contains invalid character.")
                    }

                    Section(header: Text("Where")) {
                        Button(
                            "\(targetUrl.last == "/" ? targetUrl.dropLast().components(separatedBy: "/").last!.removingPercentEncoding! : targetUrl.components(separatedBy: "/").last!.removingPercentEncoding!)"
                        ) {
                            if isTargetLocalUrl {
                                directoryPickerIsPresented.toggle()
                            }
                        }
                        .sheet(isPresented: $directoryPickerIsPresented) {
                            DirectoryPickerView(
                                type: .directory,
                                onOpen: { url in
                                    targetUrl = url.absoluteString
                                })
                        }
                    }

                }.navigationBarTitle(NSLocalizedString("New File", comment: ""))
            }
            Spacer()
        }.onAppear {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
                filenameFieldIsFocused = true
            }
        }

    }
}
