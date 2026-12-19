# Add a SwiftUI component

Use this skill when adding a SwiftUI view, modifier, control, container, or Apple framework stub to this repository.

## Pipeline

1. Match Apple's public SwiftUI signature in `Sources/SwiftUILinux/` (`Views.swift`, `Modifiers.swift`, `Scene.swift`, `Runtime.swift`, or a nearby file such as `Controls.swift`, `Containers.swift`, `Chrome.swift`, `StateExtras.swift`, `AppLifecycle.swift`, `Architecture.swift`) or in `Sources/*Stub/`.
2. Encode any new node kind, props, or modifier in `Sources/SwiftUILinux/Scene.swift` and deserialize the same fields in `host/src/scene.rs`.
3. Map layout, state, and actions in `host/src/plan.rs`. If the control is interactive, wire events in `host/src/hoststate.rs` and `Sources/SwiftUILinux/Runtime.swift`.
4. Render the node in Rune in `host/src/draw.rs`. Check both light and dark theme surface and text contrast.
5. Add the component to `Samples/ComponentGallery/ContentView.swift`, add Swift and Rust unit tests, run `scripts/acceptance.sh`, and follow the house rules: zero comments in Swift and Rust outside `Package.swift:1`, and zero em or en dashes.

## Notes

- Keep Apple argument labels and default values so app sources compile unmodified.
- Prefer a real scene `kind` over `unsupported` when the host can draw the control.
- Interactive controls should register session setters or actions during `renderTree`.
- Theme-aware fills belong in `host/src/draw.rs` next to the existing field and button surfaces.
