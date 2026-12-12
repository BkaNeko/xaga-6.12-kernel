# Shared toolchain for the GKI rebuild and its vendor modules.
# Source this file; do not fall back to an unrelated host clang.
CLANG=${CLANG:-/usr/lib/llvm-22}
if [ ! -x "$CLANG/bin/clang" ] || [ ! -x "$CLANG/bin/ld.lld" ]; then
  echo "Missing Clang/LLD 22.1.8 in $CLANG" >&2
  exit 1
fi
case "$("$CLANG/bin/clang" --version | head -1)" in
  *"clang version 22.1.8"*) ;;
  *) echo "This rebuild requires Clang 22.1.8: $CLANG" >&2; exit 1 ;;
esac
case "$("$CLANG/bin/ld.lld" --version)" in
  *"LLD 22.1.8"*) ;;
  *) echo "This rebuild requires LLD 22.1.8: $CLANG" >&2; exit 1 ;;
esac
export CLANG
export PATH="$CLANG/bin:$PATH"
export LLVM="$CLANG/bin/" LLVM_IAS=1
XAGA_RUST_VERSION=1.82.0
if [ "${XAGA_KERNEL_SERIES:-6.12}" = 6.18 ]; then
  XAGA_RUST_VERSION=1.91.1
fi
export RUSTC=${RUSTC:-${RUSTUP_HOME:-$HOME/.rustup}/toolchains/$XAGA_RUST_VERSION-x86_64-unknown-linux-gnu/bin/rustc}
if [ ! -x "$RUSTC" ] || [[ "$("$RUSTC" --version)" != "rustc $XAGA_RUST_VERSION "* ]]; then
  echo "ACK requires Rust $XAGA_RUST_VERSION; set RUSTC to that compiler" >&2
  exit 1
fi
export PATH="$CLANG/bin:$(dirname "$RUSTC"):$PATH"
export LIBCLANG_PATH=${LIBCLANG_PATH:-/usr/lib/x86_64-linux-gnu/libclang-19.so.1}

# Pin bindgen per ACK series because its generated Rust types affect KMI CRCs.
XAGA_WS=$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)
if [ "${XAGA_KERNEL_SERIES:-6.12}" = 6.18 ]; then
  BINDGEN_VERSION=0.72.1
  BINDGEN_DEFAULT=$XAGA_WS/out/host-tools-6.18/bin/bindgen
else
  BINDGEN_VERSION=0.69.5
  BINDGEN_DEFAULT=$XAGA_WS/out/host-tools/bin/bindgen
fi
export BINDGEN=${BINDGEN:-$BINDGEN_DEFAULT}
if [ ! -x "$BINDGEN" ] || [ "$("$BINDGEN" --version)" != "bindgen $BINDGEN_VERSION" ]; then
  echo "ACK requires bindgen $BINDGEN_VERSION; set BINDGEN to the pinned executable" >&2
  exit 1
fi

# Honor ACK kABI rules when deriving module symbol versions.
export KBUILD_GENDWARFKSYMS_STABLE=1

# Parsing uses ACK-era libclang; Clang 22 adds warning flags it cannot name.
# This affects bindgen diagnostics only, never kernel C compilation.
case " ${BINDGEN_EXTRA_CLANG_ARGS:-} " in
  *" -Wno-error=unknown-warning-option "*) ;;
  *) export BINDGEN_EXTRA_CLANG_ARGS="${BINDGEN_EXTRA_CLANG_ARGS:-} -Wno-error=unknown-warning-option" ;;
esac

export PATH="$CLANG/bin:$(dirname "$BINDGEN"):$(dirname "$RUSTC"):$PATH"

if [ ! -f "$LIBCLANG_PATH" ]; then
  echo "Set LIBCLANG_PATH to the libclang 19 shared-library file" >&2
  exit 1
fi
XAGA_TOOLCHAIN_ID=$(printf '%s\n' "$CLANG" "$("$CLANG/bin/clang" --version | head -1)" \
  "$("$RUSTC" --version)" "$(sha256sum "$BINDGEN" "$LIBCLANG_PATH")" \
  "$BINDGEN_EXTRA_CLANG_ARGS" "$KBUILD_GENDWARFKSYMS_STABLE" | sha256sum | cut -d' ' -f1)
