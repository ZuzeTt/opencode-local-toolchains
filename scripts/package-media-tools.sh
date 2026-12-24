#!/usr/bin/env bash
# Packages ffmpeg/ffprobe 9.1, Tesseract 5.5.6 (+ tessdata_fast eng/rus/osd) and
# ImageMagick 7.1.2-38 into the `media-tools` pack.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
WORK="${TOOLCHAIN_WORK:-$ROOT/.work}"
NDK="${ANDROID_NDK_HOME:-/mnt/disk_sdb3/Android-Studio/Sdk/ndk/28.2.13676358}"
STRIP="$NDK/toolchains/llvm/prebuilt/linux-x86_64/bin/llvm-strip"
PREF="$WORK/prefix/media-deps"
PACK="$WORK/pack/media-tools"
OUT="$ROOT/dist"
VERSION="${MEDIA_TOOLS_VERSION:-1.0}"

rm -rf "$PACK"
mkdir -p "$PACK/bin" "$PACK/share/tessdata" "$PACK/share/imagemagick" "$PACK/share/fonts" "$PACK/notices" "$OUT"

# ffmpeg / ffprobe (NDK clang, -O3/-DNDEBUG, static libraries, stripped)
cp -L "$WORK/build-ffmpeg/ffmpeg" "$PACK/bin/ffmpeg"
cp -L "$WORK/build-ffmpeg/ffprobe" "$PACK/bin/ffprobe"
# Tesseract (+ static leptonica/png/jpeg/zlib/freetype/lcms2/webp)
cp -L "$PREF/bin/tesseract" "$PACK/bin/tesseract"
# ImageMagick magick (convert etc are aliases selected by argv[0])
cp -L "$PREF/magick/bin/magick" "$PACK/bin/magick"

for f in "$PACK/bin/"*; do
  "$STRIP" --strip-unneeded "$f" 2>/dev/null || true
  chmod 755 "$f"
done

cp -L "$WORK/dl/tessdata/eng.traineddata" "$WORK/dl/tessdata/rus.traineddata" "$WORK/dl/tessdata/osd.traineddata" "$PACK/share/tessdata/"
cp -a "$PREF/magick/etc/ImageMagick-7/." "$PACK/share/imagemagick/"
cp -L /usr/share/fonts/dejavu/DejaVuSans.ttf "$PACK/share/fonts/DejaVuSans.ttf"
cp -L /usr/share/doc/dejavu-2.37/LICENSE "$PACK/notices/DejaVu-Fonts-LICENSE" 2>/dev/null || cp -L /usr/share/doc/dejavu-2.37/copyright "$PACK/notices/DejaVu-Fonts-copyright" 2>/dev/null || true

cp -L "$WORK/src/ffmpeg-9.1/COPYING.LGPLv2.1" "$PACK/notices/FFmpeg-COPYING.LGPLv2.1" 2>/dev/null || true
cp -L "$WORK/src/ffmpeg-9.1/COPYING.GPLv2" "$PACK/notices/FFmpeg-COPYING.GPLv2" 2>/dev/null || true
cp -L "$WORK/src/tesseract-5.5.6/LICENSE" "$PACK/notices/Tesseract-LICENSE" 2>/dev/null || true
cp -L "$WORK/src/leptonica-1.87.0/leptonica-license.txt" "$PACK/notices/Leptonica-LICENSE" 2>/dev/null || true
cp -L "$WORK/src/ImageMagick-7.1.2-38/LICENSE" "$PACK/notices/ImageMagick-LICENSE" 2>/dev/null || true
cp -L "$WORK/src/libpng-1.6.54/LICENSE" "$PACK/notices/libpng-LICENSE" 2>/dev/null || true
cp -L "$WORK/src/libjpeg-turbo-3.2.2/LICENSE.md" "$PACK/notices/libjpeg-turbo-LICENSE.md" 2>/dev/null || true
cp -L "$WORK/src/freetype-2.14.1/docs/FTL.TXT" "$PACK/notices/Freetype-FTL.TXT" 2>/dev/null || true
cp -L "$WORK/src/lcms2-2.19/COPYING" "$PACK/notices/lcms2-COPYING" 2>/dev/null || true
cp -L "$WORK/src/tiff-4.7.1/LICENSE.md" "$PACK/notices/libtiff-LICENSE.md" 2>/dev/null || true
cp -L "$WORK/src/zlib-1.4/LICENSE" "$PACK/notices/zlib-LICENSE" 2>/dev/null || true
cp -L "$WORK/src/libwebp-1.6.0/COPYING" "$PACK/notices/libwebp-COPYING" 2>/dev/null || true

cat > "$PACK/USAGE.txt" <<'EOF'
OpenCode Local media-tools (Android arm64)

- ffmpeg / ffprobe 9.1 (NDK clang -O3/-DNDEBUG, static libraries, 16KB pages).
- tesseract 5.5.6 with eng/rus/osd tessdata_fast (TESSDATA_PREFIX is set).
- ImageMagick 7.1.2-38: `magick`, `convert`, `identify`, `mogrify`, `montage`, `composite`,
  `compare`, `stream` (static coders; delegates: freetype jpeg png tiff webp lcms zlib).
  A DejaVuSans.ttf font is bundled; pass `-font /path/to/pack/share/fonts/DejaVuSans.ttf` when annotating text.
  Config files are in pack share/imagemagick, exposed via MAGICK_CONFIGURE_PATH.
EOF

ZIP="$OUT/media-tools-${VERSION}-arm64.zip"
rm -f "$ZIP"
(cd "$PACK" && zip -9 -r -q "$ZIP" .)
sha256sum "$ZIP"
ls -lh "$ZIP"
du -sh "$PACK"
