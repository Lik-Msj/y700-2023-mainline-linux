#!/usr/bin/env bash
# Reproducible ARM64 kernel + DTB + modules cross-build script for Lenovo Legion Y700 (2023 / TB320FC).
# Base: Official kernel.org mainline Linux 7.3.11 + patches/kernel/0001..0010.
#
# Environment overrides:
#   KDIR          Path to existing Linux 7.3.11 source tree (default: ./src/linux-7.3.11)
#   KERNEL_URL    Mirror URL for linux-7.3.11.tar.xz
#   ODIR          Out-of-tree kernel build directory (default: ./build/kernel)
#   OUT           Output artifact directory (default: ./out)
#   CROSS_COMPILE Cross-compiler prefix (default: aarch64-linux-gnu- on non-arm64 hosts)
#   JOBS              Parallel make jobs (default: nproc)
#   SKIP_PATCH        Set to 1 if KDIR already has patches applied
#   KBUILD_BUILD_USER Kernel banner build user (default: codecodev)
#   KBUILD_BUILD_HOST Kernel banner build host (default: build)
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
KERNEL_VER="7.3.11"
KERNEL_TARBALL="linux-${KERNEL_VER}.tar.xz"
KERNEL_SHA256="8113b22d40f3b971283e134e5c666b3ad7f3874d9c1e9bbc0356ca3ff6cfc65e"
KERNEL_URL="${KERNEL_URL:-https://cdn.kernel.org/pub/linux/kernel/v7.x/${KERNEL_TARBALL}}"

KDIR="${KDIR:-$REPO_ROOT/src/linux-${KERNEL_VER}}"
ODIR="${ODIR:-$REPO_ROOT/build/kernel}"
OUT="${OUT:-$REPO_ROOT/out}"
JOBS="${JOBS:-$(nproc)}"
SKIP_PATCH="${SKIP_PATCH:-0}"

# Sanitize embedded /proc/version build user@host so local machine identity
# is not baked into compiled kernel binaries by default.
export KBUILD_BUILD_USER="${KBUILD_BUILD_USER:-codecodev}"
export KBUILD_BUILD_HOST="${KBUILD_BUILD_HOST:-build}"

if [[ "$(uname -m)" == "aarch64" ]]; then
  CROSS_COMPILE="${CROSS_COMPILE:-}"
else
  CROSS_COMPILE="${CROSS_COMPILE:-aarch64-linux-gnu-}"
fi

if [[ ! -d "$KDIR" ]]; then
  mkdir -p "$(dirname "$KDIR")"
  TAR_PATH="$(dirname "$KDIR")/${KERNEL_TARBALL}"
  if [[ ! -f "$TAR_PATH" ]]; then
    echo "==> Downloading official ${KERNEL_TARBALL}..."
    curl -fL "$KERNEL_URL" -o "${TAR_PATH}.part"
    mv "${TAR_PATH}.part" "$TAR_PATH"
  fi
  echo "==> Verifying SHA-256 of ${KERNEL_TARBALL}..."
  echo "${KERNEL_SHA256}  ${TAR_PATH}" | sha256sum -c -
  echo "==> Extracting ${KERNEL_TARBALL}..."
  tar -xf "$TAR_PATH" -C "$(dirname "$KDIR")"
fi

if [[ "$SKIP_PATCH" != "1" ]]; then
  if [[ -f "$KDIR/.y700-patches-applied" ]]; then
    echo "ERROR: $KDIR already has patches applied. Set SKIP_PATCH=1 or use a clean tree." >&2
    exit 1
  fi
  "$REPO_ROOT/scripts/apply-patches.sh" "$KDIR"
  touch "$KDIR/.y700-patches-applied"
fi

mkdir -p "$ODIR" "$OUT"
KDIR_ABS="$(cd "$KDIR" && pwd -P)"
ODIR_ABS="$(cd "$ODIR" && pwd -P)"
PREFIX_FLAGS="-ffile-prefix-map=${KDIR_ABS}=. -ffile-prefix-map=${ODIR_ABS}=."
export KCFLAGS="${KCFLAGS:+${KCFLAGS} }${PREFIX_FLAGS}"

echo "==> Configuring kernel from configs/y700-asphalt.defconfig..."
cp "$REPO_ROOT/configs/y700-asphalt.defconfig" "$ODIR/.config"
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
