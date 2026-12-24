//
//  MarkdownViewerExtension.swift
//  Code
//
//  Created by Ken Chung on 23/11/2022.
//

import MarkdownView
import SwiftUI

// TODO: Localization

enum MarkdownLocalImages {
    private static let MAXIMUM_TOTAL_SIZE = 20_000_000
    // The types markdown-it accepts as data URL
    private static let MIME_TYPES = [
        "png": "image/png", "jpg": "image/jpeg", "jpeg": "image/jpeg", "gif": "image/gif",
        "webp": "image/webp",
    ]
    // ![alt](path) or ![alt](<path> "title"). Code comes first, so images in there are left alone.
    private static let IMAGE_PATTERN = try! NSRegularExpression(
        pattern:
            #"```[\s\S]*?(?:```|\z)|`[^`\n]+`|!\[[^\]]*\]\(\s*(<[^>\n]+>|[^\s)]+)(?:\s+["'][^)]*)?\s*\)"#
    )

    /// The preview can't read files from the workspace, so local images are embedded in the document.
    static func embed(in markdown: String, relativeTo fileURL: URL) -> String {
        guard fileURL.isFileURL else { return markdown }

        let matches = IMAGE_PATTERN.matches(
            in: markdown, range: NSRange(markdown.startIndex..., in: markdown))
        var result = markdown
        var remainingSize = MAXIMUM_TOTAL_SIZE
        // Back to front, so the remaining ranges stay valid
        for match in matches.reversed() {
            guard let range = Range(match.range(at: 1), in: markdown),
                let dataURL = dataURL(
                    for: markdown[range].trimmingCharacters(in: CharacterSet(charactersIn: "<>")),
                    relativeTo: fileURL, remainingSize: &remainingSize),
                let resultRange = Range(match.range(at: 1), in: result)
            else { continue }
            result.replaceSubrange(resultRange, with: dataURL)
        }
        return result
    }

    private static func dataURL(
        for path: String, relativeTo fileURL: URL, remainingSize: inout Int
    ) -> String? {
        guard !path.contains("://"), !path.hasPrefix("data:"), !path.hasPrefix("/") else {
            return nil
        }
        let imageURL = fileURL.deletingLastPathComponent()
            .appendingPathComponent(path.removingPercentEncoding ?? path)
        guard let mimeType = MIME_TYPES[imageURL.pathExtension.lowercased()],
            let size = try? imageURL.resourceValues(forKeys: [.fileSizeKey]).fileSize,
            size <= remainingSize,
            let data = try? Data(contentsOf: imageURL)
        else { return nil }
        remainingSize -= size
        return "data:\(mimeType);base64,\(data.base64EncodedString())"
    }
}

private struct MarkdownPreview: UIViewRepresentable {

    weak var view: MarkdownView?

    func updateUIView(_ uiView: MarkdownView, context: Context) {
        uiView.changeBackgroundColor(color: UIColor(id: "editor.background"))
    }

    func makeUIView(context: Context) -> MarkdownView {
        return view ?? MarkdownView()
    }
}

class MarkdownEditorInstance: EditorInstanceWithURL {

    let mdView = MarkdownView()

    func load(content: String) {
        mdView.load(
            markdown: MarkdownLocalImages.embed(in: content, relativeTo: url),
            backgroundColor: UIColor(id: "editor.background"))
    }

    init(url: URL, content: String, title: String) {
        super.init(view: AnyView(MarkdownPreview(view: mdView).id(UUID())), title: title, url: url)
        load(content: content)
    }
}

class MarkdownViewerExtension: CodeAppExtension {

    override func onInitialize(app: MainApp, contribution: CodeAppExtension.Contribution) {
        let item = ToolbarItem(
            extenionID: "MARKDOWN",
            icon: "newspaper",
            onClick: {
                guard let content = app.activeTextEditor?.content,
                    let url = app.activeTextEditor?.url
                else {
                    return
                }
                let instance = MarkdownEditorInstance(
                    url: url,
                    content: content, title: "Preview: " + url.lastPathComponent)
                instance.fileWatch?.folderDidChange = { _ in
                    Task {
                        let contentData = try await app.workSpaceStorage.contents(at: url)
                        if let content = String(data: contentData, encoding: .utf8) {
                            await MainActor.run {
                                instance.load(content: content)
                            }
                        }
                    }
                }
                instance.fileWatch?.startMonitoring()

                DispatchQueue.main.async {
                    app.appendAndFocusNewEditor(editor: instance, alwaysInNewTab: true)
                }
            },
            shouldDisplay: { app in
                ["md", "markdown"].contains(app.activeTextEditor?.languageIdentifier.lowercased())
            }
        )
        contribution.toolBar.registerItem(item: item)
    }

}
