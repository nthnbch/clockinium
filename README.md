<p align="center"><img src="docs/icon.png" width="128" alt="Clockinium icon: a blackletter H"></p>

# Clockinium

A clock that falls apart. Screen saver for macOS.

![From 10:59 to 11:00, the digits crack more and more, fall to pieces on the hour, and the new ones are stamped in their place](docs/clockinium.gif)

Each digit is stamped, and the blow cracks it a little. The cracks spread as its time runs out: a minute for the last digit, an hour for the hours. The moment it changes, it falls to pieces. It never breaks the same way twice.

- Typeface: [DominiumFraktur](https://github.com/nthnbch/dominium_design-system) or Helvetica Neue, under **Options…**
- 12 h or 24 h, like your Mac
- No network request, nothing collected

## Install

Requires macOS 13 or later and the Xcode command line tools (`xcode-select --install`).

```sh
git clone https://github.com/nthnbch/clockinium.git
cd clockinium
./install.sh
```

Then pick Clockinium in System Settings, under Screen Saver.

A ready-made version is also in the [releases](https://github.com/nthnbch/clockinium/releases/latest). It is not notarized by Apple, so macOS blocks it at first: allow it in System Settings, under Privacy & Security.

## License

Code: [MIT](LICENSE). DominiumFraktur, and UnifrakturCook which it is based on, by j. 'mach' wust and Peter Wiegel: [SIL Open Font License 1.1](Resources/DominiumFraktur-LICENSE.txt).
