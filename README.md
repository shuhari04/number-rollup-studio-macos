# NumberRollUpStudio

A macOS app for generating transparent-background rolling-number videos (`.mov`, ProRes 4444 alpha).

## Features

- Parse target values like `12,345`, `12,345.67`, `98.5%`
- Realtime live preview (looping roll-up animation)
- One-click export to transparent `.mov`
- Font family selection from installed macOS fonts
- Font weight selection (Thin/Light/Regular/Medium/Semibold/Bold/Black)
- Spacing mode selection (Monospaced Digits/Dynamic) and explicit Letter Spacing
- Adjustable width/height, FPS, duration, easing, direction, cycles
- Per-digit async controls: `Stagger Spread`, `Digit Span`, `Stagger Order`
- `Monotonic Carry` mode: overall monotonic roll, high digits slower and low digits faster
- `Step Jump` mode: no rolling, perform `n` monotonic jump increments (`Jump Count`), rhythm follows selected Easing (Linear/Ease In/Ease Out/Ease In-Out)
- `Auto Size`: estimate video resolution by digit count + point size (+ paddings)
- Soft slot edge blending: `Edge Blur Width` (top/bottom gradient blur width in px)
- Preview shows full video frame area with real aspect ratio

## Quick start (terminal run)

```bash
cd /Users/leitong/dev/NumberRollUpStudio
swift run
```

## Build standalone `.app`

```bash
cd /Users/leitong/dev/NumberRollUpStudio
./build_app.sh
open ./dist/NumberRollUpStudio.app
```

This runs as an independent app bundle, separate from Terminal focus behavior.

## Output format

- Container: `.mov`
- Codec: `Apple ProRes 4444`
- Alpha: transparent background
