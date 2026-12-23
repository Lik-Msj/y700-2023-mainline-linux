#!/usr/bin/env bash
# Reproducible ARM64 kernel + DTB + modules cross-build script for Lenovo Legion Y700 (2023 / TB320FC).
#
# Environment overrides:
#   KDIR          Path to existing asphalt-mainline checkout (default: ./src/asphalt-mainline)
#   ODIR          Out-of-tree kernel build directory (default: ./build/kernel)
#   OUT           Output artifact directory (default: ./out)
#   CROSS_COMPILE Cross-compiler prefix (default: aarch64-linux-gnu- on non-arm64 hosts)
#   JOBS          Parallel make jobs (default: nproc)
#   SKIP_PATCH    Set to 1 if KDIR already has patches applied
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
UPSTREAM_URL="${UPSTREAM_URL:-https://github.com/alghiffaryfa19/asphalt-mainline.git}"
UPSTREAM_REV="6c58ad81297913ccb911dca5934354051d3ae483"

KDIR="${KDIR:-$REPO_ROOT/src/asphalt-mainline}"
ODIR="${ODIR:-$REPO_ROOT/build/kernel}"
OUT="${OUT:-$REPO_ROOT/out}"
JOBS="${JOBS:-$(nproc)}"
SKIP_PATCH="${SKIP_PATCH:-0}"

if [[ "$(uname -m)" == "aarch64" ]]; then
  CROSS_COMPILE="${CROSS_COMPILE:-}"
else
  CROSS_COMPILE="${CROSS_COMPILE:-aarch64-linux-gnu-}"
fi

if [[ ! -d "$KDIR/.git" ]]; then
  echo "==> Fetching upstream asphalt-mainline ($UPSTREAM_REV)..."
  mkdir -p "$(dirname "$KDIR")"
  git init "$KDIR"
  git -C "$KDIR" remote add origin "$UPSTREAM_URL"
  git -C "$KDIR" fetch --depth 1 origin "$UPSTREAM_REV"
  git -C "$KDIR" checkout FETCH_HEAD
fi

if [[ "$SKIP_PATCH" != "1" ]]; then
  if [[ -n "$(git -C "$KDIR" status --porcelain)" ]]; then
    echo "ERROR: $KDIR has uncommitted changes. Use a clean checkout or set SKIP_PATCH=1." >&2
    exit 1
  fi
  "$REPO_ROOT/scripts/apply-patches.sh" "$KDIR"
fi

mkdir -p "$ODIR" "$OUT"

echo "==> Merging sm8475.config + configs/y700-asphalt.fragment..."
cp "$KDIR/arch/arm64/configs/sm8475.config" "$ODIR/.config"
KCONFIG_CONFIG="$ODIR/.config" ARCH=arm64 CROSS_COMPILE="$CROSS_COMPILE" \
  "$KDIR/scripts/kconfig/merge_config.sh" -m -O "$ODIR" \
  "$ODIR/.config" "$REPO_ROOT/configs/y700-asphalt.fragment"

make -C "$KDIR" O="$ODIR" ARCH=arm64 CROSS_COMPILE="$CROSS_COMPILE" olddefconfig

echo "==> Building ARM64 Image, sm8475-lenovo-asphalt.dtb, and modules (-j$JOBS)..."
make -C "$KDIR" O="$ODIR" ARCH=arm64 CROSS_COMPILE="$CROSS_COMPILE" -j"$JOBS" \
  Image qcom/sm8475-lenovo-asphalt.dtb modules

rm -rf "$OUT/modules"
mkdir -p "$OUT/modules"
make -C "$KDIR" O="$ODIR" ARCH=arm64 CROSS_COMPILE="$CROSS_COMPILE" \
  INSTALL_MOD_PATH="$OUT/modules" INSTALL_MOD_STRIP=1 modules_install

cp "$ODIR/arch/arm64/boot/Image" "$OUT/Image"
cp "$ODIR/arch/arm64/boot/dts/qcom/sm8475-lenovo-asphalt.dtb" "$OUT/sm8475-lenovo-asphalt.dtb"
cp "$ODIR/.config" "$OUT/kernel.config"

KREL="$(make -s -C "$KDIR" O="$ODIR" ARCH=arm64 CROSS_COMPILE="$CROSS_COMPILE" kernelrelease)"
(cd "$OUT" && sha256sum Image sm8475-lenovo-asphalt.dtb kernel.config > SHA256SUMS.txt)

echo ""
echo "Build complete ($KREL):"
echo "  Kernel  : $OUT/Image"
echo "  DTB     : $OUT/sm8475-lenovo-asphalt.dtb"
echo "  Modules : $OUT/modules/lib/modules/$KREL"
echo "  Hashes  : $OUT/SHA256SUMS.txt"
