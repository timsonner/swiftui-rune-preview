use std::env;
use std::fs;
use std::path::PathBuf;
use std::process::ExitCode;

use rune::{try_run_windows_with_args, AppSpec, Cx, El, RunOptions, WindowSpec};
use swiftui_preview::{build_guest, draw_root, repo_root, SceneNode};

struct HostState {
    scene: SceneNode,
    resource_dir: PathBuf,
    symbol_dir: PathBuf,
}

fn draw(state: &HostState, _: &mut Cx<HostState>) -> El {
    draw_root(&state.scene, &state.resource_dir, &state.symbol_dir)
}

fn main() -> ExitCode {
    match run() {
        Ok(()) => ExitCode::SUCCESS,
        Err(err) => {
            eprint!("{err}");
            if !err.ends_with('\n') {
                eprintln!();
            }
            ExitCode::from(1)
        }
    }
}

fn run() -> Result<(), String> {
    let args = Cli::parse(env::args().skip(1))?;
    let package = args.package.canonicalize().map_err(|err| err.to_string())?;
    let repo = repo_root()?;
    let symbol_dir = repo.join("host/assets/symbols");
    let config = serde_json::json!({
        "preview": args.view,
        "colorScheme": args.theme,
        "dynamicType": "large",
        "width": args.size.0,
        "height": args.size.1,
        "resourceDir": package,
    });
    let built = match build_guest(&package, &repo, args.view.as_deref(), &config.to_string()) {
        Ok(built) => built,
        Err(err) => {
            write_error(&package, &err);
            return Err(err);
        }
    };
    clear_error(&package);
    if args.dump {
        println!(
            "{}",
            serde_json::to_string_pretty(
                &serde_json::from_str::<serde_json::Value>(&built.raw)
                    .unwrap_or(serde_json::Value::String(built.raw.clone()))
            )
            .unwrap_or(built.raw.clone())
        );
    }
    if let Some(tree) = &args.tree {
        let pretty = serde_json::to_string_pretty(
            &serde_json::from_str::<serde_json::Value>(&built.raw)
                .map_err(|err| err.to_string())?,
        )
        .map_err(|err| err.to_string())?;
        if let Some(parent) = tree.parent() {
            fs::create_dir_all(parent).map_err(|err| err.to_string())?;
        }
        fs::write(tree, pretty).map_err(|err| err.to_string())?;
    }
    if let Some(png) = &args.png {
        if let Some(parent) = png.parent() {
            fs::create_dir_all(parent).map_err(|err| err.to_string())?;
        }
        let state = HostState {
            scene: built.scene,
            resource_dir: package.clone(),
            symbol_dir,
        };
        snap(state, png, args.size, args.scale, &args.theme)?;
        let (width, height) = png_size(png)?;
        let expect_w = (args.size.0 * args.scale).round() as u32;
        let expect_h = (args.size.1 * args.scale).round() as u32;
        if width != expect_w || height != expect_h {
            return Err(format!(
                "png is {width}x{height}, expected {expect_w}x{expect_h}"
            ));
        }
    }
    Ok(())
}

fn snap(
    state: HostState,
    png: &std::path::Path,
    size: (f32, f32),
    scale: f32,
    theme: &str,
) -> Result<(), String> {
    if std::path::Path::new("/usr/share/vulkan/icd.d/lvp_icd.json").exists() {
        env::set_var("VK_ICD_FILENAMES", "/usr/share/vulkan/icd.d/lvp_icd.json");
        env::set_var("VK_DRIVER_FILES", "/usr/share/vulkan/icd.d/lvp_icd.json");
    }
    let png_arg = png.to_string_lossy().to_string();
    let size_arg = format!("{}x{}", size.0 as u32, size.1 as u32);
    let scale_arg = format!("{scale}");
    let rune_args = vec![
        "--snap".to_string(),
        png_arg,
        "--size".to_string(),
        size_arg,
        "--scale".to_string(),
        scale_arg,
        "--theme".to_string(),
        theme.to_string(),
        "--at".to_string(),
        "0".to_string(),
        "--settle".to_string(),
    ];
    let spec = AppSpec::without_init("swiftui-preview", size, draw).with_state(state);
    try_run_windows_with_args(RunOptions::default(), rune_args, move |_| {
        [WindowSpec::from_app("main", spec)]
    })?;
    if !png.exists() {
        return Err(format!("snap did not write {}", png.display()));
    }
    Ok(())
}

