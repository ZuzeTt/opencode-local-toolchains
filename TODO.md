# OpenCode Local toolchains — staged pack plan (TODO)

Last updated: 2026-12-24 (after app release `0.9.11-local.22` build / first staged pack `rust-tools`).

User request (all as **separate downloadable packs**, phased rollout accepted; GHC cross-compile
explicitly approved for Haskell tools):

```
cmake, meson, ninja, autoconf, automake, libtool,
rustfmt, clippy, rustdoc, rust-analyzer,
go, gdb, lldb, delve, lldb-server,
ffmpeg, imagemagick, tesseract ocr, pandoc, poppler-utils, qpdf,
gh, shellcheck, shfmt
```

Optimization/flags: approximately like LLVM/Rust:
- C/C++: NDK r28c clang, `-O3 -DNDEBUG -flto=thin`, thin LTO linker (lld), strip.
- Rust: `[rust] optimize = true`, `debug = false`, `lto = "thin"`, `codegen-units = 0`,
  `-C opt-level=3`.
- Go: Go compiler does not support C++-style `-O3`/ThinLTO; use normal Go optimizations
  (`-trimpath`, `-ldflags="-s -w"`).
- Haskell (pandoc/shellcheck): GHC cross toolchain (must be built; host has `/usr/bin/ghc`).
- User note: processor is free now, build next packages on all cores (`-j6` on this host).

## Proposed packs and status

