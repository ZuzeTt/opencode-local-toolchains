# OpenCode Local toolchains

Optional, self-built compiler and tool packs for
[OpenCode Local](https://github.com/ZuzeTt/opencode-local) on Android arm64
(`aarch64-linux-android`).

The application APK does not bundle these large toolchains. It ships a small in-process loader
(`libtool_loader.so`) and downloads packs on demand from this repository:

- **Settings → Phone tools → Compilers** in the app, or
- the MCP tools `toolchains_list`, `toolchains_install`, `toolchains_remove`,
  `toolchains_update_all` and `toolchains_verify`.

Packs are verified after download/unpack and smoke-tested; a failed install rolls back. The app's
Compilers screen and MCP tools can update all installed packs and verify all packs at once.

Packs are hosted as `.tar.zst` archives on the
[`packs-v2` GitHub release](https://github.com/ZuzeTt/opencode-local-toolchains/releases/tag/packs-v2)
(listed in `manifest-v2.json`, used since app `0.9.15-local.14`) and as legacy `.zip` archives on
the [`packs-v1` release](https://github.com/ZuzeTt/opencode-local-toolchains/releases/tag/packs-v1)
(`manifest.json`, used by app `.12/.13`). The new app verifies SHA-256 against
`manifest-v2.json` and extracts `.tar.zst` with its small native `libtarzst.so` (zstd decoder +
streaming path-safe tar extractor) into app-private storage (`files/toolchains/packs/<id>`);
`format: "zip"` packs remain supported for compatibility. The app resolves dependencies in
`requires` automatically (for example, installing `rust` also installs `clang`) and exposes the
pack's commands on `PATH`.

Packs are loaded **in-process** by `libtool_loader.so`: executables and their shared libraries are
mapped and jumped into directly, without executing app-private files with `execve`. This is
required by Android W^X/seccomp, which blocks execution of ELF binaries and scripts stored in
app-private directories. Helper commands such as `oc-run` run freshly built binaries through the
same loader.

Compatibility: Android arm64 (`aarch64`), built against bionic/NDK. Packs target Android API 37 by
default where a compiler target is relevant (Clang). Installed packs share runtime libraries from
the `clang` pack where listed in `requires`.

## Available packs

Versions, sizes and hashes below match the current `manifest-v2.json` (release `packs-v2`, `.tar.zst`).
The legacy zip manifest `manifest.json` (release `packs-v1`) keeps the previous zip sizes.

| id | Version | Download size | Contents / key commands | Requires | License |
| --- | --- | --- | --- | --- | --- |
| `clang` | 23.1.8-6 | 41.4 MiB (43,377,216 B) | Clang/LLVM 23.1.8 + LLD, ThinLTO build. `clang`, `clang++`, `cc`, `c++`, `gcc`, `g++`, `ld.lld`, `ld`, `aarch64-linux-android-ld`, `llvm-ar/nm/objcopy/ranlib/readelf/strip`, `ar`, `ranlib`, triple-prefixed aliases (`aarch64-linux-android33-clang(++)`, `aarch64-linux-android-clang(++)`, …), `oc-clang-real`, `oc-run`. Includes NDK API 37 sysroot + bionic/glibc compat layer, `libLLVM.so`, `libclang-cpp.so`, `libc++_shared.so`, notices. | — | Apache-2.0 WITH LLVM-exception |
| `gcc` | 1.1 | 354 B | GCC-compatible driver names backed by the Clang pack: `gcc`, `g++`, `gcc-ar`, `gcc-ranlib`. Small metadata pack (no compiler binaries). **Not GNU GCC** — see notes below. | `clang` | Apache-2.0 WITH LLVM-exception |
| `rust` | 1.100.1-3 | 57.9 MiB (60,668,485 B) | Rust 1.100.1 compiler, Cargo and the `aarch64-linux-android` standard library: `rustc`, `cargo`, `oc-runner`. ThinLTO Rust built against the self-built LLVM 23. | `clang` | MIT OR Apache-2.0 |
| `rust-tools` | 1.100.1-3 | 16.4 MiB (17,151,526 B) | Rust 1.100.1 tools: `rustfmt`, `cargo-fmt`, `cargo-clippy`, `clippy-driver`, `rustdoc`, `rust-analyzer`, `rust-analyzer-proc-macro-srv`. | `rust` | MIT OR Apache-2.0 |
| `build-tools` | 1.4 | 14.2 MiB (14,938,310 B) | CMake 4.5.2, Ninja 1.13.2, Meson 1.13.0 (with default Android cross file), m4 1.4.21, Perl 5.44.0, Autoconf 2.73, Automake 1.20, Libtool 2.6.2: `cmake`, `ninja`, `meson`, `m4`, `perl`, `autoconf`, `autoheader`, `autom4te`, `autoreconf`, `autoscan`, `autoupdate`, `ifnames`, `automake`, `aclocal`, `libtoolize`, `libtool`. | — | Various (GPL/BSD/Apache/MIT; see pack notices) |
| `go-tools` | 1.3 | 44.8 MiB (47,033,038 B) | Go 1.27.5 toolchain for Android arm64 (`go`, `gofmt`, full stdlib sources), plus `gh` 2.108.0, `shfmt` 3.15.0 and `dlv`/`delve` 1.28.0. | `clang` | BSD-3-Clause / MIT (see notices) |
| `debug-tools` | 1.2 | 8.6 MiB (9,041,242 B) | LLDB 23.1.8, `lldb-server` 23.1.8 and GNU GDB 18.1 (with GDB data directory). | `clang` | Apache-2.0 WITH LLVM-exception / GPL-3.0-or-later (see notices) |
| `media-tools` | 1.1 | 20.2 MiB (21,179,005 B) | FFmpeg/ffprobe 9.1, Tesseract 5.5.6 (with `eng`/`rus`/`osd` tessdata), ImageMagick 7.1.2-38: `ffmpeg`, `ffprobe`, `tesseract`, `magick`, `convert`, `identify`, `mogrify`, `montage`, `composite`, `compare`, `stream`. Bundles DejaVuSans.ttf. | `clang` | LGPL/GPL/Apache-2.0/ImageMagick license (see notices) |
| `doc-tools` | 1.2 | 37.1 MiB (38,939,160 B) | qpdf 12.4.4, poppler-utils 26.12.0 (`pdfattach`, `pdfdetach`, `pdffonts`, `pdfimages`, `pdfinfo`, `pdfseparate`, `pdftohtml`, `pdftoppm`, `pdftops`, `pdftotext`, `pdfunite`), pandoc 3.15 (GHC 9.12.2 cross build with bundled runtime libs). | — | Apache-2.0 / GPL-2.0-or-later (see notices) |
| `shell-tools` | 1.2 | 3.6 MiB (3,773,988 B) | ShellCheck 0.12.0 (GHC 9.12.2 cross build for `aarch64-linux-android33`, dynamic PIE with bundled runtime libs). | — | GPL-3.0-or-later |
| `nodejs` | 1.0 | 26.4 MiB (27,714,178 B) | Node.js 24.24.0 LTS, npm 12.2.3, `npx`, `corepack`; bundled runtime libs (ICU 79, OpenSSL 4.1.1, SQLite 3.55.0, c-ares 1.34.9, zlib 1.4, `libc++_shared`). | `clang` | MIT (Node.js/npm) + bundled third-party licenses (see pack notices) |

## Usage notes

### Clang / LLVM and the GCC-compatible driver

The `clang` pack provides a self-built LLVM/Clang/LLD 23.1.8 for Android arm64, compiled with
ThinLTO against NDK r28c. Compiler commands go through `bin/oc-clang-wrapper.sh`:

- **Default target is `aarch64-linux-android37`**, using the packaged NDK r30 stable sysroot
  (API 37 headers and stubs). API 33 stubs are kept for explicit
  `--target=aarch64-linux-android33` builds and for the triple-prefixed aliases.
- **Not GNU GCC.** The `gcc`, `g++`, `gcc-ar` and `gcc-ranlib` pack exposes Clang's GCC driver
  mode (`--driver-mode=gcc`/`g++`). GNU GCC itself spawns `cc1`, `as` and `ld` with `execve`,
  which Android W^X blocks for app-private binaries. The `clang` pack also defines direct `gcc` and
  `g++` command names for compatibility; `gcc --version` and friends identify Clang.
- **`-static` is translated to dynamic linking with a warning.** Bionic does not ship a static
  libc here. `-static`, `-static-pie`, `-Wl,-static`, `-static-libgcc` and `-static-libstdc++` are
  dropped, and `-Wl,-Bstatic` becomes `-Wl,-Bdynamic`. Static archives (`.a`) still link normally.
- **bionic/glibc compatibility layer.** The wrapper force-includes
  `compat/include/oc_compat.h` and whole-archives `compat/lib/liboc_compat.a` into links: pthread
  cancellation stubs returning `ENOSYS`, `program_invocation_name` /
  `program_invocation_short_name`, `gnu_get_libc_version("2.39")`, `sync_file_range` fallback and
  related shims. `oc_compat.h` deliberately includes no system headers, so a source file's own
  `#define _GNU_SOURCE` still exposes `cpu_set_t`, `sched_setaffinity`, etc.
- **glibc-only library names resolve to libc.** Linker scripts in the sysroot map `-lrt`,
  `-lpthread`, `-lutil`, `-lcrypt`, `-lnsl`, `-lsocket` and `-lresolv` to `INPUT(-lc)`, avoiding
  nonexistent `DT_NEEDED` entries.
- **`ld` and `aarch64-linux-android-ld`** are LLD in GNU driver mode, so
  `clang -print-prog-name=ld` returns a usable path in `local-opencode/bin`.
- The loader supplies a unified environment (`TMPDIR`, `HOME`, `LANG`/`LC_ALL=C.UTF-8`, `PATH`
  including `local-opencode/bin` and `/system/bin`) and maps `/tmp`, `/bin`, `/usr/bin` lookups to
  the app temp/bin directories and system binaries, so e.g. `clang /tmp/x.c` works.
- Built executables in app-private storage must be started with `oc-run ./program` (or `oc-runner`
  from Cargo); direct `execve` of workspace files is still denied by Android W^X. For scripts, run
  `bash script.sh` instead of relying on a shebang.

### Rust and Cargo

- `rust` ships `rustc`, `cargo` and the target standard library; it requires `clang` and preloads
  its `libLLVM.so` / `libc++_shared.so`.
- Cargo is configured through manifest environment variables to use `aarch64-linux-android33`
  Clang/LLVM binutils for C dependencies and the loader's `oc-runner` as the target runner. Use it
  normally (`cargo build`, `cargo test`); run resulting binaries with `oc-run ./target/.../prog`
  where direct execution is not available, and set `CARGO_TARGET_AARCH64_LINUX_ANDROID_RUNNER`
  via the app environment as provided.
- `rust-tools` adds `rustfmt` (`cargo fmt`), Clippy (`cargo clippy`), `rustdoc` and
  `rust-analyzer`. It requires both `rust` and `clang` runtime libraries, which are preloaded
  relative to the pack directories.
- Procedural-macro dynamic loading is routed through memfds by the loader, and the Rust build
  patches live in `patches/rust/` (sysroot env, host runner, clippy driver env, emulated TLS,
  libc++_shared linkage, etc.).

### Go

- `go` is a wrapper script that runs the Go 1.27.5 toolchain through `oc-run`, adds
  `-toolexec=@BIN@/oc-run` and `-exec=@BIN@/oc-run` to `GOFLAGS` (preserving user values), and
  intercepts `go tool <name>`. `GOROOT=@PACK@/go`, `GOTOOLCHAIN=local`; cgo uses the Clang pack's
  `cc`/`c++`/`llvm-ar`. The pack also sets `PKG_CONFIG=@BIN@/pkg-config`.
- Pure-Go DNS resolution on Android reads `OPENCODE_DNS_SERVERS` and `OPENCODE_DNS_SEARCH` from
  the app environment instead of `/etc/resolv.conf`; `os.Executable()` honors `OC_PROGRAM_PATH`
  from the loader.
- Built Go binaries are Android PIEs and the in-process loader supports Go's entry path (both
  pure-Go and cgo). Run them with `oc-run` where needed.
- `gh`, `shfmt` and Delve are included. Delve's own attempt to exec a target in app storage may be
  denied by W^X; `dlv version`, `dlv dap`, `dlv debug` workflows that do not require direct target
  exec are safer.

### Node.js

- `nodejs` ships Node.js 24.24.0 LTS, npm 12.2.3, `npx` and `corepack`, built from Termux's
  bionic packages (NDK r30) and bundled with the shared libraries Node links against
  (`libicui18n`/`libicuuc`/`libicudata`, `libssl`/`libcrypto`, `libsqlite3`, `libcares`, `libz`,
  `libc++_shared`). It requires the `clang` pack because commands run through its `oc-run` loader.
- `node` sets `NODE_EXTRA_CA_CERTS` from the app's extracted `toolchains/cert.pem`, so HTTPS works
  with the same trust store as curl/git. npm/npx wrappers invoke the pack's Node directly; native
  addons can be built with `node-gyp` using the Clang pack as CC/CXX. Global npm installs
  (`npm install -g`) write into the pack prefix; workspace installs behave normally.
- `scripts/package-nodejs.sh` reproduces the pack from the Termux `.deb` files (cached under
  `.work/src/nodejs-debs`).

### Archive format (`tar.zst`)

- `manifest-v2.json` lists every pack with `"format": "tar.zst"`. Assets in `packs-v2` are deterministic GNU tar
  archives compressed with `zstd -22 --ultra`: total download size for all 11 packs falls from
  **444.1 MB to 283.8 MB (36.1% smaller)**, and zstd extraction is much faster than Java unzip on
  the device.
- `scripts/package-tarzst.sh` converts `dist/*.zip` from `manifest.json` into `dist/*.tar.zst`,
  computes sizes/SHA-256 and writes `manifest-v2.json`; the legacy zip manifest and assets stay
  available for `.12/.13`.
- On the device, `libtarzst.so` (built by the app's `scripts/build-tarzst.sh` from the zstd 1.6.0
  decoder amalgamation + `scripts/tarzst_extract.c`) handles streaming decompression and safe
  extraction (`openat`/`O_NOFOLLOW`, no `..`/absolute paths, symlink target confinement).

### Build tools

- `cmake`, `ninja`, `m4` and `perl` are native arm64 binaries; Meson is pure Python run by the
  `python3` already present in the app environment.
- `meson` wraps `meson setup` and adds the bundled `share/meson/android-cross.ini` unless you pass
  your own `--cross-file`: it uses `cc`/`c++`/`llvm-ar`/`llvm-strip` from the Clang pack,
  `exe_wrapper = oc-run`, `-O3 -DNDEBUG`, and `host_machine` android/aarch64. Without a cross file
  Meson's sanity check would try to execute a freshly linked binary from app storage.
- Autotools (`autoconf`, `automake`, `aclocal`, `libtoolize`, `libtool`, m4 macros) run as Perl
  or shell scripts with the bundled Perl and the required `AUTOM4TE`/`AUTOCONF`/`AUTOMAKE`/… PATH
  overrides so they never spawn absolute app-private script paths directly. Generated
  `configure` files start with `#!/bin/sh`; run them explicitly as
  `bash ./configure --host=aarch64-linux-android CC=cc`, then `make`, then `oc-run ./program`.
- CMake integration specifics include `OC_CMAKE_ROOT`/`OC_CMAKE_COMMAND`/`PREFIX` environment
  variables and `include/android/api-level.h` (`__ANDROID_API__ 33`) needed by CMake's host-Android
  detection. CMake's own `thread_local` usage is disabled in the pack because PIE local-exec TLS
  is unsafe when mapped in-process.

### Debug tools

- `lldb` and `lldb-server` 23.1.8 share `libLLVM.so`/`libclang-cpp.so` from the `clang` pack and
  bundle `liblldb.so`.
- GNU GDB 18.1 is statically built with GMP/MPFR and has no Python/Guile/TUI; the manifest passes
  `--data-directory=@PACK@/share/gdb` automatically.
- Both debuggers can inspect ELF files and debug symbols and attach where SELinux allows.
  Launching a target stored in app-private storage can be blocked by W^X.

### Media, document and shell tools

- **media-tools**: `ffmpeg`/`ffprobe` 9.1 (static libraries, zlib/PNG enabled), `tesseract` 5.5.6
  with `TESSDATA_PREFIX` pointing at bundled `eng`/`rus`/`osd` data, and ImageMagick 7.1.2-38.
  ImageMagick's `magick`, `convert`, `identify`, `mogrify`, `montage`, `composite`, `compare` and
  `stream` are multicall aliases; `MAGICK_CONFIGURE_PATH` is set, and a `DejaVuSans.ttf` font is
  bundled (`-font <pack>/share/fonts/DejaVuSans.ttf` for text annotation).
- **doc-tools**: `qpdf` 12.4.4, the poppler `pdf*` utilities 26.12.0 (`pdftotext`, `pdfinfo`,
  `pdftoppm`, `pdfimages`, …), and `pandoc` 3.15 built with a GHC 9.12.2 cross-compiler and bundled
  Termux runtime libraries. No `clang` dependency is needed.
- **shell-tools**: GHC-cross `shellcheck` 0.12.0 with bundled runtime libraries; no `clang`
  dependency.

### Updating and removing packs

- **Update:** install the newer pack version from Settings → Phone tools → Compilers or via
  `toolchains_install`; the app reads the current `manifest.json` from `main` (HTTP cache is
  disabled) and verifies the new archive's SHA-256. Versions are bumped in `manifest.json` when a
  pack changes.
- **Remove:** uninstall a pack from the same screen or with `toolchains_remove`. Removal cascades:
  deleting a dependency also removes every installed pack that transitively requires it, so
  uninstalling `clang` also removes `rust`, `go-tools`, `debug-tools`, etc. Uninstall dependents
  first if you want to keep `clang`.
- Install jobs are single-flight per pack, run in the background (with notifications) and commit
  only after all transitive dependencies succeed.

## Manifest and loader conventions

`manifest.json` on `main` is the source of truth for the app. Top-level format:

```json
{
  "version": 1,
  "packs": [
    {
      "id": "clang",
      "title": "Clang/LLVM 23.1.8 + LLD",
      "description": "…",
      "version": "23.1.8-6",
      "size": 65157201,
      "sha256": "…",
      "url": "https://github.com/ZuzeTt/opencode-local-toolchains/releases/download/packs-v1/clang-23.1.8-6-arm64.zip",
      "license": "Apache-2.0 WITH LLVM-exception",
      "requires": ["…"],
      "commands": [
        {
          "name": "clang",
          "binary": "bin/oc-clang-wrapper.sh",
          "type": "script",
          "interpreter": "bash",
          "env": { "OC_CLANG_MODE": "clang" }
        }
      ]
    }
  ]
}
```

Pack fields: `id`, `title`, `description`, `version`, `size` (bytes), `sha256`, `url`, `license`,
optional `requires` (pack ids installed automatically), and `commands`. Each command has:

- `name` — command name exposed on `PATH` (through a symlink/wrapper in `local-opencode/bin`);
- `binary` — path inside the pack (or with `@ROOT@` across packs);
- `type` — `dynamic` (ELF loaded in-process) or `script` (run with `interpreter` via `execvp`,
  e.g. `bash`, `perl`);
- optional `preloads` — shared libraries to load before the binary; relative paths are resolved
  against the pack directory;
- optional `args` — arguments prepended to every invocation;
- optional `env` — environment variables for the command (supports `@PACK@`/`@BIN@`/`@ROOT@`);
- optional `interpreter` — interpreter name for `script` commands.

Path placeholders used in the manifest, wrapper scripts and unpacked text files:

| Placeholder | Expands to |
| --- | --- |
| `@PACK@` | Installed directory of the pack (`files/toolchains/packs/<id>`) |
| `@BIN@` | Shared bin directory (`files/local-opencode/bin`) |
| `@ROOT@` | Toolchains root (`files/toolchains`), used to reference sibling packs |

On install, `ToolchainManager` expands placeholders in unpacked text files (files up to 4 MiB
that are not ELF/binary) and bytecode-patches scripts that had build-host paths. The app then
writes one `<tool>.conf` file per command (binary, preloads, args, env, interpreter) consumed by
`libtool_loader.so`, and creates the wrapper names in `local-opencode/bin`. The loader resolves
each command from its `.conf`, maps the ELF and preloaded libraries in-process and runs its entry
point without `execve`.

## Repository layout

| Path | Purpose |
| --- | --- |
| `manifest.json` | Published pack catalog consumed by the app. |
| `scripts/build-llvm.sh`, `scripts/build-rust.sh`, `scripts/build-rust-tools.sh` | Source builds for LLVM/Clang/LLD, Rust and Rust tools. |
| `scripts/package-*.sh` | Pack assembly and zip creation for each pack. |
| `compat/clang/` | Clang wrapper (`oc-clang-wrapper.sh`), compat header and C shim source. |
| `patches/` | Pinned source patches for Rust, Go, CMake and GDB (`patches/rust`, `patches/go`, `patches/cmake`, `patches/gdb`). |
| `notices/` | Upstream LLVM license and Android NDK notice shipped in packs. |
| `dist/`, `.work/` | Local build outputs and caches (gitignored). |

## Building from source

All scripts are bash, use `set -euo pipefail`, default the work directory to `.work/` under the
repository root (`TOOLCHAIN_WORK` overrides it), and write archives to `dist/` (gitignored). The
builds run on a Linux x86_64 host with Android NDK, CMake/Ninja, `zip`, `sha256sum`, Python 3 and
`patchelf` available. Environment variables used by the scripts:

- `TOOLCHAIN_WORK` — work/cache directory (default `$ROOT/.work`).
- `ANDROID_NDK_HOME` — NDK used for cross-compilation; scripts default to an NDK r28c path
  (`28.2.13676358`), so set it to your own NDK r28c (or newer) install.
- `JOBS` — parallelism (defaults vary: 4 for LLVM/Rust, 6 for Rust tools).
- `CLANG_PACK_VERSION` (default `23.1.8-6`), `CLANG_TARGET_API` (default `37`), and per-pack
  version overrides such as `GCC_COMPAT_VERSION`, `BUILD_TOOLS_VERSION`, `GO_TOOLS_VERSION`,
  `DEBUG_TOOLS_VERSION`, `MEDIA_TOOLS_VERSION`, `DOC_TOOLS_VERSION`, `SHELL_TOOLS_VERSION`;
  `STAGE0_RUSTC`, `STAGE0_CARGO`, `GHC_OUT`, `SHELLCHECK_BIN`/`SHELLCHECK_LICENSE`,
  `PANDOC_BIN` for tool-specific inputs.

### LLVM / Clang / LLD

1. Put the upstream source tarball at
   `.work/dl/llvm-project-23.1.8.src.tar.xz` (scripts extract it to
   `.work/src/llvm-project-23.1.8.src`).
2. Run `scripts/build-llvm.sh`. It configures LLVM with CMake/Ninja, the NDK CMake toolchain
   (`arm64-v8a`, `android-33`), `LLVM_ENABLE_PROJECTS="clang;lld"`, `LLVM_TARGETS_TO_BUILD=AArch64`,
   ThinLTO (`LLVM_ENABLE_LTO=Thin`, `lld`), shared `libLLVM.so`, RTTI/EH on, zlib/zstd/libxml2/FFI
   off, and uses host tablegen tools from `/usr/lib/llvm/23/bin` (`llvm-tblgen`, `clang-tblgen`,
   `LLVM_NATIVE_TOOL_DIR`). Outputs land in `.work/build-llvm`.
3. Run `scripts/package-clang.sh`. It collects the built binaries (`clang`, `lld`, `llvm-*`),
   `libLLVM.so`, `libclang-cpp.so`, NDK `libc++_shared.so`, Clang resource headers, compiler
   runtime builtins/unwind from the NDK, and a sysroot. The script selects the newest NDK sysroot
   found in sibling directories of `$ANDROID_NDK_HOME` (NDK r30 stable, API 37, when present) for
   headers/stubs and copies API 33 libs as well, then adds the glibc-only linker scripts, builds
   `liboc_compat.a` using the NDK Clang, copies `compat/clang/oc-clang-wrapper.sh` and `notices/`,
   strips binaries and writes `dist/clang-${CLANG_PACK_VERSION}-arm64.zip`.

### Rust and Rust tools

1. Put the Rust source tarball at `.work/dl/rustc-1.100.1-src.tar.xz` (extracted to
   `.work/src/rustc-1.100.1-src`) and have a stage0 host Rust available; defaults are
   `/opt/rust-bin-1.100.0/bin/{rustc,cargo}`, overridable with `STAGE0_RUSTC`/`STAGE0_CARGO`.
   The script also expects `python3`, `patch`, host `llvm-config` at
   `/usr/lib/llvm/23/bin/llvm-config`, the LLVM tree from `scripts/build-llvm.sh` (including
   `install-llvm-headers`) and its `libLLVM.so`.
2. Run `scripts/build-rust.sh`. It applies the patches in `patches/rust/` (substituting API level
   33 and the app tmp prefix), refreshes the vendored `openssl-src` checksum, writes
   `bootstrap.toml` (host = target = `aarch64-linux-android`, extended build with `cargo`,
   vendored OpenSSL, `optimize=true`, `lto="thin"`, `codegen-units=0`, no jemalloc), exports
   `PATH` with the NDK LLVM tools and the target LLVM config/libdir wrappers, and runs
   `./x.py install --stage 2`. The install prefix is `.work/prefix/rust`; the log is
   `.work/rust-build.log`.
3. `scripts/package-rust.sh` copies `rustc`, `cargo`, `librustc_driver-*.so` and the target
   standard library from the build/stage trees, includes Rust/Cargo/LLVM/NDK notices, strips
   debug symbols and writes `dist/rust-1.100.1-arm64.zip` (expects the build tree from
   `build-rust.sh`).
4. `scripts/build-rust-tools.sh` reuses the same source/build tree and target LLVM to run
   `./x.py build --stage 2 src/tools/rustfmt src/tools/clippy src/tools/rustdoc
   src/tools/rust-analyzer` with
   `OC_TARGET_LLVM_CONFIG=$WORK/prefix/llvm/bin/llvm-config-target` and
   `OC_TARGET_LLVM_LIBDIR=$WORK/prefix/llvm/lib`. `scripts/package-rust-tools.sh` then packages
   those binaries (`rustdoc-tool-binary` is packaged as `rustdoc`) with the Rust notices and writes
   `dist/rust-tools-1.100.1-arm64.zip`.

### Other packs

The remaining packs have packaging scripts but no source-build scripts in this repository; they
expect prepared source/build artifacts under `.work/` (the exact inputs are visible in each
script):

- `scripts/package-gcc-compat.sh` — metadata-only `gcc` pack (`dist/gcc-${GCC_COMPAT_VERSION}-arm64.zip`).
- `scripts/package-build-tools.sh` — expects `.work/build-cmake-android/bin/cmake`,
  `.work/src/ninja-1.13.2/ninja`, `.work/prefix/m4/bin/m4`, the CMake modules/templates and
  sources, Meson sources, a perl-cross install under `.work/prefix/build-tools/perl`, and staged
  autotools under `.work/prefix/build-tools/autotools`; uses `patchelf` for Perl's `libperl.so`
  SONAME and rewrites text files to `@PACK@` placeholders.
- `scripts/package-go-tools.sh` — expects a patched cross-built Go tree under `.work/src/go`
  (Go 1.27.5) and `gh`/`shfmt`/`dlv` binaries under `.work/go-tools-build/`.
- `scripts/package-debug-tools.sh` — expects LLDB artifacts in `.work/build-llvm` and GNU GDB
  18.1 in `.work/build-gdb2` (GDB patches in `patches/gdb/`).
- `scripts/package-media-tools.sh` — expects FFmpeg builds in `.work/build-ffmpeg`, media
  dependencies under `.work/prefix/media-deps`, tessdata and source trees under `.work/`.
- `scripts/package-doc-tools.sh` — expects qpdf at `.work/subagent-qpdf/out/qpdf`, poppler in
  `.work/build-media-deps/poppler/utils`, GHC-cross output under `.work/subagent-ghc/out`
  (`GHC_OUT` overrides; falls back to `PANDOC_BIN`), plus source licenses under `.work/src/`.
- `scripts/package-shell-tools.sh` — expects GHC-cross output under `.work/subagent-ghc/out`
  (`GHC_OUT`), or falls back to a static ShellCheck binary at `SHELLCHECK_BIN` (and patches
  blocked `set_robust_list`/`rseq` syscalls in that binary).

GHC-cross pandoc/shellcheck require a GHC 9.12.2 cross-toolchain (e.g. Termux's `ghc-cross-tools`),
cabal-install and NDK r30-beta2; that toolchain setup is kept outside the repository. To publish a
pack, upload the resulting zip to `packs-v1` and the `.tar.zst` (built by `scripts/package-tarzst.sh`)
to `packs-v2`, and update `version`, `size`, `sha256`, `url`, `format` and (if needed) `commands` in
both `manifest.json` and `manifest-v2.json`. New pack archives follow the `<id>-<version>-arm64`
naming pattern; pack metadata and source patches belong in this repo.

## Licensing and sources

- LLVM/Clang/LLD and LLDB: Apache-2.0 WITH LLVM-exception — see `notices/LLVM-LICENSE.txt`
  (and per-pack `notices/`). Upstream source: LLVM 23.1.8.
- Android NDK headers/stubs and runtime libraries: Apache-2.0 — see `notices/NDK-NOTICE.txt`.
  The compiler binaries are built with NDK r28c; the packaged sysroot headers/stubs come from
  NDK r30 stable (API 37) with API 33 stubs retained.
- Rust, Cargo and Rust tools: MIT OR Apache-2.0; Cargo third-party licenses and Rust notices are
  included in the `rust` / `rust-tools` packs (`RUST-LICENSE-APACHE`, `RUST-LICENSE-MIT`,
  `CARGO-LICENSE-THIRD-PARTY`, LLVM/NDK notices). Upstream source: Rust 1.100.1 plus the patches
  in `patches/rust/` (Android/Termux-derived fixes).
- Go 1.27.5: BSD-3-Clause; `gh`/`shfmt`/`dlv`: their respective MIT/BSD licenses (notices in the
  pack). Go patches are in `patches/go/`.
- GDB 18.1: GPL-3.0-or-later, with GMP 6.3.0 and MPFR 4.2.2 notices in `debug-tools`; patches in
  `patches/gdb/`.
- `build-tools`: CMake (BSD-3-Clause), Ninja (Apache-2.0), Meson (Apache-2.0), m4/Autoconf/
  Automake/Libtool (GPL family), Perl (Artistic/GPL); individual license files are in the pack's
  `notices/`.
- `media-tools`: FFmpeg (LGPL/GPL), Tesseract/Leptonica (Apache-2.0/BSD-2-Clause), ImageMagick
  (ImageMagick License), plus libpng/libjpeg-turbo/libtiff/freetype/lcms2/zlib/libwebp/DejaVu
  notices in the pack.
- `doc-tools`: qpdf (Apache-2.0), poppler (GPL-2.0-or-later), pandoc (GPL-2.0-or-later), plus
  bundled Termux runtime libraries and dependency notices in the pack.
- `shell-tools`: ShellCheck 0.12.0 (GPL-3.0-or-later); notice in the pack.
- `gcc` pack: metadata/scripts only, Apache-2.0 WITH LLVM-exception (it merely exposes the Clang
  pack's wrapper).

Source archives and build caches are not committed to this repository; the scripts and patches
here are the corresponding build recipes. See [ROADMAP.md](ROADMAP.md) for current limitations and
planned work.
