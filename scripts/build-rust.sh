#!/usr/bin/env bash
# Self-builds the Rust 1.100.1 compiler + cargo + std for Android arm64 (host = target =
# aarch64-linux-android) using the host x86_64 Rust as stage0, external self-built ThinLTO LLVM 23
# from build-llvm, ThinLTO for Rust, and NDK r28c clang/lld for linking. Termux's Android patches
# are applied.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
WORK="${TOOLCHAIN_WORK:-$ROOT/.work}"
SRC="$WORK/src/rustc-1.100.1-src"
NDK="${ANDROID_NDK_HOME:-/mnt/disk_sdb3/Android-Studio/Sdk/ndk/28.2.13676358}"
LLVM_PREFIX="$WORK/prefix/llvm"
HOST_LLVM_CONFIG=/usr/lib/llvm/23/bin/llvm-config
STAGE0_RUSTC="${STAGE0_RUSTC:-/opt/rust-bin-1.100.0/bin/rustc}"
STAGE0_CARGO="${STAGE0_CARGO:-/opt/rust-bin-1.100.0/bin/cargo}"
JOBS="${JOBS:-4}"
PKG_PREFIX=/data/user/0/ai.opencode.mobilecode.local/files/toolchains/packs/rust

if [ ! -d "$SRC" ]; then
  mkdir -p "$WORK/src"
  tar -xf "$WORK/dl/rustc-1.100.1-src.tar.xz" -C "$WORK/src"
fi
if [ ! -f "$SRC/.oc-patched" ]; then
  echo "==> applying Android patches to Rust source"
  sed 's|@TERMUX_PKG_API_LEVEL@|33|g' "$ROOT/patches/rust/0001-set-TERMUX_PKG_API_LEVEL.diff" | (cd "$SRC" && patch -p1 --forward --batch)
  for p in 0002-no-signal_handler.patch 0003-link-with-libc++_shared.patch 0005-define-fn-backtrace-getauxval.patch 0007-use-emulated-tls-on-android.patch 0008-cross-compile-error_index_generator.patch 0009-always-export-emutls.patch 0011-allow-unused-crate-deps.patch 0012-target-llvm-config.patch 0013-rust-sysroot-env.patch 0014-cargo-host-runner.patch 0015-openssl-src-android-stdio.patch 0016-bootstrap-tool-llvm-libdir.patch 0017-cargo-clippy-driver-env.patch force-allow-edit-vendor.diff; do
    (cd "$SRC" && patch -p1 --forward --batch < "$ROOT/patches/rust/$p")
  done
  sed "s|@TERMUX_PREFIX@|/data/user/0/ai.opencode.mobilecode.local/files/local-opencode/tmp|g" "$ROOT/patches/rust/0004-set-TMPDIR.patch" | (cd "$SRC" && patch -p1 --forward --batch)
  # Patches under vendor/ must also refresh Cargo's vendored checksum manifest.
  python3 -c 'import hashlib,json,sys; base=sys.argv[1]; rel="src/lib.rs"; p=base+"/.cargo-checksum.json"; d=json.load(open(p)); d["files"][rel]=hashlib.sha256(open(base+"/"+rel,"rb").read()).hexdigest(); open(p,"w").write(json.dumps(d))' "$SRC/vendor/openssl-src-300.6.1+3.6.3"
  touch "$SRC/.oc-patched"
fi

# Prepare our self-built target LLVM prefix for bootstrap's external LLVM config. The wrapper is an
# x86_64 host script that reports target paths (bootstrap runs llvm-config on the build machine).
echo "==> preparing target LLVM prefix"
( cd "$WORK/build-llvm" && ninja -j"$JOBS" install-llvm-headers >/dev/null )
mkdir -p "$LLVM_PREFIX/lib" "$LLVM_PREFIX/bin"
rm -f "$LLVM_PREFIX/lib/libLLVM.so" "$LLVM_PREFIX/lib"/libLLVM.so.* 2>/dev/null || true
if [ -f "$WORK/build-llvm/lib/libLLVM.so" ]; then
  cp -L "$WORK/build-llvm/lib/libLLVM.so" "$LLVM_PREFIX/lib/libLLVM.so"
fi
cat > "$LLVM_PREFIX/bin/llvm-config" <<WRAP
#!/bin/sh
exec "$HOST_LLVM_CONFIG" "\$@"
WRAP
chmod +x "$LLVM_PREFIX/bin/llvm-config"
cat > "$LLVM_PREFIX/bin/llvm-config-target" <<WRAP
#!/bin/sh
PREFIX="$LLVM_PREFIX"
HOST="$HOST_LLVM_CONFIG"
for a in "\$@"; do
  case "\$a" in
    --libs) echo "-lLLVM"; exit 0;;
    --ldflags) echo "-L\$PREFIX/lib"; exit 0;;
    --cflags|--cxxflags|--cppflags)
      echo "-I\$PREFIX/include -std=c++17 -D_GNU_SOURCE -D__STDC_CONSTANT_MACROS -D__STDC_FORMAT_MACROS -D__STDC_LIMIT_MACROS"; exit 0;;
    --includedir) echo "\$PREFIX/include"; exit 0;;
    --libdir) echo "\$PREFIX/lib"; exit 0;;
    --bindir) echo "\$PREFIX/bin"; exit 0;;
    --components) echo "ipo bitreader bitwriter linker asmparser lto coverage instrumentation aarch64"; exit 0;;
  esac
done
exec "\$HOST" "\$@"
WRAP
chmod +x "$LLVM_PREFIX/bin/llvm-config-target"

mkdir -p "$WORK/prefix/rust"
cat > "$SRC/bootstrap.toml" <<TOML
change-id = 140732
profile = "dist"

[llvm]
download-ci-llvm = false
link-shared = true

[build]
host = ["aarch64-linux-android"]
target = ["aarch64-linux-android"]
rustc = "$STAGE0_RUSTC"
cargo = "$STAGE0_CARGO"
python = "python3"
extended = true
tools = ["cargo"]
sanitizers = false
android-ndk = "$NDK"

[build.tool.cargo]
features = ["vendored-openssl"]

[install]
prefix = "$WORK/prefix/rust"
sysconfdir = "etc"
docdir = "share/doc/rust"

[rust]
optimize = true
debug = false
codegen-units = 0
lto = "thin"
jemalloc = false
channel = "stable"
deny-warnings = false
llvm-tools = false
rpath = false
lld = false

[target.x86_64-unknown-linux-gnu]
llvm-config = "$HOST_LLVM_CONFIG"
rpath = true

[target.aarch64-linux-android]
llvm-config = "$HOST_LLVM_CONFIG"
profiler = false

[dist]
src-tarball = false
compression-formats = ["gz"]
TOML

export PATH="$NDK/toolchains/llvm/prebuilt/linux-x86_64/bin:$PATH"
export OC_TARGET_LLVM_CONFIG="$LLVM_PREFIX/bin/llvm-config-target"
export OC_TARGET_LLVM_LIBDIR="$LLVM_PREFIX/lib"
echo "==> building Rust (stage 2, host=target=aarch64-linux-android)"
cd "$SRC"
./x.py install --stage 2 -j "$JOBS" > "$WORK/rust-build.log" 2>&1 || { tail -80 "$WORK/rust-build.log"; exit 1; }
echo "==> Rust installed to $WORK/prefix/rust"
ls -lh "$WORK/prefix/rust/bin"
