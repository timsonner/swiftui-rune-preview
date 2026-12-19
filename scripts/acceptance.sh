#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
xvfb_pid=""
cleanup() {
  if [[ -n "${wpid:-}" ]]; then
    kill "$wpid" 2>/dev/null || true
    wait "$wpid" 2>/dev/null || true
  fi
  if [[ -n "${xvfb_pid:-}" ]]; then
    kill "$xvfb_pid" 2>/dev/null || true
    wait "$xvfb_pid" 2>/dev/null || true
  fi
}
trap cleanup EXIT
export PATH="/opt/swift/usr/bin:${PATH}"
if [[ -x /opt/swift/usr/bin/swift ]]; then
  export SWIFT=/opt/swift/usr/bin/swift
fi

echo "== swift build =="
swift build
echo "== swift test =="
swift test

echo "== cargo fmt =="
cargo fmt --check --manifest-path host/Cargo.toml
echo "== cargo clippy =="
cargo clippy --manifest-path host/Cargo.toml --all-targets -- -D warnings
echo "== cargo test =="
cargo test --manifest-path host/Cargo.toml
echo "== cargo build =="
cargo build --manifest-path host/Cargo.toml

bin="host/target/debug/swiftui-preview"
art=".preview/artifacts"
rm -rf "$art"
mkdir -p "$art"
echo "== headless light =="
"$bin" Samples/ClearAirLike --png "$art/light.png" --tree "$art/light.json" --size 393x852 --scale 2 --theme light
echo "== headless dark =="
"$bin" Samples/ClearAirLike --png "$art/dark.png" --tree "$art/dark.json" --size 393x852 --scale 2 --theme dark
python3 scripts/png_check.py 786 1704 "$art/light.png" "$art/dark.png"
echo "== gallery light =="
"$bin" Samples/ComponentGallery --png "$art/gallery-light.png" --tree "$art/gallery-light.json" --size 393x852 --scale 2 --theme light
echo "== gallery dark =="
"$bin" Samples/ComponentGallery --png "$art/gallery-dark.png" --tree "$art/gallery-dark.json" --size 393x852 --scale 2 --theme dark
python3 scripts/png_check.py 786 1704 "$art/gallery-light.png" "$art/gallery-dark.png"
python3 - "$art/gallery-light.json" << 'PY'
import json, sys
blob = open(sys.argv[1], encoding="utf-8").read()
for needle in ("slider", "stepper", "secureField", "tabView", "Gallery"):
    if needle not in blob:
        raise SystemExit(f"gallery tree missing {needle}")
print("gallery tree ok")
PY
python3 - "$art/gallery-step.json" << 'PY'
import json, pathlib, sys
pathlib.Path(sys.argv[1]).write_text(json.dumps([
    {"type": "tap", "kind": "stepper", "label": "Steps"}
]))
PY
"$bin" Samples/ComponentGallery --script "$art/gallery-step.json" --tree "$art/gallery-step-tree.json" --size 393x852 --scale 1
python3 - "$art/gallery-step-tree.json" << 'PY'
import json, sys
data = json.loads(open(sys.argv[1], encoding="utf-8").read())
found = []
def walk(node):
    if isinstance(node, dict):
        if node.get("kind") == "stepper":
            found.append(node.get("props", {}).get("value"))
        for child in node.get("children") or []:
            walk(child)
walk(data)
if 3 not in found and 3.0 not in found:
    raise SystemExit(f"stepper value {found}")
print("gallery stepper ok")
PY
python3 - "$art/light.json" << 'PY'
import json, sys
text = open(sys.argv[1], encoding="utf-8").read()
data = json.loads(text)
blob = json.dumps(data)
if "ClearAir" not in blob or '"kind": "text"' not in blob and '"kind":"text"' not in blob:
    raise SystemExit("tree missing title or text")
if '"kind": "button"' not in blob and '"kind":"button"' not in blob:
    raise SystemExit("tree missing button")
print("tree ok")
PY

