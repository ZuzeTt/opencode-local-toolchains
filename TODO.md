# OpenCode Local toolchains — staged pack plan (TODO)

Last updated: 2026-12-25 (app `0.9.15-local.1`; dependency/background toolchain downloads and GCC-compatible pack).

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

### 3. `go-tools` — DONE (published `1.2`, asset `go-tools-1.2-arm64.zip`)
Commands (6): `go` 1.27.5 (wrapper), `gofmt`, `gh` 2.108.0, `shfmt` 3.15.0, `dlv` 1.28.0,
`delve` (alias of dlv). Requires `clang`.
- **Go toolchain:** cross-built from `go1.27.5.src.tar.gz` (SHA-256
  `72b8bac669666b1a72706f0703babf8936f316183afd4cdc479adb2a59b34779`) using host Go 1.27.5
  bootstrap `/usr/lib/go`:
  `cd src && GOOS=android GOARCH=arm64 CGO_ENABLED=1 CC=.../aarch64-linux-android33-clang
   CXX=...-clang++ CC_FOR_TARGET=... CXX_FOR_TARGET=... GO_LDFLAGS="-extldflags=-pie"
   GO_LDSO=/system/bin/linker64 GOROOT_BOOTSTRAP=/usr/lib/go GOROOT_FINAL=/opt/oc/go PKG_CONFIG=
   ./make.bash` (target binaries in `bin/android_arm64/{go,gofmt}` and
  `pkg/tool/android_arm64/*`; GOROOT copied to pack `go/`, testdata removed, debug stripped).
- Go source patches (`patches/go/`): Termux `fix-android-netlink.diff` (copied
  `syscall/netlink_linux.go`->`netlink_android.go`, `net/interface_linux.go`->`interface_android.go`;
  falls back to RTM_GETADDR/ioctls because Android 11+ denies netlink bind), `remove-pidfd.diff`
  (avoid pidfd SIGSYS on Android), and our `0003-vet-oc-run-wrapper.patch` (`go vet`/`go fix`'s
  `-flags` probe honors `OC_GO_EXEC_WRAPPER` because it otherwise execs `pkg/tool/.../vet`
  directly). `remove-futex_time64.diff` is 32-bit only and not needed.
- `gh` (`cli/cli` v2.108.0), `shfmt` (`mvdan/sh` v3.15.0), `dlv` (`go-delve/delve` v1.28.0)
  cross-compiled with host Go: `GOOS=android GOARCH=arm64 CGO_ENABLED=0 go build -trimpath
  -ldflags="-s -w"`.
- **Loader Go PIE support (app .24):** Go Android binaries are ET_DYN PIEs with PT_INTERP and
  no C `main`; their entry is Go's `_rt0_arm64_android` which reads argc/argv/envp/auxv from SP.
  `tool_loader.c` detects Go ELF by section name `.gopclntab`/`.note.go.buildid`, loads via
  `android_dlopen_ext` (relocations), reads e_entry/phdrs from file (first LOAD starts at vaddr
  0x10000 so ELF header is not at load bias), builds a Linux-style initial stack **inside the
  current pthread stack** (local 64 KiB stack frame, not mmap: runtime/cgo validates
  `pthread_getattr_np` bounds against `g0.stackhi`; an mmap stack caused
  `runtime/cgo: bad stack bounds` for cgo/net binaries), and jumps to entry. Works for both
  CGO_ENABLED=0 and cgo binaries (TLS via bionic `x_cgo_inittls`); auto-detected in `oc-run`.
