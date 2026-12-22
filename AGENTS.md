# Stats

macOS 27 menubar system monitor (SwiftUI, Swift 6 strict concurrency, Xcode 27.2). Spec and tickets live in `.scratch/stats-menubar/` (gitignored).

## Commands

Tools are pinned in `mise.toml` (XcodeGen 2.49.1); run `mise install` first on a fresh checkout.

- Generate project (required after any change to `project.yml` or after adding/removing source files): `xcodegen generate`
- Build: `xcodebuild build -scheme Stats -destination 'platform=macOS' -derivedDataPath build`
- Test: `xcodebuild test -scheme Stats -destination 'platform=macOS' -derivedDataPath build`
- Run (background; stop it by pid): `build/Build/Products/Debug/Stats.app/Contents/MacOS/Stats &` or `open build/Build/Products/Debug/Stats.app`

## After merging to main

When the user has approved merging a finished branch into local `main`, also push `main` to GitHub without asking again: scan the new commits for secrets, then `git push origin main` (never force). This exception covers `main` in this repository only. Then remove the merged worktree, and check that the Release workflow run passes.

Merging the release pull request publishes a release, so that always needs the user's explicit approval.

## After publishing a release

`/Applications/Stats.app` is the published build, not a local one: its Developer ID signature stays the same between versions, so macOS keeps Launch at Login and notification permission. Once the release has its disk image, replace the installed app without asking again:

1. `gh release download v<version> -D .scratch/release-<version>`, then check `shasum -c SHA256SUMS`, `xcrun stapler validate` and `spctl --assess --type open --context context:primary-signature` on the disk image. If any fails, stop and leave the installed app alone.
2. Mount it with `hdiutil attach -nobrowse -readonly -mountpoint <dir>`.
3. Quit the running Stats (`/Applications/Stats.app`) and any debug copy you started, by pid.
4. Move `/Applications/Stats.app` to `.scratch/Stats-previous-<timestamp>.app` as the rollback copy, then `ditto` the app from the image to `/Applications/Stats.app` and detach the image. Don't copy over the old bundle in place.
5. `open -g /Applications/Stats.app`, and check that it is the only Stats running, that its version is right and that its menubar item shows up.
6. Fast-forward local `main` to pick up the release commit.

## Releases

`.github/workflows/release.yml` publishes a notarized disk image to GitHub (`wyattjoh/stats`, public).

- Release Please reads the Conventional Commits on `main` and keeps a release pull request open. Merging it bumps `MARKETING_VERSION` in `project.yml` (keep its `x-release-please-version` comment), updates `CHANGELOG.md` and `.release-please-manifest.json`, tags `v<version>` and creates the release. The same run then attaches `Stats-<version>-arm64.dmg` and `SHA256SUMS`.
- `scripts/package-release.sh [DIST] [VERSION]` does the packaging and also runs locally; without a Developer ID certificate and notary key the image is ad hoc signed, for testing only. A release fails rather than ship an image that isn't notarized; add the missing secret, then use "Re-run failed jobs".
- Repository secrets: `SIGNING_P12_BASE64` and `SIGNING_P12_PASSWORD` (a "Developer ID Application" certificate with its key), `NOTARY_KEY_P8`, `NOTARY_KEY_ID` and `NOTARY_ISSUER_ID` (an App Store Connect team API key).
- `.github/workflows/test.yml` runs the tests on pull requests and at the start of every Release run; a failure stops the run before a release is created. Release Please's own pull requests don't trigger it (GitHub starts no workflows for `GITHUB_TOKEN` events), so their code is tested once merged.
- Running the workflow by hand is a dry run that publishes nothing. Never test it by creating a tag or release.
- The macOS jobs run on GitHub's `xcode-27` image with Xcode 27.2; change `DEVELOPER_DIR` in both workflows when moving to a newer Xcode.

## Structure and conventions

- App icon: `icons/icon.png` is the 1024 px master; `Stats/Assets.xcassets/AppIcon.appiconset` holds the sizes resized from it with ImageMagick (`ASSETCATALOG_COMPILER_APPICON_NAME: AppIcon` in `project.yml`). Regenerate every size when the master changes.
- `project.yml` is the source of truth. `Stats.xcodeproj` and `Stats/Info.plist` are generated and gitignored; never hand-edit or commit them. Info.plist keys (e.g. `LSUIElement`) are set under `info.properties` in `project.yml`.
- `Stats/` is the app target (bundle id `com.wyattjoh.stats`, ad-hoc signed, sandbox off, `LSUIElement` so no Dock icon). `StatsTests/` is the Swift Testing unit test target, hosted in the app.
- Warnings are errors (`SWIFT_TREAT_WARNINGS_AS_ERRORS`); a build must produce zero warnings. `LM_SKIP_METADATA_EXTRACTION` is set to silence the AppIntents metadata notice.
- Tests are Swift Testing (`import Testing`, `@Test`, `#expect`). Test pure functions with fixed inputs; readers and SwiftUI are not unit tested. The one exception is `AppConfigurationTests`, a smoke test of the built bundle's identifier and `LSUIElement`.
- Launch at Login (`Stats/LaunchAtLogin.swift`) wraps `SMAppService.mainApp` (`StatsApp` owns the model so view re-creation never builds another); the toggle is in the settings window and re-reads the service status whenever a menu starts tracking (`NSMenu.didBeginTrackingNotification`), when the app becomes active and after each register/unregister, never caching. Do not call `register()` from tests or ad-hoc runs on a dev machine. Ad-hoc signing gives every rebuild a new code identity, so macOS may drop the login item or re-prompt for it after a rebuild; re-enable it in System Settings > General > Login Items. The installed app is the signed release, so this affects local builds only.
- `build/` (derived data), `.scratch/` and `.claude/worktrees/` are gitignored.

