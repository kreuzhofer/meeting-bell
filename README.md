# Meeting Bell

Open `build/Meeting Bell.app` and grant calendar access when macOS asks. Click the bell in the menu bar and choose **Preview full-screen alert**. Click **Dismiss** on any display to close the alert everywhere.

For invitations with a recognized Zoom, Teams, Google Meet, or Webex link in the event URL, location, or notes, click **Join** to open the invitation link using your Mac’s usual browser or conferencing app. In the preview, Join simply closes the sample alert.

The bell menu lists the next timed event within 24 hours. If an expected Outlook meeting is missing, open Apple Calendar and confirm the meeting appears there. To sync a work account, use **System Settings → Internet Accounts → Microsoft Exchange** and enable Calendars if your organization permits it.

Alerts appear two minutes early by default. Choose zero, one, two, or five minutes under **Settings → Remind me**. Meeting Bell reads all calendars available to Apple Calendar and skips all-day, canceled, and declined events. It handles overlapping meetings one alert at a time. After wake, it also checks for meetings that started within the last five minutes and are still running. Your Mac must be awake and Meeting Bell running to display an alert.

**Launch at login** is enabled by default. Change it under **Settings**, along with **Play alert sound**. If macOS asks for approval, choose **Settings → Approve Launch at Login…**. Keep the app in a stable location, such as your Applications folder.

Build locally on macOS 14 or newer with Xcode command line tools by running `./build.sh`. The app uses Apple's EventKit, AppKit, and ServiceManagement frameworks, with no external packages or subscription. It reads events locally and remembers preferences and dismissed event identifiers in user preferences.

The editable app icon is `design/AppIcon.svg`. After changing it, run `design/generate-app-icon.sh` to regenerate `Resources/AppIcon.icns` before building. To create the drag-to-install disk image locally, run `./package-dmg.sh 'build/Meeting Bell.app' 'build/Meeting Bell.dmg'`.

## Installing a release

Download the universal macOS DMG from [Releases](https://github.com/kreuzhofer/meeting-bell/releases), open it, and drag Meeting Bell to Applications. It runs on Apple Silicon and Intel Macs with macOS 14 or newer.

## Releasing

The GitHub Actions workflow runs the conference-link checks, builds both architectures, and creates the installer for pull requests and pushes to main. To release, update both version fields in Info.plist, commit the change, then push a tag matching the displayed version (for example, v1.0). The tagged workflow uploads the tested DMG as a release candidate.

On the maintainer’s Mac, store SIGNING_IDENTITY (the full Developer ID Application certificate name) and NOTARY_PROFILE (the local notarytool Keychain profile name) in a gitignored `.env`, or export them in the shell. The `.env` contains configuration only; notarization credentials remain in the Keychain. Run `./release.sh TAG ACTIONS_RUN_ID` from the tagged checkout. The script downloads the tagged CI build, signs it with hardened runtime, notarizes and staples the app, builds the final installer, notarizes and staples the DMG, checks Gatekeeper, and publishes the DMG and SHA-256 checksum to GitHub Releases. Signing credentials stay in the local Keychain.
