import AppKit
import EventKit
import ServiceManagement
import SwiftUI

struct Meeting: Equatable {
    let key: String
    let title: String
    let start: Date
    let end: Date
    let conference: ConferenceLink?
}

struct AlertView: View {
    let meeting: Meeting
    let preview: Bool
    let join: () -> Bool
    let dismiss: () -> Void
    @State private var joinFailed = false
    var body: some View {
        ZStack {
            Color(red: 0.045, green: 0.12, blue: 0.18)
            VStack(spacing: 24) {
                Image(systemName: "bell.badge.fill").font(.system(size: 56))
                    .foregroundStyle(.mint)
                Text(preview ? "Preview" : "Upcoming meeting").font(.title2)
                Text(meeting.title).font(.system(size: 60, weight: .bold))
                    .multilineTextAlignment(.center).lineLimit(4).minimumScaleFactor(0.45)
                Text(meeting.start.formatted(date: .omitted, time: .shortened))
                    .font(.system(size: 40, weight: .medium))
                HStack(spacing: 16) {
                    if let service = meeting.conference?.service ?? (preview ? "Zoom" : nil) {
                        Button("Join " + service) { joinFailed = !join() }
                            .buttonStyle(.borderedProminent).tint(.teal)
                    }
                    Button("Dismiss", action: dismiss).buttonStyle(.bordered)
                }.controlSize(.large)
                if joinFailed { Text("Couldn’t open the meeting link. Try again or open the calendar invitation.") }
            }.foregroundStyle(.white).padding(48)
        }.ignoresSafeArea()
    }
}

final class AlertWindow: NSWindow {
    override var canBecomeKey: Bool { true }
}

final class Bell: NSObject, NSApplicationDelegate, NSMenuDelegate {
    let store = EKEventStore()
    let menu = NSMenu()
    var item: NSStatusItem!
    var timer: Timer?
    var windows: [NSWindow] = []
    var current: Meeting?
    var previewing = false
    var meetings: [Meeting] = []
    var nextRead = Date.distantPast
    let defaults = UserDefaults.standard
    let launchService = SMAppService.mainApp
    let alertPlayer = AlertPlayer()
    var launchAtLoginError: String?
    var volumeValueLabel: NSTextField?
    var soundButtons: [NSButton] = []
    var shown = UserDefaults.standard.dictionary(forKey: "shown") as? [String: Double] ?? [:]
    var permitted: Bool { EKEventStore.authorizationStatus(for: .event) == .fullAccess }
    var lead: Int { defaults.integer(forKey: "lead") }
    var launchAtLogin: Bool { defaults.bool(forKey: "launchAtLogin") }
    var playSound: Bool { defaults.bool(forKey: "playSound") }
    var alertSound: String {
        let value = defaults.string(forKey: "alertSound") ?? "Glass"
        return AlertPlayer.sounds.contains(value) ? value : "Glass"
    }
    var alertVolume: Double { defaults.double(forKey: "alertVolume") }
    var unmuteForAlerts: Bool { defaults.bool(forKey: "unmuteForAlerts") }

