#!/usr/bin/env bash
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
solc_bin="${SOLC_BIN:-solc}"

if ! command -v "$solc_bin" >/dev/null 2>&1; then
  printf 'solc not found: %s\n' "$solc_bin" >&2
  exit 127
fi

mkdir -p "$root/build"
"$solc_bin" --version
"$solc_bin" --bin --abi --optimize --output-dir "$root/build" "$root/PositionSplitMerge.sol"
printf 'compiled PositionSplitMerge.sol\n'
