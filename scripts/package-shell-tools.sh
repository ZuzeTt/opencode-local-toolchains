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
rm -rf "$PACK"; mkdir -p "$PACK/bin" "$PACK/notices" "$OUT"
cp -L "$SRC" "$PACK/bin/shellcheck"; chmod 755 "$PACK/bin/shellcheck"
cp -L "$SRC_LICENSE" "$PACK/notices/ShellCheck-LICENSE.txt" 2>/dev/null || true
cat > "$PACK/USAGE.txt" <<'TXT'
OpenCode Local shell-tools: ShellCheck 0.12.0 (static aarch64 ELF, runs via loader type=static).
TXT
ZIP="$OUT/shell-tools-${VERSION}-arm64.zip"; rm -f "$ZIP"
(cd "$PACK" && zip -9 -r -q "$ZIP" .)
sha256sum "$ZIP"; ls -lh "$ZIP"
