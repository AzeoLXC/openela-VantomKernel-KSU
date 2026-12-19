#!/usr/bin/env bash
# Build one kernel variant and write dist/<variant>.env metadata.
# Required env: VARIANT (seventeen|seventeen-qpr2), BUILD_TIME,
# KSU_REPO, KSU_BRANCH. Optional: KERNEL_HEAD (resolved when unset).
set -euo pipefail

: "${VARIANT:?}" "${BUILD_TIME:?}" "${KSU_REPO:?}" "${KSU_BRANCH:?}"
ROOT="$PWD"
KERNEL_REPO="https://github.com/PixelOS-Devices/android_kernel_xiaomi_sm6150.git"

if [ -z "${KERNEL_HEAD:-}" ]; then
  KERNEL_HEAD=$(curl -fsSL \
    "https://api.github.com/repos/PixelOS-Devices/android_kernel_xiaomi_sm6150/commits/${VARIANT}" \
    | jq -er '.sha')
fi

# Toolchains
mkdir -p clang
aria2c -q -s 16 -x 16 \
  "https://github.com/ZyCromerZ/Clang/releases/download/17.0.0-20230725-release/Clang-17.0.0-20230725.tar.gz" \
  -o clang.tar.gz
tar -xzf clang.tar.gz -C clang/
rm -f clang.tar.gz
git clone --depth=1 https://github.com/greenforce-project/gcc-arm64 -b main gcc64
git clone --depth=1 https://github.com/greenforce-project/gcc-arm -b main gcc32

# Kernel source, pinned to the resolved upstream head
git clone --depth=1 -b "$VARIANT" "$KERNEL_REPO" kernel
cd kernel
if [ "$(git rev-parse HEAD)" != "$KERNEL_HEAD" ]; then
  git fetch --depth=1 origin "$KERNEL_HEAD"
  git checkout -q "$KERNEL_HEAD"
fi

# sweet ships with either a BQ2597x or an LN8000 charge pump;
# upstream only carries the BQ2597x driver.
python3 ../scripts/patch/ln8000.py

python3 ../scripts/patch/susfs_nomount.py \
  --ksu-repo "$KSU_REPO" \
  --ksu-branch "$KSU_BRANCH"

# BakaSU uses SUSFS inline hooks for this 4.14 non-GKI kernel.
curl -fsSL \
  https://raw.githubusercontent.com/JackA1ltman/NonGKI_Kernel_Build_2nd/mainline/Patches/susfs_inline_hook_patches.sh \
  -o /tmp/susfs_inline_hook_patches.sh
bash /tmp/susfs_inline_hook_patches.sh

export ARCH=arm64
export SUBARCH=arm64
export PATH="$ROOT/clang/bin:$ROOT/gcc64/bin:$ROOT/gcc32/bin:$PATH"
export CROSS_COMPILE_COMPAT="$ROOT/gcc32/bin/arm-eabi-"
export CROSS_COMPILE_ARM32="$ROOT/gcc32/bin/arm-eabi-"
export KBUILD_BUILD_USER="azeolxc"
export KBUILD_BUILD_HOST="PixelOS-sweet"

make O=out ARCH=arm64 sweet_defconfig