fn png_size(path: &std::path::Path) -> Result<(u32, u32), String> {
    let bytes = fs::read(path).map_err(|err| err.to_string())?;
    if bytes.len() < 24 || &bytes[0..8] != b"\x89PNG\r\n\x1a\n" {
        return Err("not a png".to_string());
    }
    let width = u32::from_be_bytes(bytes[16..20].try_into().unwrap());
    let height = u32::from_be_bytes(bytes[20..24].try_into().unwrap());
    Ok((width, height))
}

fn write_error(package: &std::path::Path, message: &str) {
    let dir = package.join(".preview");
    let _ = fs::create_dir_all(&dir);
    let _ = fs::write(dir.join("last-error.txt"), message);
}

fn clear_error(package: &std::path::Path) {
    let _ = fs::remove_file(package.join(".preview/last-error.txt"));
}

struct Cli {
    package: PathBuf,
    png: Option<PathBuf>,
    tree: Option<PathBuf>,
    dump: bool,
    theme: String,
    size: (f32, f32),
    scale: f32,
    view: Option<String>,
}

impl Cli {
    fn parse(args: impl Iterator<Item = String>) -> Result<Self, String> {
        let mut package = None;
        let mut png = None;
        let mut tree = None;
        let mut dump = false;
        let mut theme = "light".to_string();
        let mut size = (393.0, 852.0);
        let mut scale = 2.0;
        let mut view = None;
        let mut it = args.peekable();
        while let Some(arg) = it.next() {
            match arg.as_str() {
                "--help" | "-h" => return Err(HELP.to_string()),
                "--dump-scene" => dump = true,
                "--png" => png = Some(PathBuf::from(need(&mut it, "--png")?)),
                "--tree" => tree = Some(PathBuf::from(need(&mut it, "--tree")?)),
                "--theme" => theme = need(&mut it, "--theme")?,
                "--size" => size = parse_size(&need(&mut it, "--size")?)?,
                "--scale" => {
                    scale = need(&mut it, "--scale")?
                        .parse()
                        .map_err(|_| "bad --scale".to_string())?;
                }
                "--view" => view = Some(need(&mut it, "--view")?),
                other if other.starts_with('-') => return Err(format!("unknown flag {other}")),
                other => {
                    if package.is_some() {
                        return Err(format!("unexpected argument {other}"));
                    }
                    package = Some(PathBuf::from(other));
                }
            }
        }
        let package = package.ok_or_else(|| HELP.to_string())?;
        if png.is_none() && tree.is_none() && !dump {
            return Err("pass --png, --tree, or --dump-scene".to_string());
        }
        if theme != "light" && theme != "dark" {
            return Err("--theme must be light or dark".to_string());
        }
        Ok(Self {
            package,
            png,
            tree,
            dump,
            theme,
            size,
            scale,
            view,
        })
    }
}

fn need(
    it: &mut std::iter::Peekable<impl Iterator<Item = String>>,
    flag: &str,
) -> Result<String, String> {
    it.next().ok_or_else(|| format!("{flag} needs a value"))
}

fn parse_size(text: &str) -> Result<(f32, f32), String> {
    let (w, h) = text
        .split_once('x')
        .ok_or_else(|| "--size must look like 393x852".to_string())?;
    let width: f32 = w.parse().map_err(|_| "bad width".to_string())?;
    let height: f32 = h.parse().map_err(|_| "bad height".to_string())?;
    if width <= 0.0 || height <= 0.0 {
        return Err("size must be positive".to_string());
    }
    Ok((width, height))
}

const HELP: &str = "\
swiftui-preview <package> --png OUT.png [--tree OUT.json] [--dump-scene]
  --theme light|dark   --size WxH   --scale N   --view TypeName
";
