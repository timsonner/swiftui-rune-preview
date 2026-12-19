use std::collections::HashSet;
use std::fs;
use std::io::Write;
use std::path::{Path, PathBuf};
use std::process::Command;

use libloading::os::unix::{Library, RTLD_GLOBAL, RTLD_LOCAL, RTLD_NOW};

use crate::scene::{parse_scene, SceneNode};

pub struct GuestOutput {
    pub scene: SceneNode,
    pub raw: String,
    pub library: PathBuf,
    pub index: u64,
    pub session: GuestSession,
}

pub struct CompiledGuest {
    pub path: PathBuf,
    pub index: u64,
    pub debug_dir: PathBuf,
}

type RenderFn = unsafe extern "C" fn(*mut std::ffi::c_void) -> *mut libc_char;
type EventFn = unsafe extern "C" fn(*mut std::ffi::c_void, *const libc_char) -> *mut libc_char;
type StateFn = unsafe extern "C" fn(*mut std::ffi::c_void) -> *mut libc_char;
type RestoreFn = unsafe extern "C" fn(*mut std::ffi::c_void, *const libc_char);
type ShutdownFn = unsafe extern "C" fn(*mut std::ffi::c_void);

pub struct GuestSession {
    handle: *mut std::ffi::c_void,
    render_fn: RenderFn,
    event_fn: EventFn,
    state_fn: StateFn,
    restore_fn: RestoreFn,
    shutdown_fn: ShutdownFn,
    alive: bool,
    pub library: PathBuf,
    pub index: u64,
}

impl GuestSession {
    pub fn render(&mut self) -> Result<(SceneNode, String), String> {
        self.read_scene(self.render_fn)
    }

    pub fn event(&mut self, json: &str) -> Result<(SceneNode, String), String> {
        let c_json = std::ffi::CString::new(json).map_err(|err| err.to_string())?;
        let event_fn = self.event_fn;
        let handle = self.handle;
        let raw = unsafe {
            let ptr = event_fn(handle, c_json.as_ptr());
            copy_cstr(ptr)
        };
        let scene = parse_scene(&raw)?;
        Ok((scene, raw))
    }

    pub fn export_state(&self) -> Result<String, String> {
        let state_fn = self.state_fn;
        let handle = self.handle;
        let raw = unsafe { copy_cstr(state_fn(handle)) };
        if raw.is_empty() {
            Ok("{\"boxes\":{}}".to_string())
        } else {
            Ok(raw)
        }
    }

    pub fn restore(&self, json: &str) -> Result<(), String> {
        let c_json = std::ffi::CString::new(json).map_err(|err| err.to_string())?;
        unsafe { (self.restore_fn)(self.handle, c_json.as_ptr()) };
        Ok(())
    }

    fn read_scene(&self, render_fn: RenderFn) -> Result<(SceneNode, String), String> {
        let handle = self.handle;
        let raw = unsafe { copy_cstr(render_fn(handle)) };
        let scene = parse_scene(&raw)?;
        Ok((scene, raw))
    }
}

unsafe impl Send for GuestSession {}

impl Drop for GuestSession {
    fn drop(&mut self) {
        if self.alive && !self.handle.is_null() {
            unsafe { (self.shutdown_fn)(self.handle) };
            self.alive = false;
        }
    }
}

pub fn build_guest(
    package: &Path,
    repo: &Path,
    view: Option<&str>,
    config_json: &str,
) -> Result<GuestOutput, String> {
    let swift = find_swift()?;
    let swift_lib = swift_lib_dir(&swift)?;
    let compiled = compile_guest(package, repo, view)?;
    let mut session = open_guest(&compiled, &swift_lib, config_json, None)?;
    let (scene, raw) = session.render()?;
    Ok(GuestOutput {
        scene,
        raw,
        library: compiled.path,
        index: compiled.index,
        session,
    })
}

