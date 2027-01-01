import Foundation

/// Reads the web without a browser, so research works whatever the browser allows.
enum Web {
    /// The page's title and text from `start`, clipped to one tool result.
    static func read(_ raw: String, from start: Int = 0) async throws -> String {
        let (html, url) = try await fetch(raw)
        let text = plain(html)
        guard text.count > max(0, start) else { throw OppyError("No readable text at \(url). Use open_url, then screenshot.") }
        let part = String(text.dropFirst(max(0, start)).prefix(K.Web.maxText)), end = max(0, start) + part.count
        let more = end < text.count ? "\n\n[\(text.count - end) more characters. Call again with start \(end).]" : ""
        return "\(title(html))\n\(url)\n\n\(part)\(more)"
    }

    static func search(_ query: String) async throws -> String {
        var parts = URLComponents(string: K.Web.searchURL)
        parts?.queryItems = [URLQueryItem(name: "q", value: query)]
        // URLComponents leaves "+" as is, and servers read it as a space.
        guard let url = parts?.string?.replacingOccurrences(of: "+", with: "%2B") else { throw OppyError("Bad search.") }
        let found = results(try await fetch(url).html)
        guard !found.isEmpty else {
            throw OppyError("The search gave no results. Try other words, or open_url with a Google search, then screenshot.")
        }
        return found.prefix(K.Web.maxResults).joined(separator: "\n\n")
    }

    private static func fetch(_ raw: String) async throws -> (html: String, url: String) {
        let full = raw.contains("://") ? raw : "https://" + raw
        guard let url = URL(string: full), ["http", "https"].contains(url.scheme?.lowercased() ?? "") else { throw OppyError("Invalid URL.") }
        var req = URLRequest(url: url, timeoutInterval: K.Web.timeout)
        req.setValue("Mozilla/5.0 (Macintosh) Oppy", forHTTPHeaderField: "User-Agent")
        let (data, resp) = try await URLSession.shared.data(for: req)
        let http = resp as? HTTPURLResponse, type = http?.mimeType ?? "text/html"
        guard (200..<300).contains(http?.statusCode ?? 0) else {
            throw OppyError("\(url.host ?? full) answered \(http?.statusCode ?? 0). Try another site, or open_url and screenshot.")
        }
        guard type.hasPrefix("text/") || type.contains("json") || type.contains("xml") else { throw OppyError("That link is a \(type) file, not a page.") }
        let encoding = http?.textEncodingName.map { CFStringConvertIANACharSetNameToEncoding($0 as CFString) }
            .flatMap { $0 == kCFStringEncodingInvalidId ? nil : String.Encoding(rawValue: CFStringConvertEncodingToNSStringEncoding($0)) }
        let html = encoding.flatMap { String(data: data, encoding: $0) } ?? String(decoding: data, as: UTF8.self)
        return (String(html.prefix(K.Web.maxHTML)), resp.url?.absoluteString ?? full)
    }

    // MARK: - HTML

    static func plain(_ html: String) -> String {
        var s = html
        for tag in ["head", "script", "style", "noscript", "svg", "template"] { s = s.swap("<\(tag)\\b[^>]*>[\\s\\S]*?</\(tag)>", " ") }
        s = s.swap("<!--[\\s\\S]*?-->", " ").swap("\\s+", " ")
        s = s.swap("</t[dh]>", " | ").swap("<(br|/?p|/?div|/?li|/?tr|/?h[1-6]|/?section|/?article|/?ul|/?table)\\b[^>]*>", "\n")
        s = entities(s.swap("<[^>]+>", " "))
        return s.swap("[ \\t\\u00a0]+", " ").swap(" ?\\n[ \\n]*", "\n").trimmed
    }

    static func results(_ html: String) -> [String] {
        html.components(separatedBy: "result__body").dropFirst().compactMap { block in
            guard let link = block.find("result__a\"[^>]*href=\"([^\"]+)\""), let name = block.find("result__a\"[^>]*>([\\s\\S]*?)</a>"),
                  let url = target(entities(link)) else { return nil }
            let about = block.find("result__snippet\"[^>]*>([\\s\\S]*?)</a>").map { plain($0) } ?? ""
            return "\(plain(name))\n\(url)\n\(about)"
        }
    }

    /// Results link through a redirect that carries the real address. Ads have none and are dropped.
    private static func target(_ link: String) -> String? {
        if link.contains("duckduckgo.com/y.js") { return nil }
        let full = link.hasPrefix("//") ? "https:" + link : link
        return URLComponents(string: full)?.queryItems?.first { $0.name == "uddg" }?.value ?? (full.hasPrefix("http") ? full : nil)
    }

    private static func title(_ html: String) -> String { html.find("<title[^>]*>([\\s\\S]*?)</title>").map { plain($0) } ?? "Untitled" }

    private static func entities(_ text: String) -> String {
        guard text.contains("&") else { return text }
        var s = text
        while let r = s.range(of: "&#(x[0-9a-fA-F]+|[0-9]+);", options: .regularExpression) {
            let code = s[r].dropFirst(2).dropLast()
            let value = code.hasPrefix("x") ? UInt32(code.dropFirst(), radix: 16) : UInt32(code)
            s.replaceSubrange(r, with: value.flatMap(Unicode.Scalar.init).map { String(Character($0)) } ?? " ")
        }
        for (name, char) in ["nbsp": " ", "lt": "<", "gt": ">", "quot": "\"", "apos": "'", "ndash": "–", "mdash": "—", "euro": "€"] {
            s = s.replacingOccurrences(of: "&\(name);", with: char)
        }
        return s.replacingOccurrences(of: "&amp;", with: "&")
    }
}

private extension String {
    func swap(_ pattern: String, _ with: String) -> String {
        replacingOccurrences(of: pattern, with: with, options: [.regularExpression, .caseInsensitive])
    }

    /// The first group of the first match.
    func find(_ pattern: String) -> String? {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: .caseInsensitive),
              let match = regex.firstMatch(in: self, range: NSRange(startIndex..., in: self)),
              let range = Range(match.range(at: 1), in: self) else { return nil }
        return String(self[range])
    }
}
