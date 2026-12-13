import SwiftUI
import MarkdownUI
#if os(iOS)
import UIKit
#elseif os(macOS)
import AppKit
#endif

extension ChatLine.Kind {
    var rendersMarkdown: Bool {
        switch self {
        case .user, .assistant, .reasoning: return true
        case .tool, .status, .error, .system: return false
        }
    }
}

/// The source remains untouched so streaming, copying and quoting use the same text.
struct ChatMarkdownView: View {
    let text: String
    var compact = false
    var expandsHorizontally = true
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Markdown(text.isEmpty ? "…" : text)
            .markdownTheme(theme)
            // Message text can come from tool output or web pages. Loading an image would send a
            // request to a URL the model or a page chose, so images are never fetched.
            .markdownImageProvider(BlockedImageProvider())
            .markdownInlineImageProvider(BlockedInlineImageProvider())
            .environment(\.openURL, OpenURLAction { url in
                Self.isAllowedLinkScheme(url) ? .systemAction : .discarded
            })
            .textSelection(.enabled)
            .frame(maxWidth: expandsHorizontally ? .infinity : nil, alignment: .leading)
    }

    static func isAllowedLinkScheme(_ url: URL) -> Bool {
        guard let scheme = url.scheme?.lowercased() else { return false }
        return ["http", "https", "mailto"].contains(scheme)
    }

    private var theme: Theme {
        Theme.gitHub
            .text {
                FontSize(compact ? 13 : 16)
                ForegroundColor(scheme == .dark ? Clover.darkText : Clover.text)
                BackgroundColor(nil)
            }
            .link {
                ForegroundColor(scheme == .dark ? Clover.darkAccent : Clover.accent)
            }
            .code {
                FontFamilyVariant(.monospaced)
                FontSize(.em(0.9))
                BackgroundColor(scheme == .dark ? Clover.darkSurface : Clover.tool)
            }
            .codeBlock { configuration in
                VStack(alignment: .leading, spacing: 0) {
                    HStack {
                        Text(configuration.language ?? "代码")
                            .font(.caption.monospaced())
                        Spacer()
                        Button("复制代码") { copyCode(configuration.content) }
                            .font(.caption)
                            .buttonStyle(.plain)
                    }
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    Divider()
                    ScrollView(.horizontal) {
                        configuration.label
                            // Keep all lines visible while the viewport scrolls horizontally.
                            .fixedSize(horizontal: true, vertical: true)
                            .markdownTextStyle {
                                FontFamilyVariant(.monospaced)
                                FontSize(.em(0.9))
                                BackgroundColor(nil)
                            }
                            .padding(12)
                    }
                }
                .background(scheme == .dark ? Clover.darkSurface : Clover.tool)
                .clipShape(RoundedRectangle(cornerRadius: 8))
                .markdownMargin(top: 0, bottom: 12)
            }
            .table { configuration in
                ScrollView(.horizontal) {
                    configuration.label
                        .fixedSize(horizontal: true, vertical: true)
                        .markdownTableBorderStyle(.init(color: scheme == .dark ? Clover.darkLine : Clover.line))
                        .markdownTableBackgroundStyle(.alternatingRows(.clear, scheme == .dark ? Clover.darkSurface : Clover.tool))
                }
                .markdownMargin(top: 0, bottom: 12)
            }
    }

    @MainActor private func copyCode(_ content: String) {
        #if os(iOS)
        UIPasteboard.general.string = content
        #elseif os(macOS)
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(content, forType: .string)
        #endif
    }
}

private struct BlockedImageProvider: ImageProvider {
    func makeImage(url: URL?) -> some View {
        let label = url.map { "[图片未加载] \($0.absoluteString)" } ?? "[图片未加载]"
        return Text(verbatim: label)
            .font(.footnote)
            .foregroundStyle(.secondary)
            .lineLimit(2)
            .truncationMode(.middle)
    }
}

private struct BlockedInlineImageProvider: InlineImageProvider {
    func image(with url: URL, label: String) async throws -> Image {
        throw URLError(.unsupportedURL)
    }
}
