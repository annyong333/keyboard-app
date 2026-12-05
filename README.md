# keyboard-app

An iPhone keyboard that learns where you actually tap. See `docs/PLAN.md`.

- The Xcode project is generated from `project.yml` by [XcodeGen](https://github.com/yonaskolb/XcodeGen) (no Mac needed in the repo).
- `.github/workflows/ci.yml` compiles the app + keyboard extension on a macOS runner on every push to `main`.
- `.github/workflows/testflight.yml` (manual) archives, signs and uploads to TestFlight once Apple secrets are set.

## Web lab (`web/`)

`web/tap-keyboard-lab.html` is a browser prototype of the learning keyboard, published as a private claude.ai artifact
(https://claude.ai/artifact/8uLTvJ93TRTysGYCtx52vx). It learns per-key tap offsets with recency weighting and scores every
practice tap three ways (standard keyboard, learned zones, learned zones + letter prediction) *before* learning from it.
`web/tools/bigrams.py` builds the letter-pair table it embeds.
