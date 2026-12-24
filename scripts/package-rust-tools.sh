#!/usr/bin/env bash
# Packages the self-built Rust 1.100.1 tools (rustfmt/cargo-fmt, clippy, rustdoc, rust-analyzer)
# into a downloadable pack zip. Runtime librustc_driver is shared from the rust pack.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
WORK="${TOOLCHAIN_WORK:-$ROOT/.work}"
SRC="$WORK/src/rustc-1.100.1-src"
NDK="${ANDROID_NDK_HOME:-/mnt/disk_sdb3/Android-Studio/Sdk/ndk/28.2.13676358}"
REL="$SRC/build/x86_64-unknown-linux-gnu/stage2-tools/aarch64-linux-android/release"
PACK="$WORK/pack/rust-tools"
OUT="$ROOT/dist"
STRIP="$NDK/toolchains/llvm/prebuilt/linux-x86_64/bin/llvm-strip"
mkdir -p "$OUT" "$PACK/bin" "$PACK/notices"
copy_bin() {
  local src="$1" dst="$2"
  [ -f "$REL/$src" ] || { echo "package-rust-tools: missing $REL/$src" >&2; exit 1; }
  cp -L "$REL/$src" "$PACK/bin/$dst"
  chmod 755 "$PACK/bin/$dst"
}
copy_bin rustfmt rustfmt
copy_bin cargo-fmt cargo-fmt
copy_bin cargo-clippy cargo-clippy
copy_bin clippy-driver clippy-driver
copy_bin rustdoc-tool-binary rustdoc
copy_bin rust-analyzer rust-analyzer
copy_bin rust-analyzer-proc-macro-srv rust-analyzer-proc-macro-srv
for f in "$WORK/pack/rust/notices/"*; do [ -f "$f" ] && cp -L "$f" "$PACK/notices/"; done
cp -L "$ROOT/notices/LLVM-LICENSE.txt" "$PACK/notices/" 2>/dev/null || true
for f in "$PACK"/bin/*; do "$STRIP" --strip-unneeded "$f" 2>/dev/null || true; done
ZIP="$OUT/rust-tools-1.100.1-arm64.zip"
rm -f "$ZIP"
(cd "$PACK" && zip -9 -r -q "$ZIP" .)
sha256sum "$ZIP"
ls -lh "$ZIP"
du -sh "$PACK"