    func applicationDidFinishLaunching(_ notification: Notification) {
        defaults.register(defaults: ["lead": 2, "launchAtLogin": true, "playSound": true,
            "alertSound": "Glass", "alertVolume": 0.8, "unmuteForAlerts": false])
        applyLaunchAtLogin()
        item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.button?.image = NSImage(systemSymbolName: "bell.fill", accessibilityDescription: "Meeting Bell")
        item.button?.toolTip = "Meeting Bell"
        item.menu = menu
        menu.delegate = self
        NotificationCenter.default.addObserver(self, selector: #selector(refresh), name: .EKEventStoreChanged, object: store)
        NotificationCenter.default.addObserver(self, selector: #selector(redraw), name: NSApplication.didChangeScreenParametersNotification, object: nil)
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(refresh), name: NSWorkspace.didWakeNotification, object: nil)
        let clock = Timer(timeInterval: 2, repeats: true) { [weak self] _ in self?.tick() }
        RunLoop.main.add(clock, forMode: .common)
        timer = clock
        if EKEventStore.authorizationStatus(for: .event) == .notDetermined {
            store.requestFullAccessToEvents { _, _ in DispatchQueue.main.async { self.refresh() } }
        }
        tick()
    }

    func applicationWillTerminate(_ notification: Notification) { alertPlayer.stop() }

    @objc func refresh() {
        if !Thread.isMainThread { DispatchQueue.main.async { self.refresh() }; return }
        nextRead = .distantPast
        tick()
    }

    func tick() {
        let now = Date()
        guard permitted else {
            meetings = []
            if current != nil && !previewing { clear() }
            return
        }
        if now >= nextRead {
            let query = store.predicateForEvents(withStart: now.addingTimeInterval(-300),
                end: now.addingTimeInterval(86400), calendars: nil)
            meetings = store.events(matching: query).compactMap { event in
                guard !event.isAllDay, event.status != .canceled,
                      event.attendees?.contains(where: { $0.isCurrentUser && $0.participantStatus == .declined }) != true,
                      let id = event.eventIdentifier, let start = event.startDate, let end = event.endDate else { return nil }
                return Meeting(key: "\(id)/\(start.timeIntervalSince1970)", title: event.title ?? "Calendar event", start: start, end: end,
                    conference: ConferenceLink.find(url: event.url, location: event.location, notes: event.notes))
            }.sorted { $0.start < $1.start }
            nextRead = now.addingTimeInterval(30)
            shown = shown.filter { $0.value > now.addingTimeInterval(-86400).timeIntervalSince1970 }
            if let active = current, !previewing {
                let latest = meetings.first { $0.key == active.key }
                if latest != active {
                    if let latest { current = latest; redraw() } else { clear() }
                }
            }
        }
        if let active = current, !previewing, active.end <= now { clear() }
        guard current == nil, !NSScreen.screens.isEmpty else { return }
        if let event = meetings.first(where: {
            let until = $0.start.timeIntervalSince(now)
            return until <= Double(lead * 60) && until >= -300 && $0.end > now && shown[$0.key] == nil
        }) {
            current = event
            redraw()
            if playSound { playAlertSound() }
        }
    }

    @objc func redraw() {
        guard let meeting = current else { return }
        windows.forEach { $0.orderOut(nil) }
        windows = NSScreen.screens.map { screen in
            let window = AlertWindow(contentRect: screen.frame, styleMask: [.borderless], backing: .buffered, defer: false)
            window.level = .screenSaver
            window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
            window.hidesOnDeactivate = false
            window.contentView = NSHostingView(rootView: AlertView(meeting: meeting, preview: previewing, join: {
                if !self.previewing {
                    guard let link = meeting.conference, NSWorkspace.shared.open(link.url) else { return false }
                }
                self.dismiss()
                return true
            }, dismiss: self.dismiss))
            window.setFrame(screen.frame, display: true)
            window.orderFrontRegardless()
            return window
        }
        windows.first?.makeKey()
    }

    func clear() {
        alertPlayer.stop()
        windows.forEach { $0.orderOut(nil) }
        windows.removeAll()
        current = nil
        previewing = false
    }

    @objc func dismiss() {
        if let meeting = current, !previewing {
            shown[meeting.key] = meeting.start.timeIntervalSince1970
            defaults.set(shown, forKey: "shown")
        }
        clear()
        tick()
    }

    @objc func preview() {
        guard current == nil else { return }
        previewing = true
        current = Meeting(key: "", title: "Your next meeting", start: Date(), end: .distantFuture, conference: nil)
        redraw()
    }

    @discardableResult
    func entry(_ title: String, _ action: Selector? = nil, in destination: NSMenu? = nil) -> NSMenuItem {
        let row = NSMenuItem(title: title, action: action, keyEquivalent: "")
        row.target = self
        (destination ?? menu).addItem(row)
        return row
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        if permitted {
            let next = meetings.first { $0.start >= Date() }
            _ = entry(next.map { "Next · " + $0.start.formatted(date: .omitted, time: .shortened) + " · " + $0.title } ?? "No upcoming events in the next 24 hours")
        } else {
            _ = entry("Calendar access required")
            _ = entry("Open Calendar Privacy Settings…", #selector(settings))
        }
        menu.addItem(.separator())
        _ = entry("Preview full-screen alert", #selector(preview))

        let settings = NSMenu()
        let launch = entry("Launch at login", #selector(changeLaunchAtLogin(_:)), in: settings)
        launch.state = launchAtLogin ? .on : .off
        if launchService.status == .requiresApproval {
            _ = entry("Approve Launch at Login…", #selector(loginSettings), in: settings)
        }
        if let launchAtLoginError {
            let warning = entry("Couldn’t update Launch at login", #selector(loginSettings), in: settings)
            warning.toolTip = launchAtLoginError
        }
        settings.addItem(.separator())
        _ = entry("Remind me", in: settings)
        for minutes in [0, 1, 2, 5] {
            let row = entry(minutes == 0 ? "At meeting start" : "\(minutes) min before", #selector(changeLead(_:)), in: settings)
            row.tag = minutes
            row.state = lead == minutes ? .on : .off
        }
        settings.addItem(.separator())
        _ = entry("Alert sound", in: settings)
        let sound = entry("Play alert sound", #selector(changePlaySound(_:)), in: settings)
        sound.state = playSound ? .on : .off
        let sounds = NSMenu()
        soundButtons = []
        for name in AlertPlayer.sounds {
            let button = NSButton(checkboxWithTitle: name, target: self, action: #selector(changeAlertSound(_:)))
            button.font = .menuFont(ofSize: 14)
            button.alignment = .left
            button.frame = NSRect(x: 0, y: 0, width: 250, height: 26)
            button.state = alertSound == name ? .on : .off
            button.setAccessibilityLabel("Select and preview \(name)")
            soundButtons.append(button)
            let row = NSMenuItem()
            row.view = button
            sounds.addItem(row)
        }
        let soundEntry = NSMenuItem(title: "Sound", action: nil, keyEquivalent: "")
        soundEntry.submenu = sounds
        settings.addItem(soundEntry)
        let volumeEntry = NSMenuItem()
        volumeEntry.view = makeVolumeView()
        settings.addItem(volumeEntry)
        let override = entry("Override mute & system volume", #selector(changeUnmuteForAlerts(_:)), in: settings)
        override.state = unmuteForAlerts ? .on : .off
        let support = entry(alertPlayer.currentOutputSupportsOverride ?
            "Restores output after each alert" : "Override unavailable on current output", in: settings)
        support.toolTip = "When supported, Meeting Bell temporarily unmutes the default output and sets its volume, then restores the previous settings."
        _ = entry("Test alert sound", #selector(testAlertSound), in: settings)
        let settingsEntry = NSMenuItem(title: "Settings", action: nil, keyEquivalent: "")
        settingsEntry.submenu = settings
        menu.addItem(settingsEntry)

        menu.addItem(.separator())
        _ = entry("Quit Meeting Bell", #selector(quit))
    }

    @objc func settings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Calendars") { NSWorkspace.shared.open(url) }
    }

    func applyLaunchAtLogin() {
        launchAtLoginError = nil
        do {
            if launchAtLogin {
                if launchService.status != .enabled && launchService.status != .requiresApproval {
                    try launchService.register()
                }
            } else if launchService.status == .enabled || launchService.status == .requiresApproval {
                try launchService.unregister()
            }
        } catch {
            launchAtLoginError = error.localizedDescription
        }
    }

    @objc func changeLaunchAtLogin(_ sender: NSMenuItem) {
        defaults.set(!launchAtLogin, forKey: "launchAtLogin")
        applyLaunchAtLogin()
    }
    @objc func loginSettings() { SMAppService.openSystemSettingsLoginItems() }
    @objc func changeLead(_ sender: NSMenuItem) { defaults.set(sender.tag, forKey: "lead"); refresh() }
    @objc func changePlaySound(_ sender: NSMenuItem) { defaults.set(!playSound, forKey: "playSound") }
    @objc func changeAlertSound(_ sender: NSButton) {
        let name = sender.title
        guard AlertPlayer.sounds.contains(name) else { return }
        defaults.set(name, forKey: "alertSound")
        soundButtons.forEach { $0.state = $0.title == name ? .on : .off }
        playAlertSound()
    }
    @objc func changeUnmuteForAlerts(_ sender: NSMenuItem) { defaults.set(!unmuteForAlerts, forKey: "unmuteForAlerts") }

    func makeVolumeView() -> NSView {
        let view = NSView(frame: NSRect(x: 0, y: 0, width: 250, height: 46))
        let label = NSTextField(labelWithString: "Alert volume")
        label.font = .menuFont(ofSize: 13)
        label.frame = NSRect(x: 12, y: 24, width: 140, height: 16)
        let value = NSTextField(labelWithString: "\(Int((alertVolume * 100).rounded()))%")
        value.font = .menuFont(ofSize: 13)
        value.alignment = .right
        value.frame = NSRect(x: 196, y: 24, width: 40, height: 16)
        volumeValueLabel = value
        let slider = NSSlider(value: alertVolume * 100, minValue: 0, maxValue: 100,
            target: self, action: #selector(changeAlertVolume(_:)))
        slider.frame = NSRect(x: 11, y: 3, width: 228, height: 20)
        slider.isContinuous = true
        slider.setAccessibilityLabel("Alert volume")
        view.addSubview(label)
        view.addSubview(value)
        view.addSubview(slider)
        return view
    }

    @objc func changeAlertVolume(_ sender: NSSlider) {
        let percentage = Int(sender.doubleValue.rounded())
        defaults.set(Double(percentage) / 100, forKey: "alertVolume")
        volumeValueLabel?.stringValue = "\(percentage)%"
    }
    @objc func testAlertSound() { playAlertSound() }
    func playAlertSound() {
        alertPlayer.play(sound: alertSound, volume: alertVolume, overrideOutput: unmuteForAlerts)
    }
    @objc func quit() { NSApp.terminate(nil) }
}

let app = NSApplication.shared
let bell = Bell()
app.delegate = bell
app.setActivationPolicy(.accessory)
app.run()