- **`go` wrapper (`bin/go-wrapper`, interpreter bash):** Android W^X forbids `go` from exec'ing
  its `pkg/tool/android_arm64/{compile,link,asm,cgo,vet,...}` directly. Wrapper sets
  `GOFLAGS` additions `-toolexec=@BIN@/oc-run -exec=@BIN@/oc-run` (unless user already set them),
  exports `OC_GO_EXEC_WRAPPER=@BIN@/oc-run`, and intercepts `go tool <name>` to invoke
  `oc-run pack/go/pkg/tool/android_arm64/<name>`. Manifest env for `go`: `GOROOT=@PACK@/go`,
  `GOTOOLCHAIN=local`, `CC=@BIN@/cc`, `CXX=@BIN@/c++`, `AR=@BIN@/llvm-ar`, `CGO_ENABLED=1`,
  `PKG_CONFIG=@BIN@/pkg-config`.
- Asset: `go-tools-1.2-arm64.zip`, 84,334,681 bytes, SHA-256
  `39f76cc034c6cb1e18054407b476eb7e9e2f45b97ee930459c39c1f9021702ce` (pack ~280MB unpacked:
  Go toolchain + sources; requires clang). Earlier 1.0/1.1 in release history.
- Verified on phone (debug app, clean install 1.2 via MCP): `go version` -> go1.27.5 android/arm64;
  `gofmt`, `gh version 2.108.0`, `shfmt v3.15.0`, `dlv version 1.28.0`; `go build` simple program
  + `oc-run ./hello` -> "hello from go"; `go run .` works; cgo build (`CC` wrapper) + `oc-run`
  prints C + Go output; `net.LookupHost("example.com")` returns 4 addresses (cgo DNS);
  `go test ./...` ok; `go vet ./...` ok (after patch 0003); `go tool compile -V` works.
  Note `go tool nm` not present in Go 1.27 target tool dir; `dlv exec ./prog` may be blocked by
  W^X on app-storage binaries.

### 4. `debug-tools` — DONE (published `1.2`, asset `debug-tools-1.2-arm64.zip`)
Commands (3): `lldb` 23.1.8, `lldb-server` 23.1.8, `gdb` 18.1. Requires `clang`.
- **LLDB:** added `lldb` to the existing LLVM 23.1.8 build tree: reconfigure
  `.work/build-llvm` with `-DLLVM_ENABLE_PROJECTS="clang;lld;lldb" -DLLDB_ENABLE_PYTHON=OFF
  -DLLDB_ENABLE_LIBEDIT=OFF -DLLDB_ENABLE_CURSES=OFF -DLLDB_ENABLE_LZMA=OFF
  -DLLDB_ENABLE_LIBXML2=OFF -DLLDB_ENABLE_SWIG=OFF -DLLDB_ENABLE_LUA=OFF
  -DLLDB_INCLUDE_TESTS=OFF -DLLDB_ENABLE_LIBCXX_TESTS=OFF
  -DLLDB_ENABLE_PROTOCOL_SERVERS=OFF`, then `ninja -C .work/build-llvm -j6 lldb lldb-server`.
  Outputs `bin/lldb`, `bin/lldb-server`, `lib/liblldb.so`; stripped with `llvm-strip
  --strip-unneeded` (17M liblldb, 3.4M lldb-server, 183K lldb). Pack preloads clang pack
  `../clang/lib/libLLVM.so`, `../clang/lib/libclang-cpp.so` (in that order) + `lib/liblldb.so`
  for `lldb`; lldb-server preloads clang libs only.
- **GDB:** GNU GDB 18.1 cross-built with NDK clang (`--host/--target=aarch64-linux-android`,
  static, no Python/Guile/TUI/Expat/LZMA/zlib, `--with-gmp --with-mpfr` from static GMP 6.3.0 +
  MPFR 4.2.2 built for Android in `.work/prefix/debug-tools`). Termux patches from
  `packages/gdb` copied to `patches/gdb/` (all apply cleanly; `gnulib-configure.patch`,
  `gdbsupport-*.patch`, `gdb-*.patch`, `gregset.h.patch`, `linux_thread_db_no_th_unique.patch`,
  `fix-tmp_prefix.patch`, `gdbserver-configure.patch`). Build issues solved:
  - GDB PIE loaded via `android_dlopen_ext` with PT_TLS (local-exec offsets) corrupted bionic
    thread state (abort/free crash on `file`); rebuilt with `-ftls-model=global-dynamic`
    (build-gdb2) and then removed GDB `thread_local` usage: `gdb/utils.c`, `gdb/cp-support.c`,
    `gdb/event-top.c`, `gdbsupport/print-utils.cc`, `gdbsupport/safe-strerror.cc`
    (`static thread_local` -> `static`) and `bfd/bfd.c` (`THREAD_LOCAL` empty). PT_TLS is now
    zero-sized. Build tree used in script: `.work/build-gdb2`; incremental relink after patches.
  - GDB data directory `/share/gdb` included (syscalls/system-gdbinit); manifest command `gdb`
    preloads `../clang/lib/libc++_shared.so` and args `--data-directory=@PACK@/share/gdb`.