pub fn compile_guest(
    package: &Path,
    repo: &Path,
    view: Option<&str>,
) -> Result<CompiledGuest, String> {
    let swift = find_swift()?;
    let swift_lib = swift_lib_dir(&swift)?;
    let sources = collect_swift(package)?;
    if sources.is_empty() {
        return Err(format!("no Swift sources in {}", package.display()));
    }
    let chosen = choose_root(&sources, view);
    let guest = package.join(".preview/guest");
    let app_dir = guest.join("Sources/PreviewGuest/App");
    let debug_dir = package.join(".preview/guest-build/debug");
    sync_symlinks(package, &sources, &app_dir)?;
    write_if_changed(
        &guest.join("Package.swift"),
        &package_manifest(repo, &swift_lib, &debug_dir),
    )?;
    write_if_changed(
        &guest.join("Sources/PreviewGuest/GeneratedEntry.swift"),
        &entry_source(&chosen),
    )?;
    let build_root = package.join(".preview/guest-build");
    let output = Command::new(&swift)
        .arg("build")
        .arg("-j")
        .arg("2")
        .arg("--package-path")
        .arg(&guest)
        .arg("--build-path")
        .arg(&build_root)
        .arg("--product")
        .arg("PreviewGuest")
        .output()
        .map_err(|err| err.to_string())?;
    if !output.status.success() {
        let mut text = String::new();
        text.push_str(&String::from_utf8_lossy(&output.stdout));
        text.push_str(&String::from_utf8_lossy(&output.stderr));
        return Err(text);
    }
    let built = debug_dir.join("libPreviewGuest.so");
    if !built.exists() {
        return Err(format!("swift build did not produce {}", built.display()));
    }
    let index = next_index(package)?;
    let versioned = package.join(format!(".preview/guest-{index}.so"));
    fs::copy(&built, &versioned).map_err(|err| err.to_string())?;
    Ok(CompiledGuest {
        path: versioned,
        index,
        debug_dir,
    })
}

pub fn open_guest(
    compiled: &CompiledGuest,
    swift_lib: &Path,
    config_json: &str,
    restore: Option<&str>,
) -> Result<GuestSession, String> {
    unsafe {
        preload_swift(swift_lib)?;
        preload_guest_dylibs(&compiled.debug_dir)?;
        let library = Library::open(Some(&compiled.path), RTLD_NOW | RTLD_LOCAL)
            .map_err(|err| err.to_string())?;
        let register: libloading::os::unix::Symbol<unsafe extern "C" fn()> = library
            .get(b"preview_guest_register")
            .map_err(|err| err.to_string())?;
        register();
        let version: libloading::os::unix::Symbol<unsafe extern "C" fn() -> u32> = library
            .get(b"preview_abi_version")
            .map_err(|err| err.to_string())?;
        let abi = version();
        if abi != 1 {
            return Err(format!("guest ABI {abi} does not match host ABI 1"));
        }
        let create: libloading::os::unix::Symbol<
            unsafe extern "C" fn(*const libc_char) -> *mut std::ffi::c_void,
        > = library
            .get(b"preview_create")
            .map_err(|err| err.to_string())?;
        let render_fn: RenderFn = *library
            .get::<RenderFn>(b"preview_render")
            .map_err(|err| err.to_string())?;
        let event_fn: EventFn = *library
            .get::<EventFn>(b"preview_event")
            .map_err(|err| err.to_string())?;
        let state_fn: StateFn = *library
            .get::<StateFn>(b"preview_state")
            .map_err(|err| err.to_string())?;
        let restore_fn: RestoreFn = *library
            .get::<RestoreFn>(b"preview_restore")
            .map_err(|err| err.to_string())?;
        let shutdown_fn: ShutdownFn = *library
            .get::<ShutdownFn>(b"preview_shutdown")
            .map_err(|err| err.to_string())?;
        let c_config = std::ffi::CString::new(config_json).map_err(|err| err.to_string())?;
        let handle = create(c_config.as_ptr());
        std::mem::forget(library);
        if handle.is_null() {
            return Err("preview_create returned null".to_string());
        }
        let session = GuestSession {
            handle,
            render_fn,
            event_fn,
            state_fn,
            restore_fn,
            shutdown_fn,
            alive: true,
            library: compiled.path.clone(),
            index: compiled.index,
        };
        if let Some(json) = restore {
            session.restore(json)?;
        }
        write_loaded(&compiled.path, compiled.index)?;
        Ok(session)
    }
}

