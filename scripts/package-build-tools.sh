#!/usr/bin/env bash
# Packages cmake, ninja, meson, m4, perl, autoconf, automake and libtool into one downloadable
# `build-tools` pack. C tools (cmake/ninja/m4/perl) are NDK r28c arm64 ThinLTO -O3 builds;
# Perl scripts are relocated via @PACK@ placeholders expanded by ToolchainManager on install.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
WORK="${TOOLCHAIN_WORK:-$ROOT/.work}"
NDK="${ANDROID_NDK_HOME:-/mnt/disk_sdb3/Android-Studio/Sdk/ndk/28.2.13676358}"
STRIP="$NDK/toolchains/llvm/prebuilt/linux-x86_64/bin/llvm-strip"
PREFIX="$WORK/prefix/build-tools"
PACK="$WORK/pack/build-tools"
OUT="$ROOT/dist"
VERSION="${BUILD_TOOLS_VERSION:-1.4}"

rm -rf "$PACK"
mkdir -p "$PACK/bin" "$PACK/share/cmake-4.5" "$PACK/meson" "$PACK/perl" "$PACK/autotools" "$PACK/notices" "$PACK/include/android" "$PACK/share/meson" "$OUT"
printf '#define __ANDROID_API__ 33\n' > "$PACK/include/android/api-level.h"

# --- native binaries ---
cp -L "$WORK/build-cmake-android/bin/cmake" "$PACK/bin/cmake"
cp -L "$WORK/src/ninja-1.13.2/ninja" "$PACK/bin/ninja"
cp -L "$WORK/prefix/m4/bin/m4" "$PACK/bin/m4"
for b in cmake ninja m4; do "$STRIP" --strip-unneeded "$PACK/bin/$b" 2>/dev/null || true; chmod 755 "$PACK/bin/$b"; done
# Ninja links against libc++_shared.so; bundle it so the pack is self-contained.
mkdir -p "$PACK/lib"
cp -L "$NDK/toolchains/llvm/prebuilt/linux-x86_64/sysroot/usr/lib/aarch64-linux-android/libc++_shared.so" "$PACK/lib/libc++_shared.so"
chmod 755 "$PACK/lib/libc++_shared.so"

# --- CMake Modules + Templates (CPack needs Templates/CPack.Generic*.txt) ---
cp -a "$WORK/src/cmake-4.5.2/Modules" "$PACK/share/cmake-4.5/Modules"
cp -a "$WORK/src/cmake-4.5.2/Templates" "$PACK/share/cmake-4.5/Templates"
# Help/man not needed at runtime; keep the license.
cp -L "$WORK/src/cmake-4.5.2/LICENSE.rst" "$PACK/notices/CMake-LICENSE.rst" 2>/dev/null || true

# --- Meson (pure Python) ---
cp -L "$WORK/src/meson-1.13.0/meson.py" "$PACK/meson/meson.py"
cp -a "$WORK/src/meson-1.13.0/mesonbuild" "$PACK/meson/mesonbuild"
cp -L "$WORK/src/meson-1.13.0/COPYING" "$PACK/notices/Meson-COPYING" 2>/dev/null || true
cat > "$PACK/share/meson/android-cross.ini" <<'EOF'
[binaries]
c = 'cc'
cpp = 'c++'
ar = 'llvm-ar'
strip = 'llvm-strip'
exe_wrapper = 'oc-run'

[host_machine]
system = 'android'
cpu_family = 'aarch64'
cpu = 'aarch64'
endian = 'little'

[properties]
needs_exe_wrapper = true

[built-in options]
c_args = ['-O3', '-DNDEBUG']
cpp_args = ['-O3', '-DNDEBUG']
EOF
cat > "$PACK/bin/meson-wrapper" <<'EOF'
#!/bin/sh
# Runs Meson on Android; `meson setup` defaults to the bundled arm64 cross file because Android
# cannot execve freshly linked binaries from app storage (exe_wrapper = oc-run).
PACK="@PACK@"
if [ "$1" = "setup" ]; then
  has_cross=0
  for a in "$@"; do
    case "$a" in --cross-file|--cross-file=*) has_cross=1 ;; esac
  done
  if [ "$has_cross" = 0 ]; then
    cmd="$1"; shift
    exec python3 "$PACK/meson/meson.py" "$cmd" --cross-file="$PACK/share/meson/android-cross.ini" "$@"
  fi
fi
exec python3 "$PACK/meson/meson.py" "$@"
EOF
chmod 755 "$PACK/bin/meson-wrapper"
cat > "$PACK/USAGE.txt" <<'EOF'
OpenCode Local build-tools quick notes (Android arm64, app-private storage)

- cmake / ninja / meson / m4 / perl work directly.
- meson: the `meson` command wraps `meson setup` with the bundled cross file
  (cc/c++ from Clang pack, exe_wrapper=oc-run, -O3 -DNDEBUG). Pass your own
  --cross-file to override.
- autotools: generated `configure`/Makefiles start with `#!/bin/sh` and binaries in app
  storage cannot be exec'd directly. Run `bash ./configure --host=aarch64-linux-android CC=cc`,
  `make`, then execute built tools with `oc-run ./program`. Autoconf's configure tests use
  cross mode so they do not try to run compiled programs.
- `autoreconf -fi`, `autoconf`, `automake`, `aclocal`, `libtoolize` work directly; `perl` is
  bundled for them (PERL5LIB is set per command).
EOF

