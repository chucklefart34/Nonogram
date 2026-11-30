# Building for Windows

The Windows build is a **standalone `.exe`**. Game data is embedded in the executable (`binary_format/embed_pck=true`), so you can ship that single file. It needs no Godot editor or installer, and runs on Windows 10 and 11 (x86_64).

## Requirements

- Godot **4.7.2** (standard edition). This works from Windows, macOS or Linux.
- Godot export templates for 4.7.2: **Editor → Manage Export Templates → Download and Install**.

## Export from the editor

1. Open the project in Godot.
2. **Project → Export…**, select the **Windows Desktop** preset.
3. Click **Export Project**, uncheck *Export With Debug*, and save as `build/windows/Inkbound.exe`.
4. (Optional) Zip the folder for distribution. Add `LICENSE` and `docs/CONTROLS.md` if you want them alongside the exe.

## Export from the command line

```bash
godot --headless --path . --import
godot --headless --path . --export-release "Windows Desktop" build/windows/Inkbound.exe
```

## Automated builds (GitHub Actions)

`.github/workflows/build.yml` downloads Godot and its templates, runs the tests, exports the Windows build and uploads `Inkbound-windows-x64.zip` as an artifact on every push to `main`. You can download it from the run's **Artifacts** section.

To publish a release, push a tag:

```bash
git tag v0.1.0
git push origin v0.1.0
```

The zip is attached to the GitHub release automatically.

## Optional: executable icon and version info

The preset ships with `application/modify_resources=false`, so CI doesn't need extra tools. To embed an icon and version info in the `.exe`:

1. Install [rcedit](https://github.com/electron/rcedit/releases) and set its path in **Editor Settings → Export → Windows → rcedit**.
2. Make an `.ico` (256×256, e.g. from `icon.png`; regenerate it with `python3 tools/make_icon.py`) and set `application/icon` in the preset.
3. Set `application/modify_resources=true`.

## Notes

- **Saves** go to `%APPDATA%\Inkbound\saves\`, never next to the exe.
- **Display**: the window starts at 1600×900 and can be resized freely. Toggle fullscreen with **F11** / **Alt+Enter** or in Settings. Any resolution and DPI works; the UI rescales, and switches to the desktop three-column layout when the window is wide.
- **Code signing**: unsigned executables may trigger SmartScreen. For wider distribution, sign with a code-signing certificate (`codesign/*` preset options). Never commit certificates or passwords.