- Asset: `debug-tools-1.2-arm64.zip`, 12,386,128 bytes, SHA-256
  `913d2fea3098dd20d9e637419ae5150acfa2c71d203ec524b75d5ab48984364b` (pack ~31MB unpacked).
- Verified on phone (debug app, clean MCP install 1.2): `lldb --version` 23.1.8,
  `lldb-server version` 23.1.8, `lldb-server platform --help`; `lldb -b -o "target create ./hi"
  -o "breakpoint set -n add"` resolves debug info/breakpoint; `gdb --version` 18.1;
  `gdb -batch -ex "file ./hi" -ex "info address main" -ex "info functions add" -ex "disassemble
  main"` works (data directory auto-injected); `lldb`/`gdb` can inspect ELF+debug symbols.
  Note: launching app-storage target via debugger may be denied by Android W^X (same caveat as
  dlv); attaching may depend on SELinux.

### 5. `media-tools` — DONE (published `1.1`, asset `media-tools-1.1-arm64.zip`)
Commands: `ffmpeg`, `ffprobe` 9.1; `tesseract` 5.5.6; ImageMagick 7.1.2-38 aliases `magick`,
`convert`, `identify`, `mogrify`, `montage`, `composite`, `compare`, `stream`. Requires `clang`.
- Shared static deps in `.work/prefix/media-deps` (NDK clang `-O3 -DNDEBUG -fPIC`, CMake/autotools):
  zlib 1.4, libpng 1.6.54, libjpeg-turbo 3.2.2, libtiff 4.7.1, freetype 2.14.1, lcms2 2.19,
  libwebp 1.6.0, leptonica 1.87.0, tesseract 5.5.6, poppler 26.12.0.
- FFmpeg 9.1: configure `--enable-cross-compile --target-os=android --arch=aarch64 --cpu=armv8-a
  --cc=... --cxx=... --ar=llvm-ar --ranlib=llvm-ranlib --strip=llvm-strip --sysroot=...
  --extra-cflags="-O3 -DNDEBUG -fPIE" --extra-ldflags="-fPIE -pie -Wl,--gc-sections -s"
  --enable-static --disable-shared --disable-doc --disable-debug --disable-ffplay --enable-ffmpeg
  --enable-ffprobe --enable-zlib --disable-autodetect`; **must include `--enable-zlib`** (with
  `--disable-autodetect`, PNG encoder/decoder omitted). NEEDED: libandroid/libm/libmediandk/
  libcamera2ndk/libc (all Android system libs; loader resolves them).
- Tesseract 5.5.6 + leptonica 1.87.0: leptonica CMake with PNG/JPEG/ZLIB/TIFF static deps
  (`ENABLE_GIF/WEBP/OPENJPEG=OFF`); had to patch `$P/lib/cmake/tiff/TiffTargets.cmake`
  `CMath::CMath` -> `m` (CMake 4.5/libtiff export issue) and
  `$P/lib/cmake/leptonica/LeptonicaTargets.cmake` remove `ZLIB::ZLIB` interface; tesseract CMake
  with `-DBUILD_TRAINING_TOOLS=OFF -DBUILD_TESTS=OFF -DOPENMP_BUILD=OFF -DGRAPHICS_DISABLED=ON
  -DDISABLE_TIFF=ON -DDISABLE_ARCHIVE=ON -DDISABLE_CURL=ON -DLEPT_TIFF_RESULT=1`; patched out
  `find_package(CpuFeaturesNdkCompat)` Android block in tesseract CMakeLists. Static binary only
  bionic libs; pack includes tessdata_fast `eng`, `rus`, `osd` (~18MB) in `share/tessdata`,
  env `TESSDATA_PREFIX=@PACK@/share/tessdata`.
