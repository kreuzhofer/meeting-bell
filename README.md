# Meeting Bell

Open `build/Meeting Bell.app` and grant calendar access when macOS asks. Click the bell in the menu bar and choose **Preview full-screen alert**. Click **Dismiss** on any display to close the alert everywhere.

For invitations with a recognized Zoom, Teams, Google Meet, or Webex link in the event URL, location, or notes, click **Join** to open the invitation link using your Mac’s usual browser or conferencing app. In the preview, Join simply closes the sample alert.

The bell menu lists the next timed event within 24 hours. If an expected Outlook meeting is missing, open Apple Calendar and confirm the meeting appears there. To sync a work account, use **System Settings → Internet Accounts → Microsoft Exchange** and enable Calendars if your organization permits it.

Alerts appear two minutes early by default. Choose zero, one, two, or five minutes in the bell menu. Meeting Bell reads all calendars available to Apple Calendar and skips all-day, canceled, and declined events. It handles overlapping meetings one alert at a time. After wake, it also checks for meetings that started within the last five minutes and are still running. Your Mac must be awake and Meeting Bell running to display an alert.

To start automatically, add the app under **System Settings → General → Login Items & Extensions → Open at Login**. Keep the app in a stable location, such as your Applications folder.

Build locally on macOS 14 or newer with Xcode command line tools by running `./build.sh`. The app uses Apple's EventKit and AppKit frameworks, with no external packages or subscription. It reads events locally and remembers dismissed event identifiers in user preferences.

## Installing a release

Download the universal macOS ZIP from [Releases](https://github.com/kreuzhofer/meeting-bell/releases), unzip it, and move Meeting Bell to Applications. It runs on Apple Silicon and Intel Macs with macOS 14 or newer.

## Releasing

The GitHub Actions workflow runs the conference-link checks and builds both architectures for pull requests and pushes to main. To release, update both version fields in Info.plist, commit the change, then push a tag matching the displayed version (for example, v1.0). The tagged workflow archives the tested app.

On the maintainer’s Mac, set SIGNING_IDENTITY to the full Developer ID Application certificate name and NOTARY_PROFILE to the local notarytool Keychain profile name. Run `./release.sh TAG ACTIONS_RUN_ID` from the tagged checkout. The script downloads the tagged CI build, signs it with hardened runtime, submits it to Apple, staples the notarization ticket, checks Gatekeeper, and publishes the ZIP and SHA-256 checksum to GitHub Releases. Signing credentials stay in the local Keychain.