fn copy_cstr(ptr: *mut libc_char) -> String {
    if ptr.is_null() {
        String::new()
    } else {
        unsafe { std::ffi::CStr::from_ptr(ptr).to_string_lossy().into_owned() }
    }
}

pub fn guest_config(
    view: Option<&str>,
    theme: &str,
    dynamic_type: &str,
    size: (f32, f32),
    package: &Path,
) -> String {
    serde_json::json!({
        "preview": view,
        "colorScheme": theme,
        "dynamicType": dynamic_type,
        "width": size.0,
        "height": size.1,
        "resourceDir": package,
    })
    .to_string()
}

pub fn write_error(package: &Path, message: &str) {
    let dir = package.join(".preview");
    let _ = fs::create_dir_all(&dir);
    let _ = fs::write(dir.join("last-error.txt"), message);
}

pub fn clear_error(package: &Path) {
    let _ = fs::remove_file(package.join(".preview/last-error.txt"));
}

fn write_loaded(library: &Path, index: u64) -> Result<(), String> {
    let Some(dir) = library.parent() else {
        return Ok(());
    };
    fs::write(
        dir.join("loaded.txt"),
        format!("{}\n{index}\n", library.display()),
    )
    .map_err(|err| err.to_string())
}

pub fn new_package(name: &str, parent: &Path, repo: &Path) -> Result<PathBuf, String> {
    validate_package_name(name)?;
    let parent = parent.canonicalize().map_err(|err| err.to_string())?;
    let package = parent.join(name);
    if package.exists() {
        let mut entries = fs::read_dir(&package).map_err(|err| err.to_string())?;
        if entries.next().is_some() {
            return Err(format!(
                "refusing to overwrite non-empty directory {}",
                package.display()
            ));
        }
    }
    fs::create_dir_all(package.join("Sources").join(name)).map_err(|err| err.to_string())?;
    write_if_changed(&package.join("Package.swift"), &app_manifest(name))?;
    write_if_changed(
        &package.join("Sources").join(name).join("ContentView.swift"),
        hello_content_view(),
    )?;
    init_package(&package, repo)?;
    Ok(package)
}

fn validate_package_name(name: &str) -> Result<(), String> {
    let mut chars = name.chars();
    let Some(first) = chars.next() else {
        return Err("package name cannot be empty".to_string());
    };
    if !first.is_ascii_alphabetic() && first != '_' {
        return Err(format!(
            "package name {name} must start with a letter or underscore"
        ));
    }
    for ch in chars {
        if !ch.is_ascii_alphanumeric() && ch != '_' {
            return Err(format!(
                "package name {name} may only contain letters, digits, and underscores"
            ));
        }
    }
    Ok(())
}

fn app_manifest(name: &str) -> String {
    format!(
        r#"// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "{name}",
    products: [
        .library(name: "{name}", targets: ["{name}"])
    ],
    targets: [
        .target(
            name: "{name}",
            path: "Sources/{name}",
            swiftSettings: [.swiftLanguageMode(.v5)]
        )
    ]
)
"#
    )
}

fn hello_content_view() -> &'static str {
    r#"import SwiftUI

struct ContentView: View {
    @State var tapped = false

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: tapped ? "checkmark.circle.fill" : "star.fill")
                .font(.largeTitle)
                .foregroundStyle(tapped ? .green : .yellow)
            Text(tapped ? "Hello again!" : "Hello, world!")
                .font(.title)
            Button(tapped ? "Reset" : "Tap me") {
                tapped.toggle()
            }
            .buttonStyle(.borderedProminent)
        }
        .padding()
    }
}

