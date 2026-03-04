# NumberRollUpStudio

NumberRollUpStudio is a macOS app for generating transparent rolling-number videos (`.mov`, ProRes 4444 with alpha).

It is built for creators who need clean number animations that can be composited into Final Cut, Premiere, Resolve, Keynote, OBS, and similar tools.

## Highlights

- Parse values like `12,345`, `12,345.67`, `98.5%`
- Live preview with looping roll-up animation
- Export transparent `.mov` in one click
- Font family + font weight selection from installed macOS fonts
- Spacing controls:
  - Monospaced digits / dynamic spacing
  - Explicit letter spacing
- Render controls:
  - Width / height
  - FPS
  - Duration
  - Easing
  - Direction
  - Cycles
- Per-digit timing controls:
  - Stagger spread
  - Digit span
  - Stagger order
- Animation modes:
  - `Monotonic Carry`: monotonic total increase, higher digits slower
  - `Step Jump`: no continuous rolling, perform `n` monotonic jumps
- `Auto Size`: estimate output resolution based on content
- Soft slot edge blending via `Edge Blur Width`
- Preview keeps true output aspect ratio

## Requirements

- macOS 13+
- Xcode 15+ (or Swift 5.10 toolchain)

## Quick Start

Run directly with Swift Package Manager:

```bash
cd /Users/leitong/dev/NumberRollUpStudio
swift run
```

## Build Standalone App Bundle

```bash
cd /Users/leitong/dev/NumberRollUpStudio
./build_app.sh
open ./dist/NumberRollUpStudio.app
```

The script builds a release binary and packages it into:

- `dist/NumberRollUpStudio.app`

## Output Format

- Container: `.mov`
- Codec: `Apple ProRes 4444`
- Alpha: transparent background

## Project Structure

```text
NumberRollUpStudio/
├─ Package.swift
├─ build_app.sh
├─ Sources/NumberRollUpStudio/
│  ├─ NumberRollUpStudioApp.swift
│  ├─ ContentView.swift
│  ├─ RollPreviewView.swift
│  ├─ RollVideoRenderer.swift
│  ├─ NumberParsing.swift
│  └─ Models.swift
└─ dist/  # generated output
```

## Development

- Build debug:

```bash
swift build
```

- Build release:

```bash
swift build -c release
```

## Contributing

Please read [CONTRIBUTING.md](./CONTRIBUTING.md) before opening PRs.

## Code of Conduct

See [CODE_OF_CONDUCT.md](./CODE_OF_CONDUCT.md).

## Security

Report vulnerabilities through [SECURITY.md](./SECURITY.md).

## License

MIT. See [LICENSE](./LICENSE).