- ImageMagick 7.1.2-38: configure `--host=aarch64-linux-android --disable-shared --enable-static
  --without-perl --without-x --disable-openmp --without-magick-plus-plus --without-modules
  --without-xml --without-gslib --without-gvc --without-jbig --without-openjp2 --without-lqr
  --without-openexr --without-raqm --without-heic --without-jxl --without-raw --without-dps
  --without-djvu --without-fftw --without-fpx --without-wmf --with-utilities=yes
  --with-zlib/png/jpeg/tiff/webp/freetype/lcms/yes` with `PKG_CONFIG_PATH=$P/lib/pkgconfig`.
  Link needed `-lsharpyuv` appended to `MAGICK_LIBS` and both `.la` dependency_libs (libwebp
  1.6 static requires libsharpyuv). Binary NEEDED libc++_shared.so -> preload
  `../clang/lib/libc++_shared.so`; env `MAGICK_CONFIGURE_PATH=@PACK@/share/imagemagick`; pack
  includes config dir + `share/fonts/DejaVuSans.ttf` (pass `-font .../DejaVuSans.ttf`).
- Asset: `media-tools-1.1-arm64.zip`, 34,440,570 bytes, SHA-256
  `8359b911f51ee917a54e476cce9f79ca9f98de332dd10e2ef951d46f51f618dc` (pack ~70MB).
- Verified on phone (debug app): `ffmpeg`/`ffprobe` versions; ffmpeg lavfi testsrc -> PNG
  (after zlib rebuild); `magick f.png f.jpg` + `identify`; font annotate -> PNG; `tesseract
  ocr.png stdout -l eng` -> "HELLO OCR 123"; lists eng/osd/rus. 1.0 lacked PNG encoder/zlib and
  leptonica TIFF; fixed in 1.1.

### 6. `doc-tools` — DONE (published `1.2`: qpdf, poppler-utils, GHC-cross pandoc)
- **qpdf 12.4.4 — DONE by subagent** (`.work/subagent-qpdf/out/qpdf`, REPORT.md): NDK clang
  `-O3 -DNDEBUG -flto=thin`, static libjpeg-turbo 3.2.2 + zlib sysroot, built-in crypto, static
  libc++; stripped 3,496,992 bytes, SHA-256
  `f2b47dd566fb48c385ae9a2234d780ce710c022f09d0ed948ec56d4e873ef942`; NEEDED only
  libm/libdl/libc; 16KB pages.
- **poppler-utils 26.12.0 — DONE:** built in `.work/build-media-deps/poppler` with shared deps
  (freetype/png/jpeg/tiff/lcms2/zlib/webp) static, `BUILD_SHARED_LIBS=OFF`, utils ON, cpp/glib/
  qt5/qt6/boost/brotli/libopenjpeg/curl/nss3/gpgme/harfbuzz OFF; needed patch to
  TiffTargets.cmake above. Binaries `pdfattach pdfdetach pdffonts pdfimages pdfinfo pdfseparate
  pdftohtml pdftoppm pdftops pdftotext pdfunite`, NEEDED libandroid/libm/libdl/libc, stripped
  in pack.
