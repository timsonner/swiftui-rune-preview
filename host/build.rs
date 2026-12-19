use std::path::PathBuf;

fn main() {
    let manifest = PathBuf::from(std::env::var("CARGO_MANIFEST_DIR").unwrap());
    let repo = manifest
        .parent()
        .and_then(|dir| dir.canonicalize().ok())
        .filter(|dir| dir.join("Sources/SwiftUILinux").is_dir());
    if let Some(repo) = repo {
        println!(
            "cargo:rustc-env=SWIFTUI_RUNE_EMBEDDED_ROOT={}",
            repo.display()
        );
    }
    println!("cargo:rerun-if-changed=build.rs");
}
