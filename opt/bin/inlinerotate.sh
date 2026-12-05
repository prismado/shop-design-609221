#!/bin/bash
set -euo pipefail

file=${1:?Usage: inlinerotate.sh <file> <num_lines>}
lines=${2:?}

[[ "$lines" =~ ^[1-9][0-9]*$ ]] || { echo "num_lines must be positive numeric" >&2; exit 1; }
[[ -f "$file" ]] || { echo "file not found: $file" >&2; exit 1; }

tmp=$(mktemp)
trap 'rm -f "$tmp"' EXIT

tail -n "$lines" "$file" > "$tmp"
cat "$tmp" > "$file"
