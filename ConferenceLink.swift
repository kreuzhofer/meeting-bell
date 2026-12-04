import Foundation

struct ConferenceLink: Equatable {
    let service: String
    let url: URL

    private static let detector = try! NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue)

    static func find(url: URL?, location: String?, notes: String?) -> ConferenceLink? {
        if let url, let link = recognize(url) { return link }
        for field in [location, notes].compactMap({ $0 }) {
            let text = field.replacingOccurrences(of: "&amp;", with: "&", options: .caseInsensitive)
            for match in detector.matches(in: text, range: NSRange(text.startIndex..., in: text)) {
                if let url = match.url, let link = recognize(url) { return link }
            }
        }
        return nil
    }

    private static func recognize(_ candidate: URL) -> ConferenceLink? {
        var url = candidate
        if let host = url.host?.lowercased(), host.hasSuffix(".safelinks.protection.outlook.com"),
           let target = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.first(where: { $0.name == "url" })?.value,
           let unwrapped = URL(string: target) { url = unwrapped }

        guard url.scheme?.lowercased() == "https", url.user == nil, url.password == nil,
              let host = url.host?.lowercased() else { return nil }
        let path = url.path
        let service: String
        if ["zoom.us", "zoomgov.com", "zoom.com"].contains(where: { host == $0 || host.hasSuffix("." + $0) }),
           path.range(of: #"^/(j/[0-9]+|my/[^/]+|s/[0-9]+|wc/(join/[0-9]+|[0-9]+/join))/?$"#, options: .regularExpression) != nil {
            service = "Zoom"
        } else if ["teams.microsoft.com", "teams.cloud.microsoft", "teams.live.com"].contains(host),
                  ["/l/meetup-join/", "/meet/"].contains(where: { path.hasPrefix($0) && path.count > $0.count }) {
            service = "Teams"
        } else if host == "meet.google.com",
                  path.range(of: #"^/([a-z]{3}-[a-z]{4}-[a-z]{3}|lookup/[^/]+)/?$"#, options: .regularExpression) != nil {
            service = "Google Meet"
        } else if host.hasSuffix(".webex.com"),
                  (["/meet/", "/join/"].contains(where: { path.lowercased().contains($0) }) ||
                   URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.contains(where: { $0.name.uppercased() == "MTID" && !($0.value ?? "").isEmpty }) == true) {
            service = "Webex"
        } else { return nil }
        return ConferenceLink(service: service, url: url)
    }
}
