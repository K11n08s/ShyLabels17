# ShyLabels17

Hides app labels on the Home Screen until you need them, for jailbroken iPhones on iOS 17 (rootless).

Swipe between pages and the labels fade in. Stop, and they fade out again. They also fade out by themselves after you unlock.

## Features

- Smooth fade in and out
- Adjustable delay, from 0 to 10 seconds
- Changes apply without a respring
- Open folders, the App Library and Spotlight are left alone

## Compatibility

| | |
| --- | --- |
| iOS | 17.x (developed for 17.2.1) |
| Jailbreak | Rootless, e.g. Dopamine |
| Architectures | arm64, arm64e |

## Installation

1. Remove any other version of Shy Labels.
2. Download the `.deb` from the Releases page and install it with Sileo, Zebra or Filza. ElleKit and PreferenceLoader are required.
3. Respring, then open **Settings → ShyLabels17**.

## Building

Builds are started by hand; pushing changes does not trigger anything.

1. Open **Actions → Build and Release → Run workflow**.
2. Enter a new version, or leave it blank to use the one in `control`.
3. The workflow builds the package and publishes it as a release.

To build locally, use Theos on macOS with Xcode and the iOS 16.5 SDK: `make package`.

## Credits

Made by [K11n08s](https://github.com/K11n08s). An earlier tweak was used for the idea only; the code and artwork here are new.

## License

[MIT](LICENSE)
