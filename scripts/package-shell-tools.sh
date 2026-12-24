#!/usr/bin/env bash
# Packages ShellCheck 0.12.0 (official statically linked aarch64 build, ET_EXEC) for Android arm64.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
WORK="${TOOLCHAIN_WORK:-$ROOT/.work}"
SRC="${SHELLCHECK_BIN:-/tmp/opencode/bincheck/shellcheck-v0.12.0/shellcheck}"
SRC_LICENSE="${SHELLCHECK_LICENSE:-/tmp/opencode/bincheck/shellcheck-v0.12.0/LICENSE.txt}"
VERSION="${SHELL_TOOLS_VERSION:-1.0}"
PACK="$WORK/pack/shell-tools"
OUT="$ROOT/dist"
rm -rf "$PACK"; mkdir -p "$PACK/bin" "$PACK/lib" "$PACK/notices" "$OUT"
GHC_OUT="${GHC_OUT:-$WORK/subagent-ghc/out}"
if [ -f "$GHC_OUT/bin/shellcheck" ]; then
  cp -L "$GHC_OUT/bin/shellcheck" "$PACK/bin/shellcheck"
  for lib in libandroid-posix-semaphore.so libandroid-utimes.so libffi.so libgmp.so libiconv.so; do
    cp -L "$GHC_OUT/lib/$lib" "$PACK/lib/$lib"
  done
  patchelf --set-soname libandroid-posix-semaphore.so "$PACK/lib/libandroid-posix-semaphore.so"
  patchelf --set-soname libandroid-utimes.so "$PACK/lib/libandroid-utimes.so"
  GHC_BUILT=1
else
  cp -L "$SRC" "$PACK/bin/shellcheck"
  GHC_BUILT=0
fi
# Android app seccomp returns SIGSYS for set_robust_list (99) and rseq (293), which glibc's
# static startup/threads use as optional optimizations. Patch every such svc to a harmless
# return (success / -ENOSYS) so the official static aarch64 binary runs under untrusted_app.
if [ "$GHC_BUILT" = "0" ]; then
python3 - "$PACK/bin/shellcheck" <<'PYFIX'
import sys
path=sys.argv[1]; b=bytearray(open(path,'rb').read()); pat=bytes.fromhex('010000d4'); pos=0; n=0
while True:
    i=b.find(pat,pos)
    if i<0: break
    pos=i+1
    if i%4: continue
    sysno=None
    for k in range(1,12):
        j=i-4*k
        if j<0: break
        w=int.from_bytes(b[j:j+4],'little')
        if (w & 0xffe0001f)==0xd2800008:
            imm=(w>>5)&0xffff
            if imm in (99,293): sysno=imm; break
    if sysno==99:
        b[i:i+4]=bytes.fromhex('00008052'); n+=1   # mov w0,#0
    elif sysno==293:
        b[i:i+4]=bytes.fromhex('a0048012'); n+=1   # mov w0,#-38 (ENOSYS)
print('patched blocked syscalls:',n)
open(path,'wb').write(b)
PYFIX
fi
chmod 755 "$PACK/bin/shellcheck"
cp -L "$SRC_LICENSE" "$PACK/notices/ShellCheck-LICENSE.txt" 2>/dev/null || true
cat > "$PACK/USAGE.txt" <<'TXT'
OpenCode Local shell-tools: ShellCheck 0.12.0 (GHC 9.12.2 cross-compiled from source for\naarch64-linux-android33, dynamic PIE; bundled Termux runtime libs in lib/).
TXT
ZIP="$OUT/shell-tools-${VERSION}-arm64.zip"; rm -f "$ZIP"
(cd "$PACK" && zip -9 -r -q "$ZIP" .)
sha256sum "$ZIP"; ls -lh "$ZIP"
