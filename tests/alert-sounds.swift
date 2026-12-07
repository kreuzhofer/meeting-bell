import Foundation

@main
struct AlertSoundTests {
    static func main() {
        precondition(AlertPlayer.sounds.count == 14)
        precondition(Set(AlertPlayer.sounds).count == AlertPlayer.sounds.count)
        for name in AlertPlayer.sounds {
            precondition(FileManager.default.fileExists(atPath: "/System/Library/Sounds/\(name).aiff"), "Missing alert sound: \(name)")
        }
        let player = AlertPlayer()
        _ = player.currentOutputSupportsOverride
        print("16 alert sound checks passed")
    }
}
