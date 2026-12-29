# Dollop

A calm notch app for the Mac: your music, and a shelf for files, links and text. Nothing moves unless something happened.

![Dollop open under the notch, with a song and four files](docs/dollop.png)

- **Music:** the cover and moving bars sit beside the notch. Open it to pause or skip. Works with Spotify, YouTube in the browser and anything else macOS shows as playing.
- **Shelf:** drop files, links or text on the notch, drag them out later or double-click to open one. Files stay where they are on disk. Everything can leave the shelf by itself after an hour, a day or a week.
- **Share:** send the shelf to AirDrop, Messages, Mail, a chat app such as WhatsApp, or your phone with [LocalSend](https://localsend.org). Where an app only takes pasted files, Dollop pastes them into the open chat and you press send. Right-click a file to send just that one.
- **Keep Awake:** click the cup in the notch and the screen stays on for 1, 2, 4 or 8 hours, or until you turn it off. A line around the notch gets shorter as the time runs out.
- **Any display:** a screen without a notch gets a small pill instead.

Click the notch or rest the pointer on it to open it. For the settings, use the menu bar icon or open Dollop again. Music, Keep Awake and the shelf each have a switch there, and what is off doesn't run.

Dollop uses about 25 MB of memory and no CPU while idle. It never connects to the internet. You can try a working copy of the notch on [dollop.rajvishwakarma.in](https://dollop.rajvishwakarma.in).

## Install

You need macOS 26 or later and a Mac with Apple silicon.

With [Homebrew](https://brew.sh), one line does everything:

```bash
brew install rajvishwakarma1/tap/dollop
```

Update it with `brew upgrade dollop`.

Without Homebrew:

1. Download [Dollop.dmg](https://github.com/rajvishwakarma1/dollop/releases/latest/download/Dollop.dmg), open it and drag Dollop to Applications.
2. Run this in Terminal:

   ```bash
   xattr -dr com.apple.quarantine /Applications/Dollop.app && open /Applications/Dollop.app
   ```

Dollop is not notarised by Apple, which costs $99 a year, so macOS blocks it until the "downloaded from the internet" mark is gone. Step 2 removes that mark, and Homebrew does it for you. If you would rather not, build Dollop yourself.

## Build

Open `Dollop.xcodeproj` in Xcode 27, or run `./make-dmg.sh`.

macOS has no public way to see what other apps are playing, so Dollop uses a private one. A macOS update may break the music until Dollop is updated.

## Licence

[GPL-3.0](LICENSE)
