#!/bin/bash
# OpenCode Local compiler wrapper: target API 37, bionic/glibc compat, dynamic-only -static,
# and unified environment. Invoked through libtool_loader from the clang pack manifest.
set -u
PACK="@PACK@"
BIN="@BIN@"
ROOT="${OC_TOOLCHAINS_DIR:-$PACK/../..}"
FILES="$(cd "$ROOT/.." 2>/dev/null && pwd || true)"
if [ "$BIN" = "@BIN@" ] || [ -z "$BIN" ]; then
  BIN="$FILES/local-opencode/bin"
fi
LOCAL_BASE="$FILES/local-opencode"
export TMPDIR="${TMPDIR:-$LOCAL_BASE/tmp}"
export HOME="${HOME:-$LOCAL_BASE/home}"
export LANG="${LANG:-C.UTF-8}"
export LC_ALL="${LC_ALL:-C.UTF-8}"
mkdir -p "$TMPDIR" "$HOME" 2>/dev/null || true
case ":$PATH:" in *":$BIN:"*) ;; *) export PATH="$BIN:${PATH:-/system/bin}" ;; esac
case ":$PATH:" in *":/system/bin:"*) ;; *) export PATH="$PATH:/system/bin" ;; esac

MODE="${OC_CLANG_MODE:-clang}"
case "$MODE" in
  clang++|c++|g++|aarch64-linux-android-clang++|aarch64-linux-android33-clang++)
    REAL="$BIN/oc-clang++-real"
    ;;
  *)
    REAL="$BIN/oc-clang-real"
    ;;
esac

args=("$@")
out=()
compile_only=0
query=0
has_source=0
has_target=0
nostdlib=0
static_warned=0
lang=""
i=0
n=${#args[@]}
while [ "$i" -lt "$n" ]; do
  arg="${args[$i]}"
  case "$arg" in
    --version|-dumpmachine|-dumpversion|-print-*|-print-search-dirs|-print-resource-dir|-print-target-triple|-print-targets|-print-supported-cpus|-print-effective-triple|-print-multiarch)
      query=1
      out+=("$arg")
      ;;
    -c|-S|-E|-fsyntax-only|--analyze|--analyze=*|-M|-MM)
      compile_only=1
      out+=("$arg")
      ;;
    -M*|-MD|-MMD|-MP|-MF)
      out+=("$arg")
      ;;
    -nostdlib|-nodefaultlibs)
      nostdlib=1
      out+=("$arg")
      ;;
    -static|-static-pie|-Wl,-static|-static-libgcc|-static-libstdc++)
      if [ "$static_warned" = 0 ]; then
        echo "oc-clang: -static is not supported by Android bionic here; linking dynamically instead" >&2
        static_warned=1
      fi
      ;;
    -Wl,-Bstatic)
      if [ "$static_warned" = 0 ]; then
        echo "oc-clang: -static is not supported by Android bionic here; linking dynamically instead" >&2
        static_warned=1
      fi
      out+=("-Wl,-Bdynamic")
      ;;
    --target=*)
      has_target=1
      out+=("$arg")
      ;;
    -target)
      has_target=1
      out+=("$arg")
      if [ $((i + 1)) -lt "$n" ]; then
        i=$((i + 1))
        out+=("${args[$i]}")
      fi
      ;;
    -x)
      out+=("$arg")
      if [ $((i + 1)) -lt "$n" ]; then
        i=$((i + 1))
        lang="${args[$i]}"
        out+=("${args[$i]}")
      fi
      ;;
    *.c|*.cc|*.cpp|*.cxx|*.C|*.CPP|*.c++|*.m|*.mm)
      has_source=1
      out+=("$arg")
      ;;
    *)
      out+=("$arg")
      ;;
  esac
  i=$((i + 1))
done

# A forced -x language also needs the compat header.
case "$lang" in
  c|c++|objective-c|objective-c++|c-header|c++-header|objective-c-header|objective-c++-header) has_source=1 ;;
esac

common=( "-resource-dir=$PACK/lib/clang/23" "--sysroot=$PACK/sysroot" "-fintegrated-cc1" )
if [ "$has_target" = 0 ]; then
  common=( "--target=aarch64-linux-android37" "${common[@]}" )
fi
case "$MODE" in
  gcc) common=( "--driver-mode=gcc" "${common[@]}" ) ;;
  g++) common=( "--driver-mode=g++" "${common[@]}" ) ;;
esac
if [ "$nostdlib" = 0 ] && [ "$has_source" = 1 ]; then
  common=( "-include" "$PACK/compat/include/oc_compat.h" "${common[@]}" )
fi

if [ "$compile_only" = 0 ] && [ "$query" = 0 ] && [ "$nostdlib" = 0 ]; then
  exec "$REAL" "${common[@]}" "${out[@]}" -Wl,--whole-archive "$PACK/compat/lib/liboc_compat.a" -Wl,--no-whole-archive
else
  exec "$REAL" "${common[@]}" "${out[@]}"
fi
