# swiftui-rune-preview

Linux previewer for SwiftUI views. SwiftUILinux evaluates a view tree into scene JSON. It does not draw. The `swiftui-preview` host loads that JSON through a C ABI and draws it with Rune.

License: MIT. Copyright (c) 2026 Tim Sonner.

## Quickstart

Install system dependencies, put `swiftui-preview` on your `PATH`, then open a live preview window or scaffold a fresh package with `swiftui-preview new`.

### Install dependencies

**Arch Linux and Omarchy**

```bash
sudo pacman -S swift-bin rustup vulkan-icd-loader libxkbcommon wayland
rustup default stable
```

**Ubuntu 24.04**

```bash
sudo apt update
sudo apt install -y swift rustc mesa-vulkan-drivers libxkbcommon0 libwayland-client0
```

For headless PNG output without a GPU, install Mesa lavapipe (included in `mesa-vulkan-drivers` on Ubuntu when `/usr/share/vulkan/icd.d/lvp_icd.json` is present).

### Build and install the host

```bash
git clone https://github.com/timsonner/swiftui-rune-preview.git
cd swiftui-rune-preview
export PATH="/opt/swift/usr/bin:$PATH"
cargo install --path host
```

`cargo install --path host` records the checkout path used at build time. If you move the repo later, point the binary at it with `SWIFTUI_RUNE_PREVIEW_PATH` (or the older alias `SWIFTUI_RUNE_ROOT`):

```bash
export SWIFTUI_RUNE_PREVIEW_PATH=~/swiftui-rune-preview
```

You can also run the binary from a local build without installing:

```bash
cargo build --manifest-path host/Cargo.toml
./host/target/debug/swiftui-preview --help
```

### Live preview beside your editor

Tile a preview window next to OmarWrite, Neovim, or any editor. Pass the Swift package directory (a folder with `.swift` sources or a `Sources/` tree):

```bash
swiftui-preview Samples/ClearAirLike
```

Save a `.swift` file under that package. Rune hot-reloads in about two seconds on a warm SwiftPM cache. Primitive `@State` (`Bool`, `Int`, `Double`, `String`, and matching optionals) survives reloads. A syntax error keeps the last good frame and overlays the compiler diagnostic.

Headless snapshots for CI or scripts:

```bash
swiftui-preview Samples/ClearAirLike \
  --png out.png --tree out.json --size 393x852 --scale 2 --theme light
```

### Scaffold a standalone package

```bash
swiftui-preview new HelloDemo
cd HelloDemo
swiftui-preview .
```

`swiftui-preview new <Name> [--dir <parent>]` writes `Package.swift`, `Sources/<Name>/ContentView.swift` (Hello, world! with an icon, text, and button), and `.preview/Package.swift` wired to `swiftui-rune-preview`. It refuses to overwrite a non-empty directory.

Wire an existing app checkout the same way as before:

```bash
swiftui-preview init /path/to/your-app
swiftui-preview /path/to/your-app
```

`init` symlinks sources and does not edit your app `Package.swift`.

### xtool on Linux plus iPhone deploy

