# Stats

macOS 27 menubar system monitor (SwiftUI, Swift 6 strict concurrency, Xcode 27.2). Spec and tickets live in `.scratch/stats-menubar/` (gitignored).

## Commands

Tools are pinned in `mise.toml` (XcodeGen 2.49.1); run `mise install` first on a fresh checkout.

- Generate project (required after any change to `project.yml` or after adding/removing source files): `xcodegen generate`
- Build: `xcodebuild build -scheme Stats -destination 'platform=macOS' -derivedDataPath build`
- Test: `xcodebuild test -scheme Stats -destination 'platform=macOS' -derivedDataPath build`
- Run (background; stop it by pid): `build/Build/Products/Debug/Stats.app/Contents/MacOS/Stats &` or `open build/Build/Products/Debug/Stats.app`

## Structure and conventions

- `project.yml` is the source of truth. `Stats.xcodeproj` and `Stats/Info.plist` are generated and gitignored; never hand-edit or commit them. Info.plist keys (e.g. `LSUIElement`) are set under `info.properties` in `project.yml`.
- `Stats/` is the app target (bundle id `com.wyattjoh.stats`, ad-hoc signed, sandbox off, `LSUIElement` so no Dock icon). `StatsTests/` is the Swift Testing unit test target, hosted in the app.
- Warnings are errors (`SWIFT_TREAT_WARNINGS_AS_ERRORS`); a build must produce zero warnings. `LM_SKIP_METADATA_EXTRACTION` is set to silence the AppIntents metadata notice.
- Tests are Swift Testing (`import Testing`, `@Test`, `#expect`). Test pure functions with fixed inputs; readers and SwiftUI are not unit tested.
- `build/` (derived data), `.scratch/` and `.claude/worktrees/` are gitignored.