echo "== swiftui-preview new =="
new_root="$(mktemp -d)"
"$bin" new HelloDemo --dir "$new_root"
"$bin" "$new_root/HelloDemo" --png "$art/hello-new.png" --tree "$art/hello-new.json" --size 393x852 --scale 2 --theme light
python3 - "$art/hello-new.json" << 'PY'
import json, sys
blob = open(sys.argv[1], encoding="utf-8").read()
if "Hello, world!" not in blob:
    raise SystemExit("new project tree missing greeting")
if '"kind": "button"' not in blob and '"kind":"button"' not in blob:
    raise SystemExit("new project tree missing button")
print("new project ok")
PY
rm -rf "$new_root"

echo "== syntax error =="
tmp="$(mktemp -d)"
while IFS= read -r -d '' f; do
  rel="${f#Samples/ClearAirLike/}"
  mkdir -p "$tmp/$(dirname "$rel")"
  cp "$f" "$tmp/$rel"
done < <(find Samples/ClearAirLike -name '*.swift' -not -path '*/.preview/*' -print0)
printf '\nstruct Broken: View { var body: some View { Text( }\n' >> "$tmp/ContentView.swift"
set +e
err="$("$bin" "$tmp" --png "$art/bad.png" --size 80x80 --scale 1 2>&1)"
code=$?
set -e
if [[ "$code" -eq 0 ]]; then
  echo "syntax error was expected to fail"
  exit 1
fi
printf '%s\n' "$err"
if ! grep -Eq '[A-Za-z0-9_/.-]+\.swift:[0-9]+:[0-9]+' <<< "$err"; then
  echo "stderr missing file:line diagnostic"
  exit 1
fi
if ! grep -Eq '[A-Za-z0-9_/.-]+\.swift:[0-9]+:[0-9]+' "$tmp/.preview/last-error.txt"; then
  echo "last-error.txt missing file:line diagnostic"
  exit 1
fi
rm -rf "$tmp"

echo "== script =="
script_dir="$(mktemp -d)"
cp -a Samples/ClearAirLike/. "$script_dir/"
rm -rf "$script_dir/.preview"
"$bin" "$script_dir" --dump-scene --size 393x852 --scale 1 > "$art/before.json"
python3 - "$art/before.json" "$art/star.json" << 'PY'
import json, pathlib, sys
src, dest = sys.argv[1:]
data = json.loads(pathlib.Path(src).read_text())
pathlib.Path(dest).write_text(json.dumps([
    {"type": "tap", "kind": "button", "label": "Star"}
], indent=2))
print("star script")
PY
"$bin" "$script_dir" --script "$art/star.json" --tree "$art/star-tree.json" --size 393x852 --scale 1
python3 - "$art/star-tree.json" << 'PY'
import json, sys
blob = open(sys.argv[1], encoding="utf-8").read()
if "Starred" not in blob:
    raise SystemExit("star tap did not flip the label")
print("star ok")
PY
python3 - "$art/field.json" << 'PY'
import json, pathlib, sys
pathlib.Path(sys.argv[1]).write_text(json.dumps([
    {"type": "setText", "kind": "textfield", "text": "nampa"}
]))
PY
"$bin" "$script_dir" --script "$art/field.json" --tree "$art/field-tree.json" --size 393x852 --scale 1
python3 - "$art/field-tree.json" << 'PY'
import json, sys
data = json.loads(open(sys.argv[1], encoding="utf-8").read())
found = []
def walk(node):
    if isinstance(node, dict):
        if node.get("kind") == "textfield":
            found.append(node.get("props", {}).get("text"))
        for child in node.get("children") or []:
            walk(child)
walk(data)
if "nampa" not in found:
    raise SystemExit(f"text field value {found}")