## Metrics architecture (set by the CPU ticket; later metrics follow it)

- `Stats/Metrics/`: pure value types and functions (snapshot in, display value out, e.g. `CPUTicks` -> `CPUUsage.between`) plus `Format` (all display formatting). Every decision about what to show, including when to skip or reset a sample, lives here. Unit tested with fixed inputs. No system calls.
- `Stats/Readers/`: thin readers that make the system calls for one metric and return a raw snapshot (e.g. `CPUReader.read() -> CPUTicks?`). Only unpacking and summing (e.g. ticks across cores): no rates, percentages or other decisions. Not unit tested. Mach readers take the host port from `MachHost.port` (taken once: every `mach_host_self()` call adds a port reference that would leak per sample). `NetworkPathMonitor` is the one stateful observer here: it holds an `NWPathMonitor` and reports the measured interface under a lock.
- `Stats/MetricsStore.swift`: the one `@Observable @MainActor` store. `start()` samples every metric once, starts the path monitor and schedules the timers: a shared 5 s timer for CPU, memory and network and a 60 s timer for disk (tolerances 1 s and 5 s, `.common` run loop mode so they keep firing while the menu is open). Keep previous raw snapshots as `@ObservationIgnored` state and publish only the latest display value per metric. The store holds no policy: it passes the previous state to a pure function and stores the result.
- Disk (`DiskReader` -> `DiskUsage`) is sampled by `MetricsStore.sampleDisk()` at launch and on its own 60 s timer (5 s tolerance), not from `sample()`. Capacity comes from URL resource values on `/` (`volumeAvailableCapacityForImportantUsage`, so purgeable counts as free like Finder); sizes in the detail row are always decimal GB (1000-based, two decimals) like Finder, via `Format.diskDetail`.
- Network (`Stats/Readers/NetworkReader.swift`, `NetworkPathMonitor.swift`): `NWPathMonitor` picks the first available interface of the path (nil = offline) and resamples immediately when it changes. Byte counters come from the interface MIB sysctl (`CTL_NET, PF_LINK, NETLINK_GENERIC, IFMIB_IFDATA, ifindex, IFDATA_GENERAL`, 64-bit, same as `netstat -ib`). Do not switch to `NET_RT_IFLIST2` (its byte counters are truncated to 32 bits on macOS 27; verified: they wrap at 4 GiB while `netstat -ib` keeps counting) or `getifaddrs` (32-bit link data). Rate = byte delta over elapsed `ContinuousClock` time (`NetworkReading.between`); an interface change, a backwards counter or going offline resets the baseline. `NetworkSampling.next` (tested) holds the rest of the policy and returns the reading plus the new `NetworkBaseline` (counters and instant), or nil to skip: a sample of the same interface less than 1 s after the last is skipped without reading (a path-change sample can land next to a timer tick, and dividing by a few milliseconds shows a spike; going offline and interface changes are never skipped), and an interface whose counters cannot be read is `.measuring`, not `.offline`. The store also samples network from the path-monitor callback, not only from `sample()`.
- Memory (`MemoryReader` -> `MemoryUsage`): `MemorySnapshot` (page counts, page size, `hw.memsize`) -> `MemoryUsage` (used/total bytes, `percent`), used = (internal - purgeable + wired + compressor) pages x page size, clamped so purgeable > internal cannot underflow. The detail row (`Format.memoryDetail`) shows binary GB (1024^3, like Activity Monitor): used with one decimal, total whole. Symbol: `memorychip`. The inline value is a `percent`; to cross-check, compute the formula from `vm_stat` (Anonymous pages - Pages purgeable + Pages wired down + Pages occupied by compressor).
- Inline rates (`Format.rate`) are at most four characters with a one-letter unit, K/M/G in powers of 1024: K is whole, M and G show one decimal below 10; a value switches unit as soon as it would round to 1000 so it never needs a fourth digit. Detail rows use full units (`Format.rateDetail`).
- `Stats/Views/`: `MenuBarLabel` (inline fields), `MetricRows` (menu detail rows) and `AlertSettingsView` (the settings window, plus the `SettingsButton` that opens it).

