import Foundation

extension String {
    /// Описания на сайте приходят с HTML-разметкой. Убираем теги и лишние пробелы,
    /// чтобы показывать аккуратный текст в SwiftUI.
    var cleanedHTML: String {
        var text = self
        let lineBreaks = ["<br>", "<br/>", "<br />", "</p>", "</div>", "<p>", "<div>"]
        for token in lineBreaks {
            text = text.replacingOccurrences(of: token, with: "\n", options: .caseInsensitive)
        }

        text = text.replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression)
        text = text.replacingOccurrences(of: "&nbsp;", with: " ")
        text = text.replacingOccurrences(of: "&quot;", with: "\"")
        text = text.replacingOccurrences(of: "&#39;", with: "'")
        text = text.replacingOccurrences(of: "&laquo;", with: "«")
        text = text.replacingOccurrences(of: "&raquo;", with: "»")
        text = text.replacingOccurrences(of: "&mdash;", with: "—")
        text = text.replacingOccurrences(of: "&ndash;", with: "–")
        text = text.replacingOccurrences(of: "&amp;", with: "&")

        text = text.replacingOccurrences(of: "[ \\t]+", with: " ", options: .regularExpression)
        text = text.replacingOccurrences(of: "\\n{3,}", with: "\n\n", options: .regularExpression)
        return text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var trimmed: String {
        trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var nilIfEmpty: String? {
        let value = trimmed
        return value.isEmpty ? nil : value
    }
}
