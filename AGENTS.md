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
- Launch at Login (`Stats/LaunchAtLogin.swift`) wraps `SMAppService.mainApp`; the toggle re-reads the service status whenever a menu starts tracking (`NSMenu.didBeginTrackingNotification`) and after each register/unregister, never caching. Do not call `register()` from tests or ad-hoc runs on a dev machine. Ad-hoc signing gives every rebuild a new code identity, so macOS may drop the login item or re-prompt for it after a rebuild; re-enable it in System Settings > General > Login Items, or sign with a development team to fix it.
- `build/` (derived data), `.scratch/` and `.claude/worktrees/` are gitignored.

## Metrics architecture (set by the CPU ticket; later metrics follow it)

- `Stats/Metrics/`: pure value types and functions (snapshot in, display value out, e.g. `CPUTicks` -> `CPUUsage.between`) plus `Format` (all display formatting). Unit tested with fixed inputs. No system calls.
- `Stats/Readers/`: thin readers that make one system call and return a raw snapshot (e.g. `CPUReader.read() -> CPUTicks?`). No arithmetic beyond unpacking; not unit tested.
- `Stats/MetricsStore.swift`: the one `@Observable @MainActor` store. It owns the shared 5 s timer (1 s tolerance, `.common` run loop mode so it keeps firing while the menu is open) and samples once at launch. Keep previous raw snapshots as `@ObservationIgnored` state and publish only the latest display value per metric.
- Disk (`DiskReader` -> `DiskUsage`) is sampled by `MetricsStore.sampleDisk()` at launch and on its own 60 s timer (5 s tolerance), not from `sample()`. Capacity comes from URL resource values on `/` (`volumeAvailableCapacityForImportantUsage`, so purgeable counts as free like Finder); sizes in the detail row are always decimal GB (1000-based, two decimals) like Finder, via `Format.diskDetail`.
- Network (`Stats/Readers/NetworkReader.swift`, `NetworkPathMonitor.swift`): `NWPathMonitor` picks the first available interface of the path (nil = offline) and resamples immediately when it changes. Byte counters come from the interface MIB sysctl (`CTL_NET, PF_LINK, NETLINK_GENERIC, IFMIB_IFDATA, ifindex, IFDATA_GENERAL`, 64-bit, same as `netstat -ib`). Do not switch to `NET_RT_IFLIST2` (its byte counters are truncated to 32 bits on macOS 27; verified: they wrap at 4 GiB while `netstat -ib` keeps counting) or `getifaddrs` (32-bit link data). Rate = byte delta over elapsed `ContinuousClock` time (`NetworkReading.between`); an interface change, a backwards counter or going offline resets the baseline.
- Rate fields (`Format.rateParts`/`rateField`) are 4 number characters plus a unit letter, K/M/G in powers of 1024; a value switches unit as soon as it would round to 1000 so it never needs a fourth digit. Whole numbers end in U+2008 PUNCTUATION SPACE (as wide as the decimal point). The unit letter is drawn in a monospaced face (`LabelField.unit`) because K, M and G have different proportional widths. Detail rows use full units (`Format.rateDetail`).
- `Stats/Views/`: `MenuBarLabel` (inline fields) and `MetricRows` (menu detail rows).

**Adding a metric** is four small additions:
1. Pure type + function in `Stats/Metrics/` with tests; formatting in `Format` with tests.
2. Reader in `Stats/Readers/`.
3. A property and a `sample<Metric>()` in `MetricsStore`, called from `sample()` (disk gets its own 60 s timer instead).
4. One `LabelField(symbol:value:)` in `MenuBarLabel.fields` (menubar order) and one `DetailRow` in `MetricRows`.

**Label rendering (settled).** Interpolating `Image(systemName:)` into a `Text` inside a `MenuBarExtra` label does not work: the status item shows only the text and drops the symbol. The label therefore renders its content with `ImageRenderer` into a template `NSImage` (black foreground, `isTemplate = true`, so the system tints it). Rules:
- Read store values in `MenuBarLabel.body` (the `fields` property) and pass plain strings to the rendered views; reads made inside `ImageRenderer` content are not observed and the label would never refresh.
- Values are fixed-width strings from `Format`: padding is U+2007 FIGURE SPACE and the placeholder is U+2012 FIGURE DASH, both digit-width under `.monospacedDigit()`. Never pad with a normal space or hyphen.
- Fields are separated by an HStack gap; don't add per-field widths, the strings already fix the width.

**Memory.** `MemorySnapshot` (page counts, page size, `hw.memsize`) -> `MemoryUsage` (used/total bytes, `percent`), used = (internal - purgeable + wired + compressor) pages x page size, clamped so purgeable > internal cannot underflow. `MemoryReader` keeps its own static `mach_host_self()` port. The detail row (`Format.memoryDetail`) shows binary GB (1024^3, like Activity Monitor): used with one decimal, total whole. Symbol: `memorychip`. The inline value is a `percentField`; to cross-check, compute the formula from `vm_stat` (Anonymous pages - Pages purgeable + Pages wired down + Pages occupied by compressor).

**Menu rows.** Detail rows are disabled `Button`s (`DetailRow`) in `MetricRows`; the Divider, `LaunchAtLoginToggle` and Quit stay in `StatsApp`. CPU value is nil until two samples exist and after a zero total delta; the placeholder renders as dashes.

**Verifying the label.** Run the built app in the background, then `screencapture -x -m /tmp/full.png` (main display) and crop the right end of the menubar with `sips -c 40 360 --cropOffset 0 <x> ...`. Stop only the pid you started.
