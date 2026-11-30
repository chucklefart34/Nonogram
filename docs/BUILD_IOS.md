# Building for iOS

> **Status:** the iOS export preset and the iPhone layout, touch input, haptics and safe-area handling are implemented. An iOS build **has not yet been compiled, signed or tested on a device**. Follow this guide to do it yourself.

## Requirements

- A Mac with a recent **Xcode** (the App Store currently requires the iOS 18 SDK or newer).
- Godot **4.7.2** for macOS, plus 4.7.2 export templates (**Editor → Manage Export Templates**).
- An **Apple Developer account**. A free account can run on your own device; the paid program ($99/yr) is required for TestFlight and the App Store.

## 1. Configure the preset

In Godot, open **Project → Export… → iOS**:

| Option | Value |
|---|---|
| `application/app_store_team_id` | Your 10-character Team ID (Apple Developer → Membership) |
| `application/bundle_identifier` | A reverse-DNS id you own, e.g. `com.yourname.inkbound` |
| `application/short_version` / `version` | Marketing version (`0.1.0`) / build number (`1`, increment every upload) |
| `application/min_ios_version` | `15.0` (default here) |
| `application/targeted_device_family` | iPhone (the game is designed for portrait iPhone) |
| `application/export_project_only` | On: Godot generates an Xcode project and you build in Xcode |

Signing identities and provisioning profiles can be left empty if you let Xcode manage signing (recommended). Don't commit your Team ID if the repo is public; it isn't secret, but it's personal. Godot stores sensitive preset values in `.godot/export_credentials.cfg`, which is git-ignored.

Orientation (portrait), the hidden home indicator and the icon (`icon.png`, rendered by Godot to all required sizes; regenerate with `python3 tools/make_icon.py`) come from Project Settings.

## 2. Export the Xcode project

**Export Project** → choose an empty folder such as `build/ios/` → name it `Inkbound.ipa`. Because *export project only* is enabled, Godot writes an Xcode project (`Inkbound.xcodeproj`) and the game's `.pck` instead of an ipa.

From the command line:

```bash
godot --headless --path . --export-release "iOS" build/ios/Inkbound.ipa
```

## 3. Build and run with Xcode

1. Open `build/ios/Inkbound.xcodeproj`.
2. Select the **Inkbound** target → **Signing & Capabilities** → tick *Automatically manage signing*, and choose your Team.
3. Connect an iPhone (enable Developer Mode on the phone: Settings → Privacy & Security → Developer Mode).
4. Choose the device and press **Run** (⌘R).

Things to test on a device:

- Portrait layout on small (iPhone SE/mini) and large (Pro Max) phones, and safe-area margins around the notch and Dynamic Island.
- Tap, long-press, drag-paint, and pinch zoom on 12×12 and 15×15 boards.
- Haptics, sound and music, and muting from Settings.
- Background the app mid-puzzle, force-quit, and relaunch: **Continue Run** should restore the board.
- Airplane mode: the game is fully offline.

## 4. TestFlight & App Store

1. In [App Store Connect](https://appstoreconnect.apple.com), create an app with the same bundle id.
2. In Xcode, set the destination to **Any iOS Device (arm64)** → **Product → Archive**.
3. In the Organizer: **Distribute App → App Store Connect → Upload**.
4. Once processed, add testers in **TestFlight**.
5. For release, complete the listing: screenshots (6.9" and 6.5" iPhone), description, keywords, support URL, **privacy policy URL**, age rating and pricing.
   - **App Privacy**: Inkbound collects no data. There are no analytics, accounts or network calls, so "Data Not Collected" applies.
   - **Export compliance**: the app uses no non-exempt encryption. You can add `ITSAppUsesNonExemptEncryption = NO` to Info.plist to skip the prompt.
6. Submit for review.

## Optional: CI export

The workflow's `ios-xcode-project` job, run manually with **Actions → Test & Build → Run workflow**, exports the Xcode project on a macOS runner. It needs the repository secrets `IOS_TEAM_ID` (and optionally `IOS_BUNDLE_ID`). It produces the Xcode project only; signing and upload still happen in Xcode on your Mac.

## Troubleshooting

- **"No export template found"**: install the 4.7.2 templates in Godot (the versions must match exactly).
- **Signing errors in Xcode**: make sure the bundle id is unique and your account's Team is selected.
- **Black screen**: check the Xcode console. This project uses the Compatibility renderer (OpenGL ES 3 via ANGLE/Metal), which is the most widely supported option.