- Pack `doc-tools` 1.0: `doc-tools-1.0-arm64.zip`, 17,369,190 bytes, SHA-256
  `701cc1d120936595273ec2ef9bd5a5fd71a10ab54efad993537318823010664b` (commit `bf5d2d7`),
  `scripts/package-doc-tools.sh`. Verified on phone: qpdf 12.4.4, pdftotext/pdfinfo/pdftoppm
  26.12.0; ImageMagick PNG->PDF then pdfinfo, qpdf --check/--linearize, pdftoppm -> PNG all ok.
- **pandoc 3.15 — DONE (true GHC-cross build in 1.2):** research found official pandoc 3.15 linux-arm64 is a static
  ET_EXEC (180MB, no INTERP/NEEDED, musl/GHC 9.10.3) tested on device API37; also
  termux/ghc-cross-tools `ghc-v9.12.2+patch1` works on host (cross compiling YES, target
  aarch64-unknown-linux, LLVM target android) and Termux has pandoc 3.15/shellcheck 0.12.0
  cross recipes (dynamic bionic binaries needing libgmp/libffi/libiconv/ncurses/etc). Follow-up
  subagent is attempting true GHC-cross build; fallback static binaries in
  `/tmp/opencode/bincheck/`. Report `/tmp/opencode/ghc-subagent-report.md`.
- **Loader static ET_EXEC support (app .25, commit `b66e382`+zero-GPR fix `8ca485f`):**
  `tool_loader.c` `run_static` patched: if `e_type == ET_EXEC` map PT_LOAD at fixed p_vaddr
  (base 0) instead of random base; AT_PHDR computed from containing LOAD; keep file mapped until
  stack built (fix UAF of eh). Needed for official static pandoc/shellcheck (ET_EXEC vaddr
  0x400000, 2 LOAD; shellcheck has small PT_TLS which static glibc sets via TPIDR itself).

### 7. `shell-tools` — DONE (published `1.2`: GHC-cross ShellCheck)
- `shellcheck` 0.12.0 official static aarch64 ELF (ET_EXEC, glibc-static, 8.0MB) via loader
  `type=static`. `scripts/package-shell-tools.sh` patches (Python scan for `svc #0` preceded by
  `mov x8,#99` set_robust_list / `#293` rseq) four syscalls: x8=99 -> `mov w0,#0` (success),
  x8=293 -> `mov w0,#-38` (ENOSYS). Needed because Android app seccomp returns SIGSYS for those
  syscalls used by static glibc startup/threads; without patch found via GDB on phone (x8=99 then
  293). Also static glibc atexit crash fixed in loader by zeroing GPRs before entry (x0 as
  rtld_fini; see run_static).
- Asset: `shell-tools-1.1-arm64.zip`, 2,235,021 bytes, SHA-256
  `ae9c02f9190f1596a779b16a6c711e4982466522ce428c0073c7720fb16e032a`.
- Verified on phone: `shellcheck --version` 0.12.0; lint output with SC2154/SC2086, exit 1 on
  warnings, exit 0 on clean script.
- **1.2 update (GHC-cross) supersedes static 1.1:** subagent completed true GHC cross-compilation via
  `termux/ghc-cross-tools ghc-v9.12.2+patch1`, cabal-install 3.16.1.0, NDK r30-beta2 and
  Termux recipes, producing dynamic bionic PIE binaries:
  - `pandoc` 255,132,384 bytes (SHA-256 `32e4d46cda2ce852e455957b482e23084ed9bb351678b65da38b144b0dc7fd60`),
    NEEDED bionic + `libgmp`, `libffi`, `libiconv`, `libandroid-posix-semaphore`,
    `libandroid-utimes`, `liblua5.4.so.5.4`, `libz.so.1`;
  - `shellcheck` 18,740,368 bytes (SHA-256 `67b36b04f175c4fc96ff2186c0b94faa4a2f778b231d6acf9994af3557e5b693`),
    NEEDED bionic + `libgmp`, `libffi`, `libiconv`, `libandroid-posix-semaphore`,
    `libandroid-utimes`.
  - Bundled libs in each pack's `lib/`; `patchelf --set-soname` on the two android shim libs
    (they lacked SONAME); manifest commands changed to `type=dynamic` with explicit preload lists.
  - Assets: `doc-tools-1.2-arm64.zip` 65MB (SHA-256 `eea261f4885c6269c8f65855948813020db5e1be16d368e7576e24afd7e1440c`),
    `shell-tools-1.2-arm64.zip` 5.1MB (SHA-256 `d68bd276e5f9732f876d1687377c2f8ca48169a6465a7c3ac9e5c1793513e442`);
    manifest commit `b2f1746`.
  - **Verified on phone (debug app, MCP clean install 1.2):** GHC-cross `shellcheck --version`
    0.12.0, lint SC2154/SC2086 exit 1, clean script exit 0; GHC-cross `pandoc --version` 3.15
    (+server +lua), markdown→HTML works; qpdf/pdftotext still ok.
  - Subagent report: `.work/subagent-ghc/REPORT.md`; GHC-cross toolchain in
    `.work/subagent-ghc/ghc-cross` (~3.6GB), source/cabal logs there too.

