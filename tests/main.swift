import Foundation
let zoom = "https://acme.zoom.us/j/123456789?pwd=A%2BB"
let teams = "https://teams.microsoft.com/l/meetup-join/19%3ameeting_abc%40thread.v2/0?context=%7B%22Tid%22%3A%22abc%22%7D"
let wrapper = "https://nam01.safelinks.protection.outlook.com/?url=" + zoom.addingPercentEncoding(withAllowedCharacters: .alphanumerics)!
let samples: [(String,String?)] = [
    ("Join Zoom: " + zoom, "Zoom"), (teams, "Teams"), ("https://teams.live.com/meet/123?p=abc","Teams"),
    ("https://meet.google.com/abc-defg-hij","Google Meet"), ("https://acme.webex.com/meet/sam","Webex"),
    ("https://acme.webex.com/acme/j.php?MTID=m123","Webex"), (wrapper,"Zoom"),
    ("https://acme.zoom.us/help",nil), ("https://zoom.us.example.org/j/123",nil),
    ("Office 3",nil)
]
for (input, service) in samples {
    let found = ConferenceLink.find(url: nil, location: nil, notes: input)
    precondition(found?.service == service, "failed: " + input)
}
precondition(ConferenceLink.find(url: nil, location: wrapper, notes: nil)?.url.absoluteString == zoom)
precondition(ConferenceLink.find(url: URL(string: zoom), location: teams, notes: nil)?.url.absoluteString == zoom)
print("12 link checks passed")
