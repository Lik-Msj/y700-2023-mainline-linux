#!/usr/bin/env bash
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PATCH_DIR="$REPO_ROOT/patches/kernel"
SERIES="$PATCH_DIR/series"
KDIR="${1:-}"

if [[ -z "$KDIR" || ! -d "$KDIR" ]]; then
  echo "Usage: $0 <path-to-asphalt-mainline-kernel-tree>" >&2
  exit 1
fi

if [[ ! -f "$SERIES" ]]; then
  echo "ERROR: missing patch series file: $SERIES" >&2
  exit 1
fi

while IFS= read -r patch || [[ -n "$patch" ]]; do
  [[ -z "$patch" || "$patch" == \#* ]] && continue
  patch_path="$PATCH_DIR/$patch"
  if [[ ! -f "$patch_path" ]]; then
    echo "ERROR: missing patch file: $patch_path" >&2
    exit 1
  fi
  echo "==> Checking $patch"
  git -C "$KDIR" apply --check "$patch_path"
  echo "==> Applying $patch"
  git -C "$KDIR" apply "$patch_path"
done < "$SERIES"

echo "All kernel patches applied cleanly to $KDIR."