## Current app/toolchains repo state

- App repo: `/home/akula/Projects/opencode-mobile-local`; remotes:
  - `fork` -> `git@github.com:ZuzeTt/opencode-local.git` (new real fork; default `main`)
  - `github` -> `git@github.com:ZuzeTt/opencode-local-archive.git` (old repo, private archive)
  - `origin` -> `anomalyco/opencode-mobile.git` (upstream)
  - Latest app commit on `fork/main`: `265dcc9442615279a45291a25cfef1abd0883b19` (release .22 docs),
    previous `7e4bf04` (HTTP cache fix), `7260a27` (MCP toolchain tools), `97d6bf1` (release .21).
- App release `.25` **published and installed** (commit `643f161`): static ET_EXEC loader + zero GPRs
  before entry, 8MB static stack, media-tools 1.1, doc-tools 1.1, shell-tools 1.1. APK
  `OpenCode-Local-0.9.11-local.25-arm64.apk` 113,658,946 bytes, SHA-256
  `3ec2a16ebc5c98edc927702b8712af95ea040e9c4eda6b224489fa6425dc6732`,
  <https://github.com/ZuzeTt/opencode-local/releases/tag/v0.9.11-local.25>. Previous `.24`
  (published/verified): Go PIE loader + go-tools 1.2, APK 113,658,946 bytes SHA
  `30aade74…9a1ee76`. Installed in place over `.23`/`.25` preserving `firstInstallTime`
  2026-12-23 21:32:13.
- Old line (for history): App release `.24` **published and installed** (commit `4494741`): adds Go PIE loader support
  (`run_go` in libtool_loader) + go-tools 1.2. APK `OpenCode-Local-0.9.11-local.24-arm64.apk`
  113,658,946 bytes, SHA-256 `30aade74d37a09df4de45f7f9336b2a3724a60b734307babc743d8b5a9a1ee76`,
  <https://github.com/ZuzeTt/opencode-local/releases/tag/v0.9.11-local.24>. Installed in place
  over `.23` (`firstInstallTime` 2026-12-23 21:32:13 preserved). Previous `.23` (commit `c20e18f`)
  added script loader/relocation, APK 113,654,850 bytes SHA `5e4aec1b…60c122df`.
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
  `adb-1d108f01-1cxUjJ._adb-tls-connect._tcp`; release app `ai.opencode.mobilecode.local` is `.25`
  (verified); debug app uninstalled; all adb forwards (13750-13777) removed; `stayon` false.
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
1. Start `debug-tools` pack (cmake/ninja first; meson; perl+m4+autoconf+automake+libtool).
   CPU is free; use `-j6`.
2. Then `go-tools`, `debug-tools`, `media-tools`, `doc-tools`, `shell-tools`; for pandoc/shellcheck
   build GHC cross first (or as dedicated stage).
