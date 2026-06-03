#!/usr/bin/env bash
# Scan a pip package's source for top-level import statements to find
# undeclared or missing dependencies.
# Usage: scan_pip_imports.sh <package-name>
#
# Outputs a sorted, deduplicated list of top-level module names.
# False positives possible (TYPE_CHECKING blocks, optional features) — use judgment.

set -euo pipefail

PACKAGE="$1"
SCAN_DIR="/tmp/pkg-scan-$$"

cleanup() { rm -rf "$SCAN_DIR"; }
trap cleanup EXIT

mkdir -p "$SCAN_DIR"
cd "$SCAN_DIR"

# Download source distribution (try sdist first, fall back to wheel)
pip download "$PACKAGE" --no-deps --no-binary :all: -d "$SCAN_DIR" 2>/dev/null \
    || pip download "$PACKAGE" --no-deps -d "$SCAN_DIR" 2>/dev/null \
    || { echo "Error: failed to download $PACKAGE" >&2; exit 1; }

# Extract
for f in "$SCAN_DIR"/*; do
    case "$f" in
        *.tar.gz) tar xzf "$f" -C "$SCAN_DIR" ;;
        *.whl)    unzip -q "$f" -d "$SCAN_DIR" ;;
    esac
done

# Find extracted directory (skip the archive files themselves)
EXTRACTED=$(find "$SCAN_DIR" -maxdepth 1 -type d ! -name "$(basename "$SCAN_DIR")" | head -1)
if [ -z "$EXTRACTED" ]; then
    echo "Error: no extracted directory found" >&2
    exit 1
fi

# Scan for top-level imports, strip package's own submodules
grep -rh "^import \|^from .* import" "$EXTRACTED"/ --include="*.py" \
    | sed 's/^from \([^ ]*\) .*/\1/' \
    | sed 's/^import \([^ ]*\).*/\1/' \
    | sort -u \
    | grep -v "^${PACKAGE}" \
    | grep -v "^_" \
    | grep -v "^$"
