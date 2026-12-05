# Keyboard App — Plan

Findings carried over from Bill's "iOS keyboard tap calibration" chat on claude.ai (via `SETUP-PLAN.md`).

## Goal

An iPhone keyboard that learns where Bill actually taps and adjusts key hit zones, plus better autocorrect and automatic space insertion (example of what to fix: "writingonthis").

## Tap data (549 taps)

- 88% accuracy.
- Taps land about 10 pt low on average, about 13 pt on the right half vs 6 pt on the left; "o" is worst at about 21 pt low.
- Bottom-row letters sometimes register as space; the space bar itself is hit reliably.
- Shifting hit zones up 8 pt raised accuracy to about 92% in re-scoring.

## Approach

- Learned per-key tap zones, probabilistic letter scoring, automatic space insertion.
- Current keyboards: Hex (open source) and Gboard. Hex's adaptive touch changes autocorrect guesses, not hit zones.
- Tap Drift Test page (published artifact) can collect more calibration data.

## Build target

Native Swift keyboard extension (custom keyboards must be native). No Mac, so build with GitHub Actions on a macOS runner and upload to TestFlight.

## Milestones

1. A minimal keyboard extension that types letters, builds in Actions, and installs via TestFlight.
2. Per-key offset learning using the drift data.
