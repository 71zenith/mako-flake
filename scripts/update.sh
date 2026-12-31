#!/usr/bin/env bash
# Update package.nix to the newest upstream MAKO Renderer release.
set -euo pipefail

repo_root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$repo_root"

package_file="package.nix"
current_version="$(sed -n 's/^[[:space:]]*version = "\([^"]*\)";/\1/p' "$package_file" | head -n1)"
if [[ -z "$current_version" ]]; then
  echo "update.sh: could not read version from $package_file" >&2
  exit 1
fi

latest_version="$(
  curl -fsSL 'https://api.github.com/repos/eugeniosegala/MAKO/releases?per_page=100' |
    python3 -c '
import json, re, sys
releases = json.load(sys.stdin)
versions = []
for release in releases:
    if release.get("draft") or release.get("prerelease"):
        continue
    match = re.fullmatch(r"render-v(\d+(?:\.\d+)+)", release.get("tag_name", ""))
    if match:
        versions.append(match.group(1))
if not versions:
    raise SystemExit("no render-v* releases found")
print(max(versions, key=lambda v: tuple(int(p) for p in v.split("."))))
'
)"

if [[ -z "$latest_version" ]]; then
  echo "update.sh: failed to determine latest Renderer release" >&2
  exit 1
fi

if [[ "$latest_version" == "$current_version" ]]; then
  echo "mako-renderer is already up to date ($current_version)"
  exit 0
fi

echo "Updating mako-renderer from $current_version to $latest_version"

tmp_dir="$(mktemp -d)"
trap 'rm -rf "$tmp_dir"' EXIT
asset="MAKO-Renderer-v${latest_version}-linux.tar.xz"
url="https://github.com/eugeniosegala/MAKO/releases/download/render-v${latest_version}/${asset}"

curl -fsSL --retry 3 -o "$tmp_dir/$asset" "$url"
new_hash="$(nix hash file --type sha256 --sri "$tmp_dir/$asset")"

cp "$package_file" "$tmp_dir/package.nix.orig"
python3 - "$package_file" "$latest_version" "$new_hash" <<'PY'
import pathlib, re, sys

path = pathlib.Path(sys.argv[1])
version, file_hash = sys.argv[2], sys.argv[3]
text = path.read_text()
text, version_count = re.subn(
    r'(?m)^(\s*version = ")[^"]*(";)',
    rf"\g<1>{version}\g<2>",
    text,
    count=1,
)
text, hash_count = re.subn(
    r'(?m)^(\s*hash = ")[^"]*(";)',
    rf"\g<1>{file_hash}\g<2>",
    text,
    count=1,
)
if version_count != 1 or hash_count != 1:
    raise SystemExit("failed to update version/hash in package.nix")
path.write_text(text)
PY

if ! nix flake check --no-warn-dirty; then
  echo "update.sh: checks failed for $latest_version; reverting package.nix" >&2
  cp "$tmp_dir/package.nix.orig" "$package_file"
  exit 1
fi

echo "Updated mako-renderer to $latest_version ($new_hash)"
