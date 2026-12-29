---
name: project-goals
description: "Priority order, subsystem bars, and runnable checks for Flux."
---

# Project goals

## Priority order

1. Near-zero idle CPU and crash-free menu bar management across macOS 14 to 27.
2. Clean script hygiene, helper property invariants, and secret-free commits.
3. Safe macOS packaging, signing, and non-intrusive visual quality.
4. Fast PR feedback across CI and CodeQL.

## Subsystem bars

- **Cross-platform hygiene:** `Scripts/check-hygiene.sh` exits `0` on Linux and macOS.
- **Script tests:** `Scripts/test_repo_hygiene.py` and `Scripts/test_script_properties.py` pass with zero failures.
- **Packaging (macOS):** `Scripts/build_app.sh` and `Scripts/build_dmg.sh` produce valid, launch-verified artifacts.

## Verification commands

- Fast hygiene (Linux and macOS): `Scripts/check-hygiene.sh`
- Hygiene unit tests: `python3 -B -m unittest Scripts/test_repo_hygiene.py`
- Script property tests: `python3 -B -m unittest Scripts/test_script_properties.py`
- Build app and DMG (macOS): `Scripts/build_app.sh` and `Scripts/build_dmg.sh`
