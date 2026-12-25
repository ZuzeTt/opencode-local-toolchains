#!/usr/bin/env bash
# Packages the self-built Clang/LLVM 23.1.8 + LLD + NDK sysroot + Android/Linux compat layer.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
WORK="${TOOLCHAIN_WORK:-$ROOT/.work}"
BUILD="$WORK/build-llvm"
SRC="$WORK/src/llvm-project-23.1.8.src"
NDK="${ANDROID_NDK_HOME:-/mnt/disk_sdb3/Android-Studio/Sdk/ndk/28.2.13676358}"
PACK="$WORK/pack/clang"
OUT="$ROOT/dist"
CLANG_PACK_VERSION="${CLANG_PACK_VERSION:-23.1.8-4}"
TARGET_API="${CLANG_TARGET_API:-37}"
mkdir -p "$OUT"
rm -rf "$PACK"
mkdir -p "$PACK/bin" "$PACK/lib/clang/23/include" "$PACK/sysroot/usr/lib/aarch64-linux-android/$TARGET_API" "$PACK/sysroot/usr/lib/aarch64-linux-android"

# Prefer the newest installed NDK sysroot (API 36 stubs/headers) while keeping the r28c-built
# compiler binaries. This gives target android37 access to newer bionic headers and link stubs.
SYSROOT_NDK="$NDK"
best_api=0
NDK_PARENT="$(dirname "$NDK")"
for c in "$NDK_PARENT"/*; do
  sr="$c/toolchains/llvm/prebuilt/linux-x86_64/sysroot/usr/lib/aarch64-linux-android"
  [ -d "$sr" ] || continue
  maxapi="$(ls "$sr" 2>/dev/null | grep -E '^[0-9]+$' | sort -n | tail -1 || true)"
  if [ -n "$maxapi" ] && [ "$maxapi" -ge "$best_api" ]; then
    best_api="$maxapi"
    SYSROOT_NDK="$c"
  fi
done
[ "$best_api" -gt 0 ] || { echo "package-clang: no Android API lib dirs found" >&2; exit 1; }
SYSROOT="$SYSROOT_NDK/toolchains/llvm/prebuilt/linux-x86_64/sysroot"
API_LIBS="$SYSROOT/usr/lib/aarch64-linux-android/$best_api"
echo "package-clang: sysroot NDK=$SYSROOT_NDK (API $best_api libs -> target $TARGET_API)"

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

# Compiler runtime builtins and libunwind (arm64 Android) expected by the clang driver for the
# default android37 target as well as old android33 aliases.
RT_DEST="$PACK/lib/clang/23/lib/aarch64-unknown-linux-android$TARGET_API"
mkdir -p "$RT_DEST"
NDK_CLANG_LIB="$NDK/toolchains/llvm/prebuilt/linux-x86_64/lib/clang/19/lib/linux"
cp -L "$NDK_CLANG_LIB/libclang_rt.builtins-aarch64-android.a" "$RT_DEST/libclang_rt.builtins.a"
cp -L "$NDK_CLANG_LIB/aarch64/libunwind.a" "$RT_DEST/libunwind.a"
for api in 33 35 36; do
  if [ "$api" != "$TARGET_API" ]; then
    d="$PACK/lib/clang/23/lib/aarch64-unknown-linux-android$api"
    mkdir -p "$d"
    cp -L "$NDK_CLANG_LIB/libclang_rt.builtins-aarch64-android.a" "$d/libclang_rt.builtins.a"
    cp -L "$NDK_CLANG_LIB/aarch64/libunwind.a" "$d/libunwind.a"
  fi
done

# Android NDK sysroot headers + link libraries: newer headers/API libs for default android37,
# plus the old API33 libs (when r28c is present) for explicit --target=...android33 builds.
cp -a "$SYSROOT/usr/include" "$PACK/sysroot/usr/"
cp -a "$API_LIBS/." "$PACK/sysroot/usr/lib/aarch64-linux-android/$TARGET_API/"
if [ -d "$NDK/toolchains/llvm/prebuilt/linux-x86_64/sysroot/usr/lib/aarch64-linux-android/33" ] &&
   [ "33" != "$TARGET_API" ]; then
  mkdir -p "$PACK/sysroot/usr/lib/aarch64-linux-android/33"
  cp -a "$NDK/toolchains/llvm/prebuilt/linux-x86_64/sysroot/usr/lib/aarch64-linux-android/33/." \
    "$PACK/sysroot/usr/lib/aarch64-linux-android/33/"
fi

# glibc-only link libraries used by many portable projects: map them to bionic libc without
# adding a nonexistent DT_NEEDED entry (librt.so etc. are GNU ld linker scripts resolved by lld).
for lib in rt pthread util crypt nsl socket resolv; do
  printf 'INPUT(-lc)\n' > "$PACK/sysroot/usr/lib/aarch64-linux-android/$TARGET_API/lib$lib.so"
  if [ -d "$PACK/sysroot/usr/lib/aarch64-linux-android/33" ]; then
    printf 'INPUT(-lc)\n' > "$PACK/sysroot/usr/lib/aarch64-linux-android/33/lib$lib.so"
  fi
  printf 'INPUT(-lc)\n' > "$PACK/sysroot/usr/lib/aarch64-linux-android/lib$lib.so"
done

# Compat header + static library (pthread cancellation stubs, glibc program_invocation globals,
# gnu_get_libc_version) and the compiler wrapper that force-includes/links them.
mkdir -p "$PACK/compat/include" "$PACK/compat/lib"
cp "$ROOT/compat/clang/oc_compat.h" "$PACK/compat/include/oc_compat.h"
cp "$ROOT/compat/clang/oc-clang-wrapper.sh" "$PACK/bin/oc-clang-wrapper.sh"
chmod 755 "$PACK/bin/oc-clang-wrapper.sh"
NDK_BIN="$NDK/toolchains/llvm/prebuilt/linux-x86_64/bin"
"$NDK_BIN/aarch64-linux-android33-clang" -O2 -fPIC -c "$ROOT/compat/clang/oc_compat.c" -o "$WORK/compat-oc.o"
"$NDK_BIN/llvm-ar" rcs "$PACK/compat/lib/liboc_compat.a" "$WORK/compat-oc.o"
cp -a "$ROOT/notices" "$PACK/notices" 2>/dev/null || true

# Strip pack binaries/libs to keep the download small (never the wrapper script).
STRIP="$NDK/toolchains/llvm/prebuilt/linux-x86_64/bin/llvm-strip"
for f in "$PACK/bin/clang" "$PACK/bin/lld" "$PACK/bin/llvm-ar" "$PACK/bin/llvm-nm" \
         "$PACK/bin/llvm-objcopy" "$PACK/bin/llvm-ranlib" "$PACK/bin/llvm-readelf" \
         "$PACK/bin/llvm-strip" "$PACK/lib/libLLVM.so"* "$PACK/lib/libclang-cpp.so" \
         "$PACK/lib/libc++_shared.so"; do
  [ -f "$f" ] && "$STRIP" --strip-all "$f" 2>/dev/null || true
done

ZIP="$OUT/clang-${CLANG_PACK_VERSION}-arm64.zip"
rm -f "$ZIP"
(cd "$WORK/pack/clang" && zip -9 -r -q "$ZIP" .)
sha256sum "$ZIP"
stat -c '%s' "$ZIP"
ls -lh "$ZIP"
du -sh "$PACK"