# --- Perl (cross-built with perl-cross) ---
cp -a "$PREFIX/perl/bin" "$PACK/perl/bin"
mkdir -p "$PACK/perl/lib/perl5"
cp -a "$PREFIX/perl/lib/perl5/5.44.0" "$PACK/perl/lib/perl5/5.44.0"
# bionic resolves DT_NEEDED libperl.so by SONAME; add it (the build left none).
chmod u+w "$PACK/perl/lib/perl5/5.44.0/aarch64-android/CORE/libperl.so"
patchelf --set-soname libperl.so "$PACK/perl/lib/perl5/5.44.0/aarch64-android/CORE/libperl.so"
# Trim documentation, POD and CORE headers not needed to run scripts.
rm -rf "$PACK/perl/lib/perl5/5.44.0/pod" "$PACK/perl/lib/perl5/5.44.0/unicore/TestNorm.pl"
find "$PACK/perl/lib/perl5" -name '*.pod' -delete
find "$PACK/perl/lib/perl5/5.44.0/aarch64-android/CORE" -type f ! -name 'libperl.so' -delete
rm -rf "$PACK/perl/bin/perldoc" "$PACK/perl/bin/perlthanks" "$PACK/perl/bin/perlbug" 2>/dev/null || true
cp -L "$WORK/src/perl-5.44.0/Artistic" "$PACK/notices/Perl-Artistic" 2>/dev/null || true
cp -L "$WORK/src/perl-5.44.0/Copying" "$PACK/notices/Perl-Copying" 2>/dev/null || true

# --- Autoconf / Automake / Libtool scripts + M4 macros ---
AT="$PREFIX/autotools"
cp -a "$AT/bin" "$PACK/autotools/bin"
mkdir -p "$PACK/autotools/share" "$PACK/autotools/lib"
cp -a "$AT/share/autoconf" "$PACK/autotools/share/autoconf"
cp -a "$AT/share/automake-1.20" "$PACK/autotools/share/automake-1.20"
cp -a "$AT/share/aclocal" "$PACK/autotools/share/aclocal"
cp -a "$AT/share/aclocal-1.20" "$PACK/autotools/share/aclocal-1.20"
cp -a "$AT/share/libtool" "$PACK/autotools/share/libtool"
cp -L "$WORK/src/autoconf-2.73/COPYING" "$PACK/notices/Autoconf-COPYING" 2>/dev/null || true
cp -L "$WORK/src/automake-1.20/COPYING" "$PACK/notices/Automake-COPYING" 2>/dev/null || true
cp -L "$WORK/src/libtool-2.6.2/COPYING" "$PACK/notices/Libtool-COPYING" 2>/dev/null || true
cp -L "$WORK/src/m4-1.4.21/COPYING" "$PACK/notices/M4-COPYING" 2>/dev/null || true

# --- Relocate build-host paths in text files to app-expanded placeholders ---
chmod -R u+w "$PACK"
PERL_STAGE_1="$WORK/build-perl/../prefix/build-tools/perl"
PERL_STAGE_2="$PREFIX/perl"
AT_STAGE="$AT"
python3 - "$PACK" "$PERL_STAGE_1" "$PERL_STAGE_2" "$AT_STAGE" <<'PY'
import os, sys
pack, perl1, perl2, at = sys.argv[1:5]
pairs = [(perl1, "@PACK@/perl"), (perl2, "@PACK@/perl"), (at, "@PACK@/autotools")]
changed = 0
for dirpath, dirnames, filenames in os.walk(pack):
    for name in filenames:
        path = os.path.join(dirpath, name)
        if os.path.islink(path):
            continue
        try:
            if os.path.getsize(path) > 4 * 1024 * 1024:
                continue
            raw = open(path, "rb").read()
        except OSError:
            continue
        if raw[:4] == b"\x7fELF" or b"\x00" in raw[:4096]:
            continue
        text = raw.decode("latin-1")
        orig = text
        for src, dst in pairs:
            if src in text:
                text = text.replace(src, dst)
        if text != orig:
            open(path, "wb").write(text.encode("latin-1"))
            changed += 1
print("relocated text files:", changed)
PY

# The autotools scripts were configured on the host and hardcode /usr/bin/sed, /usr/bin/m4 and
# /usr/bin/perl. Point them at PATH-resolved device commands instead.
python3 - "$PACK" <<'PYFIX'
import os, sys
pack = sys.argv[1]
subs = [(b"/usr/bin/sed", b"sed"), (b"/usr/bin/m4", b"m4"), (b"/usr/bin/perl", b"perl")]
for dirpath, _, names in os.walk(os.path.join(pack, "autotools")):
    for n in names:
        path = os.path.join(dirpath, n)
        raw = open(path, "rb").read()
        if raw[:4] == b"\x7fELF" or b"\x00" in raw[:1024]:
            continue
        new = raw
        for a, b in subs:
            new = new.replace(a, b)
        if new != raw:
            open(path, "wb").write(new)
PYFIX

# Sanity: no build-host paths left in text files
if grep -rIl "$WORK" "$PACK" 2>/dev/null | grep -v -E '\.so$|/bin/(cmake|ninja|m4)$'; then
  echo "package-build-tools: leftover build paths found" >&2
  exit 1
fi

ZIP="$OUT/build-tools-${VERSION}-arm64.zip"
rm -f "$ZIP"
(cd "$PACK" && zip -9 -r -q "$ZIP" .)
sha256sum "$ZIP"
ls -lh "$ZIP"
du -sh "$PACK"