#Preview {
    ContentView()
}
"#
}

pub fn init_package(app: &Path, repo: &Path) -> Result<PathBuf, String> {
    let modules = discover_modules(app)?;
    if modules.is_empty() || modules.iter().all(|module| module.files.is_empty()) {
        return Err(format!("no Swift sources in {}", app.display()));
    }
    let names: HashSet<String> = modules.iter().map(|module| module.name.clone()).collect();
    let root = app.join(".preview");
    let _ = fs::remove_dir_all(root.join("Sources"));
    for module in &modules {
        sync_symlinks(
            &module.root,
            &module.files,
            &root.join("Sources").join(&module.name),
        )?;
    }
    let manifest = init_manifest(repo, &modules, &names);
    write_if_changed(&root.join("Package.swift"), &manifest)?;
    Ok(root)
}

struct PreviewModule {
    name: String,
    root: PathBuf,
    files: Vec<PathBuf>,
}

fn discover_modules(app: &Path) -> Result<Vec<PreviewModule>, String> {
    let sources = app.join("Sources");
    if sources.is_dir() {
        let mut modules = Vec::new();
        for entry in fs::read_dir(&sources).map_err(|err| err.to_string())? {
            let path = entry.map_err(|err| err.to_string())?.path();
            if !path.is_dir() {
                continue;
            }
            let Some(name) = path.file_name().and_then(|name| name.to_str()) else {
                continue;
            };
            if name.starts_with('.') {
                continue;
            }
            let mut files = Vec::new();
            walk_swift(&path, &mut files).map_err(|err| err.to_string())?;
            if files.is_empty() {
                continue;
            }
            files.sort();
            modules.push(PreviewModule {
                name: name.to_string(),
                root: path,
                files,
            });
        }
        modules.sort_by(|a, b| a.name.cmp(&b.name));
        if !modules.is_empty() {
            return Ok(modules);
        }
    }
    let mut files = collect_swift(app)?;
    files.sort();
    if files.is_empty() {
        return Ok(Vec::new());
    }
    Ok(vec![PreviewModule {
        name: "AppPreview".to_string(),
        root: app.to_path_buf(),
        files,
    }])
}

fn local_imports(files: &[PathBuf], names: &HashSet<String>) -> Vec<String> {
    let mut found = HashSet::new();
    for file in files {
        let text = fs::read_to_string(file).unwrap_or_default();
        for line in text.lines() {
            let Some(rest) = line.trim().strip_prefix("import ") else {
                continue;
            };
            let Some(name) = rest.split_whitespace().next() else {
                continue;
            };
            if names.contains(name) && !found.contains(name) {
                found.insert(name.to_string());
            }
        }
    }
    let mut out: Vec<String> = found.into_iter().collect();
    out.sort();
    out
}

fn sync_symlinks(package: &Path, sources: &[PathBuf], app_dir: &Path) -> Result<(), String> {
    fs::create_dir_all(app_dir).map_err(|err| err.to_string())?;
    let mut keep = HashSet::new();
    for source in sources {
        let rel = source.strip_prefix(package).unwrap_or(source);
        let dest = app_dir.join(rel);
        if let Some(parent) = dest.parent() {
            fs::create_dir_all(parent).map_err(|err| err.to_string())?;
        }
        keep.insert(dest.clone());
        if dest.symlink_metadata().is_ok() {
            if fs::read_link(&dest).ok().as_ref() == Some(source) {
                continue;
            }
            fs::remove_file(&dest).map_err(|err| err.to_string())?;
        }
        std::os::unix::fs::symlink(source, &dest).map_err(|err| err.to_string())?;
    }
    remove_stale(app_dir, &keep)
}

