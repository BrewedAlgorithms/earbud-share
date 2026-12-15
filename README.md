# Earbud Share

Earbud Share plays the same Mac audio through multiple connected Bluetooth earbuds. It uses Core Audio to create a Multi-Output Device, then selects that device as the Mac’s default output.

## Share audio

1. Connect each pair of earbuds in **System Settings → Bluetooth**.
2. Open **Earbud Share** and select the pairs you want to use.
3. Click **Start Sharing** and play audio in an app that uses the Mac’s default output.
4. Click **Stop Sharing** to return to your previous output if it’s still available.

Every pair must appear as an audio output on the Mac. How many can play simultaneously depends on the Mac and the connected devices.

## Build on macOS

Install Apple’s Swift 6 toolchain and macOS SDK through Xcode or the Xcode Command Line Tools. From the repository root, run the build script and open the app.

```sh
./build.sh
open "dist/Earbud Share.app"
```

The build produces a locally signed app for Apple silicon and Intel Macs running macOS 14 or later.

## Build the macOS installer

Run `./build-installer.sh` to build the app and package it into `dist/Earbud-Share-<version>.pkg`. The package installs the app in `/Applications`. The locally built package is unsigned.