3. For every new pack: add manifest entry (short one-line description, requires if needed),
   upload zip to release `packs-v1` (`gh release upload packs-v1 dist/<zip> --clobber`), bump
   version, commit/push toolchains repo; test via MCP `toolchains_install` on phone debug app
   (auto deps, no HTTP cache issue now). Publish app release `.23+` when appropriate with docs
   bumped (current latest `.22`).

## 2026-12-25 follow-up: dependency installs, background notifications, GCC-compatible pack

- App `ToolchainManager`: install jobs are single-flight per pack (`CompletableDeferred` map).
  Dependencies and the tapped pack download in parallel into per-pack staging dirs; each pack
  commits only after all transitive dependencies succeeded, so concurrent taps no longer fail
  with "Could not install required pack". `installAsync` keeps running on the manager's IO scope
  after leaving Settings, and posts per-pack progress/install/result notifications.
- Removal now cascades: deleting a dependency also deletes every installed pack that transitively
  requires it (dependents first).
- New `gcc` pack 1.0 (`gcc-1.0-arm64.zip`, 426 bytes, SHA-256
  `cddf641eed30eb1d75048f14559b553472dcdf4f6c6bf1f960c75b550e724898`, requires `clang`):
  provides `gcc`, `g++`, `gcc-ar`, `gcc-ranlib` in GCC driver mode via Clang; packaged by
  `scripts/package-gcc-compat.sh`. Not GNU GCC (GNU cc1/as/ld subprocesses need execve).
## 2026-12-25 follow-up: loader TLS/path shim + clang compat (pack 23.1.8-3)

- `libtool_loader.so`:
  - `oc-run`/`oc-runner` now execute dynamic PIE programs in a child `/system/bin/linker64`
    using a memfd copy (argv0 basename preserved via short-lived TMPDIR symlink). This fixes
    local-exec TLS (`.tdata` now initializes: `static __thread int x=42` prints 42, not garbage);
    static/ET_EXEC and Go binaries keep their existing paths.
  - libc path shim (`open/openat/stat/access/fopen/opendir/unlink/mkdir/rename` + fortified
    variants) maps `/tmp`→`$TMPDIR`, `/bin`→`/system/bin`, `/usr/bin`→`local-opencode/bin`;
    defaults `TMPDIR/HOME/LANG/LC_ALL` when unset.
- Clang pack 23.1.8-3: default target android37; sysroot headers/API36 libs from NDK 30;
  `compat/clang/{oc_compat.h,oc_compat.c}` + wrapper (`oc-clang-wrapper.sh`) force-include/link
  pthread cancel stubs, program_invocation globals, gnu_get_libc_version, -lrt/-lpthread/... link
  scripts, and translate `-static` to dynamic with warning.
- GCC pack 1.1 points gcc/g++ at the wrapper; requires clang.
- Verified on phone shell (same loader+pack): clang/gcc default target android37; `clang
  /tmp/oc-tmp.c -o /tmp/oc-tmp` via path shim; `oc-run` TLS test prints x=42 y=7; compat test
  links `-lrt -lpthread -lutil -lcrypt -lnsl -lsocket -lresolv`, pthread cancel returns ENOSYS,
  program_invocation/short_name/gnu_get_libc_version/strlcpy/strlcat/malloc_usable_size/
  mallinfo2/backtrace work; C++ works; `-static` warning + dynamic run.
- Remaining known limit: direct `execve` of scripts/binaries in app-private workspace by build
  systems is still blocked by Android W^X (`./mkreleasehdr.sh`, `./conftest`); use build-system
  cross settings/`oc-run`/`bash script` explicitly. Shebang path lookups via open/stat are mapped,
  but kernel execve of app-private files is not.
## 2026-12-25 follow-up: Clang pack 23.1.8-5 (NDK r30 API37 + header-free compat)

