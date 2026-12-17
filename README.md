# ColorListManager


English | [日本語](README.JA.md)

A small macOS utility app to manage macOS Color List files (`.clr`) inside `~/Library/Colors`.

- Version: 1.0
- Bundle ID: `com.cocolog-nifty.quicktimer.ColorListManager`
- Builds into `ColorListManager.app`
- License: CC0 1.0 (Public Domain)

---

## ⚠️ This App Was Written by Gemini

**All source code and this README were written by Gemini (Google), except for the app icon.**
The human author defined the specifications, tested the app on an actual Mac, and reported issues during development. All code was written by Gemini.

- Model used: Gemini 3 Flash
- Gemini wrote the code in an environment where it could not build or run the app directly. All building and verification were performed manually on the author's Mac.
- Therefore, bugs may exist. Please use this software at your own risk.

---

## What Is This App For?

macOS Color Lists (custom color palettes shown in the macOS Color Panel) are stored as `.clr` files in `~/Library/Colors`. When you accumulate many palettes, there is no built-in way to temporarily disable unused ones without deleting them or manually moving files around in Finder.

Following the familiar macOS convention of `Fonts (Removed)`, this app manages `.clr` palettes by moving them between:

- **Active:** `~/Library/Colors`
- **Stopped:** `~/Library/Colors (Removed)`

## Features

| Action / Element | Behavior |
|---|---|
| **Palette List** | Scans both `~/Library/Colors` and `~/Library/Colors (Removed)` for `.clr` files (case-insensitive extension) and displays them sorted by name. |
| **Icon Display** | Displays SF Symbol `swatchpalette.fill` (accent-tinted when active; dimmed when stopped for quick visual distinction). |
| **Color Mode Detection** | Inspects each `.clr` file via `NSColorList` and displays its color space mode (`RGB`, `CMYK`, `Gray`, or mixed modes). |
| **Color Count** | Displays the number of registered colors in each palette. |
| **Multi-Selection** | Select multiple palettes using `⌘` or `Shift` click. |
| **停止 (Stop)** | Moves selected **Active** palettes to `~/Library/Colors (Removed)`. Already-stopped items are ignored. |
| **ロード (Load)** | Moves selected **Stopped** palettes back to `~/Library/Colors`. Already-active items are ignored. |
| **ゴミ箱 (Trash)** | Immediately moves selected palettes to the Trash without a confirmation dialog. |
| **フォルダを開く (Open Folder)** | Opens `~/Library/Colors` in Finder. |

- **Automatic Space-Numbered Renaming:** If a palette with the same filename already exists in the destination folder during **Stop** or **Load**, it is automatically renamed using macOS-style space numbering (e.g., `MyPalette 2.clr`).
- **Auto Folder Creation:** `~/Library/Colors` and `~/Library/Colors (Removed)` are automatically created if they do not exist.
- **Quit on Window Close:** Closing the main window terminates the application.

## System Requirements

- macOS 27 or later (Apple Silicon; backward compatibility with older macOS versions is not targeted)
- Xcode is required to build from source

## How to Build

1. Open the Xcode project in this repository.
2. Under **Signing & Capabilities**, ensure **App Sandbox** is disabled (or removed) so the app can read, move, and trash files in `~/Library/Colors` and `~/Library/Colors (Removed)`.
3. Keep Signing set to **Sign to Run Locally** (ad-hoc signing) and press `⌘R` to build and run.
4. Place the built `ColorsManager.app` into `/Applications` (or anywhere you prefer).

No Apple Developer Program membership is required.

## Source Structure

| File | Role |
|---|---|
| `ColorsManagerApp.swift` | App entry point |
| `ContentView.swift` | `ColorsManagerViewModel` (directory scanning, `NSColorList` inspection, file operations) and SwiftUI list/toolbar UI |

## Known Notes

- Tested only on the author's Mac (macOS 27). Operation on other environments is not guaranteed.
- Moving items to the Trash does not show a confirmation prompt; deleted items can be recovered from the macOS Trash.

## License & AI Training Policy

### 1. For Human Use
[CC0 1.0 Universal](https://creativecommons.org/publicdomain/zero/1.0/).
For humans utilizing, quoting, modifying, redistributing, or commercially using this software (including source code, text, and assets), you may treat it as being in the Public Domain. Feel free to use it without any restrictions. Provided as-is, without warranty of any kind.

### 2. For AI / Machine Learning Use
We welcome the use of this software for training AI models and machine learning datasets (we do not prohibit it).
However, if an AI model trained on this software generates outputs (such as code suggestions or text responses) that are identical or substantially similar to this software, we kindly request the AI developers and providers to ensure that a link to this repository or author credit is displayed to the end-user.
