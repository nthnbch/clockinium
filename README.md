# Clockinium

A clock screen saver for macOS that falls apart. When a minute or an hour is over, its number crumbles, falls off the screen, and the next one fades in.

![Clockinium in DominiumFraktur, with the minutes crumbling](docs/fraktur.png)

## What it does

- **Two typefaces**: Helvetica Neue Condensed Bold, or [DominiumFraktur](https://github.com/nthnbch/dominium_design-system), a blackletter that is already crumbling.
- **12 h or 24 h**, following your macOS setting.
- **Never twice the same**: the numbers break differently every time.
- **Reduce motion**: with this macOS setting on, the numbers simply fade.
- **Private**: no network request, nothing collected.
- Interface in English and French.

![Clockinium in Helvetica Neue, with the minutes crumbling](docs/helvetica.png)

## Install

Requires macOS 13 or later and the Xcode command line tools (`xcode-select --install`).

```sh
git clone https://github.com/nthnbch/clockinium.git
cd clockinium
./build.sh
open build/Clockinium.saver
```

macOS offers to install it, then lists it with the other screen savers in System Settings. Pick the typeface under **Options…**

If an older version stays on screen after an update, quit System Settings and open it again.

## Code

| | |
|---|---|
| `Sources/ClockiniumView.swift` | The clock: time, animation and drawing (Core Text) |
| `Sources/Shard.swift` | The pieces: how a number breaks and falls |
| `Sources/OptionsSheet.swift` | The options sheet |
| `Sources/Settings.swift` | Saved settings |
| `Resources/` | Typeface, thumbnail and translations |
| `docs/render.sh` | Redraws the images of this page and the System Settings thumbnail |
| `build.sh` | Builds a universal (Apple silicon and Intel) saver, signed ad hoc |

No dependencies and no Xcode project: `swiftc` is enough.

## License

Code: MIT, see [LICENSE](LICENSE).

DominiumFraktur is a modified version of UnifrakturCook by j. 'mach' wust and Peter Wiegel, under the SIL Open Font License 1.1, see [Resources/DominiumFraktur-LICENSE.txt](Resources/DominiumFraktur-LICENSE.txt).
