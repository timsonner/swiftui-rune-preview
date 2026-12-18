# swiftui-rune-preview

Linux previewer for SwiftUI views. SwiftUILinux evaluates a view tree into scene JSON. It does not draw. The `swiftui-preview` host loads that JSON through a C ABI and draws it with Rune, headless in this PR.

License: MIT. Copyright (c) 2026 Tim Sonner.

## Layout

- `Sources/SwiftUILinux` is the SwiftPM target named `SwiftUI` (module `SwiftUI` on Linux).
- `Sources/MapKitStub` and `Sources/CoreLocationStub` are Linux stand-ins so `import MapKit` compiles. Map renders as a labeled placeholder.
- `Sources/PreviewRuntime` exports preview ABI version 1: `preview_abi_version`, `preview_create`, `preview_render`, `preview_event`, `preview_shutdown`, `preview_free`.
- `Sources/SwiftUIMacros` implements `#Preview`. One `#Preview` per Swift file. The macro registers the body with `PreviewCatalog` at image load. Declaration macros cannot introduce arbitrary names at file scope (MEASURED, Swift 6.3.3), so the expansion uses one fixed registration.
- `Samples/ClearAirLike` and `Samples/ClearAirLikeMap` are fixture packages.
- `host/` is the Rust binary. Rune is pinned to git rev `054c42a854eee9f7fe5caae44c1cc75b1b078b7d`. `rust-toolchain.toml` pins Rust 1.99.1.

## Headless use

```bash
export PATH="/opt/swift/usr/bin:$PATH"
cargo build --manifest-path host/Cargo.toml
./host/target/debug/swiftui-preview Samples/ClearAirLike \
  --png out.png --tree out.json --size 393x852 --scale 2 --theme light
```

`--theme dark` switches the semantic palette. `--dump-scene` prints the guest JSON. A failed `swift build` exits nonzero, prints diagnostics to stderr, and writes `.preview/last-error.txt`.

The loader copies `libPreviewGuest.so` to `.preview/guest-<n>.so` and does not `dlclose` it. Swift images can hold runtime metadata, so the handle is leaked on purpose.

`scripts/acceptance.sh` runs the Swift tests, Rust fmt, clippy, unit tests, both theme snaps, and the syntax-error check. Interactive scripts, hot reload, and the guest-n swap test are PR 2.

## MEASURED on this VM (2026-12-18)

The plan's original notes were taken on Debian 13. This run is Ubuntu 24.04.5 LTS, x86_64, no `/dev/dri`, `DISPLAY` set. Swift 6.3.3 (`swift-6.3.3-RELEASE`) is at `/opt/swift`, target `x86_64-unknown-linux-gnu`. `rustc 1.99.1`. `mesa-vulkan-drivers` is installed and `/usr/share/vulkan/icd.d/lvp_icd.json` exists.

- Rune rev `054c42a` builds as a Cargo git dependency of `host/`. The host binary links in debug. A later headless snap does not need a display server.
- `swiftui-preview Samples/ClearAirLike --png --size 393x852 --scale 2 --theme light` wrote a 786x1704 PNG with 10 distinct colors (not a flat fill). Rune reported `gpu init` about 181 ms with `VK_ICD_FILENAMES` and `VK_DRIVER_FILES` pointed at `lvp_icd.json`. The tree JSON contains `ClearAir`, kind `text`, and kind `button`.
- The same command with `--theme dark` wrote a 786x1704 PNG whose bytes differ from the light PNG (28913 vs 31154 bytes).
- A syntax error in the sample makes the command exit 1. stderr and `.preview/last-error.txt` contain `ContentView.swift:80:23: error:`.
- `swift build` and `swift test` pass. Tests cover stacks, padding, `@State` tap, `TextField`, `Toggle`, navigation push and pop, `@Environment(\.colorScheme)`, and `@Observable` (`withObservationTracking` bumps a counter when a property changes, and the next render shows the new text).
- `Samples/ClearAirLike` (`import SwiftUI`) and `Samples/ClearAirLikeMap` (`import MapKit`) both compile as package targets.
- SwiftPM package identity for a path dependency is the directory name, not the manifest `name`. The generated guest manifest uses that identity. MEASURED: a guest that named the package `swiftui-rune-preview` failed on this checkout (`/workspace`) with `unknown package`, and the identity `workspace` built.
- `#Preview { Text("preview-macro") }` compiles in the test target after the macro registers through `__swiftuiPreviewRegistration` instead of a fresh top-level type.

## UNVERIFIED

- Whether Rune's CpuPainter path is what `--snap` uses when lavapipe is absent. This VM has lavapipe, and the snap succeeded through the Vulkan ICD.
- `dlopen` returning a stale handle for a rewritten path. The loader always uses a new `guest-<n>.so`. The swap test is PR 2.
- Paint order of overlapping ZStack children. The host puts the first child in flow and later children at `absolute(0, 0)`.
- Reload under 3 seconds. Hot reload is PR 2.
- Pixel match with Apple SwiftUI, SF Pro, or SF Symbols. The symbol SVGs under `host/assets/symbols` are original geometry.

## Out of this PR

Window chrome, inotify reload, `--script`, `swiftui-preview init`, and keeping `@Observable` objects across reloads are later work. `@State` primitive snapshot across reload is also later. This host renders one built guest and exits.
