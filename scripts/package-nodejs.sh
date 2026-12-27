#!/usr/bin/env bash
# Packages Node.js 24 LTS + npm + corepack for Android arm64 from Termux's bionic packages
# (NDK r30 build), bundling the shared runtime libraries Node links against.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
WORK="${TOOLCHAIN_WORK:-$ROOT/.work}"
SRC="$WORK/src/nodejs-debs"
PACK="$WORK/pack/nodejs"
OUT="$ROOT/dist"
VERSION="${NODEJS_PACK_VERSION:-1.0}"
BASE="https://packages-cf.termux.dev/apt/termux-main/pool/main"
mkdir -p "$SRC" "$PACK/bin" "$PACK/lib" "$PACK/notices" "$OUT"

fetch_deb() {
  local name="$1" url="$2" dest="$SRC/$1.deb"
  if [ ! -s "$dest" ] || ! file "$dest" | grep -q 'Debian binary package'; then
    curl -fsSL --retry 3 -o "$dest" "$url"
  fi
  local ex="$SRC/$name-extracted"
  rm -rf "$ex"; mkdir -p "$ex"
  (cd "$ex" && ar x "$dest" && tar xf data.tar.*)
  echo "$ex"
}

NODE_DEB="$(fetch_deb nodejs "https://packages-cf.termux.dev/apt/termux-main/pool/main/n/nodejs-lts/nodejs-lts_24.24.0-1_aarch64.deb")"
NPM_DEB="$(fetch_deb npm "$BASE/n/npm/npm_12.2.3_all.deb")"
CARES_DEB="$(fetch_deb c-ares "$BASE/c/c-ares/c-ares_1.34.9_aarch64.deb")"
LIBCPP_DEB="$(fetch_deb libc++ "$BASE/libc/libc++/libc++_30_aarch64.deb")"
ICU_DEB="$(fetch_deb libicu "$BASE/libi/libicu/libicu_79.1_aarch64.deb")"
SQLITE_DEB="$(fetch_deb libsqlite "$BASE/libs/libsqlite/libsqlite_3.55.0_aarch64.deb")"
SSL_DEB="$(fetch_deb openssl "$BASE/o/openssl/openssl_1%3A4.1.1_aarch64.deb")"
ZLIB_DEB="$(fetch_deb zlib "$BASE/z/zlib/zlib_1.4_aarch64.deb")"
PREFIXT=data/data/com.termux/files/usr

rm -rf "$PACK"; mkdir -p "$PACK/bin" "$PACK/lib/node_modules" "$PACK/notices"
cp -L "$NODE_DEB/$PREFIXT/bin/node" "$PACK/bin/node-real"
cp -a "$NODE_DEB/$PREFIXT/lib/node_modules/." "$PACK/lib/node_modules/"
cp -a "$NPM_DEB/$PREFIXT/lib/node_modules/npm" "$PACK/lib/node_modules/npm"

copy_lib() {
  local deb="$1" rel="$2" name="$3"
  cp -L "$deb/$PREFIXT/lib/$rel" "$PACK/lib/$name"
}
copy_lib "$CARES_DEB" libcares.so libcares.so
copy_lib "$LIBCPP_DEB" libc++_shared.so libc++_shared.so
copy_lib "$ICU_DEB" libicudata.so.79.1 libicudata.so.79
copy_lib "$ICU_DEB" libicui18n.so.79.1 libicui18n.so.79
copy_lib "$ICU_DEB" libicuuc.so.79.1 libicuuc.so.79
copy_lib "$SQLITE_DEB" libsqlite3.so.3.55.0 libsqlite3.so
copy_lib "$SSL_DEB" libcrypto.so.4 libcrypto.so.4
copy_lib "$SSL_DEB" libssl.so.4 libssl.so.4
copy_lib "$ZLIB_DEB" libz.so.1.4 libz.so.1
chmod 755 "$PACK/bin/node-real" "$PACK"/lib/*.so*

# Make script shebangs portable: npm/npx wrappers run with the pack's node; child scripts use env node.
find "$PACK/lib/node_modules" -type f \( -name '*.js' -o -name '*.cjs' -o -name '*.mjs' \) -print0 | \
  xargs -0 -r sed -i '1s|^#!/data/data/com.termux/files/usr/bin/env |#!/usr/bin/env |'

cat > "$PACK/bin/node-wrapper" <<'WRAP'
#!/bin/bash
PACK="@PACK@"
BIN="@BIN@"
CERT="$PACK/../../cert.pem"
if [ -f "$CERT" ]; then export NODE_EXTRA_CA_CERTS="$CERT"; fi
# Preload the pack's libc++_shared (NDK r30 / Termux libc++ 30) before Clang's oc-run preloads
# its older libc++_shared; Node 24 references __hash_memory added in the newer libc++.
export LD_PRELOAD="$PACK/lib/libc++_shared.so${LD_PRELOAD:+:$LD_PRELOAD}"
exec "$BIN/oc-run" "$PACK/bin/node-real" "$@"
WRAP
cat > "$PACK/bin/npm-wrapper" <<'WRAP'
#!/bin/bash
PACK="@PACK@"
BIN="@BIN@"
exec "$BIN/node" "$PACK/lib/node_modules/npm/bin/npm-cli.js" "$@"
WRAP
cat > "$PACK/bin/npx-wrapper" <<'WRAP'
#!/bin/bash
PACK="@PACK@"
BIN="@BIN@"
exec "$BIN/node" "$PACK/lib/node_modules/npm/bin/npx-cli.js" "$@"
WRAP
cat > "$PACK/bin/corepack-wrapper" <<'WRAP'
#!/bin/bash
PACK="@PACK@"
BIN="@BIN@"
exec "$BIN/node" "$PACK/lib/node_modules/corepack/dist/corepack.js" "$@"
WRAP
chmod 755 "$PACK/bin/"*-wrapper

cp -L "$NODE_DEB/$PREFIXT/share/doc/nodejs-lts/copyright" "$PACK/notices/Node.js-LICENSE.txt" 2>/dev/null || true
cp -L "$NPM_DEB/$PREFIXT/lib/node_modules/npm/LICENSE" "$PACK/notices/npm-LICENSE.txt" 2>/dev/null || true
cp -L "$ICU_DEB/$PREFIXT/share/doc/libicu/copyright" "$PACK/notices/ICU-LICENSE.txt" 2>/dev/null || true
cp -L "$SSL_DEB/$PREFIXT/share/doc/openssl/copyright" "$PACK/notices/OpenSSL-LICENSE.txt" 2>/dev/null || true

cat > "$PACK/USAGE.txt" <<'TXT'
OpenCode Local nodejs (Android arm64)

- Node.js 24.24.0 LTS, npm 12.2.3, npx, corepack.
- Built from Termux's bionic packages (NDK r30); bundled runtime libs live in lib/.
- Node is launched in-process through the Clang pack's oc-run; package requires clang.
- npm global installs use the pack prefix; `npm install -g <pkg>` writes into this pack's bin.
- Native addons can be built with the Clang pack + node-gyp (see README).
TXT

ZIP="$OUT/nodejs-${VERSION}-arm64.zip"
rm -f "$ZIP"
(cd "$PACK" && zip -9 -r -q "$ZIP" .)
sha256sum "$ZIP"
stat -c '%s %n' "$ZIP"
du -sh "$PACK"
