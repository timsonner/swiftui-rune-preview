use std::collections::HashMap;
use std::fs;
use std::mem;
use std::path::{Path, PathBuf};
use std::sync::atomic::{AtomicBool, Ordering};
use std::sync::{Arc, Mutex};
use std::thread;
use std::time::Duration;

use notify::RecommendedWatcher;
use rune::{TextEdit, Tx, Waker};
use serde_json::Value;

use crate::guest::{
    clear_error, compile_guest, guest_config, open_guest, write_error, CompiledGuest, GuestSession,
};
use crate::scene::{parse_scene, SceneNode};
use crate::script::{load_steps, resolve, GuestEvent};
use crate::watch::WatchHub;

#[derive(Clone, Debug)]
pub(crate) enum Cmd {
    Tap(String),
    Select { id: String, tag: String },
    NavPop(String),
    Dismiss(String),
    Env,
}

pub struct WindowArgs {
    pub package: PathBuf,
    pub repo: PathBuf,
    pub symbol_dir: PathBuf,
    pub view: Option<String>,
    pub theme: String,
    pub dynamic_type: String,
    pub size: (f32, f32),
    pub preview_name: String,
    pub session: Option<GuestSession>,
    pub scene: SceneNode,
    pub raw: String,
    pub library: String,
    pub index: u64,
    pub error: Option<String>,
}

pub struct HostState {
    pub scene: SceneNode,
    pub raw: String,
    pub resource_dir: PathBuf,
    pub symbol_dir: PathBuf,
    package: PathBuf,
    repo: PathBuf,
    view: Option<String>,
    pub theme: String,
    pub dynamic_type: String,
    pub size: (f32, f32),
    pub preview_name: String,
    pub status: String,
    pub error: Option<String>,
    pub type_menu: bool,
    pub fields: HashMap<String, TextEdit>,
    sent: HashMap<String, String>,
    pub(crate) pending: Vec<Cmd>,
    guest: Option<GuestSession>,
    library: String,
    index: u64,
    hub: WatchHub,
    watcher: Option<RecommendedWatcher>,
    waker: Option<Waker>,
    build: BuildSlot,
    swift_lib: PathBuf,
}

struct BuildSlot {
    running: Arc<AtomicBool>,
    result: Arc<Mutex<Option<Result<CompiledGuest, String>>>>,
}

impl BuildSlot {
    fn new() -> Self {
        Self {
            running: Arc::new(AtomicBool::new(false)),
            result: Arc::new(Mutex::new(None)),
        }
    }

    fn busy(&self) -> bool {
        self.running.load(Ordering::SeqCst)
    }

    fn start(&self, package: PathBuf, repo: PathBuf, view: Option<String>, waker: Option<Waker>) {
        if self.running.swap(true, Ordering::SeqCst) {
            return;
        }
        let running = self.running.clone();
        let slot = self.result.clone();
        thread::spawn(move || {
            let compiled = compile_guest(&package, &repo, view.as_deref());
            *lock(&slot) = Some(compiled);
            running.store(false, Ordering::SeqCst);
            if let Some(waker) = waker {
                waker();
            }
        });
    }

    fn take(&self) -> Option<Result<CompiledGuest, String>> {
        lock(&self.result).take()
    }
}

impl HostState {
    pub fn prepare(args: WindowArgs) -> Result<Self, String> {
        let swift = crate::guest::find_swift()?;
        let swift_lib = crate::guest::swift_lib_dir(&swift)?;
        let mut state = Self {
            scene: args.scene,
            raw: args.raw,
            resource_dir: args.package.clone(),
            symbol_dir: args.symbol_dir,
            package: args.package,
            repo: args.repo,
            view: args.view,
            theme: args.theme,
            dynamic_type: args.dynamic_type,
            size: args.size,
            preview_name: args.preview_name,
            status: if args.error.is_some() {
                "failed".to_string()
            } else {
                "ready".to_string()
            },
            error: args.error,
            type_menu: false,
            fields: HashMap::new(),
            sent: HashMap::new(),
            pending: Vec::new(),
            guest: args.session,
            library: args.library,
            index: args.index,
            hub: WatchHub::new(),
            watcher: None,
            waker: None,
            build: BuildSlot::new(),
            swift_lib,
        };
        sync_fields(&mut state);
        write_live(&state);
        Ok(state)
    }
}

pub fn window_size(content: (f32, f32)) -> (f32, f32) {
    (content.0 + 48.0, content.1 + 88.0)
}

