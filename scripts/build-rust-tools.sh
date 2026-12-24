#!/usr/bin/env bash
# Builds Rust 1.100.1 tools (rustfmt, clippy, rustdoc, rust-analyzer) for Android arm64 using
# the existing self-built Rust source/build tree and self-built ThinLTO LLVM 23.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
WORK="${TOOLCHAIN_WORK:-$ROOT/.work}"
SRC="$WORK/src/rustc-1.100.1-src"
NDK="${ANDROID_NDK_HOME:-/mnt/disk_sdb3/Android-Studio/Sdk/ndk/28.2.13676358}"
LLVM_PREFIX="$WORK/prefix/llvm"
JOBS="${JOBS:-6}"
export PATH="$NDK/toolchains/llvm/prebuilt/linux-x86_64/bin:$PATH"
export OC_TARGET_LLVM_CONFIG="$LLVM_PREFIX/bin/llvm-config-target"
export OC_TARGET_LLVM_LIBDIR="$LLVM_PREFIX/lib"
cd "$SRC"
./x.py build --stage 2 src/tools/rustfmt src/tools/clippy src/tools/rustdoc src/tools/rust-analyzer -j "$JOBS"
