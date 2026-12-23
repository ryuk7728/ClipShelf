# ClipShelf

A clipboard history picker for macOS. Press **Option + V** to find something you copied, or drag a saved item from the menu bar shelf into another app.

**[Download ClipShelf for Mac](https://github.com/ryuk7728/ClipShelf/releases/latest/download/ClipShelf-macOS.zip)** · [Release notes and checksums](https://github.com/ryuk7728/ClipShelf/releases/latest)

Requires macOS Ventura 13 or later. One download supports Apple silicon and Intel. No developer tools are needed for the prebuilt app.

## See it in 12 seconds

[![ClipShelf demo. Press Option + V, search for brunch, press Return to copy, then Command + V to paste into a note.](docs/ClipShelf.gif)](https://github.com/ryuk7728/ClipShelf/releases/download/v2.0.0/ClipShelf-Demo.mp4)

[Download the 1080p demo (MP4)](https://github.com/ryuk7728/ClipShelf/releases/download/v2.0.0/ClipShelf-Demo.mp4) · [View a still image](docs/compact.png)

## Install

1. Download **ClipShelf-macOS.zip** above. Double-click the ZIP in Finder if it hasn't expanded automatically.
2. Drag **ClipShelf.app** into **Applications**, then open it. Look for the clipboard icon in the menu bar. ClipShelf has no Dock icon.
3. Copy a line of text, press **Option + V**, then press **Return**. When the footer says **Copy**, switch back to your document and press **Command + V**.

**First launch:** This build is ad hoc signed and hasn't been notarized by Apple. If macOS says it can't verify the developer, check that the download came from this repository. Only if you trust it, open **System Settings → Privacy & Security**, scroll to **Security**, choose **Open Anyway** for ClipShelf, and confirm. See [Apple's instructions](https://support.apple.com/en-us/102445). If macOS reports malware or a damaged file, stop and check the download.

To start automatically, add ClipShelf under **System Settings → General → Login Items**. Otherwise, launch it from Applications after signing in.

## Use the picker

| Action | Shortcut |
| --- | --- |
| Show or hide the centered picker | Option + V |
| Find a clip | Start typing |
| Move between clips | ↑ / ↓ |
| Preview the selection | Space, or Shift + Space while typing a search |
| Copy and close, or paste if enabled | Return |
| Copy without auto-pasting | Command + C |
| Pin or unpin | Command + P |
| Delete the selected clip | Command + Delete |
| Leave the preview, clear search, or close | Escape |

Click the **clipboard icon** in the menu bar for the movable shelf. Click a row to copy it, drag a row into another app, or drop a file into the shelf. Right-click an item to pin or delete it. Open **…** to pause capture, save the current clipboard, clear history, change the shortcut, or quit.

### Optional direct paste

Choose **… → Enable direct paste**. Allow ClipShelf under **System Settings → Privacy & Security → Accessibility** only if you want it to send Command + V to your previous app. Reopen the picker from a document. The footer shows **Paste** when available. Regular copying works without this permission.

## Privacy and storage

- ClipShelf records new copies while running, including plain text, images and videos. Previous clipboard history can't be recovered. Very rapid changes and some app-specific formats may be missed.
- History stays on your Mac in `~/Library/Application Support/ClipShelf/History`. The app has no cloud sync or analytics. Files aren't separately encrypted.
- **Pause before copying sensitive information.** ClipShelf skips common concealed and temporary clipboard markers, but apps don't always flag secrets. Pausing lasts for the current session.
- Images and videos are copied into the archive and can take significant disk space. Other files are stored as paths and must remain accessible. A copied video link stays a link.
- History persists until you delete items. **… → Clear all history** includes pinned clips. It leaves original files and the system clipboard alone.

## Troubleshooting and updates

- **Option + V does nothing** — Check that ClipShelf is running. Open the menu bar shelf and choose **… → Keyboard shortcut → Control + Option + V** if another app uses the shortcut. Choose **Off** to restore normal typing with Option + V.
- **Return copies instead of pasting** — Check the footer and Accessibility permission. You can always use Command + V after copying.
- **Update** — Quit ClipShelf from **…**, replace the app in Applications, then reopen it. History is stored separately. You may need to reauthorize direct paste after updating.
- **Uninstall** — Clear history first if desired, quit, remove the login item if configured, and move ClipShelf.app to the Trash.

## Build from source

Install Xcode Command Line Tools with `xcode-select --install` if needed. Use a current Swift toolchain and macOS SDK.

```sh
git clone https://github.com/ryuk7728/ClipShelf.git
cd ClipShelf
./build.sh
open ClipShelf.app
```

The build runs archive tests on the host, compiles both architectures, combines them into a universal app and verifies the local signature. Tests use a temporary folder and leave your real clipboard history alone.