fn remove_stale(dir: &Path, keep: &HashSet<PathBuf>) -> Result<(), String> {
    let mut stack = vec![dir.to_path_buf()];
    let mut doomed = Vec::new();
    while let Some(current) = stack.pop() {
        let entries = fs::read_dir(&current).map_err(|err| err.to_string())?;
        for entry in entries {
            let path = entry.map_err(|err| err.to_string())?.path();
            let meta = fs::symlink_metadata(&path).map_err(|err| err.to_string())?;
            if meta.file_type().is_dir() {
                stack.push(path);
            } else if !keep.contains(&path) {
                doomed.push(path);
            }
        }
    }
    for path in doomed {
        fs::remove_file(path).map_err(|err| err.to_string())?;
    }
    Ok(())
}

fn write_if_changed(path: &Path, contents: &str) -> Result<(), String> {
    if let Ok(existing) = fs::read_to_string(path) {
        if existing == contents {
            return Ok(());
        }
    }
    if let Some(parent) = path.parent() {
        fs::create_dir_all(parent).map_err(|err| err.to_string())?;
    }
    fs::write(path, contents).map_err(|err| err.to_string())
}

#[allow(non_camel_case_types)]
type libc_char = std::ffi::c_char;

fn preload_guest_dylibs(debug: &Path) -> Result<(), String> {
    let path = debug.join("libPreviewStack.so");
    if path.exists() {
        if let Ok(lib) = unsafe { Library::open(Some(&path), RTLD_NOW | RTLD_GLOBAL) } {
            std::mem::forget(lib);
        }
    }
    Ok(())
}

fn preload_swift(dir: &Path) -> Result<(), String> {
    let names = [
        "libswiftCore.so",
        "libswiftSwiftOnoneSupport.so",
        "libswift_Concurrency.so",
        "libswiftDispatch.so",
        "libswiftGlibc.so",
        "libswiftObservation.so",
        "libFoundation.so",
        "libFoundationEssentials.so",
    ];
    for name in names {
        let path = dir.join(name);
        if path.exists() {
            if let Ok(lib) = unsafe { Library::open(Some(&path), RTLD_NOW | RTLD_GLOBAL) } {
                std::mem::forget(lib);
            }
        }
    }
    Ok(())
}

fn package_manifest(repo: &Path, swift_lib: &Path, guest_debug: &Path) -> String {
    let identity = package_identity(repo);
    format!(
        "// swift-tools-version: 6.0\nimport PackageDescription\nlet package = Package(\n    name: \"preview-guest\",\n    products: [\n        .library(name: \"PreviewGuest\", type: .dynamic, targets: [\"PreviewGuest\"])\n    ],\n    dependencies: [\n        .package(path: \"{repo}\")\n    ],\n    targets: [\n        .target(\n            name: \"PreviewGuest\",\n            dependencies: [\n                .product(name: \"PreviewStack\", package: \"{identity}\"),\n            ],\n            path: \"Sources/PreviewGuest\",\n            swiftSettings: [.swiftLanguageMode(.v5)],\n            linkerSettings: [\n                .unsafeFlags([\"-Xlinker\", \"-rpath\", \"-Xlinker\", \"{lib}\", \"-Xlinker\", \"-rpath\", \"-Xlinker\", \"{debug}\", \"-Xlinker\", \"-u\", \"-Xlinker\", \"preview_abi_version\", \"-Xlinker\", \"-u\", \"-Xlinker\", \"preview_create\", \"-Xlinker\", \"-u\", \"-Xlinker\", \"preview_render\", \"-Xlinker\", \"-u\", \"-Xlinker\", \"preview_event\", \"-Xlinker\", \"-u\", \"-Xlinker\", \"preview_state\", \"-Xlinker\", \"-u\", \"-Xlinker\", \"preview_restore\", \"-Xlinker\", \"-u\", \"-Xlinker\", \"preview_shutdown\", \"-Xlinker\", \"-u\", \"-Xlinker\", \"preview_free\"])\n            ]\n        )\n    ]\n)\n",
        repo = repo.display(),
        identity = identity,
        lib = swift_lib.display(),
        debug = guest_debug.display()
    )
}

