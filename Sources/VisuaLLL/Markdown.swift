import SwiftUI

/// Renders Markdown as inline text (line-by-line, never failing). Whitespace is
/// preserved so line breaks survive; the whole string is used verbatim as a
/// fallback when the markdown decoder rejects it.
func markdown(_ text: String) -> Text {
    let attributed: AttributedString = (try? AttributedString(
        markdown: text,
        options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)
    )) ?? AttributedString(text)
    return Text(attributed)
}
