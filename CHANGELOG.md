# Changelog

## 1.0.0 (2026-12-22)


### Features

* add alert delay, notification status and launch at login to settings ([2cdb9f7](https://github.com/wyattjoh/stats/commit/2cdb9f7aa0daddd0059692bd54fb22e0680fda85))
* add app icon ([111aa5d](https://github.com/wyattjoh/stats/commit/111aa5dc5750e287ad09457867349ec81ca21b95))
* add configurable warning and critical alerts with a settings window ([df40e80](https://github.com/wyattjoh/stats/commit/df40e809b397c2f089cfebd43887f2763cb4223e))
* add Launch at Login toggle backed by SMAppService ([d81404c](https://github.com/wyattjoh/stats/commit/d81404c9ab2b2afc9b205a03934e69a587d1a135))
* compact menubar label with titles over values and short rate units ([c814c67](https://github.com/wyattjoh/stats/commit/c814c67ed65033178731ec1bacf68dd53443e2a5))
* draw stacked menubar titles in black weight ([0af0217](https://github.com/wyattjoh/stats/commit/0af021708d367b55282e4ec3936358f6ccc7b32f))
* label alerts in the menubar and open Activity Monitor from notifications ([0f0f8e5](https://github.com/wyattjoh/stats/commit/0f0f8e5c7800a6941f850b4d07a635aa53d296d1))
* notify when a metric reaches its warning or critical level ([4dd82b7](https://github.com/wyattjoh/stats/commit/4dd82b74d9e494271b1811019dcf92d4828bafb5))
* pulse critical alerts between deep and light red ([08ad780](https://github.com/wyattjoh/stats/commit/08ad780341d3e69445e39c49f6c55ad774945b90))
* redesign the settings window and add per-metric notification switches ([a2d0687](https://github.com/wyattjoh/stats/commit/a2d06873c84895c14de88bcc7fecdb5814dca76c))
* rotate menubar metric titles and tighten title spacing ([f01149e](https://github.com/wyattjoh/stats/commit/f01149e639aa3ce1fe6a707f234cdc658353044b))
* scaffold Stats menubar agent app with XcodeGen and Swift Testing ([89696e0](https://github.com/wyattjoh/stats/commit/89696e06363e0044597cd4e0ecc2e885a6e77550))
* show alerts as tall one-line cards with optional hazard stripes ([0cf7e7d](https://github.com/wyattjoh/stats/commit/0cf7e7d6c501701a118c03dcf89b312a4021c0a5))
* show boot disk usage in the menubar and menu ([3662159](https://github.com/wyattjoh/stats/commit/36621592c5a4ed8d45f8f7bde20be14f56900462))
* show default-route network throughput in the menubar and menu ([37acb51](https://github.com/wyattjoh/stats/commit/37acb51226bf1daba4ee8e282ca94d3846d39041))
* show live system-wide CPU usage in the menubar and menu ([06af5d1](https://github.com/wyattjoh/stats/commit/06af5d11bbc3a4680e454a12f0bd529be901ec48))
* show memory used in the menubar and menu ([29630d1](https://github.com/wyattjoh/stats/commit/29630d12f1a9d0486b65ab41df50fdc4e58bf727))
* shrink and tighten stacked titles against their values ([c30abe5](https://github.com/wyattjoh/stats/commit/c30abe58b9e9ae8055113f3f63ae5eafde81de9d))
* stack menubar title letters and network rates vertically ([5e52c97](https://github.com/wyattjoh/stats/commit/5e52c978cadff1380b623141c8d174d3a27f733a))
* title menubar fields with text and show rates in B/s units ([e736aad](https://github.com/wyattjoh/stats/commit/e736aad05d5860c4f77e3c5f1696d59ad00ec9a7))


### Bug Fixes

* address CPU review (host port reuse, consistent CPU split, fixed label scale) ([b5d9639](https://github.com/wyattjoh/stats/commit/b5d9639f6dfaf206da2f030cb42a4a517aad3021))
* always show disk sizes in decimal GB with two decimals ([4e6e7e6](https://github.com/wyattjoh/stats/commit/4e6e7e60847a3ab52998f72f227583994c0ccc35))
* bring the settings window to the front when it opens ([c7f0016](https://github.com/wyattjoh/stats/commit/c7f001683fae89459f7880a5b0d72e801721c419))
* keep the settings window's traffic lights visible ([61a6400](https://github.com/wyattjoh/stats/commit/61a6400ddf3094ed2872a952833d9e1ef9f22241))
* never skip the offline transition in the network sample gap check ([9b13980](https://github.com/wyattjoh/stats/commit/9b13980daf95e5b8a46b19deb50c3cd78862fc34))


### Reverts

* flash critical alerts instead of fading ([7ce67bd](https://github.com/wyattjoh/stats/commit/7ce67bd867e70e9edaff3161590d948077d9d3e7))
