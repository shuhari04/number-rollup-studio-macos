# Contributing to NumberRollUpStudio

Thanks for contributing.

## Development Environment

- macOS 13+
- Xcode 15+ or Swift 5.10+

## Setup

```bash
git clone <your-fork-or-repo-url>
cd NumberRollUpStudio
swift build
swift run
```

## Branching

- Create feature branches from `main`
- Branch naming examples:
  - `feat/add-new-easing`
  - `fix/export-alpha-edge`
  - `docs/update-readme`

## Commit Messages

Use clear, scoped messages.

Examples:

- `feat: add monotonic carry timing preset`
- `fix: prevent percent symbol clipping`
- `docs: improve quick-start section`

## Pull Requests

Please include:

- What changed
- Why it changed
- How it was tested
- Screenshots or short clips for UI/visual changes

## Testing Checklist

Before opening a PR:

- `swift build` passes
- `swift run` launches app normally
- Transparent export works for at least one sample value
- No obvious regressions in preview animation

## Style

- Keep code readable and focused
- Prefer small, composable types/functions
- Avoid unrelated refactors in the same PR
