---
name: design-principles
description: "Ranked tradeoffs, defaults, and hard invariants for Flux."
---

# Design principles

## Tradeoff order

1. Near-zero idle CPU and event-driven state beat polling or ScreenCaptureKit redraws.
2. Native macOS safety (non-intrusive probes, no cursor hijack, atomic binary staging) beats quick hacks.
3. Fast cross-platform hygiene (`Scripts/check-hygiene.sh`) beats waiting only on macOS builds.
4. Calm, native settings and drawer UI verified in light and dark captures beats unverified edits.

## Defaults

- Use expandable status items on macOS 14 to 26 and `MenuBarAgent` on macOS 27 rather than capturing and redrawing pixels.
- Run `Scripts/check-hygiene.sh` before every commit; keep scripts free of secrets and bytecode.
- Inspect real rendered light and dark screenshots before approving settings or drawer changes.
- Reconcile lagged OS session queries with bounded short rechecks and zero idle polling.

## Hard invariants

- Never hijack the user's mouse cursor during automated menu bar checks or probes on macOS.
- Never overwrite signed macOS Mach-O binaries or active shell scripts in place; stage and move atomically.
- Never add ScreenCaptureKit polling loops that raise idle CPU.
- Keep `ci.yml` and `codeql.yml` green on PRs targeting `main`.
