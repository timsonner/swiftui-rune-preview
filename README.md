# swiftui-rune-preview

Linux previewer for SwiftUI views. SwiftUILinux evaluates a view tree into scene JSON. It does not draw. The `swiftui-preview` host loads that JSON through a C ABI and draws it with Rune.

License: MIT. Copyright (c) 2026 Tim Sonner.

## Layout

- `Sources/SwiftUILinux` is the SwiftPM target named `SwiftUI` (module `SwiftUI` on Linux).
- `Sources/MapKitStub`, `Sources/CoreLocationStub`, `Sources/CombineStub`, `Sources/UIKitStub`, and `Sources/CoreGraphicsStub` are Linux stand-ins so those imports compile. Map renders as a labeled placeholder. `import Observation` uses the Swift toolchain module, which SwiftUI also re-exports.
- `.agents/skills/add-swiftui-component/SKILL.md` is the pipeline for adding another view, modifier, control, or stub.
- `Sources/PreviewRuntime` exports preview ABI version 1: `preview_abi_version`, `preview_create`, `preview_render`, `preview_event`, `preview_state`, `preview_restore`, `preview_shutdown`, `preview_free`.
- `Sources/SwiftUIMacros` implements `#Preview`. One `#Preview` per Swift file. The macro registers the body with `PreviewCatalog` at image load. Declaration macros cannot introduce arbitrary names at file scope (MEASURED, Swift 6.3.3), so the expansion uses one fixed registration.
- The `PreviewStack` product is one dynamic library containing SwiftUI, PreviewRuntime, MapKit, and CoreLocation. Guest libraries link that single image so a reload does not construct a second copy of the SwiftUI module.
- `Samples/ClearAirLike`, `Samples/ClearAirLikeMap`, and `Samples/ComponentGallery` are fixture packages.
- `host/` is the Rust binary. Rune is pinned to git rev `054c42a854eee9f7fe5caae44c1cc75b1b078b7d`. `rust-toolchain.toml` pins Rust 1.99.1.

## Commands

```bash
export PATH="/opt/swift/usr/bin:$PATH"
cargo build --manifest-path host/Cargo.toml
./host/target/debug/swiftui-preview Samples/ClearAirLike \
  --png out.png --tree out.json --size 393x852 --scale 2 --theme light
```

With no `--png`, `--tree`, or `--dump-scene`, the process opens a window. The window is the device frame plus a 40 pt toolbar: preview name, light/dark chip, Dynamic Type chip, and reload status. A build failure keeps the last scene and draws the diagnostics over it.

`--theme dark` switches the semantic palette. `--dump-scene` prints the guest JSON. `--script FILE.json` applies guest events before the snapshot or the window. A failed `swift build` in headless mode exits nonzero, prints diagnostics to stderr, and writes `.preview/last-error.txt`.

`swiftui-preview init <app package>` writes `<app>/.preview/Package.swift`. It symlinks the app's Swift sources and depends on this checkout. It does not edit the app manifest. Tests directories are not included.

### Script file

A JSON array, one object, or `{"events":[...]}`. Each step has `type` plus either `id` or `kind` and `label`.

- `tap` on a `button` or `navlink`. `label` matches descendant text.
- `setText` or `type` on a `textfield`. `text` is the new value.
- `navPop` on the navigation stack. `dismissSheet` closes a sheet.
- `setBool`, `select`, and `env` (`colorScheme`, `dynamicType`) are the same events the window sends.

### Reload

Saving a `.swift` file under the package schedules a build after 150 ms. The host copies `libPreviewGuest.so` to `.preview/guest-<n>.so` with a new `n` and `dlopen`s that path. It does not `dlclose`. The previous guest exports primitive `@State` (`Bool`, `Int`, `Double`, `String`, optional of those, and `RawRepresentable` where the raw value is `String` or `Int`). The next guest restores matching keys. `@Observable` instances reset on reload. `.preview/live.json` records the pid, guest index, theme, error text, and last scene. Writing `.preview/inject.json` applies one script event without a rebuild.

## MEASURED on this VM (2026-12-19)