fn entry_source(chosen: &str) -> String {
    if chosen.is_empty() {
        return r#"import SwiftUI
import PreviewRuntime

@_cdecl("preview_guest_register")
public func preview_guest_register() {
    _ = previewKeepABI()
}
"#
        .to_string();
    }
    format!(
        r#"import SwiftUI
import PreviewRuntime

@_cdecl("preview_guest_register")
public func preview_guest_register() {{
    _ = previewKeepABI()
    PreviewCatalog.register(name: "{name}", id: "{name}") {{ {name}() }}
    PreviewCatalog.prefer("{name}")
}}
"#,
        name = chosen
    )
}

fn choose_root(sources: &[PathBuf], view: Option<&str>) -> String {
    let mut previews = Vec::new();
    let mut views = Vec::new();
    for source in sources {
        let text = fs::read_to_string(source).unwrap_or_default();
        let stem = sanitize(
            source
                .file_stem()
                .and_then(|s| s.to_str())
                .unwrap_or("Preview"),
        );
        for (index, line) in text.lines().enumerate() {
            let trimmed = line.trim();
            if trimmed.starts_with("#Preview") {
                previews.push(format!("Preview_{stem}_{}", index + 1));
            }
            if let Some(name) = struct_view_name(trimmed) {
                views.push(name);
            }
        }
    }
    if let Some(view) = view {
        return view.to_string();
    }
    if views.iter().any(|name| name == "ContentView") {
        return "ContentView".to_string();
    }
    if !previews.is_empty() {
        return String::new();
    }
    views
        .first()
        .cloned()
        .unwrap_or_else(|| "ContentView".to_string())
}

fn struct_view_name(line: &str) -> Option<String> {
    let rest = line
        .strip_prefix("public struct ")
        .or_else(|| line.strip_prefix("struct "))?;
    if rest.contains('<') && rest.find('<') < rest.find(':') {
        return None;
    }
    let (name, after) = rest.split_once(':')?;
    let name = name.trim();
    if name.is_empty() || name.contains(' ') {
        return None;
    }
    let head = after.split('{').next().unwrap_or(after);
    let is_view = head.split([',', ' ', '\t']).any(|part| part == "View");
    if is_view {
        Some(name.to_string())
    } else {
        None
    }
}

fn sanitize(stem: &str) -> String {
    stem.chars()
        .map(|ch| if ch.is_ascii_alphanumeric() { ch } else { '_' })
        .collect()
}

fn collect_swift(dir: &Path) -> Result<Vec<PathBuf>, String> {
    let mut out = Vec::new();
    walk_swift(dir, &mut out).map_err(|err| err.to_string())?;
    out.sort();
    Ok(out)
}

fn walk_swift(dir: &Path, out: &mut Vec<PathBuf>) -> std::io::Result<()> {
    let skip = dir
        .file_name()
        .and_then(|n| n.to_str())
        .is_some_and(|name| {
            matches!(
                name,
                ".preview" | ".build" | ".swiftpm" | ".git" | "Tests" | "tests"
            )
        });
    if skip {
        return Ok(());
    }
    for entry in fs::read_dir(dir)? {
        let path = entry?.path();
        if path.is_dir() {
            walk_swift(&path, out)?;
        } else if path.extension().and_then(|ext| ext.to_str()) == Some("swift")
            && path.file_name().and_then(|name| name.to_str()) != Some("Package.swift")
        {
            out.push(path);
        }
    }
    Ok(())
}

fn next_index(package: &Path) -> Result<u64, String> {
    let path = package.join(".preview/build-count");
    let current = fs::read_to_string(&path)
        .ok()
        .and_then(|text| text.trim().parse::<u64>().ok())
        .unwrap_or(0);
    let next = current + 1;
    if let Some(parent) = path.parent() {
        fs::create_dir_all(parent).map_err(|err| err.to_string())?;
    }
    let mut file = fs::File::create(&path).map_err(|err| err.to_string())?;
    write!(file, "{next}").map_err(|err| err.to_string())?;
    Ok(next)
}

