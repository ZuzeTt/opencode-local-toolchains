# Roadmap

Status of the OpenCode Local toolchain packs and open work. Current pack versions, commands and
licenses are authoritative in `manifest.json` (see `README.md` for the full table).

## Current status

All eleven packs listed in `manifest.json` are published on the `packs-v1` GitHub release (both as
legacy `.zip` and as `.tar.zst` listed in `manifest-v2.json`) and verified on an Android arm64
device through the app loader:

- **Compiler core:** `clang` 23.1.8-6 (LLVM/Clang/LLD + bionic/glibc compat, NDK API 37 sysroot,
  `ld` aliases) and the `gcc` 1.1 Clang-driver compatibility pack.
- **Rust:** `rust` 1.100.1-3 and `rust-tools` 1.100.1-3 (rustfmt, clippy, rustdoc,
  rust-analyzer).
- **Build tools:** `build-tools` 1.4 (CMake 4.5.2, Ninja 1.13.2, Meson 1.13.0, m4, Perl,
  Autoconf/Automake/Libtool, CMake Templates included).
- **Go:** `go-tools` 1.3 (Go 1.27.5 with Android DNS/executable patches, gh 2.108.0, shfmt 3.15.0,
  delve 1.28.0).
- **JavaScript:** `nodejs` 1.0 (Node.js 24.24.0 LTS, npm 12.2.3, npx, corepack with bundled ICU,
  OpenSSL, SQLite, c-ares, zlib runtime libraries; requires clang for `oc-run`).
- **Debugging:** `debug-tools` 1.2 (LLDB/lldb-server 23.1.8, GNU GDB 18.1).
- **Media/document/shell:** `media-tools` 1.1 (FFmpeg 9.1, Tesseract 5.5.6 + eng/rus/osd,
  ImageMagick 7.1.2-38), `doc-tools` 1.2 (qpdf 12.4.4, poppler-utils 26.12.0, pandoc 3.15
  GHC-cross), `shell-tools` 1.2 (ShellCheck 0.12.0 GHC-cross).

App-side support includes on-demand downloads with SHA-256 verification, automatic dependency
installation (`requires`), single-flight background install jobs, cascading removal of dependents,
in-process loading via `libtool_loader.so` (ELF/static ET_EXEC/Go PIE/scripts), and the
`toolchains_list` / `toolchains_install` / `toolchains_remove` MCP tools.

## Known limitations

- Android W^X blocks direct `execve` of binaries and scripts in app-private storage. Built programs
  must be run through `oc-run`/`oc-runner`; generated `./configure` scripts need `bash ./configure`;
  debuggers (Delve, LLDB, GDB) may be unable to launch targets from workspace/app storage and
  attaching depends on SELinux.
- Static linking is not supported by bionic: the Clang wrapper translates `-static` to dynamic
  linking with a warning.
- The `gcc` pack is a Clang GCC-driver compatibility layer, not GNU GCC, because GNU GCC spawns
  `cc1`/`as`/`ld` via `execve`.
- Rust `rust-analyzer` is packaged with `rust-analyzer-proc-macro-srv`, but automatic discovery of
  the proc-macro server by the in-process loader is not fully verified and may require explicit
  configuration.
- Only LLVM/Clang, Rust and Rust tools have source-build scripts in this repository
  (`scripts/build-*.sh`). Other packs have packaging scripts that rely on build trees prepared
  manually under `.work/`; GHC-cross pandoc/shellcheck additionally depend on an external
  GHC 9.12.2 cross-toolchain setup.
- Some pack packaging scripts still default their version variables to earlier values; published
  versions are selected through environment overrides when building (`README.md`).

## Ideas / next steps

- Add reproducible build scripts for the remaining packs (CMake/Ninja/Meson/Perl/autotools, Go,
  GDB, media/doc/shell tools) and document the GHC-cross setup, so the whole catalog can be rebuilt
  from a clean checkout plus source tarballs.
- Unify packaging-script default versions with `manifest.json` and add a manifest/asset consistency
  check (`size`, `sha256`, archive contents).
- Add an automated on-device smoke-test matrix for every pack (commands, compilers, build-system
  samples, preload dependencies) and run it per release.
- Continue improving in-process Rust tooling support (proc-macro server discovery for
  rust-analyzer) and debugger ergonomics under W^X.