This run is Ubuntu 24.04.5 LTS, x86_64, no `/dev/dri`, `DISPLAY=:1`. Swift 6.3.3 (`swift-6.3.3-RELEASE`) is at `/opt/swift`, target `x86_64-unknown-linux-gnu`. `rustc 1.99.1`. `mesa-vulkan-drivers` is installed and `/usr/share/vulkan/icd.d/lvp_icd.json` exists. `libxkbcommon0`, `libwayland-client0`, and Xvfb are installed.

- Rune rev `054c42a` builds as a Cargo git dependency of `host/`. Headless `--snap` writes a PNG through lavapipe (`VK_ICD_FILENAMES` and `VK_DRIVER_FILES` point at `lvp_icd.json`).
- Separate dynamic products for SwiftUI, PreviewRuntime, and MapKit each contained a full copy of the SwiftUI module (MEASURED: `nm -D` showed `PreviewCatalog.factories` defined in all three, and none of those libraries `NEEDED` `libSwiftUI.so`). The guest registered the preview in one copy and `preview_create` read another, so the scene was `kind: empty`. `PreviewStack` is one dynamic product. After that change, `nm` shows a single `PreviewCatalog.factories`, the guest `NEEDED` list includes `libPreviewStack.so`, and the ClearAirLike scene contains the text field, `ClearAir`, and a button.
- `dlopen` of two copies of the same guest file (`RTLD_LOCAL` after `libPreviewStack.so` with `RTLD_GLOBAL`) both registered and `preview_render` returned the ClearAirLike scene. MEASURED with Python `ctypes` on `/tmp/guest-a.so` and `/tmp/guest-b.so`.
- A shared SwiftPM `--build-path` reused another package's `libPreviewGuest.so`, so a syntax error in a fresh package still exited 0. Each package now builds in its own `.preview/guest-build`.
- `swift build` and `swift test` pass, including primitive `@State` restore and the ABI state symbols.
- `Samples/ClearAirLike` (`import SwiftUI`), `Samples/ClearAirLikeMap` (`import MapKit`), and `Samples/ComponentGallery` compile as package targets.
- `scripts/acceptance.sh` exited 0. Light and dark snaps are 786x1704 with 13 sampled colors and different bytes. The tree contains `ClearAir`, a text node, and a button. `--script` flips Star to Starred, writes `nampa` into the search field, pushes Harbor, and pops back to ClearAir. A second headless load of an edited title used `guest-2.so` after `guest-1.so`. The live window kept the same pid, kept `Starred` across an edit of the navigation title, increased the guest index, and after a syntax error kept that scene under an error string that matches `file:line:column`.
- `Samples/ComponentGallery` light and dark snaps are 786x1704 with 22 sampled colors. The gallery tree contains `slider`, `stepper`, `secureField`, `tabView`, and `Gallery`. A stepper tap raised the value from 2 to 3.
- SwiftPM package identity for a path dependency is the directory name, not the manifest `name`.
- `swiftui-preview init` on a local copy of `timsonner/clearair-ios` at `345aeee` (file contents read through the GitHub API; the app repo was not modified and was not cloned) writes one SwiftPM target per directory under `Sources/`. ClearAir depends on ClearAirAPI. MEASURED: `swift build` of that manifest fails. Putting both trees in one target fails first on `import ClearAirAPI`. With separate targets, SwiftUI's `@_exported import Foundation` supplies `Date`, `URL`, and `Bundle`. The build still fails on `@Observable`, `App`, `Scene`, `WindowGroup`, `ButtonStyle`, `ToolbarContent`, `CLLocationManager`, `Color.teal`, `Image` asset lookup, `Menu`, `ShareLink`, `ContentUnavailableView`, `LabeledContent`, and `Link`.

## UNVERIFIED

- Whether Rune's CpuPainter path is what `--snap` uses when lavapipe is absent. This VM has lavapipe.
- Paint order of overlapping ZStack children. The host puts the first child in flow and later children at `absolute(0, 0)`.
- A reload under 3 seconds on a cold SwiftPM cache. Warm incremental rebuilds are what `scripts/acceptance.sh` times when it edits a title.
- Pixel match with Apple SwiftUI, SF Pro, or SF Symbols. The symbol SVGs under `host/assets/symbols` are original geometry.

`scripts/acceptance.sh` runs the Swift tests, Rust fmt, clippy, unit tests, both theme snaps, the syntax-error check, scripted tap / text / navigation, the guest index check, and a live reload under the current display.