pub fn setup(state: &mut HostState, waker: Waker) {
    state.waker = Some(waker.clone());
    state.hub.set_waker(waker);
    match state.hub.watch(&state.package) {
        Ok(watcher) => state.watcher = Some(watcher),
        Err(err) => {
            state.status = "watch failed".to_string();
            state.error = Some(err);
        }
    }
}

pub(crate) fn field_slot<'a>(state: &'a mut HostState, id: &str) -> &'a mut TextEdit {
    state.fields.entry(id.to_string()).or_default()
}

pub fn poll(state: &mut HostState, _now: f64, tx: &mut Tx) -> bool {
    let mut changed = false;
    let _ = state.hub.take_inject();
    if apply_inject(state) {
        changed = true;
    } else if inject_waiting(&state.package) {
        tx.wake_after(Duration::from_millis(40));
    }
    if drain_pending(state) {
        changed = true;
    }
    if drain_text(state) {
        changed = true;
    }
    if take_build(state) {
        changed = true;
    }
    if schedule_build(state, tx) {
        changed = true;
    }
    if changed {
        sync_fields(state);
        write_live(state);
    }
    changed
}

fn schedule_build(state: &mut HostState, tx: &mut Tx) -> bool {
    let Some(at) = state.hub.dirty_at() else {
        return false;
    };
    if at.elapsed() < Duration::from_millis(150) {
        tx.wake_after(Duration::from_millis(160));
        return false;
    }
    if state.build.busy() {
        return false;
    }
    state.hub.clear_dirty();
    state.status = "building".to_string();
    let waker = state.waker.clone();
    state.build.start(
        state.package.clone(),
        state.repo.clone(),
        state.view.clone(),
        waker,
    );
    true
}

fn take_build(state: &mut HostState) -> bool {
    let Some(result) = state.build.take() else {
        return false;
    };
    match result {
        Ok(compiled) => match swap_guest(state, compiled) {
            Ok(()) => {
                state.error = None;
                state.status = "reloaded".to_string();
                clear_error(&state.package);
            }
            Err(err) => fail(state, err),
        },
        Err(err) => fail(state, err),
    }
    true
}

fn fail(state: &mut HostState, err: String) {
    state.status = "failed".to_string();
    write_error(&state.package, &err);
    state.error = Some(err);
}

fn swap_guest(state: &mut HostState, compiled: CompiledGuest) -> Result<(), String> {
    let snapshot = match state.guest.as_ref() {
        Some(guest) => guest.export_state()?,
        None => "{\"boxes\":{}}".to_string(),
    };
    let config = guest_config(
        state.view.as_deref(),
        &state.theme,
        &state.dynamic_type,
        state.size,
        &state.package,
    );
    let mut session = open_guest(&compiled, &state.swift_lib, &config, Some(&snapshot))?;
    let (scene, raw) = session.render()?;
    state.guest = Some(session);
    state.scene = scene;
    state.raw = raw;
    state.library = compiled.path.display().to_string();
    state.index = compiled.index;
    state.fields.clear();
    state.sent.clear();
    Ok(())
}

fn inject_waiting(package: &Path) -> bool {
    fs::metadata(package.join(".preview/inject.json")).is_ok()
}

fn apply_inject(state: &mut HostState) -> bool {
    let path = state.package.join(".preview/inject.json");
    let Ok(text) = fs::read_to_string(&path) else {
        return false;
    };
    if text.trim().is_empty() {
        return false;
    }
    let _ = fs::remove_file(&path);
    let steps = match load_steps(&text) {
        Ok(steps) => steps,
        Err(err) => {
            state.error = Some(err);
            return true;
        }
    };
    let mut changed = false;
    for step in steps {
        match resolve(&state.scene, &step) {
            Ok(event) => {
                if let Err(err) = apply_event(state, &event) {
                    state.error = Some(err);
                }
                changed = true;
            }
            Err(err) => {
                state.error = Some(err);
                changed = true;
            }
        }
    }
    changed
}

