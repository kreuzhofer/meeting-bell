import AVFoundation
import CoreAudio

final class AlertPlayer: NSObject, AVAudioPlayerDelegate {
    static let sounds = [
        "Basso", "Blow", "Bottle", "Frog", "Funk", "Glass", "Hero",
        "Morse", "Ping", "Pop", "Purr", "Sosumi", "Submarine", "Tink"
    ]

    private struct OutputState {
        let device: AudioDeviceID
        let volume: Float32?
        let muted: UInt32?
    }

    private var player: AVAudioPlayer?
    private var savedOutput: OutputState?

    var currentOutputSupportsOverride: Bool {
        guard let state = Self.outputState() else { return false }
        return state.volume != nil && state.muted != nil
    }

    func play(sound name: String, volume: Double, overrideOutput: Bool) {
        stop()
        guard Self.sounds.contains(name),
              let next = try? AVAudioPlayer(contentsOf: URL(fileURLWithPath: "/System/Library/Sounds/\(name).aiff")) else { return }
        let level = Float32(min(max(volume, 0), 1))
        next.delegate = self
        next.volume = overrideOutput ? 1 : level
        next.prepareToPlay()

        if overrideOutput, let state = Self.outputState(), state.volume != nil, state.muted != nil {
            savedOutput = state
            let volumeApplied = Self.write(state.device, Self.volumeAddress, level)
            let muteApplied = volumeApplied && Self.write(state.device, Self.muteAddress, UInt32(0))
            if !volumeApplied || !muteApplied {
                stop()
                next.volume = level
            }
        }
        player = next
        if !next.play() { stop() }
    }

    func stop() {
        player?.stop()
        player = nil
        guard let savedOutput else { return }
        if let volume = savedOutput.volume { Self.write(savedOutput.device, Self.volumeAddress, volume) }
        if let muted = savedOutput.muted { Self.write(savedOutput.device, Self.muteAddress, muted) }
        self.savedOutput = nil
    }

    func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) { stop() }
    func audioPlayerDecodeErrorDidOccur(_ player: AVAudioPlayer, error: (any Error)?) { stop() }

    private static var volumeAddress: AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(mSelector: kAudioDevicePropertyVolumeScalar,
            mScope: kAudioObjectPropertyScopeOutput, mElement: kAudioObjectPropertyElementMain)
    }
    private static var muteAddress: AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(mSelector: kAudioDevicePropertyMute,
            mScope: kAudioObjectPropertyScopeOutput, mElement: kAudioObjectPropertyElementMain)
    }

    private static func outputState() -> OutputState? {
        var device = AudioDeviceID(0)
        let defaultOutput = AudioObjectPropertyAddress(mSelector: kAudioHardwarePropertyDefaultOutputDevice,
            mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain)
        guard read(AudioObjectID(kAudioObjectSystemObject), defaultOutput, &device), device != 0 else { return nil }
        var volume = Float32(0)
        var muted = UInt32(0)
        let volumeAvailable = isSettable(device, volumeAddress) && read(device, volumeAddress, &volume)
        let muteAvailable = isSettable(device, muteAddress) && read(device, muteAddress, &muted)
        return OutputState(device: device, volume: volumeAvailable ? volume : nil, muted: muteAvailable ? muted : nil)
    }

    private static func isSettable(_ device: AudioObjectID, _ address: AudioObjectPropertyAddress) -> Bool {
        var address = address
        var settable = DarwinBoolean(false)
        return AudioObjectIsPropertySettable(device, &address, &settable) == noErr && settable.boolValue
    }

    private static func read<T>(_ device: AudioObjectID, _ address: AudioObjectPropertyAddress, _ value: inout T) -> Bool {
        var address = address
        var size = UInt32(MemoryLayout<T>.size)
        return withUnsafeMutablePointer(to: &value) {
            AudioObjectGetPropertyData(device, &address, 0, nil, &size, $0) == noErr
        }
    }

    @discardableResult
    private static func write<T>(_ device: AudioObjectID, _ address: AudioObjectPropertyAddress, _ value: T) -> Bool {
        var address = address
        var value = value
        return withUnsafeMutablePointer(to: &value) {
            AudioObjectSetPropertyData(device, &address, 0, nil, UInt32(MemoryLayout<T>.size), $0) == noErr
        }
    }
}
