#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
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
echo "SKIP acceptance 7, 8, and 9 (interactive script, hot reload, guest-n swap). Those are PR 2."
echo "acceptance ok"