scripts/config --file out/.config \
  -e CONFIG_KSU \
  -e CONFIG_DEBUG_KERNEL \
  -e CONFIG_KALLSYMS \
  -e CONFIG_KALLSYMS_ALL \
  -e CONFIG_KPROBES \
  -e CONFIG_KRETPROBES \
  -e CONFIG_KSU_SUSFS \
  -e CONFIG_KSU_SUSFS_SUS_PATH \
  -e CONFIG_KSU_SUSFS_SUS_MOUNT \
  -e CONFIG_KSU_SUSFS_AUTO_ADD_SUS_KSU_DEFAULT_MOUNT \
  -e CONFIG_KSU_SUSFS_AUTO_ADD_SUS_BIND_MOUNT \
  -e CONFIG_KSU_SUSFS_SUS_KSTAT \
  -e CONFIG_KSU_SUSFS_TRY_UMOUNT \
  -e CONFIG_KSU_SUSFS_SPOOF_UNAME \
  -e CONFIG_KSU_SUSFS_ENABLE_LOG \
  -e CONFIG_KSU_SUSFS_HIDE_KSU_SUSFS_SYMBOLS \
  -e CONFIG_KSU_SUSFS_SPOOF_CMDLINE_OR_BOOTCONFIG \
  -e CONFIG_KSU_SUSFS_OPEN_REDIRECT \
  -e CONFIG_KSU_SUSFS_SUS_MAP \
  -e CONFIG_NOMOUNT \
  -e CONFIG_CHARGER_LN8000 \
  -d CONFIG_HZ_100 \
  -e CONFIG_HZ_300 \
  --set-val CONFIG_HZ 300 \
  -e CONFIG_JUMP_LABEL \
  -e CONFIG_WQ_POWER_EFFICIENT_DEFAULT \
  -e CONFIG_TCP_CONG_ADVANCED \
  -e CONFIG_TCP_CONG_BBR \
  --set-str CONFIG_DEFAULT_TCP_CONG "bbr" \
  -e CONFIG_NET_SCH_FQ \
  -d CONFIG_PROFILING

make O=out ARCH=arm64 olddefconfig
grep -q '^CONFIG_KALLSYMS_ALL=y$' out/.config || {
  echo "CONFIG_KALLSYMS_ALL was not enabled; BakaSU static symbol checks cannot pass."
  exit 1
}
grep -q '^CONFIG_CHARGER_LN8000=y$' out/.config || {
  echo "CONFIG_CHARGER_LN8000 was not enabled; LN8000 sweet units would lose fast charging."
  exit 1
}

make -j"$(nproc --all)" O=out ARCH=arm64 \
  LLVM=1 \
  LLVM_IAS=1 \
  CC=clang \
  CLANG_TRIPLE=aarch64-linux-gnu- \
  CROSS_COMPILE="$ROOT/gcc64/bin/aarch64-elf-" \
  CROSS_COMPILE_COMPAT="$ROOT/gcc32/bin/arm-eabi-" \
  CROSS_COMPILE_ARM32="$ROOT/gcc32/bin/arm-eabi-" \
  Image.gz dtbs 2>&1 | tee build.log

KSU_NAME=$(awk -F': ' '/-- BakaSU version name:/ {gsub(/[[:space:]]/, "", $2); print $2; exit}' build.log)
KSU_CODE=$(awk -F': ' '/-- BakaSU version code:/ {gsub(/[[:space:]]/, "", $2); print $2; exit}' build.log)
SUSFS_VER=$(awk -F': ' '/-- SUSFS_VERSION:/ {gsub(/[[:space:]]/, "", $2); print $2; exit}' build.log)
NOMOUNT_VER=$(awk -F'"' '/NOMOUNT_BASE_VERSION/ {print $2; exit}' fs/nomount/nomount.h)
test -s out/include/config/kernel.release
KERNEL_VERSION=$(cat out/include/config/kernel.release)
CLANG_VERSION=$(clang --version | sed -nE 's/.*clang version ([^ ]+).*/\1/p' | head -n 1)
CLANG_COMMIT=$(clang --version | sed -nE 's/.*llvm-project(\.git)? ([0-9a-f]{40}).*/\2/p' | head -n 1)

cd "$ROOT"
mkdir -p dist
cat > "dist/${VARIANT}.env" <<EOF
VARIANT=${VARIANT}
KERNEL_HEAD=${KERNEL_HEAD}
KERNEL_VERSION=${KERNEL_VERSION:-unknown}
KSU_NAME=${KSU_NAME:-unknown}
KSU_CODE=${KSU_CODE:-unknown}
SUSFS_VER=${SUSFS_VER:-unknown}
NOMOUNT_VER=${NOMOUNT_VER:-unknown}
CLANG_VERSION=${CLANG_VERSION:-unknown}
CLANG_COMMIT=${CLANG_COMMIT:-unknown}
EOF
