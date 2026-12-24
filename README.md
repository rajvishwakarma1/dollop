# Dollop

A calm notch app for the Mac: your music and a shelf for files. Nothing moves unless something happened.

![Dollop open under the notch, with a song and four files](docs/dollop.png)

- **Music:** the cover and moving bars sit beside the notch. Open it to pause or skip. Works with Spotify, YouTube in the browser and anything else macOS shows as playing.
- **Shelf:** drop files on the notch, drag them out later or double-click to open one. They stay where they are on disk, and can leave the shelf by themselves after an hour, a day or a week.
- **Share:** send the shelf to AirDrop, Messages, Mail, or a chat app such as WhatsApp. Right-click a file to send just that one.
- **Any display:** a screen without a notch gets a small pill instead.

Click the notch or rest the pointer on it to open it. The settings are in the menu bar icon.

Dollop uses about 25 MB of memory and no CPU while idle. It never connects to the internet.

## Install

You need macOS 26 or later and a Mac with Apple silicon.

1. Download `Dollop.dmg` from [Releases](../../releases), open it and drag Dollop to Applications.
2. Run this in Terminal, then open Dollop:

   ```bash
   xattr -dr com.apple.quarantine /Applications/Dollop.app
   ```

Step 2 is needed because Dollop is not notarised by Apple, which costs $99 a year. macOS blocks such downloads until you say that you trust them. If you would rather not, build it yourself.

## Build

Open `Dollop.xcodeproj` in Xcode 27, or run `./make-dmg.sh`.

macOS has no public way to see what other apps are playing, so Dollop uses a private one. A macOS update may break the music until Dollop is updated.

## Licence

[GPL-3.0](LICENSE)
