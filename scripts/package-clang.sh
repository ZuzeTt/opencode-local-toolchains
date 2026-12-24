#!/usr/bin/env bash
# Packages the self-built Clang/LLVM 23.1.8 + LLD + NDK sysroot into a downloadable pack zip.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
WORK="${TOOLCHAIN_WORK:-$ROOT/.work}"
BUILD="$WORK/build-llvm"
SRC="$WORK/src/llvm-project-23.1.8.src"
NDK="${ANDROID_NDK_HOME:-/mnt/disk_sdb3/Android-Studio/Sdk/ndk/28.2.13676358}"
PACK="$WORK/pack/clang"
OUT="$ROOT/dist"
mkdir -p "$OUT"
rm -rf "$PACK"
mkdir -p "$PACK/bin" "$PACK/lib/clang/23/include" "$PACK/sysroot/usr/lib/aarch64-linux-android/33" "$PACK/sysroot/usr/lib/aarch64-linux-android"

copy_bin() {
  local name="$1"
  local src="$BUILD/bin/$name"
  if [ ! -e "$src" ]; then
    echo "package-clang: missing $src" >&2
    exit 1
  fi
  cp -L "$src" "$PACK/bin/$name"
  chmod 755 "$PACK/bin/$name"
}

for b in clang lld llvm-ar llvm-nm llvm-objcopy llvm-ranlib llvm-readelf llvm-strip; do
  copy_bin "$b"
done

# Runtime shared libraries needed by clang/lld (keep the DT_SONAME file names).
shopt -s nullglob
for f in "$BUILD"/lib/libLLVM.so "$BUILD"/lib/libclang-cpp.so; do
  [ -f "$f" ] || { echo "package-clang: missing $f" >&2; exit 1; }
  cp -L "$f" "$PACK/lib/$(basename "$f")"
done
cp -L "$NDK/toolchains/llvm/prebuilt/linux-x86_64/sysroot/usr/lib/aarch64-linux-android/libc++_shared.so" "$PACK/lib/libc++_shared.so"
cp -L "$NDK/toolchains/llvm/prebuilt/linux-x86_64/sysroot/usr/lib/aarch64-linux-android/libc++_shared.so" "$PACK/sysroot/usr/lib/aarch64-linux-android/libc++_shared.so"

# Clang resource headers (stddef.h, immintrin.h, ...).
RES_INC="$BUILD/lib/clang/23/include"
if [ ! -d "$RES_INC" ]; then
  RES_INC="$BUILD/tools/clang/lib/Headers"
fi
if [ ! -d "$RES_INC" ] || [ -z "$(ls -A "$RES_INC" 2>/dev/null)" ]; then
  echo "package-clang: clang resource headers missing" >&2
  exit 1
fi
cp -a "$RES_INC/." "$PACK/lib/clang/23/include/"
find "$PACK/lib/clang/23/include" -name '*.d' -delete 2>/dev/null || true

# Compiler runtime builtins and libunwind (arm64 Android) expected by the clang driver.
RT_DEST="$PACK/lib/clang/23/lib/aarch64-unknown-linux-android33"
mkdir -p "$RT_DEST"
NDK_CLANG_LIB="$NDK/toolchains/llvm/prebuilt/linux-x86_64/lib/clang/19/lib/linux"
cp -L "$NDK_CLANG_LIB/libclang_rt.builtins-aarch64-android.a" "$RT_DEST/libclang_rt.builtins.a"
cp -L "$NDK_CLANG_LIB/aarch64/libunwind.a" "$RT_DEST/libunwind.a"

# Android NDK sysroot for target aarch64-linux-android33 (headers + link libs/crt).
cp -a "$NDK/toolchains/llvm/prebuilt/linux-x86_64/sysroot/usr/include" "$PACK/sysroot/usr/"
cp -a "$NDK/toolchains/llvm/prebuilt/linux-x86_64/sysroot/usr/lib/aarch64-linux-android/33/." "$PACK/sysroot/usr/lib/aarch64-linux-android/33/"
cp -a "$ROOT/notices" "$PACK/notices" 2>/dev/null || true

# Strip pack binaries/libs to keep the download small.
STRIP="$NDK/toolchains/llvm/prebuilt/linux-x86_64/bin/llvm-strip"
for f in "$PACK/bin/"* "$PACK/lib/libLLVM.so"* "$PACK/lib/libclang-cpp.so" "$PACK/lib/libc++_shared.so"; do
  [ -f "$f" ] && "$STRIP" --strip-all "$f" 2>/dev/null || true
done

ZIP="$OUT/clang-23.1.8-arm64.zip"
rm -f "$ZIP"
(cd "$WORK/pack/clang" && zip -9 -r -q "$ZIP" .)
sha256sum "$ZIP"
ls -lh "$ZIP"
du -sh "$PACK"