print("field ok")
PY
python3 - "$art/nav.json" << 'PY'
import json, pathlib, sys
pathlib.Path(sys.argv[1]).write_text(json.dumps([
    {"type": "tap", "kind": "navlink", "label": "Harbor"}
]))
PY
"$bin" "$script_dir" --script "$art/nav.json" --tree "$art/nav-tree.json" --size 393x852 --scale 1
python3 - "$art/nav-tree.json" << 'PY'
import json, sys
data = json.loads(open(sys.argv[1], encoding="utf-8").read())
def walk(node):
    if isinstance(node, dict):
        if node.get("kind") == "navstack":
            props = node.get("props") or {}
            if props.get("navTitle") == "Harbor" and props.get("backVisible") is True:
                return True
        for child in node.get("children") or []:
            if walk(child):
                return True
    return False
if not walk(data):
    raise SystemExit("navigation did not show Harbor")
print("nav ok")
PY
python3 - "$art/back.json" << 'PY'
import json, pathlib, sys
pathlib.Path(sys.argv[1]).write_text(json.dumps([
    {"type": "tap", "kind": "navlink", "label": "Harbor"},
    {"type": "navPop", "kind": "navstack"}
]))
PY
"$bin" "$script_dir" --script "$art/back.json" --tree "$art/back-tree.json" --size 393x852 --scale 1
python3 - "$art/back-tree.json" << 'PY'
import json, sys
data = json.loads(open(sys.argv[1], encoding="utf-8").read())
def walk(node):
    if isinstance(node, dict):
        if node.get("kind") == "navstack":
            props = node.get("props") or {}
            if props.get("navTitle") == "ClearAir" and props.get("backVisible") is not True:
                return True
        for child in node.get("children") or []:
            if walk(child):
                return True
    return False
if not walk(data):
    raise SystemExit("back did not return to ClearAir")
print("back ok")
PY
rm -rf "$script_dir"

echo "== guest index =="
idx="$(mktemp -d)"
cp -a Samples/ClearAirLike/. "$idx/"
rm -rf "$idx/.preview"
"$bin" "$idx" --dump-scene --size 80x80 --scale 1 > "$art/idx-a.json"
n1="$(tr -d '[:space:]' < "$idx/.preview/build-count")"
lib1="$(head -n 1 "$idx/.preview/loaded.txt")"
python3 - "$idx/ContentView.swift" << 'PY'
import pathlib, sys
path = pathlib.Path(sys.argv[1])
text = path.read_text()
path.write_text(text.replace('.navigationTitle("ClearAir")', '.navigationTitle("ClearAir Next")', 1))
PY
"$bin" "$idx" --dump-scene --size 80x80 --scale 1 > "$art/idx-b.json"
n2="$(tr -d '[:space:]' < "$idx/.preview/build-count")"
lib2="$(head -n 1 "$idx/.preview/loaded.txt")"
python3 - "$art/idx-b.json" "$n1" "$n2" "$lib1" "$lib2" << 'PY'
import json, sys
blob, n1, n2, lib1, lib2 = sys.argv[1:]
text = open(blob, encoding="utf-8").read()
if "ClearAir Next" not in text:
    raise SystemExit("second load did not use the edited title")
if int(n2) <= int(n1):
    raise SystemExit(f"build count did not increase ({n1} -> {n2})")
if lib1 == lib2 or "guest-" not in lib2:
    raise SystemExit(f"loader reused {lib1} / {lib2}")
print(f"index {n1} -> {n2}")
print(lib2)
PY
rm -rf "$idx"

has_live_display() {
  if [[ -n "${WAYLAND_DISPLAY:-}" && -n "${XDG_RUNTIME_DIR:-}" && -S "${XDG_RUNTIME_DIR}/${WAYLAND_DISPLAY}" ]]; then
    return 0
  fi
  if command -v xdpyinfo >/dev/null 2>&1 && xdpyinfo >/dev/null 2>&1; then
    return 0
  fi
  return 1
}
if ! has_live_display; then
  if ! command -v Xvfb >/dev/null; then
    echo "Xvfb missing"
    exit 1
  fi
  Xvfb :98 -screen 0 1280x900x24 >/tmp/xvfb.log 2>&1 &
  xvfb_pid=$!
  export DISPLAY=:98
  sleep 0.5
fi

