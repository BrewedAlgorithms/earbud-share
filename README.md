<p align="center">
  <img src="docs/images/app-icon.png" width="96" height="96" alt="Earbud Share app icon">
</p>

<h1 align="center">Earbud Share</h1>

<p align="center"><strong>Play the same Mac audio through multiple Bluetooth earbuds or headphones.</strong></p>

<p align="center">
  <a href="https://github.com/BrewedAlgorithms/earbud-share/releases/latest"><strong>Download for macOS</strong></a>
  · <a href="#quick-start">Quick start</a>
  · <a href="#build-from-source">Build from source</a>
</p>

Earbud Share is a free, open-source macOS app for listening together from one Mac. Use two or more pairs of Bluetooth headphones to watch a movie, listen to music, or hear the same presentation. It works with apps that play through the Mac’s default audio output.

## Screenshots

<table>
  <tr>
    <th>Select Bluetooth headphones</th>
    <th>Share the Mac’s audio</th>
  </tr>
  <tr>
    <td><a href="docs/images/choose-bluetooth-devices-light.png"><img src="docs/images/choose-bluetooth-devices-light.png" width="470" alt="Earbud Share in light mode with four example Bluetooth audio devices selected and Start Sharing enabled"></a></td>
    <td><a href="docs/images/sharing-mac-audio-light.png"><img src="docs/images/sharing-mac-audio-light.png" width="470" alt="Earbud Share in light mode showing an example sharing session and a Stop Sharing button"></a></td>
  </tr>
</table>

The screenshots show example devices. The number of pairs that can play together depends on your setup.

## Install

1. Download the `.pkg` installer from the [latest release](https://github.com/BrewedAlgorithms/earbud-share/releases/latest).
2. Open the package and follow the prompts. It installs Earbud Share in **Applications**.

**Requirements** · macOS 14 Sonoma or later on Apple silicon or Intel Macs. Each pair must be connected to the Mac and available as an audio output.

The installer is unsigned. If macOS blocks a download you trust, Apple documents how to open it through **Privacy & Security**. [Apple Support](https://support.apple.com/en-us/102445)

## Quick start

1. Connect each pair in **System Settings → Bluetooth**.
2. Open **Earbud Share** and check the pairs you want to use, or click **Select All**.
3. Click **Start Sharing**, then play audio in your browser, music player, or video app.
4. Click **Stop Sharing** or quit Earbud Share to return to your previous output if it’s still available.

## Compatibility and troubleshooting

**Can I use four pairs of Bluetooth earbuds or headphones on one Mac?** Connect all four pairs and check that each appears under **System Settings → Sound → Output**. Select the four devices in Earbud Share and test playback on each. Simultaneous playback depends on the Mac and the Bluetooth devices.

**Why is one pair missing?** Check that it shows as connected in macOS Bluetooth settings and can play audio on its own. If it keeps switching back to a phone or tablet, disconnect it there and reconnect it to the Mac.

**Why is one app still playing through the old output?** Some apps have their own speaker setting. Choose **Earbud Share** or the system default in that app.

**Why do the headphones sound slightly out of sync?** Bluetooth devices can have different playback delays. Even when the same audio goes to each device, the sound may reach each listener at a slightly different time.

## How it works

Earbud Share is a native SwiftUI app. It uses Core Audio to create a temporary **Multi-Output Device** with your selected Bluetooth outputs, then makes it the Mac’s default playback device. The same macOS feature is available manually in **Audio MIDI Setup**. Earbud Share handles switching and cleanup for you and requires no additional audio driver. [Apple’s Multi-Output Device guide](https://support.apple.com/en-jo/guide/audio-midi-setup/ams7c093f372/mac)

## Build from source

Use Apple’s Swift 6 toolchain and macOS SDK from Xcode or the Xcode Command Line Tools.

```sh
git clone https://github.com/BrewedAlgorithms/earbud-share.git
cd earbud-share
./build.sh
open "dist/Earbud Share.app"
```

Run `./build-installer.sh` to package the universal app as `dist/Earbud-Share-<version>.pkg`.

## Contribute

Bug reports and pull requests are welcome. If audio sharing fails, include your Mac model, macOS version, headphone models, and how many pairs you tried. [Open an issue](https://github.com/BrewedAlgorithms/earbud-share/issues/new)

## License

Earbud Share is available under the [MIT License](LICENSE).
