#!/usr/bin/env bash
# Render release notes for both variants from dist/*.env.
# Required env: GITHUB_SHA, GITHUB_REPOSITORY, GITHUB_SERVER_URL.
# Writes release-notes.md in the current directory.
set -euo pipefail

: "${GITHUB_SHA:?}" "${GITHUB_REPOSITORY:?}" "${GITHUB_SERVER_URL:?}"
BUILD_SHORT="${GITHUB_SHA:0:7}"

# shellcheck disable=SC1091
source dist/seventeen.env
S_ZIP="$ZIP_NAME"; S_SHA="$ZIP_SHA256"; S_HEAD="$KERNEL_HEAD"
S_KERNEL="$KERNEL_VERSION"
# shellcheck disable=SC1091
source dist/seventeen-qpr2.env
Q_ZIP="$ZIP_NAME"; Q_SHA="$ZIP_SHA256"; Q_HEAD="$KERNEL_HEAD"
Q_KERNEL="$KERNEL_VERSION"

if [[ "$CLANG_COMMIT" =~ ^[0-9a-f]{40}$ ]]; then
  TOOLCHAIN="ZyC Clang ${CLANG_VERSION} ([llvm-project@${CLANG_COMMIT:0:7}](https://github.com/llvm/llvm-project/commit/${CLANG_COMMIT}))"
else
  TOOLCHAIN="ZyC Clang ${CLANG_VERSION} (LLVM commit unavailable)"
fi

cat > release-notes.md <<EOF
## VantomKernel for Redmi Note 10 Pro (\`sweet\`)

PixelOS Android 17 kernel with BakaSU root, SUSFS inline hooks, and built-in NoMount. Two variants are attached, one per PixelOS branch. Flash the one that matches your ROM.

> [!WARNING]
> Only for \`sweet\` running PixelOS Android 17. Not for MIUI/HyperOS, other Android releases, or other devices. Back up your current boot image before flashing.

### Which ZIP do I flash?

- \`$S_ZIP\` for PixelOS \`seventeen\` (non-QPR).
- \`$Q_ZIP\` for PixelOS \`seventeen-qpr2\`.

### Build

| Item | \`seventeen\` | \`seventeen-qpr2\` |
| --- | --- | --- |
| Package | \`$S_ZIP\` | \`$Q_ZIP\` |
| SHA-256 | \`$S_SHA\` | \`$Q_SHA\` |
| Kernel | \`$S_KERNEL\` | \`$Q_KERNEL\` |
| Kernel source | [PixelOS-Devices/android_kernel_xiaomi_sm6150@${S_HEAD:0:7}](https://github.com/PixelOS-Devices/android_kernel_xiaomi_sm6150/commit/$S_HEAD) | [PixelOS-Devices/android_kernel_xiaomi_sm6150@${Q_HEAD:0:7}](https://github.com/PixelOS-Devices/android_kernel_xiaomi_sm6150/commit/$Q_HEAD) |
| Build commit | [$GITHUB_REPOSITORY@$BUILD_SHORT]($GITHUB_SERVER_URL/$GITHUB_REPOSITORY/commit/$GITHUB_SHA) | [$GITHUB_REPOSITORY@$BUILD_SHORT]($GITHUB_SERVER_URL/$GITHUB_REPOSITORY/commit/$GITHUB_SHA) |
| Toolchain | $TOOLCHAIN | $TOOLCHAIN |

### Components

| Component | Version |
| --- | --- |
| BakaSU | $KSU_NAME (version code $KSU_CODE), SUSFS inline-hook mode |
| SUSFS | $SUSFS_VER, kernel-4.14 backport |
| NoMount | $NOMOUNT_VER, built into the kernel; userspace metamodule is separate |

### Included

- BakaSU kernel root with per-app profiles and metamodule support. The manager app is not in the ZIP.
- SUSFS path and mount hiding, kstat spoofing, uname and cmdline spoofing, sus map, and open redirect interfaces.
- NoMount VFS path redirection compiled into the kernel.
- Charge pump drivers for both sweet hardware variants, TI BQ2597x and LionSemi LN8000, so fast charging works on either board.
- BBR congestion control with \`sch_fq\`, 300 Hz tick rate, jump labels, and power-efficient workqueues.

SUSFS features are kernel capabilities, not a guarantee that every app or integrity check will be bypassed.

### Install

1. Confirm the device is a Redmi Note 10 Pro (\`sweet\`) running PixelOS Android 17, and note whether your ROM is \`seventeen\` or \`seventeen-qpr2\`.
2. Back up the current boot image.
3. Flash the matching ZIP from a compatible custom recovery and reboot.
4. Install a [BakaSU Manager](https://github.com/Baka-SU/BakaSU/releases) compatible with the BakaSU version above, then verify root access.
5. Optional: install the [NoMount metamodule](https://github.com/maxsteeel/nomount/releases) matching the NoMount version above through BakaSU Manager.

The ZIP contains the kernel only. It does not install a ROM, vendor image, recovery, or BakaSU Manager. If the device does not boot, restore the backed-up boot image from recovery or fastboot.

Full feature and compatibility notes: [README]($GITHUB_SERVER_URL/$GITHUB_REPOSITORY/blob/main/README.md)
EOF
echo "Wrote release-notes.md"