### 1. `rust-tools` — DONE (published `1.100.1-3`)
Tools: `rustfmt`, `cargo-fmt`, `cargo-clippy`, `clippy-driver`, `rustdoc`,
`rust-analyzer`, `rust-analyzer-proc-macro-srv`.
Requires: `rust` (which requires `clang`).
- Scripts: `scripts/build-rust-tools.sh`, `scripts/package-rust-tools.sh`.
- Patches: `patches/rust/0016-bootstrap-tool-llvm-libdir.patch` (tool link uses target LLVM
  `LLVM_PREFIX/lib` via `OC_TARGET_LLVM_LIBDIR`), `0017-cargo-clippy-driver-env.patch`
  (`OC_CLIPPY_DRIVER` override because loader's `current_exe` is the loader stub); cargo-fmt uses
  manifest env `RUSTFMT=@BIN@/rustfmt`.
- Exported `OC_TARGET_LLVM_LIBDIR="$LLVM_PREFIX/lib"` in `scripts/build-rust.sh`.
- Asset: `rust-tools-1.100.1-arm64.zip`, 25,023,031 bytes, SHA-256
  `0a2fa689a5dfa9704b1313578754c3ae3debae5ed64cae47d8367f61fd662451`, in `packs-v1`.
- Manifest: `rust-tools` 1.100.1-3, requires `rust`, preloads
  `../clang/lib/libc++_shared.so`, `../clang/lib/libLLVM.so`,
  `../rust/lib/librustc_driver-07bf6a22b5260a09.so`; env `OC_RUST_SYSROOT=@ROOT@/packs/rust`.
- Verified on phone (`untrusted_app`): rustfmt 1.11.0-stable, cargo fmt, cargo clippy
  (compiled small crate), rustdoc 1.100.1 (generated docs), rust-analyzer 1.100.1.
  `rust-analyzer-proc-macro-srv` is packaged as a command; proc-macro server discovery still
  unverified (may need rust-analyzer config to point at PATH/sysroot).
- Toolchains repo commits: `da21c3a`, `5384d58`, `8477ce6` (latest manifest).

### 2. `build-tools` — DONE (published `1.3`, asset `build-tools-1.3-arm64.zip`)
Commands (18): `cmake` 4.5.2, `ninja` 1.13.2, `meson` 1.13.0 (wrapper with default
cross file), `m4` 1.4.21, `perl` 5.44.0, `autoconf` 2.73, `autoheader`, `autom4te`,
`autoreconf`, `autoscan`, `autoupdate`, `ifnames`, `automake` 1.20, `automake-1.20`,
`aclocal`, `aclocal-1.20`, `libtoolize` 2.6.2, `libtool`.
- Source/version: CMake 4.5.2 (`cmake-4.5.2.tar.gz`), Ninja 1.13.2, Meson 1.13.0,
  m4 1.4.21, Perl 5.44.0 + perl-cross 1.6.5, autoconf 2.73, automake 1.20, libtool 2.6.2.
- C/C++ builds: NDK r28c clang, `-O3 -DNDEBUG -flto=thin`, lld, strip, 16KB pages
  (cmake, ninja, m4, perl).
- **CMake Android fixes** (`patches/cmake/0001-android-build.patch`):
  - `Utilities/cmlibarchive/libarchive/android_lf.h` stub (header missing from 4.5.2 tarball);
  - cmzstd `cover.c`: avoid qsort_r on Android bionic (API 33 has no qsort_r);
  - cmlibuv: build Linux backend sources on Android (`CMAKE_SYSTEM_NAME STREQUAL "Android"`),
    use `sched_setaffinity` instead of missing `pthread_setaffinity_np`;
  - `Source/cmSystemTools.cxx`: `OC_CMAKE_ROOT` env sets CMake Modules root and
    `OC_CMAKE_COMMAND` sets self command (needed because loader's `/proc/self/exe` is loader);
    disable CMake thread_local on Android — loader maps PIE as shared object and PIE
    local-exec TLS (`thread_local std::mt19937`, 5001-byte PT_TLS) corrupted bionic thread
    state, causing jemalloc `pthread_getspecific` pointer corruption / SIGSEGV at Generate.
    With TLS removed (`PT_TLS.memsz=0`) CMake configure/build works fully.
  - Manifest cmake env: `OC_CMAKE_ROOT=@PACK@/share/cmake-4.5`,
    `OC_CMAKE_COMMAND=@BIN@/cmake`, `PREFIX=@PACK@`; pack contains
    `include/android/api-level.h` (`#define __ANDROID_API__ 33`) because CMake 4.5's host-Android
    detection reads `$PREFIX/include/android/api-level.h`.
- Ninja: bootstrapped ARM aarch64 binary (bootstrap tried to run itself and failed after build;
  binary is complete). NEEDED libc++_shared.so; pack bundles `lib/libc++_shared.so` and manifest
  preloads it.
- Perl: cross-built with perl-cross 1.6.5; configure target `aarch64-linux-android`,
  `-Dosname=android -Duseshrplib -Duseithreads -Dusemultiplicity`, `--with-libs="-ldl -lm"`
  (important: `--with-libs` value is raw linker flags, not comma names), NDK `llvm-readelf`/
  `llvm-nm`/`llvm-objdump` env override; build sequential (`make SHELL=/bin/sh`), because -j6
  raced and some XS modules (Fcntl, File::Glob, B, Hash::Util, Devel::PPPort) were left unbuilt;
  fixed by building those ext dirs individually + `make install`. Installed `libperl.so` lacked
  SONAME -> `patchelf --set-soname libperl.so`; binary preloads CORE/libperl.so. Trimmed docs/POD/
  CORE headers. PERL5LIB env points to `@PACK@/perl/lib/perl5/5.44.0` and
  `.../aarch64-android`. Binary's compiled-in @INC still has build-host prefix, but PERL5LIB
  entries are first and all modules resolve.
- Autoconf/automake/libtool built on host as scripts/m4; staging prefix `/home/.../.work/prefix/
  build-tools/autotools` replaced by `@PACK@/autotools` in text files at packaging. `/usr/bin/sed`
  -> `sed`, `/usr/bin/m4` -> `m4`, `/usr/bin/perl` -> `perl`. Manifest env for all Perl autotools
  scripts sets `AUTOM4TE=autom4te`, `AUTOCONF=autoconf`, `AUTOHEADER=autoheader`,
  `ACLOCAL=aclocal`, `AUTOMAKE=automake`, `LIBTOOLIZE=libtoolize` (otherwise autoreconf passes
  absolute pack paths to child scripts, which Android W^X denies executing). `libtoolize`,
  `libtool` are bash scripts (`interpreter=bash`).
- Meson: pure Python source `meson.py` + `mesonbuild/` in pack; wrapper `bin/meson-wrapper`
  (interpreter bash) adds `--cross-file=@PACK@/share/meson/android-cross.ini` for `meson setup`
  unless user already passes `--cross-file`. Cross file uses `cc`/`c++`/`llvm-ar`/`llvm-strip`,
  `exe_wrapper='oc-run'`, host_machine android/aarch64, `needs_exe_wrapper=true`, `-O3 -DNDEBUG`.
  Without cross file meson sanity check tries to execute compiled binary in app storage (EACCES).
- Asset: `build-tools-1.3-arm64.zip`, 23,944,471 bytes, SHA-256
  `a9402c7efe0dbfd3106ba28767000fada7f7e31a28e80a5eebc7298ee358499f` (uploaded to `packs-v1`;
  manifest commit `b131dbd`).
- App changes needed for build-tools (in `/home/akula/Projects/opencode-mobile-local`, currently
  debug-verified, commit pending): `libtool_loader.so` supports `type=script` + `interpreter=`
  (execvp interpreter in PATH with pack script path; Android W^X forbids executing app-storage
  scripts); `ToolchainManager` parses `interpreter`, writes config, and expands `@PACK@`/`@ROOT@`/
  `@BIN@` placeholders in unpacked text files (max 4MB, skips ELF); `ToolCommand.interpreter`.
  Crash handler currently added to loader (prints OCBT backtrace/maps); make conditional on
  `OC_DEBUG_CRASH` before next APK build.
- Verified on phone (debug app): clean install of 1.3 via MCP; `cmake --version` 4.5.2,
  `ninja --version` 1.13.2, `meson --version` 1.13.0, `m4` 1.4.21, `perl` 5.44.0 with
  File::Temp/Fcntl/File::Glob, autoconf 2.73, automake 1.20, aclocal 1.20, libtoolize 2.6.2.
  - CMake project with `-G Ninja -DCMAKE_C_COMPILER=cc`: configure/build/`oc-run hello` ok.
  - Meson project `meson setup build --backend=ninja` with default wrapper + `ninja -C` +
    `oc-run` ok.
  - Autotools sample: `autoreconf -fi`, `bash ./configure --host=aarch64-linux-android CC=cc`,
    `make`, `oc-run ./hello` ok; `libtoolize --force --copy` + autoreconf ok.
  Note: generated `./configure` has shebang `#!/bin/sh` (non-existent on Android) and compiled
  test binaries in app storage cannot exec; use `bash ./configure --host=aarch64-linux-android`
  and `oc-run` to run outputs (documented in pack USAGE.txt).
- Next: maybe add `scripts/build-build-tools.sh` for reproducibility (build commands recorded
  above; `package-build-tools.sh` committed).

### 3. `go-tools` — TODO
- `go`: full Go toolchain for Android arm64 (Go source bootstrap; host Go 1.27.5 at `/usr/bin/go`;
  Termux patches may be needed). Verify `go build`/`go run` on phone; CGO optional.
- `gh` (GitHub CLI), `shfmt`, `delve` (dlv): cross-compile Go binaries for Android arm64
  (`GOOS=android GOARCH=arm64 CGO_ENABLED=0` or verify); `-trimpath -ldflags="-s -w"`.
- `shfmt` belongs here or `shell-tools`; `delve` debugger can also be listed in debug tools but
  do it here with Go.
- Analyze whether `go` needs `GOROOT`/`GOPATH` env in manifest config
  (`GOROOT=@PACK@/go`, `GOPATH` under HOME, `CGO_ENABLED`).

### 4. `debug-tools` — TODO
- `lldb`, `lldb-server`: build from existing LLVM 23.1.8 source (`.work/src/llvm-project-23.1.8.src/lldb`)
  with ThinLTO; likely configure `LLVM_ENABLE_PROJECTS="clang;lld;lldb"` in separate build dir or
  add to existing; disable Python (`-DLLDB_ENABLE_PYTHON=OFF`), libedit/XML2/FFI off; package
  required libs (`liblldb`? lldb-server static/dynamic) and commands/config preloads.
- `gdb`: GNU GDB cross-compile for Android arm64 (consider `--host=aarch64-linux-android
  --target=aarch64-linux-android`, disable readline/termcap/python, bionic patches; hard).
- `delve` could live here too; `lldb-server` needed for remote/on-device debugging.

### 5. `media-tools` — TODO
- `ffmpeg` (+ `ffprobe`): NDK clang, `--enable-cross-compile --target-os=android --arch=aarch64`,
  `-O3`/ThinLTO; strip; determine codecs/demuxers to enable static libs.
- `imagemagick` (`magick`/`convert`): heavy delegates: build static/minimal cross deps
  (libpng, libjpeg(-turbo), libtiff, libwebp, zlib, freetype/fontconfig, lcms2, libxml2 as
  needed); configure NDK clang ThinLTO.
- `tesseract` OCR + `leptonica`: cross-build leptonica and tesseract with image deps; include
  `tessdata` language files (`eng`, `rus`, maybe `osd`) as data in pack; verify `tesseract --version`.

### 6. `doc-tools` — TODO
- `poppler-utils` (`pdftotext`, `pdftoppm`, etc.): cross-build poppler + freetype/fontconfig/
  libpng/jpeg/tiff/lcms2 (share deps with media pack if possible; packs can duplicate libs or
  depend on a shared `libs` pack — decide).
- `qpdf`: C++ NDK ThinLTO, minimal deps (zlib/jpeg optional).
- `pandoc`: **Haskell** — requires GHC cross-compiler for Android arm64 (approved). Build GHC
  cross toolchain first (research GHC Android cross support / Hadrian), then pandoc deps
  (aeson, skylighting, texmath, etc.); likely the largest task. Keep as a separate blocker/subtask.

### 7. `shell-tools` — TODO
- `shfmt`: Go (could be in go-tools).
- `shellcheck`: **Haskell** — same GHC cross toolchain as pandoc; build Haskell package on cross
  GHC; large blocker.

## Current app/toolchains repo state

- App repo: `/home/akula/Projects/opencode-mobile-local`; remotes:
  - `fork` -> `git@github.com:ZuzeTt/opencode-local.git` (new real fork; default `main`)
  - `github` -> `git@github.com:ZuzeTt/opencode-local-archive.git` (old repo, private archive)
  - `origin` -> `anomalyco/opencode-mobile.git` (upstream)
  - Latest app commit on `fork/main`: `265dcc9442615279a45291a25cfef1abd0883b19` (release .22 docs),
    previous `7e4bf04` (HTTP cache fix), `7260a27` (MCP toolchain tools), `97d6bf1` (release .21).
- App release `.23` **published and installed** (commit `c20e18f`): includes script loader
  (`type=script`/`interpreter=`), placeholder relocation in ToolchainManager, optional crash
  backtrace (`OC_DEBUG_CRASH`). APK `OpenCode-Local-0.9.11-local.23-arm64.apk` 113,654,850 bytes,
  SHA-256 `5e4aec1b0c6013b4da83fd85dad976b53eab8fe545bdd4cc949a151560c122df`,
  <https://github.com/ZuzeTt/opencode-local/releases/tag/v0.9.11-local.23>. Installed in place
  over `.22` (`firstInstallTime` 2026-12-23 21:32:13 preserved).
- App release `.22` (**published and verified**):
  - APK: `OpenCode-Local-0.9.11-local.22-arm64.apk`, 113,642,562 bytes, SHA-256
    `c70385bf9aa2cdf11594f9431b6236f09b985788a57a061f6f9ea07ef3db3d83`.
  - GitHub release: <https://github.com/ZuzeTt/opencode-local/releases/tag/v0.9.11-local.22>
    (latest; published 2026-12-24, asset attached).
  - Installed in place over `.21` on phone: `versionCode=22`, `versionName=0.9.11-local.22`,
    `firstInstallTime=2026-12-23 21:32:13` preserved.
  - App features added: MCP tools `toolchains_list`, `toolchains_install` (background, auto deps,
    returns immediately, poll list), `toolchains_remove`; manifest/download HTTP cache disabled
    (`useCaches=false`, `Cache-Control: no-cache`).
  - Debug package uninstalled, adb forwards removed, `svc power stayon false` restored.
- Toolchains repo: `/home/akula/Projects/opencode-local-toolchains`, remote `github` ->
  `ZuzeTt/opencode-local-toolchains`; latest commit `8477ce6` (manifest rust-tools 1.100.1-3).
  Manifest packs currently: `clang` 23.1.8-2, `rust` 1.100.1-3, `rust-tools` 1.100.1-3.
- Phone: Realme GT Neo 6 (Android 17), adb serial via mDNS
  `adb-1d108f01-1cxUjJ._adb-tls-connect._tcp`; release app `ai.opencode.mobilecode.local` is `.23`
  (verified); debug app uninstalled; all adb forwards (13750-13766) removed; `stayon` false.
  Debug package install path `/data/user/0/ai.opencode.mobilecode.local.debug/files/...`; debug MCP
  port 4098 (token in shared_prefs/local_android_mcp.xml), OpenCode server password in
  shared_prefs/local_opencode_server.xml. `/tmp/opencode/ocsh.py` helper expects port/password
  updated per debug session.
  NOTE: re-check phone connection/token at start of next session (mDNS serial and app MCP token
  can change after app reinstall; read `shared_prefs/local_android_mcp.xml` via run-as on debug).
- Build environment:
  - `TOOLCHAIN_WORK` = `/home/akula/Projects/opencode-local-toolchains/.work`.
  - LLVM ThinLTO build in `.work/build-llvm`, prefix `.work/prefix/llvm`.
  - Rust source/build tree `.work/src/rustc-1.100.1-src`; stage2 tools in
    `build/x86_64-unknown-linux-gnu/stage2-tools/aarch64-linux-android/release/`.
  - NDK r28c: `/mnt/disk_sdb3/Android-Studio/Sdk/ndk/28.2.13676358`.
  - Host tools: `zig 0.17.1`, `cmake 4.5.2`, `ninja 1.13.2`, `go 1.27.5`, `perl`, `m4`,
    `ghc` at `/usr/bin/ghc`, `ffmpeg`, `tesseract`, `qpdf`, `poppler` tools (use as build deps
    / references; Android targets must be cross-built).
  - Disk ~38GB free; LLVM/Rust caches are large. Use `-j6` for next builds.
  - Rust toolchain build logs: `.work/rust-tools-build{,2,3,4}.log`.
  - Note: `x.py build --stage 2 src/tools/...` used with env
    `PATH=$NDK/toolchains/llvm/prebuilt/linux-x86_64/bin:$PATH`,
    `OC_TARGET_LLVM_CONFIG=$WORK/prefix/llvm/bin/llvm-config-target`,
    `OC_TARGET_LLVM_LIBDIR=$WORK/prefix/llvm/lib`.
  - Patch list in `scripts/build-rust.sh` now includes 0016 and 0017.

## Next immediate steps for next session
1. Start `build-tools` pack (cmake/ninja first; meson; perl+m4+autoconf+automake+libtool).
   CPU is free; use `-j6`.
2. Then `go-tools`, `debug-tools`, `media-tools`, `doc-tools`, `shell-tools`; for pandoc/shellcheck
   build GHC cross first (or as dedicated stage).
3. For every new pack: add manifest entry (short one-line description, requires if needed),
   upload zip to release `packs-v1` (`gh release upload packs-v1 dist/<zip> --clobber`), bump
   version, commit/push toolchains repo; test via MCP `toolchains_install` on phone debug app
   (auto deps, no HTTP cache issue now). Publish app release `.23+` when appropriate with docs
   bumped (current latest `.22`).