pub fn find_swift() -> Result<PathBuf, String> {
    if let Some(path) = std::env::var_os("SWIFT") {
        return Ok(PathBuf::from(path));
    }
    if let Ok(path) = which("swift") {
        return Ok(path);
    }
    let fallback = PathBuf::from("/opt/swift/usr/bin/swift");
    if fallback.exists() {
        Ok(fallback)
    } else {
        Err("swift not found".to_string())
    }
}

fn which(bin: &str) -> Result<PathBuf, String> {
    let output = Command::new("which")
        .arg(bin)
        .output()
        .map_err(|err| err.to_string())?;
    if !output.status.success() {
        return Err("missing".to_string());
    }
    let text = String::from_utf8_lossy(&output.stdout).trim().to_string();
    if text.is_empty() {
        Err("missing".to_string())
    } else {
        Ok(PathBuf::from(text))
    }
}

pub fn swift_lib_dir(swift: &Path) -> Result<PathBuf, String> {
    let resolved = fs::canonicalize(swift).unwrap_or_else(|_| swift.to_path_buf());
    let usr = resolved
        .parent()
        .and_then(|p| p.parent())
        .ok_or("swift layout")?;
    let lib = usr.join("lib/swift/linux");
    if lib.is_dir() {
        Ok(lib)
    } else {
        Err(format!("swift lib dir missing at {}", lib.display()))
    }
}

fn init_manifest(repo: &Path, modules: &[PreviewModule], names: &HashSet<String>) -> String {
    let identity = package_identity(repo);
    let mut imported = HashSet::new();
    let mut target_deps = Vec::new();
    for module in modules {
        let deps = local_imports(&module.files, names);
        for dep in &deps {
            imported.insert(dep.clone());
        }
        target_deps.push(deps);
    }
    let exported: Vec<&str> = modules
        .iter()
        .filter(|module| !imported.contains(&module.name))
        .map(|module| module.name.as_str())
        .collect();
    let exported = if exported.is_empty() {
        modules.iter().map(|module| module.name.as_str()).collect()
    } else {
        exported
    };
    let product_targets = exported
        .iter()
        .map(|name| format!("\"{name}\""))
        .collect::<Vec<_>>()
        .join(", ");
    let mut targets = String::new();
    for (module, deps) in modules.iter().zip(target_deps) {
        if !targets.is_empty() {
            targets.push_str(",\n");
        }
        let mut dep_list = String::new();
        for dep in deps {
            dep_list.push_str(&format!("\"{dep}\", "));
        }
        dep_list.push_str(&format!(
            ".product(name: \"SwiftUI\", package: \"{identity}\"), .product(name: \"MapKit\", package: \"{identity}\"), .product(name: \"CoreLocation\", package: \"{identity}\"), .product(name: \"Combine\", package: \"{identity}\"), .product(name: \"UIKit\", package: \"{identity}\"), .product(name: \"CoreGraphics\", package: \"{identity}\")"
        ));
        targets.push_str(&format!(
            "        .target(name: \"{name}\", dependencies: [{dep_list}], path: \"Sources/{name}\", swiftSettings: [.swiftLanguageMode(.v5)])",
            name = module.name
        ));
    }
    format!(
        "// swift-tools-version: 6.0\nimport PackageDescription\nlet package = Package(\n    name: \"preview-app\",\n    products: [\n        .library(name: \"AppPreview\", targets: [{product_targets}])\n    ],\n    dependencies: [\n        .package(path: \"{repo}\")\n    ],\n    targets: [\n{targets}\n    ]\n)\n",
        repo = repo.display()
    )
}

fn package_identity(repo: &Path) -> String {
    repo.file_name()
        .and_then(|name| name.to_str())
        .unwrap_or("swiftui-rune-preview")
        .to_ascii_lowercase()
}

