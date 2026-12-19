#!/usr/bin/env bash
# Package the built Image.gz as an AnyKernel3 ZIP in dist/.
# Required env: VARIANT, BUILD_TIME. Appends ZIP_NAME/ZIP_SHA256 to
# dist/<variant>.env.
set -euo pipefail

: "${VARIANT:?}" "${BUILD_TIME:?}"
ZIP_NAME="PixelOS-sweet-${VARIANT}-BakaSU-SuSFS-NoMount-${BUILD_TIME}.zip"

git clone --depth=1 https://github.com/osm0sis/AnyKernel3.git ak3
cp anykernel/anykernel.sh ak3/anykernel.sh
cp kernel/out/arch/arm64/boot/Image.gz ak3/Image.gz

mkdir -p dist
(cd ak3 && zip -r "../dist/${ZIP_NAME}" . -x '.git/*' README.md '*placeholder')

ZIP_SHA256=$(sha256sum "dist/${ZIP_NAME}" | awk '{print $1}')
{
  echo "ZIP_NAME=${ZIP_NAME}"
  echo "ZIP_SHA256=${ZIP_SHA256}"
} >> "dist/${VARIANT}.env"
echo "Packaged dist/${ZIP_NAME} (${ZIP_SHA256})"
