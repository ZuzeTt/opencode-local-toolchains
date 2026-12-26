# OpenCode Local toolchains

Self-built, optional compiler toolchains for [OpenCode Local](https://github.com/ZuzeTt/opencode-local)
(Android arm64). The APK ships only a tiny in-process loader (`libtool_loader.so`); packs from this
repository are downloaded on demand by **Settings → Phone tools → Compiler toolchains** and loaded
from app-private storage without `execve` (Android W^X).

## Packs

- **Clang/LLVM 23.1.8 + LLD** (`clang` 23.1.8-6) — self-built C/C++ compiler + linker for
  Android arm64 (LLVM/Clang/LLD built with **ThinLTO**), loaded in-process; downloads as a zip,
  verifies SHA-256, installs into private app storage.
  Provides `clang`, `clang++`, `cc`, `c++`, `gcc`, `g++`, `ld`, `ld.lld`, `aarch64-linux-android-ld`, LLVM binutils, plus
  `aarch64-linux-android33-clang(++)`, `aarch64-linux-android-clang(++)`, `ar`/`ranlib` and
  triple-prefixed aliases for build systems such as `cc-rs`.
  Since `23.1.8-3` the compiler commands go through `bin/oc-clang-wrapper.sh`:
  - default target `aarch64-linux-android37` using the NDK r30 stable (`30.0.16248370`)
    API 37 headers/stubs sysroot (old API 33 libs kept for explicit `--target=...android33`);
  - auto force-includes and links `compat/lib/liboc_compat.a` + `compat/include/oc_compat.h`
    (pthread cancellation stubs returning `ENOSYS`, `program_invocation_name` /
    `program_invocation_short_name`, `gnu_get_libc_version("2.39")`, `sync_file_range` fallback);
    `oc_compat.h` includes no system headers so source `#define _GNU_SOURCE` still enables
    `cpu_set_t`, `sched_setaffinity`, `sync_file_range`, etc.;
  - glibc-only `-lrt`, `-lpthread`, `-lutil`, `-lcrypt`, `-lnsl`, `-lsocket`, `-lresolv` resolve
    via `INPUT(-lc)` linker scripts in the sysroot (no nonexistent DT_NEEDED);
  - `-static` / `-static-pie` / `-Wl,-Bstatic` are translated to dynamic linking with a warning
    (bionic static libc is not shipped);
  - since `23.1.8-6` `ld` and `aarch64-linux-android-ld` resolve through LLD's GNU driver, so
    `clang -print-prog-name=ld` returns a usable absolute path in `local-opencode/bin/ld` (curl /
    OpenSSL configure detect the linker without `LD=.../ld.lld`);
  - unified `TMPDIR`/`HOME`/`PATH`/`LANG=C.UTF-8`/`LC_ALL=C.UTF-8`; `/tmp`, `/bin`, `/usr/bin`
    paths are mapped by `libtool_loader.so` to the app temp/bin dirs, `/system/bin`, and
    `local-opencode/bin`; `clang /tmp/x.c` works.
- **GCC-compatible C/C++ driver** (`gcc` 1.1) — tiny metadata pack providing `gcc`, `g++`,
  `gcc-ar`, `gcc-ranlib` through the Clang wrapper in GCC driver mode; requires and
  auto-installs `clang`. This is GCC-compatible driver behavior, not GNU GCC: GNU GCC spawns
  `cc1`/`as`/`ld` via `execve`, which Android W^X blocks for app-private binaries. Packaged by
  `scripts/package-gcc-compat.sh` as `dist/gcc-1.1-arm64.zip`.
- **Rust 1.100.1** (`rust`) — self-built `rustc`, `cargo` and the standard library for Android
  arm64 (host = target `aarch64-linux-android`, **ThinLTO** for Rust) from the Rust 1.100.1 source
  tarball with Termux Android patches, linked against the self-built LLVM 23. **Requires the
  Clang/LLVM pack** (its `libLLVM.so` and `libc++_shared.so` are preloaded). The app installs
  missing dependencies automatically when installing a pack (e.g. Clang for Rust). Cargo build
  scripts run through the loader's `oc-runner`, and `rustc`'s `dlopen` of procedural-macro crates
  is redirected through memfds.

## Manifest

`manifest.json` on `main` lists packs: `id`, `title`, `description`, `version`, `size`, `sha256`,
`url`, `license`, optional `requires` (pack ids installed automatically as dependencies), and `commands`
(`name`, `binary`, `type`, `preloads`, `args`, `env`). Paths in a pack use `@PACK@` for the
installed pack directory, `@BIN@` for `files/local-opencode/bin` and `@ROOT@` for the toolchains
root. Relative preload paths are resolved against the pack directory. The app writes `<tool>.conf`
files consumed by `libtool_loader.so` and symlinks wrapper names in `local-opencode/bin` to the
APK loader.

## Build from source

- `scripts/build-llvm.sh` + `scripts/package-clang.sh` — LLVM/Clang/LLD 23.1.8 built with Android
  NDK r28c for `arm64-v8a`/API 33 and ThinLTO, packaged as `dist/clang-23.1.8-arm64.zip`.
- `scripts/build-rust.sh` + `scripts/package-rust.sh` — Rust 1.100.1 built with ThinLTO and the
  self-built ThinLTO LLVM 23 (host/target `aarch64-linux-android`, stage0 host Rust) and packaged
  as `dist/rust-1.100.1-arm64.zip`. Patches live in `patches/rust/`. Build caches live in `.work/`
  (gitignored).

## Licensing

- Clang/LLVM: Apache-2.0 WITH LLVM-exception (`notices/LLVM-LICENSE.txt`).
- Android NDK sysroot headers/libs: Apache-2.0 (`notices/NDK-NOTICE.txt`).
- Rust: MIT OR Apache-2.0; Cargo third-party licenses are included in the Rust pack notices.
- Corresponding sources are the upstream LLVM 23.1.8, Android NDK r28c and Rust 1.100.1 releases.