pub fn repo_root() -> Result<PathBuf, String> {
    for key in ["SWIFTUI_RUNE_PREVIEW_PATH", "SWIFTUI_RUNE_ROOT"] {
        if let Some(path) = std::env::var_os(key) {
            let path = PathBuf::from(path);
            if path.join("Sources/SwiftUILinux").is_dir() {
                return Ok(path);
            }
            return Err(format!(
                "{key} points at {}, which is not a swiftui-rune-preview checkout",
                path.display()
            ));
        }
    }
    if let Some(path) = option_env!("SWIFTUI_RUNE_EMBEDDED_ROOT") {
        let path = PathBuf::from(path);
        if path.join("Sources/SwiftUILinux").is_dir() {
            return Ok(path);
        }
    }
    let mut dir = std::env::current_dir().map_err(|err| err.to_string())?;
    loop {
        if dir.join("Sources/SwiftUILinux").is_dir() && dir.join("Package.swift").is_file() {
            return Ok(dir);
        }
        if !dir.pop() {
            break;
        }
    }
    if let Ok(exe) = std::env::current_exe() {
        let mut dir = exe;
        for _ in 0..8 {
            if dir.join("Sources/SwiftUILinux").is_dir() {
                return Ok(dir);
            }
            if !dir.pop() {
                break;
            }
        }
    }
    Err("cannot find the swiftui-rune-preview checkout".to_string())
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn guest_index_increases() {
        let dir = std::env::temp_dir().join(format!("swiftui-guest-index-{}", std::process::id()));
        let _ = fs::remove_dir_all(&dir);
        fs::create_dir_all(dir.join(".preview")).unwrap();
        let first = next_index(&dir).unwrap();
        let second = next_index(&dir).unwrap();
        assert!(second > first);
        let _ = fs::remove_dir_all(&dir);
    }

    #[test]
    fn new_package_scaffold_and_refuse_overwrite() {
        let repo = PathBuf::from(env!("CARGO_MANIFEST_DIR"))
            .parent()
            .unwrap()
            .to_path_buf();
        let parent = std::env::temp_dir().join(format!("swiftui-new-{}", std::process::id()));
        let _ = fs::remove_dir_all(&parent);
        fs::create_dir_all(&parent).unwrap();
        let package = new_package("HelloDemo", &parent, &repo).unwrap();
        assert!(package.join("Package.swift").is_file());
        assert!(package
            .join("Sources/HelloDemo/ContentView.swift")
            .is_file());
        assert!(package.join(".preview/Package.swift").is_file());
        let content =
            fs::read_to_string(package.join("Sources/HelloDemo/ContentView.swift")).unwrap();
        assert!(content.contains("Hello, world!"));
        assert!(content.contains("#Preview"));
        let err = new_package("HelloDemo", &parent, &repo).unwrap_err();
        assert!(err.contains("refusing to overwrite"));
        let _ = fs::remove_dir_all(&parent);
    }

    #[test]
    fn swift_lib_dir_follows_canonical_swift_binary() {
        let root = std::env::temp_dir().join(format!("swiftui-swift-lib-{}", std::process::id()));
        let _ = fs::remove_dir_all(&root);
        let real_bin = root.join("real/usr/bin/swift");
        let lib_dir = root.join("real/usr/lib/swift/linux");
        fs::create_dir_all(real_bin.parent().unwrap()).unwrap();
        fs::create_dir_all(&lib_dir).unwrap();
        fs::write(&real_bin, b"").unwrap();
        let link_bin = root.join("bin/swift");
        fs::create_dir_all(link_bin.parent().unwrap()).unwrap();
        std::os::unix::fs::symlink(&real_bin, &link_bin).unwrap();
        let found = swift_lib_dir(&link_bin).unwrap();
        assert_eq!(found, lib_dir);
        let _ = fs::remove_dir_all(&root);
    }
}
