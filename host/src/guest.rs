use std::fs;
use std::io::Write;
use std::path::{Path, PathBuf};
use std::process::Command;

use libloading::os::unix::{Library, RTLD_GLOBAL, RTLD_NOW};

use crate::scene::{parse_scene, SceneNode};

pub struct GuestOutput {
    pub scene: SceneNode,
    pub raw: String,
    pub library: PathBuf,
}

pub fn build_guest(
    package: &Path,
    repo: &Path,
    view: Option<&str>,
    config_json: &str,
) -> Result<GuestOutput, String> {
    let swift = find_swift()?;
    let swift_lib = swift_lib_dir(&swift)?;
    let sources = collect_swift(package)?;
    if sources.is_empty() {
        return Err(format!("no Swift sources in {}", package.display()));
    }
    let chosen = choose_root(&sources, view);
    let guest = package.join(".preview/guest");
    let app_dir = guest.join("Sources/PreviewGuest/App");
    if app_dir.exists() {
        fs::remove_dir_all(&app_dir).map_err(|err| err.to_string())?;
    }
    fs::create_dir_all(&app_dir).map_err(|err| err.to_string())?;
    for source in &sources {
        let rel = source.strip_prefix(package).unwrap_or(source);
        let dest = app_dir.join(rel);
        if let Some(parent) = dest.parent() {
            fs::create_dir_all(parent).map_err(|err| err.to_string())?;
        }
        std::os::unix::fs::symlink(source, &dest).map_err(|err| err.to_string())?;
    }
    fs::write(
        guest.join("Package.swift"),
        package_manifest(repo, &swift_lib),
    )
    .map_err(|err| err.to_string())?;
    fs::write(
        guest.join("Sources/PreviewGuest/GeneratedEntry.swift"),
        entry_source(&chosen),
    )
    .map_err(|err| err.to_string())?;

    let output = Command::new(&swift)
        .arg("build")
        .arg("-j")
        .arg("2")
        .arg("--package-path")
        .arg(&guest)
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
    let built = guest.join(".build/debug/libPreviewGuest.so");
    if !built.exists() {
        return Err(format!("swift build did not produce {}", built.display()));
    }
    let n = next_index(package)?;
    let versioned = package.join(format!(".preview/guest-{n}.so"));
    fs::copy(&built, &versioned).map_err(|err| err.to_string())?;
    load_scene(&versioned, &swift_lib, config_json)
}

fn load_scene(
    library_path: &Path,
    swift_lib: &Path,
    config_json: &str,
) -> Result<GuestOutput, String> {
    unsafe {
        preload_swift(swift_lib)?;
        let library = Library::open(Some(library_path), RTLD_NOW | RTLD_GLOBAL)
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
        let render: libloading::os::unix::Symbol<
            unsafe extern "C" fn(*mut std::ffi::c_void) -> *mut libc_char,
        > = library
            .get(b"preview_render")
            .map_err(|err| err.to_string())?;
        let c_config = std::ffi::CString::new(config_json).map_err(|err| err.to_string())?;
        let handle = create(c_config.as_ptr());
        if handle.is_null() {
            return Err("preview_create returned null".to_string());
        }
        let ptr = render(handle);
        let raw = if ptr.is_null() {
            String::new()
        } else {
            std::ffi::CStr::from_ptr(ptr).to_string_lossy().into_owned()
        };
        std::mem::forget(library);
        let scene = parse_scene(&raw)?;
        Ok(GuestOutput {
            scene,
            raw,
            library: library_path.to_path_buf(),
        })
    }
}

#[allow(non_camel_case_types)]
type libc_char = std::ffi::c_char;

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

fn package_manifest(repo: &Path, swift_lib: &Path) -> String {
    let identity = repo
        .file_name()
        .and_then(|name| name.to_str())
        .unwrap_or("swiftui-rune-preview")
        .to_ascii_lowercase();
    format!(
        "// swift-tools-version: 6.0\nimport PackageDescription\nlet package = Package(\n    name: \"preview-guest\",\n    products: [\n        .library(name: \"PreviewGuest\", type: .dynamic, targets: [\"PreviewGuest\"])\n    ],\n    dependencies: [\n        .package(path: \"{repo}\")\n    ],\n    targets: [\n        .target(\n            name: \"PreviewGuest\",\n            dependencies: [\n                .product(name: \"SwiftUI\", package: \"{identity}\"),\n                .product(name: \"PreviewRuntime\", package: \"{identity}\"),\n                .product(name: \"MapKit\", package: \"{identity}\"),\n                .product(name: \"CoreLocation\", package: \"{identity}\"),\n            ],\n            path: \"Sources/PreviewGuest\",\n            swiftSettings: [.swiftLanguageMode(.v5)],\n            linkerSettings: [\n                .unsafeFlags([\"-Xlinker\", \"-rpath\", \"-Xlinker\", \"{lib}\", \"-Xlinker\", \"-u\", \"-Xlinker\", \"preview_abi_version\", \"-Xlinker\", \"-u\", \"-Xlinker\", \"preview_create\", \"-Xlinker\", \"-u\", \"-Xlinker\", \"preview_render\", \"-Xlinker\", \"-u\", \"-Xlinker\", \"preview_event\", \"-Xlinker\", \"-u\", \"-Xlinker\", \"preview_shutdown\", \"-Xlinker\", \"-u\", \"-Xlinker\", \"preview_free\"])\n            ]\n        )\n    ]\n)\n",
        repo = repo.display(),
        identity = identity,
        lib = swift_lib.display()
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
    if !previews.is_empty() {
        return String::new();
    }
    if let Some(view) = view {
        return view.to_string();
    }
    if views.iter().any(|name| name == "ContentView") {
        return "ContentView".to_string();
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
    if dir.file_name().and_then(|n| n.to_str()) == Some(".preview") {
        return Ok(());
    }
    for entry in fs::read_dir(dir)? {
        let path = entry?.path();
        if path.is_dir() {
            walk_swift(&path, out)?;
        } else if path.extension().and_then(|ext| ext.to_str()) == Some("swift") {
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
    let usr = swift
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

pub fn repo_root() -> Result<PathBuf, String> {
    if let Some(path) = std::env::var_os("SWIFTUI_RUNE_ROOT") {
        return Ok(PathBuf::from(path));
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
