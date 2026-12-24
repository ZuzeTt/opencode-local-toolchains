#!/usr/bin/env bash
# Packages the self-built Rust 1.100.1 compiler + cargo + std (Android arm64, host = target)
# into a downloadable pack zip. Runtime libLLVM/libc++_shared are shared from the clang pack.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
WORK="${TOOLCHAIN_WORK:-$ROOT/.work}"
SRC="$WORK/src/rustc-1.100.1-src"
BUILD="$WORK/build-llvm"
NDK="${ANDROID_NDK_HOME:-/mnt/disk_sdb3/Android-Studio/Sdk/ndk/28.2.13676358}"
PACK="$WORK/pack/rust"
OUT="$ROOT/dist"
STAGE2="$SRC/build/aarch64-linux-android/stage2"
CARGO_BIN="$SRC/build/x86_64-unknown-linux-gnu/stage2-tools/aarch64-linux-android/release/cargo"
STRIP="$NDK/toolchains/llvm/prebuilt/linux-x86_64/bin/llvm-strip"

if [ ! -x "$STAGE2/bin/rustc" ]; then
  echo "package-rust: missing $STAGE2/bin/rustc (run scripts/build-rust.sh first)" >&2
  exit 1
fi
if [ ! -x "$CARGO_BIN" ]; then
  echo "package-rust: missing $CARGO_BIN (cargo target build failed)" >&2
  exit 1
fi

rm -rf "$PACK"
mkdir -p "$OUT" "$PACK/bin" "$PACK/lib/rustlib/aarch64-linux-android/lib" "$PACK/notices"

cp -L "$STAGE2/bin/rustc" "$PACK/bin/rustc"
cp -L "$CARGO_BIN" "$PACK/bin/cargo"
chmod 755 "$PACK/bin/rustc" "$PACK/bin/cargo"

# rustc driver dylib and the target standard library.
cp -L "$STAGE2"/lib/librustc_driver-*.so "$PACK/lib/"
# The target standard library lands in the stage1 host's rustlib directory (and in the install
# prefix after x.py install); stage2/lib/rustlib only carries self-contained linker bits.
STD_DIR=""
for d in "$WORK/prefix/rust/lib/rustlib/aarch64-linux-android/lib" \
         "$STAGE2/lib/rustlib/aarch64-linux-android/lib" \
         "$SRC/build/x86_64-unknown-linux-gnu/stage1/lib/rustlib/aarch64-linux-android/lib"; do
  if ls "$d"/libstd-*.rlib >/dev/null 2>&1; then STD_DIR="$d"; break; fi
done
if [ -z "$STD_DIR" ]; then
  echo "package-rust: target standard library not found (run scripts/build-rust.sh first)" >&2
  exit 1
fi
cp -aL "$STD_DIR/." "$PACK/lib/rustlib/aarch64-linux-android/lib/"

# License notices.
for f in LICENSE-APACHE LICENSE-MIT; do
  [ -f "$SRC/$f" ] && cp -L "$SRC/$f" "$PACK/notices/RUST-$f.txt"
done
[ -f "$SRC/src/tools/cargo/LICENSE-THIRD-PARTY" ] && cp -L "$SRC/src/tools/cargo/LICENSE-THIRD-PARTY" "$PACK/notices/CARGO-LICENSE-THIRD-PARTY.txt"
cp -L "$ROOT/notices/LLVM-LICENSE.txt" "$PACK/notices/" 2>/dev/null || true
cp -L "$ROOT/notices/NDK-NOTICE.txt" "$PACK/notices/" 2>/dev/null || true

# Keep the download small: drop compiler debug info/symbols, keep dynamic symbols.
for f in "$PACK/bin/rustc" "$PACK/bin/cargo" "$PACK"/lib/librustc_driver-*.so "$PACK"/lib/rustlib/aarch64-linux-android/lib/*.so; do
  [ -f "$f" ] && "$STRIP" --strip-unneeded "$f" 2>/dev/null || true
done
# rlibs keep their metadata; strip only embedded debug sections where safe.

ZIP="$OUT/rust-1.100.1-arm64.zip"
rm -f "$ZIP"
(cd "$PACK" && zip -9 -r -q "$ZIP" .)
sha256sum "$ZIP"
ls -lh "$ZIP"
du -sh "$PACK"
