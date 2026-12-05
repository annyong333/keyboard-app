# keyboard-app

An iPhone keyboard that learns where you actually tap. See `docs/PLAN.md`.

- The Xcode project is generated from `project.yml` by [XcodeGen](https://github.com/yonaskolb/XcodeGen) (no Mac needed in the repo).
- `.github/workflows/ci.yml` compiles the app + keyboard extension on a macOS runner on every push to `main`.
- `.github/workflows/testflight.yml` (manual) archives, signs and uploads to TestFlight once Apple secrets are set.