echo "== hot reload =="
live="$(mktemp -d)"
cp -a Samples/ClearAirLike/. "$live/"
rm -rf "$live/.preview"
log="$art/window.log"
"$bin" "$live" --size 393x852 --theme light > "$log" 2>&1 &
wpid=$!
python3 - "$live/.preview/live.json" << 'PY'
import json, pathlib, sys, time
path = pathlib.Path(sys.argv[1])
for _ in range(180):
    if path.exists():
        data = json.loads(path.read_text())
        blob = json.dumps(data.get("scene"))
        if data.get("error") in (None, "") and "ClearAir" in blob and "Star" in blob:
            print("window ready", data.get("pid"), data.get("index"))
            sys.exit(0)
    time.sleep(1)
raise SystemExit("window did not publish a scene")
PY
ready_pid="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["pid"])' "$live/.preview/live.json")"
ready_index="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["index"])' "$live/.preview/live.json")"
if ! kill -0 "$wpid"; then
  echo "window exited early"
  cat "$log"
  exit 1
fi
if [[ "$ready_pid" != "$wpid" ]]; then
  echo "live pid $ready_pid is not window pid $wpid"
  exit 1
fi
mkdir -p "$live/.preview"
python3 - "$live/.preview/inject.json" << 'PY'
import json, pathlib, sys
pathlib.Path(sys.argv[1]).write_text(json.dumps({"type":"tap","kind":"button","label":"Star"}))
PY
python3 - "$live/.preview/live.json" << 'PY'
import json, pathlib, sys, time
path = pathlib.Path(sys.argv[1])
for _ in range(60):
    if path.exists() and "Starred" in path.read_text():
        print("starred")
        sys.exit(0)
    time.sleep(0.5)
raise SystemExit("toggle did not stick in the live scene")
PY
python3 - "$live/ContentView.swift" << 'PY'
import pathlib, sys
path = pathlib.Path(sys.argv[1])
text = path.read_text()
path.write_text(text.replace('.navigationTitle("ClearAir")', '.navigationTitle("ClearAir Reloaded")', 1))
PY
python3 - "$live/.preview/live.json" "$ready_index" "$wpid" << 'PY'
import json, pathlib, sys, time
path = pathlib.Path(sys.argv[1])
old = int(sys.argv[2])
pid = int(sys.argv[3])
for _ in range(180):
    if path.exists():
        data = json.loads(path.read_text())
        blob = json.dumps(data.get("scene"))
        if (
            "ClearAir Reloaded" in blob
            and "Starred" in blob
            and int(data.get("index") or 0) > old
            and int(data.get("pid") or 0) == pid
            and data.get("error") in (None, "")
        ):
            print("reloaded", data.get("index"), data.get("library"))
            sys.exit(0)
    time.sleep(1)
text = path.read_text() if path.exists() else ""
raise SystemExit("reload did not keep state\n" + text[-2000:])
PY
if ! kill -0 "$wpid"; then
  echo "window died during reload"
  cat "$log"
  exit 1
fi
printf '\nstruct Broken: View { var body: some View { Text( }\n' >> "$live/ContentView.swift"
python3 - "$live/.preview/live.json" "$wpid" << 'PY'
import json, pathlib, re, sys, time
path = pathlib.Path(sys.argv[1])
pid = int(sys.argv[2])
pat = re.compile(r"[A-Za-z0-9_./-]+\.swift:[0-9]+:[0-9]+")
for _ in range(180):
    if path.exists():
        data = json.loads(path.read_text())
        err = data.get("error") or ""
        blob = json.dumps(data.get("scene"))
        if pat.search(err) and "ClearAir Reloaded" in blob and "Starred" in blob and int(data.get("pid") or 0) == pid:
            print("overlay kept last scene")
            sys.exit(0)
    time.sleep(1)
text = path.read_text() if path.exists() else ""
raise SystemExit("error overlay did not keep the last scene\n" + text[-2000:])
PY
kill "$wpid" || true
wait "$wpid" || true
rm -rf "$live"
echo "acceptance ok"
