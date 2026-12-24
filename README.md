# OpenCode Local toolchains

Self-built, optional compiler toolchains for [OpenCode Local](https://github.com/ZuzeTt/opencode-local)
(Android arm64). The APK ships only a tiny in-process loader (`libtool_loader.so`); packs from this
repository are downloaded on demand by **Settings → Phone tools → Compiler toolchains** and loaded
from app-private storage without `execve` (Android W^X).

## Packs

- **Clang/LLVM 23.1.8** (`clang`) — self-built C/C++ compiler + LLD linker for Android arm64,
  loaded in-process; downloads as a zip, verifies SHA-256, installs into private app storage.
- **Rust** (planned/next) — self-built Rust compiler/cargo for Android arm64 from source.

## Manifest

`manifest.json` on `main` lists packs: `id`, `title`, `description`, `version`, `size`, `sha256`,
`url`, `license`, and `commands` (`name`, `binary`, `type`, `preloads`, `args`, `env`). Paths in a
pack use `@PACK@` for the installed pack directory. The app writes `<tool>.conf` files consumed by
`libtool_loader.so` and symlinks wrapper names in `local-opencode/bin` to the APK loader.

## Build from source

See `scripts/package-clang.sh` (LLVM/Clang/LLD 23.1.8 built with Android NDK r28c for
`arm64-v8a`/API 33, Zstd-independent pack). Build caches live in `.work/` (gitignored).

## Licensing

Clang/LLVM: Apache-2.0 WITH LLVM-exception (`notices/LLVM-LICENSE.txt`); Android NDK sysroot
headers/libs: Apache-2.0 (`notices/NDK-NOTICE.txt`). Corresponding sources are the upstream LLVM
23.1.8 and Android NDK r28c releases.
