<p align="center">
  <img src="design/github-hero.png" alt="Meeting Bell — Never miss the start of another meeting. Full-screen alerts, one-click join, and private calendar access for macOS." width="100%">
</p>

<p align="center">
  <a href="https://github.com/kreuzhofer/meeting-bell/actions/workflows/build.yml">
    <img src="https://github.com/kreuzhofer/meeting-bell/actions/workflows/build.yml/badge.svg" alt="Build and test status">
  </a>
</p>

<p align="center">
  <strong><a href="https://github.com/kreuzhofer/meeting-bell/releases/latest">Download Meeting Bell for macOS →</a></strong>
  <br>
  <sub>Signed and notarized · Apple Silicon and Intel · macOS 14 or later</sub>
</p>

Meeting Bell is a small menu-bar app that gives your meetings an unmistakable, full-screen reminder. See what’s next, join the call in one click, and get on with your work.

## Install in under a minute

**1. [Download the latest DMG](https://github.com/kreuzhofer/meeting-bell/releases/latest) and open it.**

**2. Drag Meeting Bell into Applications.**

<p align="center">
  <img src="design/installer-window.png" alt="Meeting Bell installer showing dragging the app to Applications" width="720">
</p>

**3. Open Meeting Bell and allow Calendar access.**

Look for the bell in your menu bar. **Launch at login** is enabled by default, so Meeting Bell is ready when your next meeting arrives.

## A reminder you won’t overlook

Two minutes before a meeting, Meeting Bell takes over every connected display with the event name, start time, and a one-click way to join. Choose a different lead time—or an alert at the meeting’s start—under **Settings → Remind me**.

<p align="center">
  <img src="design/alert-preview.png" alt="Meeting Bell full-screen alert with the meeting title, time, and Join and Dismiss buttons" width="960">
</p>

Meeting links are recognized in the event URL, location, or notes for **Zoom, Microsoft Teams, Google Meet, and Webex**. **Dismiss** anywhere closes the alert on every display.

## Your alerts, tuned your way

Under **Settings → Alert sound**:

- Choose from **14 built-in macOS sounds** and hear each one as you select it.
- Compare sounds without the submenu closing after every choice.
- Set the alert’s volume with a **0–100% slider**.
- Use **Test alert sound** to preview the complete configuration.
- Turn sound off entirely with **Play alert sound**.

The optional **Override mute & system volume** setting temporarily unmutes the default output and applies your chosen volume directly. Your previous output settings are restored when the sound finishes, the alert is dismissed, or the app quits. This option is **off by default**.

> macOS doesn’t allow software volume and mute control on every HDMI, Bluetooth, or hardware-controlled output. Settings tells you when the current output doesn’t support the override.

## Simple by design

- **Every display:** full-screen alerts appear wherever you’re working.
- **Your calendars:** reads calendars available to Apple Calendar, including configured work accounts.
- **Sensible defaults:** alerts two minutes early and automatic launch at login.
- **Useful after wake:** checks for recently started meetings that are still running.
- **Fewer distractions:** skips all-day, canceled, and declined events.
- **No account or subscription:** no Meeting Bell service to sign up for.

**Your Mac must be awake and Meeting Bell running for an alert to appear.** Your calendars must be available in Apple Calendar; all-day, canceled, and declined events are skipped, and overlapping meetings are shown one at a time.

## Private by design

Meeting Bell reads events locally through Apple’s EventKit framework. Your calendar is not sent to a Meeting Bell server because there isn’t one. Opening a meeting simply hands its link to your usual browser or conferencing app.

No tracking, no external packages, and no subscription.

---

<details>
<summary><strong>Build from source</strong></summary>

<br>

Build locally on macOS 14 or newer with Xcode command line tools:

```sh
./build.sh
```

Create the drag-to-install disk image:

```sh
./package-dmg.sh 'build/Meeting Bell.app' 'build/Meeting Bell.dmg'
```

The app uses Apple’s EventKit, AppKit, ServiceManagement, AVFoundation, SwiftUI, and CoreAudio frameworks. The editable app icon is `design/AppIcon.svg`; regenerate the compiled icon after changing it:

```sh
design/generate-app-icon.sh
```

</details>

<details>
<summary><strong>Publish a release</strong></summary>

<br>

GitHub Actions runs the conference-link and alert-sound checks, builds both architectures, and creates the installer for pull requests and pushes to `main`.

1. Update both version fields in `Info.plist`.
2. Commit the change and push a tag matching the displayed version, such as `v1.2.0`.
3. Wait for the tagged **Build and test** run to complete successfully.
4. Set `SIGNING_IDENTITY` to the full Developer ID Application certificate name and `NOTARY_PROFILE` to your local notarytool Keychain profile name.
5. Run:

```sh
./release.sh TAG ACTIONS_RUN_ID
```

You can keep both settings in a gitignored `.env`; the release script loads it automatically. This file contains configuration only—notarization credentials remain in the Keychain.

The release script verifies the tagged CI run, signs with hardened runtime, notarizes and staples the app, builds and signs the final installer, notarizes and staples the DMG, validates Gatekeeper, and publishes the DMG and SHA-256 checksum to GitHub Releases.

</details>
