use std::path::{Path, PathBuf};
use std::sync::{Arc, Mutex};
use std::thread;
use std::time::{Duration, Instant};

use notify::{Event, EventKind, RecommendedWatcher, RecursiveMode, Watcher};
use rune::Waker;

struct HubInner {
    dirty: Option<Instant>,
    inject: bool,
    waker: Option<Waker>,
}

#[derive(Clone)]
pub struct WatchHub {
    inner: Arc<Mutex<HubInner>>,
}

impl WatchHub {
    pub fn new() -> Self {
        Self {
            inner: Arc::new(Mutex::new(HubInner {
                dirty: None,
                inject: false,
                waker: None,
            })),
        }
    }

    pub fn set_waker(&self, waker: Waker) {
        let mut guard = lock(&self.inner);
        guard.waker = Some(waker);
    }

    pub fn dirty_at(&self) -> Option<Instant> {
        lock(&self.inner).dirty
    }

    pub fn clear_dirty(&self) {
        lock(&self.inner).dirty = None;
    }

    pub fn take_inject(&self) -> bool {
        let mut guard = lock(&self.inner);
        let flag = guard.inject;
        guard.inject = false;
        flag
    }

    pub fn watch(&self, package: &Path) -> Result<RecommendedWatcher, String> {
        let inner = self.inner.clone();
        let mut watcher =
            notify::recommended_watcher(move |result: Result<Event, notify::Error>| {
                let Ok(event) = result else {
                    return;
                };
                if matches!(event.kind, EventKind::Access(_)) {
                    return;
                }
                note(&inner, &event.paths);
            })
            .map_err(|err| err.to_string())?;
        watcher
            .watch(package, RecursiveMode::Recursive)
            .map_err(|err| err.to_string())?;
        Ok(watcher)
    }
}

fn note(inner: &Mutex<HubInner>, paths: &[PathBuf]) {
    let mut swift = false;
    let mut inject = false;
    for path in paths {
        match classify(path) {
            Some(Kind::Swift) => swift = true,
            Some(Kind::Inject) => inject = true,
            None => {}
        }
    }
    if !swift && !inject {
        return;
    }
    let waker = {
        let mut guard = lock(inner);
        if swift {
            guard.dirty = Some(Instant::now());
        }
        if inject {
            guard.inject = true;
        }
        guard.waker.clone()
    };
    if let Some(waker) = waker.clone() {
        waker();
        if swift {
            thread::spawn(move || {
                thread::sleep(Duration::from_millis(170));
                waker();
            });
        }
    }
}

enum Kind {
    Swift,
    Inject,
}

fn classify(path: &Path) -> Option<Kind> {
    let mut hidden = false;
    for component in path.components() {
        let name = component.as_os_str();
        if name == ".preview" || name == ".build" || name == ".swiftpm" {
            hidden = true;
        }
    }
    if path.file_name().and_then(|name| name.to_str()) == Some("inject.json") && hidden {
        return Some(Kind::Inject);
    }
    if hidden {
        return None;
    }
    if path.extension().and_then(|ext| ext.to_str()) == Some("swift") {
        Some(Kind::Swift)
    } else {
        None
    }
}

fn lock<T>(mutex: &Mutex<T>) -> std::sync::MutexGuard<'_, T> {
    mutex.lock().unwrap_or_else(|err| err.into_inner())
}
