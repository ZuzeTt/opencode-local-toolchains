#!/usr/bin/env bash
# Packages qpdf 12.4.4 and poppler-utils 26.12.0 (pdf* tools) into the `doc-tools` pack.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
WORK="${TOOLCHAIN_WORK:-$ROOT/.work}"
NDK="${ANDROID_NDK_HOME:-/mnt/disk_sdb3/Android-Studio/Sdk/ndk/28.2.13676358}"
STRIP="$NDK/toolchains/llvm/prebuilt/linux-x86_64/bin/llvm-strip"
POP="$WORK/build-media-deps/poppler/utils"
QPDF="$WORK/subagent-qpdf/out/qpdf"
PACK="$WORK/pack/doc-tools"
OUT="$ROOT/dist"
VERSION="${DOC_TOOLS_VERSION:-1.0}"

rm -rf "$PACK"
mkdir -p "$PACK/bin" "$PACK/lib" "$PACK/notices" "$OUT"

cp -L "$QPDF" "$PACK/bin/qpdf"
# pandoc 3.15 built with GHC-cross (ghc 9.12.2) for aarch64-linux-android33; dynamic PIE
# needing the bundled Termux runtime libs below.
GHC_OUT="${GHC_OUT:-$WORK/subagent-ghc/out}"
if [ -f "$GHC_OUT/bin/pandoc" ]; then
  cp -L "$GHC_OUT/bin/pandoc" "$PACK/bin/pandoc"
  for lib in libandroid-posix-semaphore.so libandroid-utimes.so libffi.so libgmp.so libiconv.so liblua5.4.so.5.4 libz.so.1; do
    cp -L "$GHC_OUT/lib/$lib" "$PACK/lib/$lib"
  done
  patchelf --set-soname libandroid-posix-semaphore.so "$PACK/lib/libandroid-posix-semaphore.so"
  patchelf --set-soname libandroid-utimes.so "$PACK/lib/libandroid-utimes.so"
else
  PANDOC="${PANDOC_BIN:-/tmp/opencode/bincheck/pandoc-3.15/bin/pandoc}"
  cp -L "$PANDOC" "$PACK/bin/pandoc"
fi
for t in pdfattach pdfdetach pdffonts pdfimages pdfinfo pdfseparate pdftohtml pdftoppm pdftops pdftotext pdfunite; do
  cp -L "$POP/$t" "$PACK/bin/$t"
done
for f in "$PACK/bin/"*; do
  "$STRIP" --strip-unneeded "$f" 2>/dev/null || true
  chmod 755 "$f"
done

cp -L "$WORK/src/poppler-26.12.0/COPYING" "$PACK/notices/Poppler-COPYING" 2>/dev/null || true
cp -L "$WORK/subagent-qpdf/src/qpdf-12.4.4/LICENSE.txt" "$PACK/notices/qpdf-LICENSE.txt" 2>/dev/null || true
cp -L "$WORK/src/freetype-2.14.1/docs/FTL.TXT" "$PACK/notices/Freetype-FTL.TXT" 2>/dev/null || true
cp -L "$WORK/src/libjpeg-turbo-3.2.2/LICENSE.md" "$PACK/notices/libjpeg-turbo-LICENSE.md" 2>/dev/null || true
cp -L "$WORK/src/libpng-1.6.54/LICENSE" "$PACK/notices/libpng-LICENSE" 2>/dev/null || true
cp -L "$WORK/src/lcms2-2.19/COPYING" "$PACK/notices/lcms2-COPYING" 2>/dev/null || true
cp -L "$WORK/src/tiff-4.7.1/LICENSE.md" "$PACK/notices/libtiff-LICENSE.md" 2>/dev/null || true
cp -L "$WORK/src/zlib-1.4/LICENSE" "$PACK/notices/zlib-LICENSE" 2>/dev/null || true
cp -L /tmp/opencode/bincheck/pandoc-3.15/COPYING.md "$PACK/notices/pandoc-COPYING.md" 2>/dev/null || true
printf '%s\n' 'Bundled Termux runtime libraries: libgmp 6.3.0 (LGPLv3+/GPLv2+), libffi 3.8.3 (MIT), libiconv 1.19.1 (LGPL), zlib 1.4 (zlib), lua54 5.4.9 (MIT), libandroid-posix-semaphore 0.1, libandroid-utimes 0.4.' > "$PACK/notices/GHC-cross-runtime-libs.txt"

cat > "$PACK/USAGE.txt" <<'EOF'
OpenCode Local doc-tools (Android arm64)

- qpdf 12.4.4 (C++ NDK clang -O3 -DNDEBUG -flto=thin, static libjpeg-turbo/zlib, built-in crypto).
- poppler-utils 26.12.0: pdfattach, pdfdetach, pdffonts, pdfimages, pdfinfo, pdfseparate,
  pdftohtml, pdftoppm, pdftops, pdftotext, pdfunite (static libpoppler/freetype/libpng/jpeg/tiff/
  lcms2/zlib/webp; delegates: freetype jpeg png tiff lcms zlib, no JPX/curl/nss).
- pandoc 3.15 (GHC 9.12.2 cross-compiled from source for aarch64-linux-android33, dynamic PIE;
  +server +lua; bundled libgmp/libffi/libiconv/liblua5.4/libz/android-* libs in lib/).
EOF

ZIP="$OUT/doc-tools-${VERSION}-arm64.zip"
rm -f "$ZIP"
(cd "$PACK" && zip -9 -r -q "$ZIP" .)
sha256sum "$ZIP"
ls -lh "$ZIP"
du -sh "$PACK"