- Installed Android NDK r30 stable `30.0.16248370` (API 37 sysroot).
- Clang pack `23.1.8-5` (`clang-23.1.8-5-arm64.zip`, 65,157,201 bytes, SHA-256
  `70860ae3e8b20f3c36fec2c9cf7ffbaef1c9ce36c9d6040dd94ae8a52c11c68d`): sysroot from NDK r30
  API37; `oc_compat.h` now has **no libc includes** (declares plain C types only) so an
  `#include`d-before-`#define _GNU_SOURCE` cannot lock `__USE_GNU` — fixes `cpu_set_t`,
  `sched_setaffinity`, `sync_file_range`; added `sync_file_range` declaration + syscall fallback.
- Shell-verified with loaded pack: `#define _GNU_SOURCE` Redis-like test compiles/links with
  `-lrt -lpthread -lutil -lcrypt -lresolv` and runs: `affinity_rc=0`, `sync_rc=-1`,
  `cancel_rc=38`, `type_rc=38`, `program_invocation_name=/tmp/redislike`; `-static` translates to
  dynamic with warning.

## 2026-12-26 follow-up: loader argv[0]/`$^X`, `ld` alias, CMake Templates, Go DNS

User-reported build issues fixed in packs (`clang 23.1.8-6`, `build-tools 1.4`, `go-tools 1.3`)
and app `0.9.15-local.6`:

- **`libtool_loader.c` program identity:** loader now exports `readlink`/`readlinkat` and answers
  `/proc/self/exe` with the invoked multicall wrapper path in `local-opencode/bin/<tool>` (or the
  `oc-run <path>` payload), sets `argv[0]` to that path and exports `OC_PROGRAM_NAME` /
  `OC_PROGRAM_PATH`. Fixes Perl `$^X` (OpenSSL Makefile `PERL=$(PERL)` no longer points at
  `lib/libtool_loader.so`); tested with bionic x86_64 runtime under qemu (`fakeperl` payload,
  both full-path and basename `argv[0]`).
- **Clang pack `23.1.8-6`** (`clang-23.1.8-6-arm64.zip`, 65,157,201 bytes, SHA-256
  `a6235f7e6149b35d7c7e84e35885fb8cc6405dc23240c6d701ddd9e1c6b9aab6`): manifest adds `ld` and
  `aarch64-linux-android-ld` commands backed by LLD (GNU flavor via argv[0]); `-print-prog-name=ld`
  now resolves through PATH to an absolute wrapper path. Wrapper contents unchanged from `-5`.
- **Build-tools pack `1.4`** (`build-tools-1.4-arm64.zip`, 24,084,638 bytes, SHA-256
  `0b04ba68398a32e18773ac153cbbec905ec2b6a7cfce7e668a0af9aa7e8d9714`): packages CMake 4.5.2
  `share/cmake-4.5/Templates/` (CPack.GenericWelcome/Description/License), fixing
  `CPack welcome resource file ... could not be found` for fmt/CPack projects.
- **Go-tools pack `1.3`** (`go-tools-1.3-arm64.zip`, 84,334,473 bytes, SHA-256
  `600eb5a3350bad5b62451e2bb4fc2ba6327146b86aef82be58da4e1f355c59be`): Go 1.27.5 rebuilt with
  `patches/go/0004-android-dns-env.patch` — on Android `net.dnsReadConfig("/etc/resolv.conf")`
  uses `OPENCODE_DNS_SERVERS` / `OPENCODE_DNS_SEARCH` from the app env instead of the missing
  `/etc/resolv.conf`, so pure-Go (`CGO_ENABLED=0`) resolvers work; `gh`/`shfmt`/`dlv` rebuilt with
  patched stdlib; `patches/go/0005-executable-env.patch` makes `os.Executable()` honor
  `OC_PROGRAM_PATH`.
- **App `0.9.15-local.6`** (versionCode 31): new `libtool_loader.so` + `ToolEnvironment` also
  exports `OPENCODE_DNS_SEARCH` (LinkProperties domains). Verified Go DNS parser with overlaid
  host test (`OPENCODE_DNS_SERVERS=1.1.1.1` -> example.com resolves) and loader readlink via bionic
  qemu harness.