fn drain_pending(state: &mut HostState) -> bool {
    if state.pending.is_empty() {
        return false;
    }
    let cmds = mem::take(&mut state.pending);
    let mut changed = false;
    for cmd in cmds {
        let event = match cmd {
            Cmd::Tap(id) => GuestEvent {
                kind: "tap".to_string(),
                id,
                text: None,
                value: None,
                tag: None,
                color_scheme: None,
                dynamic_type: None,
            },
            Cmd::Select { id, tag } => GuestEvent {
                kind: "select".to_string(),
                id,
                text: None,
                value: None,
                tag: Some(tag),
                color_scheme: None,
                dynamic_type: None,
            },
            Cmd::NavPop(id) => GuestEvent {
                kind: "navPop".to_string(),
                id,
                text: None,
                value: None,
                tag: None,
                color_scheme: None,
                dynamic_type: None,
            },
            Cmd::Dismiss(id) => GuestEvent {
                kind: "dismissSheet".to_string(),
                id,
                text: None,
                value: None,
                tag: None,
                color_scheme: None,
                dynamic_type: None,
            },
            Cmd::Env => GuestEvent {
                kind: "env".to_string(),
                id: String::new(),
                text: None,
                value: None,
                tag: None,
                color_scheme: Some(state.theme.clone()),
                dynamic_type: Some(state.dynamic_type.clone()),
            },
        };
        if let Err(err) = apply_event(state, &event) {
            state.error = Some(err);
        }
        changed = true;
    }
    changed
}

fn drain_text(state: &mut HostState) -> bool {
    let mut edits = Vec::new();
    for (id, edit) in &state.fields {
        let prev = state.sent.get(id).map(String::as_str).unwrap_or("");
        if edit.text != prev {
            edits.push((id.clone(), edit.text.clone()));
        }
    }
    if edits.is_empty() {
        return false;
    }
    for (id, text) in edits {
        state.sent.insert(id.clone(), text.clone());
        let event = GuestEvent {
            kind: "setText".to_string(),
            id,
            text: Some(text),
            value: None,
            tag: None,
            color_scheme: None,
            dynamic_type: None,
        };
        if let Err(err) = apply_event(state, &event) {
            state.error = Some(err);
        }
    }
    true
}

fn apply_event(state: &mut HostState, event: &GuestEvent) -> Result<(), String> {
    let Some(guest) = state.guest.as_mut() else {
        return Err("guest is not loaded".to_string());
    };
    let (scene, raw) = guest.event(&event.to_json())?;
    state.scene = scene;
    state.raw = raw;
    Ok(())
}

fn sync_fields(state: &mut HostState) {
    let mut live = HashMap::new();
    collect_fields(&state.scene, &mut live);
    for (id, text) in &live {
        match state.fields.get_mut(id) {
            None => {
                state.fields.insert(id.clone(), TextEdit::new(text.clone()));
                state.sent.insert(id.clone(), text.clone());
            }
            Some(edit) => {
                let sent = state.sent.get(id).cloned().unwrap_or_default();
                if edit.text == sent && sent != *text {
                    edit.replace_text(text.clone());
                    state.sent.insert(id.clone(), text.clone());
                } else if edit.text == *text {
                    state.sent.insert(id.clone(), text.clone());
                }
            }
        }
    }
    state.fields.retain(|id, _| live.contains_key(id));
    state.sent.retain(|id, _| live.contains_key(id));
}

fn collect_fields(node: &SceneNode, out: &mut HashMap<String, String>) {
    if node.kind == "textfield" || node.kind == "secureField" || node.kind == "textEditor" {
        out.insert(node.id.clone(), node.props.text.clone().unwrap_or_default());
    }
    for child in &node.children {
        collect_fields(child, out);
    }
}

fn write_live(state: &HostState) {
    let scene = serde_json::from_str::<Value>(&state.raw).unwrap_or(Value::Null);
    let payload = serde_json::json!({
        "pid": std::process::id(),
        "index": state.index,
        "library": state.library,
        "status": state.status,
        "error": state.error,
        "theme": state.theme,
        "dynamicType": state.dynamic_type,
        "scene": scene,
    });
    let dir = state.package.join(".preview");
    let _ = fs::create_dir_all(&dir);
    let pretty = serde_json::to_string_pretty(&payload).unwrap_or_else(|_| "{}".to_string());
    let tmp = dir.join("live.json.tmp");
    if fs::write(&tmp, pretty).is_ok() {
        let _ = fs::rename(&tmp, dir.join("live.json"));
    }
}

pub fn empty_scene() -> SceneNode {
    parse_scene(r#"{"id":"root","kind":"empty"}"#).unwrap_or_else(|_| SceneNode {
        id: "root".to_string(),
        kind: "empty".to_string(),
        props: Default::default(),
        children: Vec::new(),
        mods: Vec::new(),
    })
}

fn lock<T>(mutex: &Mutex<T>) -> std::sync::MutexGuard<'_, T> {
    mutex.lock().unwrap_or_else(|err| err.into_inner())
}
