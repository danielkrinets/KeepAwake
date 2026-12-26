<p align="center"><img src="assets/logo-256.png" width="150" alt="KeepAwake logo: an open eye with a crescent moon inside"></p>
<h1 align="center">KeepAwake</h1>
<p align="center"><b>Keeps your Mac awake, even with the lid closed.</b><br>One click in the menu bar.</p>

<p align="center">
  <a href="https://github.com/danielkrinets/KeepAwake/releases/latest"><img src="https://img.shields.io/github/v/release/danielkrinets/KeepAwake?color=3B3F9E" alt="Latest release"></a>
  <img src="https://img.shields.io/badge/macOS-13%2B-black?logo=apple" alt="macOS 13 or later">
  <img src="https://img.shields.io/badge/Apple%20Silicon%20%2B%20Intel-universal-555" alt="Apple Silicon and Intel">
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-555" alt="MIT license"></a>
</p>

<p align="center"><b>English</b> · <a href="README.ru.md">Русский</a></p>

<p align="center"><a href="https://github.com/danielkrinets/KeepAwake/releases/latest/download/KeepAwake.dmg"><b>Download KeepAwake.dmg</b></a></p>

<p align="center">
  <img src="assets/screenshot-en-light.png" width="300" alt="KeepAwake window, light theme">
  &nbsp;&nbsp;
  <img src="assets/screenshot-en-dark.png" width="300" alt="KeepAwake window, dark theme">
</p>

## Why

Closing the lid forces a Mac to sleep, and `caffeinate` can't stop that. KeepAwake switches on the system setting `pmset disablesleep`, so builds, downloads, SSH sessions and AI agents keep running with the lid closed.

## Features

| | |
|---|---|
| **Keep Awake** | The Mac doesn't sleep, lid open or closed. |
| **Keep Display On** | The screen doesn't switch off while you're away. |
| **Burn-in Protection** | After 1 to 60 minutes without input (you choose), every display goes to minimum brightness. Touch the mouse or a key and it comes back. **Dim now** does it at once. |
| **Keyboard Backlight** | Turn the keyboard light on or off. |
| **Schedule** | Turns Keep Awake on and off at set times, on the days you tick. It can't wake a sleeping Mac, and KeepAwake must be running. |
| **Battery protection** | On battery, KeepAwake turns itself off at 10%. |
| **Open at Login** | Starts together with your Mac. |

## Install

1. Download [KeepAwake.dmg](https://github.com/danielkrinets/KeepAwake/releases/latest/download/KeepAwake.dmg), open it and drag KeepAwake to Applications.
2. Open KeepAwake. The app isn't notarized by Apple, so macOS blocks the first launch. Go to **System Settings → Privacy & Security** and click **Open Anyway**.
3. Click the moon in the menu bar and choose **Keep Awake**. macOS asks for your password once.

## How burn-in protection works

- **Built-in screen and Apple displays:** the real backlight goes to its lowest visible step, then returns to exactly where it was.
- **Other monitors:** most don't let macOS change their brightness, so KeepAwake darkens the picture by 92% instead. The monitor's own backlight setting doesn't change.
- It works while Keep Awake is on, and pauses when another app asks macOS to keep the display on, as video players and calls usually do.

## Security

- The password installs one narrow rule, `/etc/sudoers.d/keepawake`. It allows exactly two commands: `pmset -a disablesleep 1` and `pmset -a disablesleep 0`.
- KeepAwake collects nothing. **Report a Bug** opens a pre-filled GitHub issue in your browser, and you decide whether to submit it.
- Quitting the app returns normal sleep.
- Don't put a running Mac in a bag with the lid closed: it keeps producing heat.

## Build from source

You need the Command Line Tools (`xcode-select --install`), not Xcode.

```bash
./build.sh      # build/KeepAwake.app, .dmg and .zip
./install.sh    # build and install to /Applications
```

## Uninstall

Quit KeepAwake, then run:

```bash
sudo pmset -a disablesleep 0
sudo rm /etc/sudoers.d/keepawake
rm -rf /Applications/KeepAwake.app
```

## Known limits

Keyboard backlight and built-in brightness use private macOS frameworks, because Apple has no public ones. A future macOS update may break them. Everything else will keep working.

## Author

Made by [Daniel Krinets](https://github.com/danielkrinets). Found a bug? [Open an issue](https://github.com/danielkrinets/KeepAwake/issues/new/choose).

[MIT License](LICENSE)