Create a new iOS SwiftUI app with [xtool](https://github.com/xtool-org/xtool), preview it live with Rune on Linux, and deploy the same tree to an iPhone over USB without editing `Package.swift` or `xtool.yml`:

```bash
xtool new MyApp
cd MyApp
swiftui-preview init .
swiftui-preview .
```

Edit SwiftUI in your editor; the Linux window reloads. When you are ready on device:

```bash
xtool dev
```

## Commands

```bash
swiftui-preview init <package>
swiftui-preview new <name> [--dir <parent>]
swiftui-preview <package> [--png OUT.png] [--tree OUT.json] [--dump-scene]
  [--script FILE.json] [--theme light|dark] [--size WxH] [--scale N] [--view TypeName]
```

With no `--png`, `--tree`, or `--dump-scene`, the process opens a window. The window is the device frame plus a 40 pt toolbar: preview name, light/dark chip, Dynamic Type chip, and reload status. A build failure keeps the last scene and draws the diagnostics over it.

`--theme dark` switches the semantic palette. `--dump-scene` prints the guest JSON. `--script FILE.json` applies guest events before the snapshot or the window. A failed `swift build` in headless mode exits nonzero, prints diagnostics to stderr, and writes `.preview/last-error.txt`.

### Script file

A JSON array, one object, or `{"events":[...]}`. Each step has `type` plus either `id` or `kind` and `label`.

- `tap` on a `button` or `navlink`. `label` matches descendant text.
- `setText` or `type` on a `textfield`. `text` is the new value.
- `navPop` on the navigation stack. `dismissSheet` closes a sheet.
- `setBool`, `select`, and `env` (`colorScheme`, `dynamicType`) are the same events the window sends.

### Reload

Saving a `.swift` file under the package schedules a build after 150 ms. The host copies `libPreviewGuest.so` to `.preview/guest-<n>.so` with a new `n` and `dlopen`s that path. It does not `dlclose`. The previous guest exports primitive `@State` (`Bool`, `Int`, `Double`, `String`, optional of those, and `RawRepresentable` where the raw value is `String` or `Int`). The next guest restores matching keys. `@Observable` instances reset on reload. `.preview/live.json` records the pid, guest index, theme, error text, and last scene. Writing `.preview/inject.json` applies one script event without a rebuild.

## Repository layout

- `Sources/SwiftUILinux` is the SwiftPM target named `SwiftUI` (module `SwiftUI` on Linux).
- `Sources/MapKitStub` and `Sources/CoreLocationStub` are Linux stand-ins so `import MapKit` and `import CoreLocation` compile. Map renders as a labeled placeholder.
- `Sources/PreviewRuntime` exports preview ABI version 1: `preview_abi_version`, `preview_create`, `preview_render`, `preview_event`, `preview_state`, `preview_restore`, `preview_shutdown`, `preview_free`.
- `Sources/SwiftUIMacros` implements `#Preview`. One `#Preview` per Swift file. The macro registers the body with `PreviewCatalog` at image load. Declaration macros cannot introduce arbitrary names at file scope (MEASURED, Swift 6.3.3), so the expansion uses one fixed registration.
- The `PreviewStack` product is one dynamic library containing SwiftUI, PreviewRuntime, MapKit, and CoreLocation. Guest libraries link that single image so a reload does not construct a second copy of the SwiftUI module.
- `Samples/ClearAirLike`, `Samples/ClearAirLikeMap`, and `Samples/ComponentGallery` are fixture packages.
- `host/` is the Rust binary. Rune is pinned to git rev `054c42a854eee9f7fe5caae44c1cc75b1b078b7d`. `rust-toolchain.toml` pins Rust 1.99.1.
- `.agents/skills/add-swiftui-component/SKILL.md` documents how to add a SwiftUI primitive to this repo.

## MEASURED on this VM (2026-12-18)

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
- `swiftui-preview init` on a local copy of `timsonner/clearair-ios` at `345aeee` (file contents read through the GitHub API; the app repo was not modified and was not cloned) writes one SwiftPM target per directory under `Sources/`. ClearAir depends on ClearAirAPI. An earlier checkout failed that manifest, first on `import ClearAirAPI` when both trees shared one target. This checkout provides `App`, `Scene`, `WindowGroup`, `ButtonStyle`, `ToolbarContent`, `CLLocationManager`, `Color.teal`, `Menu`, `ShareLink`, `ContentUnavailableView`, `LabeledContent`, and `Link`. Missing image assets render as a labeled placeholder.

## UNVERIFIED

- Whether Rune's CpuPainter path is what `--snap` uses when lavapipe is absent. This VM has lavapipe.
- Paint order of overlapping ZStack children. The host puts the first child in flow and later children at `absolute(0, 0)`.
- A reload under 3 seconds on a cold SwiftPM cache. Warm incremental rebuilds are what `scripts/acceptance.sh` times when it edits a title.
- Pixel match with Apple SwiftUI, SF Pro, or SF Symbols. The symbol SVGs under `host/assets/symbols` are original geometry.

`scripts/acceptance.sh` runs the Swift tests, Rust fmt, clippy, unit tests, both theme snaps, a `swiftui-preview new` headless snap, the syntax-error check, scripted tap / text / navigation, the guest index check, and a live reload under the current display.