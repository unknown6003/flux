# Flux

macOS menu bar manager built with SwiftPM (macOS 14+, zero-polling idle design).

## Checks

- Fast cross-platform hygiene: `Scripts/check-hygiene.sh`
- Hygiene unit tests: `Scripts/test_repo_hygiene.py`
- Script helper property tests: `Scripts/test_script_properties.py`
- Build and packaging (macOS): `Scripts/build_app.sh` and `Scripts/build_dmg.sh`

## Lessons
- [ops] Run `Scripts/check-hygiene.sh` before every commit; keep scripts syntactically valid and free of secrets or bytecode.
- [perf] Keep idle CPU near zero; react to user events instead of polling or redrawing with ScreenCaptureKit.
- [host-ops] Never hijack the user's mouse cursor during automated menu bar or probe runs on macOS.
- [ui] Inspect real rendered light and dark screenshots before approving settings or drawer changes.
