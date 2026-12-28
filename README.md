# Clockinium

A split-flap clock screen saver for macOS. Hours, minutes and, if you like, seconds, on a black screen.

![Clockinium in DominiumFraktur, with the seconds card in mid-flip](docs/fraktur.png)

## What it does

- **Two typefaces**: Helvetica Neue Condensed Bold, or [DominiumFraktur](https://github.com/nthnbch/dominium_design-system), a blackletter with one crack in every digit.
- **12 h or 24 h**, following your macOS setting.
- **Optional seconds.**
- **Private**: no network request, nothing collected.
- Interface in English and French.

![Clockinium in Helvetica Neue, with the seconds card in mid-flip](docs/helvetica.png)

## Install

Requires macOS 13 or later and the Xcode command line tools (`xcode-select --install`).

```sh
git clone https://github.com/nthnbch/clockinium.git
cd clockinium
./build.sh
open build/Clockinium.saver
```

macOS offers to install it, then lists it with the other screen savers in System Settings. Pick the typeface and the seconds under **Options…**

If an older version stays on screen after an update, quit System Settings and open it again.

## Code

| | |
|---|---|
| `Sources/ClockiniumView.swift` | The clock: time, flip animation and drawing (Core Text) |
| `Sources/OptionsSheet.swift` | The options sheet |
| `Sources/Settings.swift` | Saved settings |
| `Resources/` | Typeface, thumbnail and translations |
| `docs/render.sh` | Redraws the images of this page and the System Settings thumbnail |
| `build.sh` | Builds a universal (Apple silicon and Intel) saver, signed ad hoc |

No dependencies and no Xcode project: `swiftc` is enough.

## License

Code: MIT, see [LICENSE](LICENSE).

DominiumFraktur is a modified version of UnifrakturCook by j. 'mach' wust and Peter Wiegel, under the SIL Open Font License 1.1, see [Resources/DominiumFraktur-LICENSE.txt](Resources/DominiumFraktur-LICENSE.txt).
