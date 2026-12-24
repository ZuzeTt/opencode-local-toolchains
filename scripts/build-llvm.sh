#!/usr/bin/env bash
# Self-builds LLVM/Clang/LLD 23.1.8 for Android arm64 (bionic) with the NDK r28c and ThinLTO.
# Outputs build-llvm/bin/{clang,lld,llvm-*}, libLLVM, and clang resource headers.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
WORK="${TOOLCHAIN_WORK:-$ROOT/.work}"
SRC="$WORK/src/llvm-project-23.1.8.src"
NDK="${ANDROID_NDK_HOME:-/mnt/disk_sdb3/Android-Studio/Sdk/ndk/28.2.13676358}"
mkdir -p "$WORK/src" "$WORK/dl" "$WORK/prefix"
if [ ! -d "$SRC" ]; then
  tar -xf "$WORK/dl/llvm-project-23.1.8.src.tar.xz" -C "$WORK/src"
fi
cmake -G Ninja -S "$SRC/llvm" -B "$WORK/build-llvm" \
  -DCMAKE_TOOLCHAIN_FILE="$NDK/build/cmake/android.toolchain.cmake" \
  -DANDROID_ABI=arm64-v8a -DANDROID_PLATFORM=android-33 \
  -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX="$WORK/prefix/llvm" \
  -DLLVM_ENABLE_LTO=Thin -DLLVM_USE_LINKER=lld \
  -DLLVM_ENABLE_PROJECTS="clang;lld" -DLLVM_TARGETS_TO_BUILD="AArch64" \
  -DLLVM_DEFAULT_TARGET_TRIPLE=aarch64-linux-android33 \
  -DLLVM_TABLEGEN=/usr/lib/llvm/23/bin/llvm-tblgen \
  -DCLANG_TABLEGEN=/usr/lib/llvm/23/bin/clang-tblgen \
  -DLLVM_NATIVE_TOOL_DIR=/usr/lib/llvm/23/bin \
  -DLLVM_BUILD_LLVM_DYLIB=ON -DLLVM_LINK_LLVM_DYLIB=ON \
  -DLLVM_ENABLE_RTTI=ON -DLLVM_ENABLE_EH=ON \
  -DLLVM_ENABLE_ZLIB=OFF -DLLVM_ENABLE_ZSTD=OFF -DLLVM_ENABLE_LIBXML2=OFF \
  -DLLVM_ENABLE_FFI=OFF -DLLVM_ENABLE_LIBEDIT=OFF -DLLVM_ENABLE_BINDINGS=OFF \
  -DLLVM_INCLUDE_TESTS=OFF -DLLVM_INCLUDE_DOCS=OFF -DLLVM_INCLUDE_EXAMPLES=OFF \
  -DLLVM_INCLUDE_BENCHMARKS=OFF -DLLVM_ENABLE_ASSERTIONS=OFF \
  -DCLANG_ENABLE_STATIC_ANALYZER=OFF -DCLANG_INCLUDE_TESTS=OFF -DCLANG_INCLUDE_DOCS=OFF
ninja -C "$WORK/build-llvm" -j"${JOBS:-4}" clang lld llvm-ar llvm-objcopy llvm-nm llvm-strip llvm-ranlib llvm-readelf llvm-config clang-resource-headers
