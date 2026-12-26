#!/usr/bin/env bash
# Packages the self-built Go 1.27.5 Android arm64 toolchain plus go-tools
# (gh, shfmt, dlv) into the `go-tools` pack.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
WORK="${TOOLCHAIN_WORK:-$ROOT/.work}"
NDK="${ANDROID_NDK_HOME:-/mnt/disk_sdb3/Android-Studio/Sdk/ndk/28.2.13676358}"
STRIP="$NDK/toolchains/llvm/prebuilt/linux-x86_64/bin/llvm-strip"
GO="$WORK/src/go"
UT="$WORK/go-tools-build"
PACK="$WORK/pack/go-tools"
OUT="$ROOT/dist"
VERSION="${GO_TOOLS_VERSION:-1.3}"

rm -rf "$PACK"
mkdir -p "$PACK/go/bin" "$PACK/go/pkg/tool/android_arm64" "$PACK/go/pkg/include" "$PACK/go/lib" "$PACK/bin" "$PACK/notices" "$OUT"

# --- Go toolchain (cross-built from go1.27.5 source with Android patches) ---
cp -L "$GO/bin/android_arm64/go" "$PACK/go/bin/go"
cp -L "$GO/bin/android_arm64/gofmt" "$PACK/go/bin/gofmt"
cp -a "$GO/pkg/tool/android_arm64/." "$PACK/go/pkg/tool/android_arm64/"
cp -a "$GO/pkg/include/." "$PACK/go/pkg/include/"
cp -a "$GO/lib/." "$PACK/go/lib/"
cp -L "$GO/VERSION" "$PACK/go/VERSION"
cp -L "$GO/go.env" "$PACK/go/go.env"
sed -i 's/^GOTOOLCHAIN=auto$/GOTOOLCHAIN=local/' "$PACK/go/go.env"
mkdir -p "$PACK/go/src"
cp -a "$GO/src/." "$PACK/go/src/"
find "$PACK/go/src" -type d -name testdata -prune -exec rm -rf {} +

# Remove DWARF debug info (keep Go pclntab/symtab so stack traces still work).
for f in "$PACK/go/bin/go" "$PACK/go/bin/gofmt" "$PACK/go/pkg/tool/android_arm64"/*; do
  [ -f "$f" ] && "$STRIP" --strip-debug "$f" 2>/dev/null || true
done
chmod 755 "$PACK/go/bin/go" "$PACK/go/bin/gofmt" "$PACK/go/pkg/tool/android_arm64"/*

# --- Go tools (cross-compiled with host Go, GOOS=android GOARCH=arm64 CGO_ENABLED=0) ---
for t in gh shfmt dlv; do
  cp -L "$UT/$t" "$PACK/bin/$t"
  chmod 755 "$PACK/bin/$t"
done

cat > "$PACK/bin/go-wrapper" <<'EOF'
#!/bin/sh
# Runs the Go toolchain via the in-process loader (`oc-run`) and makes `go` invoke its
# pkg/tool binaries (compile/link/asm/cgo/...) through oc-run too: Android W^X forbids
# executing app-private ELF files directly. `-exec` lets `go run`/`go test` launch built
# binaries through oc-run as well.
PACK="@PACK@"
BIN="@BIN@"
case " $GOFLAGS " in
  *" -toolexec="*) ;; *) export GOFLAGS="${GOFLAGS:+$GOFLAGS }-toolexec=$BIN/oc-run" ;;
esac
case " $GOFLAGS " in
  *" -exec="*) ;; *) export GOFLAGS="${GOFLAGS:+$GOFLAGS }-exec=$BIN/oc-run" ;;
esac
export OC_GO_EXEC_WRAPPER="$BIN/oc-run"
if [ "$1" = "tool" ] && [ -n "$2" ]; then
  tool="$2"; shift 2
  exec "$BIN/oc-run" "$PACK/go/pkg/tool/android_arm64/$tool" "$@"
fi
exec "$BIN/oc-run" "$PACK/go/bin/go" "$@"
EOF
chmod 755 "$PACK/bin/go-wrapper"

cp -L "$GO/LICENSE" "$PACK/notices/Go-LICENSE" 2>/dev/null || true
cp -L "$WORK/src/go-tools-src/cli/LICENSE" "$PACK/notices/gh-LICENSE" 2>/dev/null || true
cp -L "$WORK/src/go-tools-src/sh/LICENSE" "$PACK/notices/shfmt-LICENSE" 2>/dev/null || true
cp -L "$WORK/src/go-tools-src/delve/LICENSE" "$PACK/notices/dlv-LICENSE" 2>/dev/null || true

cat > "$PACK/USAGE.txt" <<'EOF'
OpenCode Local go-tools (Android arm64)

- Go 1.27.5 toolchain (GOROOT=pack/go, GOTOOLCHAIN=local); cgo uses Clang pack cc/c++.
- Pure-Go DNS resolver reads OPENCODE_DNS_SERVERS / OPENCODE_DNS_SEARCH from the app environment
  (Android has no /etc/resolv.conf); os.Executable() honors OC_PROGRAM_PATH from the loader.
- gh 2.108.0, shfmt 3.15.0, delve 1.28.0.
- Built Go binaries are Android PIEs; the in-process loader enters Go's rt0 itself, so they
  run normally (no execve of app-private files). Compiled Go programs can be run with `oc-run`.
- Android W^X applies to Delve's own exec of app-storage binaries: `dlv exec ./prog` may be
  denied by the OS; use `dlv version`/`dlv dap` as available in this environment.
EOF

ZIP="$OUT/go-tools-${VERSION}-arm64.zip"
rm -f "$ZIP"
(cd "$PACK" && zip -9 -r -q "$ZIP" .)
sha256sum "$ZIP"
ls -lh "$ZIP"
du -sh "$PACK"
