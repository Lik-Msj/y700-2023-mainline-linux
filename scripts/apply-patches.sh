#!/usr/bin/env bash
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PATCH_DIR="$REPO_ROOT/patches/kernel"
SERIES="$PATCH_DIR/series"
KDIR="${1:-}"

if [[ -z "$KDIR" || ! -d "$KDIR" ]]; then
  echo "Usage: $0 <path-to-linux-7.3.11-source-tree>" >&2
  exit 1
fi

if [[ ! -f "$SERIES" ]]; then
  echo "ERROR: missing patch series file: $SERIES" >&2
  exit 1
fi

# Prevent git apply from walking up to this outer repository when KDIR is an
# unpacked tarball inside ./src/linux-7.3.11 (which would silently skip patches).
KDIR="$(cd "$KDIR" && pwd -P)"
export GIT_CEILING_DIRECTORIES="$(dirname "$KDIR")"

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

# Verify key Y700 additions actually landed in KDIR
for expected in \
  "arch/arm64/boot/dts/qcom/sm8475-lenovo-asphalt.dts" \
  "drivers/media/platform/qcom/iris/iris_secure_arp.c"; do
  if [[ ! -f "$KDIR/$expected" ]]; then
    echo "ERROR: expected patched file missing after apply: $KDIR/$expected" >&2
    exit 1
  fi
done

echo "All kernel patches applied cleanly to $KDIR."
