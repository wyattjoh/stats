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
- Tests are Swift Testing (`import Testing`, `@Test`, `#expect`). Test pure functions with fixed inputs; readers and SwiftUI are not unit tested. The one exception is `AppConfigurationTests`, a smoke test of the built bundle's identifier and `LSUIElement`.
- Launch at Login (`Stats/LaunchAtLogin.swift`) wraps `SMAppService.mainApp` (`StatsApp` owns the model so view re-creation never builds another); the toggle re-reads the service status whenever a menu starts tracking (`NSMenu.didBeginTrackingNotification`) and after each register/unregister, never caching. Do not call `register()` from tests or ad-hoc runs on a dev machine. Ad-hoc signing gives every rebuild a new code identity, so macOS may drop the login item or re-prompt for it after a rebuild; re-enable it in System Settings > General > Login Items, or sign with a development team to fix it.
- `build/` (derived data), `.scratch/` and `.claude/worktrees/` are gitignored.

## Metrics architecture (set by the CPU ticket; later metrics follow it)

- `Stats/Metrics/`: pure value types and functions (snapshot in, display value out, e.g. `CPUTicks` -> `CPUUsage.between`) plus `Format` (all display formatting). Every decision about what to show, including when to skip or reset a sample, lives here. Unit tested with fixed inputs. No system calls.
- `Stats/Readers/`: thin readers that make the system calls for one metric and return a raw snapshot (e.g. `CPUReader.read() -> CPUTicks?`). Only unpacking and summing (e.g. ticks across cores): no rates, percentages or other decisions. Not unit tested. Mach readers take the host port from `MachHost.port` (taken once: every `mach_host_self()` call adds a port reference that would leak per sample). `NetworkPathMonitor` is the one stateful observer here: it holds an `NWPathMonitor` and reports the measured interface under a lock.
- `Stats/MetricsStore.swift`: the one `@Observable @MainActor` store. `start()` samples every metric once, starts the path monitor and schedules the timers: a shared 5 s timer for CPU, memory and network and a 60 s timer for disk (tolerances 1 s and 5 s, `.common` run loop mode so they keep firing while the menu is open). Keep previous raw snapshots as `@ObservationIgnored` state and publish only the latest display value per metric. The store holds no policy: it passes the previous state to a pure function and stores the result.
- Disk (`DiskReader` -> `DiskUsage`) is sampled by `MetricsStore.sampleDisk()` at launch and on its own 60 s timer (5 s tolerance), not from `sample()`. Capacity comes from URL resource values on `/` (`volumeAvailableCapacityForImportantUsage`, so purgeable counts as free like Finder); sizes in the detail row are always decimal GB (1000-based, two decimals) like Finder, via `Format.diskDetail`.
- Network (`Stats/Readers/NetworkReader.swift`, `NetworkPathMonitor.swift`): `NWPathMonitor` picks the first available interface of the path (nil = offline) and resamples immediately when it changes. Byte counters come from the interface MIB sysctl (`CTL_NET, PF_LINK, NETLINK_GENERIC, IFMIB_IFDATA, ifindex, IFDATA_GENERAL`, 64-bit, same as `netstat -ib`). Do not switch to `NET_RT_IFLIST2` (its byte counters are truncated to 32 bits on macOS 27; verified: they wrap at 4 GiB while `netstat -ib` keeps counting) or `getifaddrs` (32-bit link data). Rate = byte delta over elapsed `ContinuousClock` time (`NetworkReading.between`); an interface change, a backwards counter or going offline resets the baseline. `NetworkSampling.next` (tested) holds the rest of the policy and returns the reading plus the new `NetworkBaseline` (counters and instant), or nil to skip: a sample of the same interface less than 1 s after the last is skipped without reading (a path-change sample can land next to a timer tick, and dividing by a few milliseconds shows a spike; going offline and interface changes are never skipped), and an interface whose counters cannot be read is `.measuring`, not `.offline`. The store also samples network from the path-monitor callback, not only from `sample()`.
- Memory (`MemoryReader` -> `MemoryUsage`): `MemorySnapshot` (page counts, page size, `hw.memsize`) -> `MemoryUsage` (used/total bytes, `percent`), used = (internal - purgeable + wired + compressor) pages x page size, clamped so purgeable > internal cannot underflow. The detail row (`Format.memoryDetail`) shows binary GB (1024^3, like Activity Monitor): used with one decimal, total whole. Symbol: `memorychip`. The inline value is a `percentField`; to cross-check, compute the formula from `vm_stat` (Anonymous pages - Pages purgeable + Pages wired down + Pages occupied by compressor).
- Rate fields (`Format.rateParts`) are 4 number characters plus a 4-character unit (` B/s`, `KB/s`, `MB/s`, `GB/s`, powers of 1024): B/s is whole, the others use one decimal below 100; a value switches unit as soon as it would round to 1000 so it never needs a fourth digit. Whole numbers end in U+2008 PUNCTUATION SPACE (as wide as the decimal point). The unit is drawn in a monospaced face (`LabelField.unit`) so every unit has the same width. Detail rows use `Format.rateDetail`.
- `Stats/Views/`: `MenuBarLabel` (inline fields) and `MetricRows` (menu detail rows).

**Adding a metric** is four small additions:
1. Pure type + function in `Stats/Metrics/` with tests; formatting in `Format` with tests.
2. Reader in `Stats/Readers/`.
3. A property and a `sample<Metric>()` in `MetricsStore`, called from `sample()` (disk gets its own 60 s timer instead; network is also sampled from the path-monitor callback).
4. One `LabelField` in `MenuBarLabel.percents` (menubar order) for a percentage metric, or in `rates` via `rateField(title:_:)` (which sets `unit`) for a rate, and one `DetailRow` in `MetricRows`.

**Label rendering (settled).** Fields are titled with short text, not SF Symbols: `CPU`, `MEM` and `SSD` are drawn small with upright letters stacked top to bottom (`StackedTitle`, 7 pt black weight in 5.75 pt cells), 1 pt from the value; the view left-aligns the percentage against its title inside the fixed-width slot, so the padding slack falls after the `%`. The network rates are stacked in one column in a smaller font, upload (↑) above download (↓). Interpolating `Image(systemName:)` into a `Text` inside a `MenuBarExtra` label does not work: the status item shows only the text and drops the symbol. The label therefore renders its content with `ImageRenderer` into a template `NSImage` (black foreground, `isTemplate = true`, so the system tints it). Rules:
- Read store values in `MenuBarLabel.body` (the `fields` property) and pass plain strings to the rendered views; reads made inside `ImageRenderer` content are not observed and the label would never refresh.
- Values are fixed-width strings from `Format`: padding is U+2007 FIGURE SPACE and the placeholder is U+2012 FIGURE DASH, both digit-width under `.monospacedDigit()`. Never pad with a normal space or hyphen.
- Percentage fields and the rate column are separated by an HStack gap; don't add per-field widths, the strings already fix the width.

**Menu rows.** Detail rows are disabled `Button`s (`DetailRow`) in `MetricRows`; the Divider, `LaunchAtLoginToggle` and Quit stay in `StatsApp`. CPU value is nil until two samples exist, after a zero total delta and when any counter goes backwards; the placeholder renders as dashes.

**Verifying the label.** Run the built app in the background, then `screencapture -x -m /tmp/full.png` (main display) and crop the right end of the menubar with `sips -c 40 360 --cropOffset 0 <x> ...`. Stop only the pid you started.
