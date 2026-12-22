<img src="icons/icon.png" alt="" width="96">

# Stats

A small macOS menubar app that shows CPU, memory, disk and network use at a glance, and warns you when something runs high.

- **Menubar:** CPU, memory and SSD percentages, plus upload and download speeds. Click it for the details.
- **Alerts:** set a warning (yellow) and a critical (flashing red) level for each percentage, or turn either off. By default, memory warns at 80% and disk at 90%, and CPU alerts are off.
- **Notifications:** optional for each metric. Clicking one opens Activity Monitor.
- **Private:** everything is measured on your Mac. Stats makes no network requests.

## Install

You need macOS 27 or later on a Mac with Apple silicon.

1. Download the `.dmg` from the [latest release](https://github.com/wyattjoh/stats/releases/latest).
2. Open it and drag **Stats** into **Applications**.
3. Open Stats. It appears in the menubar, not the Dock.

To start it automatically, choose **Settings…** from its menu and turn on **Launch at Login**.

Releases are signed and notarized by Apple. Stats doesn't update itself: to update, quit it and install the new version the same way.

## Build from source

You need Xcode 27.2 and [mise](https://mise.jdx.dev), which installs [XcodeGen](https://github.com/yonaskolb/XcodeGen).

```sh
mise install
xcodegen generate
xcodebuild build -scheme Stats -destination 'platform=macOS' -derivedDataPath build
open build/Build/Products/Debug/Stats.app
```

Run the tests with `xcodebuild test` and the same options. [AGENTS.md](AGENTS.md) describes how the code is organized.

## Releases

Commits follow [Conventional Commits](https://www.conventionalcommits.org/). [Release Please](https://github.com/googleapis/release-please) turns them into a release pull request with the next version number and [changelog](CHANGELOG.md) entries. Merging it publishes the release, and GitHub Actions builds, signs and notarizes the disk image.

## License

[MIT](LICENSE)
