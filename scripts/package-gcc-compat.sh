#!/usr/bin/env bash
# Packages the GCC-compatible driver commands (gcc/g++/gcc-ar/gcc-ranlib) backed by Clang.
# GNU GCC itself spawns cc1/as/ld via execve, which Android W^X forbids for app-private code;
# this tiny metadata pack exposes gcc-compatible commands using the Clang/LLVM pack.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
WORK="${TOOLCHAIN_WORK:-$ROOT/.work}"
VERSION="${GCC_COMPAT_VERSION:-1.0}"
PACK="$WORK/pack/gcc"
OUT="$ROOT/dist"
rm -rf "$PACK"; mkdir -p "$PACK" "$OUT"
cat > "$PACK/USAGE.txt" <<'TXT'
OpenCode Local gcc pack: GCC-compatible C/C++ driver commands (gcc, g++, gcc-ar, gcc-ranlib)
backed by the Clang/LLVM compiler pack (Clang driver mode gcc/g++). Requires the clang pack.
This is not GNU GCC: GNU GCC spawns cc1/as/ld via execve, which Android W^X blocks in app-private
storage. Use gcc/g++ exactly like a GCC-style compiler driver; clang-specific flags also work.
TXT
ZIP="$OUT/gcc-${VERSION}-arm64.zip"; rm -f "$ZIP"
(cd "$PACK" && zip -9 -r -q "$ZIP" .)
sha256sum "$ZIP"; stat -c '%s' "$ZIP"; ls -lh "$ZIP"