**Alerts.** Each percentage metric has a warning and a critical level that can be switched off separately. `AlertThresholds.level(for:)` (`Stats/Metrics/`, tested) decides the level from the rounded, displayed percentage, and keeps warning below critical by pushing the other level along. `AlertSettings` saves each metric's thresholds as JSON under its own user defaults key (`alerts.<AlertMetric raw value>`; never rename a raw value). `SustainedAlert` (`Stats/Metrics/`, tested) then holds a rise back until it has lasted for the user's `AlertDelay` (default none; falls apply at once). `AlertMonitor` combines store and settings through `withObservationTracking`, publishes the resulting levels, re-evaluates on a one-shot timer when a waiting level is due (an unchanged metric triggers no observation), and runs the 0.5 s flash timer only while something is critical; with Reduce Motion on, critical stays solid red. Defaults: CPU off, memory 80/90, disk 90/95. The debug build shares the installed app's bundle id and so its saved settings; to try alerts without changing them, pass `-alerts.memory '<hex of the JSON>'` as a launch argument.

**Alert notifications.** `NotificationPermission` reads whether macOS allows them, and the settings window shows a notice only when it doesn't and some metric wants them. Each metric can turn them off (`AlertThresholds.notifies`; settings saved without it decode as on). `AlertHistory` (`Stats/Metrics/`, tested) decides when to notify: on each rise to a higher level, and for the same alert again only after the lower level has held for 5 minutes. `AlertNotifier` posts through `UNUserNotificationCenter`, one identifier per metric so critical replaces the warning; only critical plays a sound. Clicking a notification opens Activity Monitor. macOS asks for permission on the first alert. `StatsApp` passes no notifier under unit tests, which are hosted in the app.

**Settings window.** It is a `Window` scene with `.defaultLaunchBehavior(.suppressed)`, so it opens only from the menu. `SettingsButton` also brings it to the front: macOS can ignore an `LSUIElement` app's activation request and leave the window behind the active app's, so the button floats the window for 0.3 s and then returns it to the normal level. `AlertSettingsView` shows the app icon and version on the left and one card per metric on the right, then Appearance with a live `AlertCard` preview, and General (alert delay, Launch at Login). `ThresholdBar` draws the zones, the current reading and the draggable thumbs; the steppers carry the same values for keyboard and VoiceOver. The title bar is hidden (`.hiddenTitleBar`; it still insets the content by 32 pt, which serves as the top margin); the traffic lights stay visible, since they are the obvious way to close the window.

**Adding a metric** is four small additions:
1. Pure type + function in `Stats/Metrics/` with tests; formatting in `Format` with tests.
2. Reader in `Stats/Readers/`.
3. A property and a `sample<Metric>()` in `MetricsStore`, called from `sample()` (disk gets its own 60 s timer instead; network is also sampled from the path-monitor callback).
4. One `percentField` in `MenuBarLabel.percents` (menubar order) for a percentage metric, or one `LabelField` in `rates` for a rate, and one `DetailRow` in `MetricRows`. A percentage metric also needs an `AlertMetric` case, which the compiler then requires in `MetricsStore.percent(of:)`, the default thresholds and the name.

**Label rendering (settled).** Each percentage is a small text title (`CPU`, `MEM`, `SSD`) above its value, and the network rates are stacked in one column, upload (↑) above download (↓); everything is left-aligned. No SF Symbols: interpolating `Image(systemName:)` into a `Text` inside a `MenuBarExtra` label does not work (the status item shows only the text). The label renders its content with `ImageRenderer` into a template `NSImage` (black foreground, `isTemplate = true`, so the system tints it). A template can only be one colour, so while any metric has an alert the image is not a template: text is black or white by `colorScheme`, and each metric with an alert is drawn as an `AlertCard`: `WARNING SSD 81%` on one line in tall compressed capitals, black on yellow, or for critical flashing between white on red and bare red text. The card was picked from variants kept on branches `wyattjoh/stats-highlight-prototype` and `wyattjoh/stats-alert-word-prototype`. The layout was picked from ten prototyped variants, kept on branch `wyattjoh/stats-label-prototype`. Rules:
- Read store values in `MenuBarLabel.body` (the `fields` property) and pass plain strings to the rendered views; reads made inside `ImageRenderer` content are not observed and the label would never refresh.
- `Format` returns unpadded values; the view fixes the width by drawing each value in a `Slot`, sized by a hidden template of the widest value (`Format.percentTemplate`, `Format.rateTemplate`) with the text left-aligned. The placeholder is U+2012 FIGURE DASH, digit-width under `.monospacedDigit()`. Tests check no value renders wider than its template.
- The lit and unlit halves of a critical flash have the same width, so the item never jitters while flashing. Hazard stripes on the card's left edge are optional (`AlertSettings.showsStripes`, off by default, in the settings window under Appearance).
- Percentage fields and the rate column are separated by an HStack gap; don't add other per-field widths.

**Menu rows.** Detail rows are disabled `Button`s (`DetailRow`) in `MetricRows`; the Divider, `SettingsButton` and Quit stay in `StatsApp`. CPU value is nil until two samples exist, after a zero total delta and when any counter goes backwards; the placeholder renders as dashes.

**Verifying the label.** Run the built app in the background, then `screencapture -x -m /tmp/full.png` (main display) and crop the right end of the menubar with `sips -c 40 360 --cropOffset 0 <x> ...`. Stop only the pid you started.
