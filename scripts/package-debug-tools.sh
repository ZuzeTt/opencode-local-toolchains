#!/usr/bin/env bash
# Packages LLDB 23.1.8 (lldb, lldb-server, liblldb.so) and GNU GDB 18.1 for Android arm64.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
WORK="${TOOLCHAIN_WORK:-$ROOT/.work}"
NDK="${ANDROID_NDK_HOME:-/mnt/disk_sdb3/Android-Studio/Sdk/ndk/28.2.13676358}"
STRIP="$NDK/toolchains/llvm/prebuilt/linux-x86_64/bin/llvm-strip"
PACK="$WORK/pack/debug-tools"
OUT="$ROOT/dist"
VERSION="${DEBUG_TOOLS_VERSION:-1.0}"

rm -rf "$PACK"
mkdir -p "$PACK/bin" "$PACK/lib" "$PACK/share/gdb" "$PACK/notices" "$OUT"

# --- LLDB (built in the existing LLVM 23.1.8 ThinLTO build tree with lldb project added) ---
cp -L "$WORK/build-llvm/bin/lldb" "$PACK/bin/lldb"
cp -L "$WORK/build-llvm/bin/lldb-server" "$PACK/bin/lldb-server"
cp -L "$WORK/build-llvm/lib/liblldb.so" "$PACK/lib/liblldb.so"

# --- GDB 18.1 (cross-built with NDK clang; static GMP/MPFR; no Python/Guile/TUI/Expat) ---
cp -L "$WORK/build-gdb2/gdb/gdb" "$PACK/bin/gdb"
cp -a "$WORK/build-gdb2/gdb/data-directory/." "$PACK/share/gdb/"
rm -f "$PACK/share/gdb/Makefile" "$PACK/share/gdb"/stamp-* 2>/dev/null || true

for f in "$PACK/bin/lldb" "$PACK/bin/lldb-server" "$PACK/lib/liblldb.so" "$PACK/bin/gdb"; do
  "$STRIP" --strip-unneeded "$f" 2>/dev/null || true
  chmod 755 "$f"
done

cp -L "$WORK/src/llvm-project-23.1.8.src/llvm/LICENSE.TXT" "$PACK/notices/LLVM-LICENSE.TXT" 2>/dev/null || true
cp -L "$WORK/src/gdb-18.1/COPYING" "$PACK/notices/GDB-COPYING" 2>/dev/null || true
cp -L "$WORK/src/gmp-6.3.0/COPYINGv3" "$PACK/notices/GMP-COPYINGv3" 2>/dev/null || true
cp -L "$WORK/src/mpfr-4.2.2/COPYING" "$PACK/notices/MPFR-COPYING" 2>/dev/null || true

cat > "$PACK/USAGE.txt" <<'EOF'
OpenCode Local debug-tools (Android arm64)

- lldb 23.1.8 + lldb-server (LLVM/Clang/LLD 23.1.8 ThinLTO build; preloads clang pack libLLVM/libclang-cpp).
- GNU gdb 18.1 (NDK r28c clang -O3 -DNDEBUG; static GMP 6.3.0 + MPFR 4.2.2; no Python/Guile/TUI).
- Android W^X forbids execve of binaries in app-private storage: debugging targets in workspace
  with `lldb file`/`gdb file` + run may be denied when the debugger tries to exec the target;
  `lldb --version`, `lldb-server --version`/`platform`, `gdb --version`, attaching to running
  processes (if allowed by SELinux) work.
EOF

ZIP="$OUT/debug-tools-${VERSION}-arm64.zip"
rm -f "$ZIP"
(cd "$PACK" && zip -9 -r -q "$ZIP" .)
sha256sum "$ZIP"
ls -lh "$ZIP"
du -sh "$PACK"
