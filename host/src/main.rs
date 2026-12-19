use std::env;
use std::fs;
use std::path::PathBuf;
use std::process::ExitCode;

use rune::{try_run_windows_with_args, AppSpec, RunOptions, WindowSpec};
use swiftui_preview::{
    build_guest, draw_root, draw_window, empty_scene, guest_config, init_package, play, poll,
    repo_root, setup, window_size, HostState, SceneNode, WindowArgs,
};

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
    let mut argv = env::args().skip(1).peekable();
    if argv.peek().map(String::as_str) == Some("init") {
        argv.next();
        let package = PathBuf::from(
            argv.next()
                .ok_or_else(|| "init needs a package path".to_string())?,
        );
        let package = package.canonicalize().map_err(|err| err.to_string())?;
        let repo = repo_root()?;
        let manifest = init_package(&package, &repo)?;
        println!("{}", manifest.display());
        return Ok(());
    }
    if argv.peek().map(String::as_str) == Some("new") {
        argv.next();
        let name = argv
            .next()
            .ok_or_else(|| "new needs a package name".to_string())?;
        let mut parent = env::current_dir().map_err(|err| err.to_string())?;
        while let Some(arg) = argv.next() {
            match arg.as_str() {
                "--dir" => {
                    parent = PathBuf::from(
                        argv.next()
                            .ok_or_else(|| "--dir needs a path".to_string())?,
                    );
                }
                other => return Err(format!("unexpected argument {other}")),
            }
        }
        let repo = repo_root()?;
        let package = swiftui_preview::new_package(&name, &parent, &repo)?;
        println!("Created {}", package.display());
        println!("swiftui-preview {}", package.display());
        return Ok(());
    }
    let args = Cli::parse(argv)?;
    let package = args.package.canonicalize().map_err(|err| err.to_string())?;
    let repo = repo_root()?;
    let symbol_dir = repo.join("host/assets/symbols");
    let dynamic_type = "large".to_string();
    let config = guest_config(
        args.view.as_deref(),
        &args.theme,
        &dynamic_type,
        args.size,
        &package,
    );
    let headless = args.png.is_some() || args.tree.is_some() || args.dump;
    let built = match build_guest(&package, &repo, args.view.as_deref(), &config) {
        Ok(built) => built,
        Err(err) => {
            swiftui_preview::write_error(&package, &err);
            if headless {
                return Err(err);
            }
            return open_window(WindowArgs {
                package,
                repo,
                symbol_dir,
                view: args.view,
                theme: args.theme,
                dynamic_type,
                size: args.size,
                preview_name: "Preview".to_string(),
                session: None,
                scene: empty_scene(),
                raw: r#"{"id":"root","kind":"empty"}"#.to_string(),
                library: String::new(),
                index: 0,
                error: Some(err),
            });
        }
    };
    swiftui_preview::clear_error(&package);
    let mut session = built.session;
    let mut scene = built.scene;
    let mut raw = built.raw;
    if let Some(script) = &args.script {
        play(&mut session, &mut scene, &mut raw, script)?;
    }
    if args.dump {
        println!("{}", pretty_json(&raw));
    }
    if let Some(tree) = &args.tree {
        if let Some(parent) = tree.parent() {
            fs::create_dir_all(parent).map_err(|err| err.to_string())?;
        }
        fs::write(tree, pretty_json(&raw)).map_err(|err| err.to_string())?;
    }
    if let Some(png) = &args.png {
        if let Some(parent) = png.parent() {
            fs::create_dir_all(parent).map_err(|err| err.to_string())?;
        }
        let state = SnapState {
            scene: scene.clone(),
            resource_dir: package.clone(),
            symbol_dir: symbol_dir.clone(),
            theme: args.theme.clone(),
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
    if !headless {
        let preview_name = args
            .view
            .clone()
            .unwrap_or_else(|| "ContentView".to_string());
        return open_window(WindowArgs {
            package,
            repo,
            symbol_dir,
            view: args.view,
            theme: args.theme,
            dynamic_type,
            size: args.size,
            preview_name,
            session: Some(session),
            scene,
            raw,
            library: built.library.display().to_string(),
            index: built.index,
            error: None,
        });
    }
    Ok(())
}

fn prepare_vulkan() {
    if std::path::Path::new("/usr/share/vulkan/icd.d/lvp_icd.json").exists() {
        env::set_var("VK_ICD_FILENAMES", "/usr/share/vulkan/icd.d/lvp_icd.json");
        env::set_var("VK_DRIVER_FILES", "/usr/share/vulkan/icd.d/lvp_icd.json");
    }
}

fn open_window(args: WindowArgs) -> Result<(), String> {
    prepare_vulkan();
    let size = window_size(args.size);
    let state = HostState::prepare(args)?;
    let mut spec = AppSpec::without_init("swiftui-preview", size, draw_window);
    spec.poll = Some(poll);
    spec.setup = Some(setup);
    spec.min_size = Some((360.0, 480.0));
    let app = spec.with_state(state);
    try_run_windows_with_args(RunOptions::default(), Vec::<String>::new(), move |_| {
        [WindowSpec::from_app("main", app)]
    })?;
    Ok(())
}

fn pretty_json(raw: &str) -> String {
    serde_json::to_string_pretty(
        &serde_json::from_str::<serde_json::Value>(raw)
            .unwrap_or(serde_json::Value::String(raw.to_string())),
    )
    .unwrap_or_else(|_| raw.to_string())
}

struct SnapState {
    scene: SceneNode,
    resource_dir: PathBuf,
    symbol_dir: PathBuf,
    theme: String,
}

fn draw_snap(state: &SnapState, _: &mut rune::Cx<SnapState>) -> rune::El {
    draw_root(
        &state.scene,
        &state.resource_dir,
        &state.symbol_dir,
        &state.theme,
    )
}

fn snap(
    state: SnapState,
    png: &std::path::Path,
    size: (f32, f32),
    scale: f32,
    theme: &str,
) -> Result<(), String> {
    prepare_vulkan();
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
    let spec = AppSpec::without_init("swiftui-preview", size, draw_snap).with_state(state);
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

struct Cli {
    package: PathBuf,
    png: Option<PathBuf>,
    tree: Option<PathBuf>,
    script: Option<PathBuf>,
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
        let mut script = None;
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
                "--script" => script = Some(PathBuf::from(need(&mut it, "--script")?)),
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
        if theme != "light" && theme != "dark" {
            return Err("--theme must be light or dark".to_string());
        }
        Ok(Self {
            package,
            png,
            tree,
            script,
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
swiftui-preview init <package>
swiftui-preview new <name> [--dir <parent>]
swiftui-preview <package> [--png OUT.png] [--tree OUT.json] [--dump-scene]
  [--script FILE.json] [--theme light|dark] [--size WxH] [--scale N] [--view TypeName]
With no output flag, opens a live window and reloads when Swift files change.
";
