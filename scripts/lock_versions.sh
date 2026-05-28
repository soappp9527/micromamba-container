#!/usr/bin/env bash
# Export resolved package versions from a built container and update environment.yml.
# Usage: lock_versions.sh <runtime> <image_tag> <packages...>
# Example: lock_versions.sh docker myapp:20260401-local python numpy pandas r-ggplot2
#
# Only extracts the packages you specify (plus python/r-base if present),
# NOT all 300+ transitive dependencies.

set -euo pipefail

RUNTIME="$1"
IMAGE_TAG="$2"
shift 2

PACKAGES=("$@")

if [ ${#PACKAGES[@]} -eq 0 ]; then
    echo "Error: no packages specified" >&2
    echo "Usage: lock_versions.sh <runtime> <image_tag> <packages...>" >&2
    exit 1
fi

# Build grep pattern from requested packages + essential bases
PATTERN=""
for pkg in "${PACKAGES[@]}"; do
    if [ -n "$PATTERN" ]; then
        PATTERN="${PATTERN}|"
    fi
    # Escape dots, hyphens, and plus signs for grep regex
    escaped=$(echo "$pkg" | sed 's/\./\\./g; s/-/\\-/g; s/+/\\+/g')
    PATTERN="${PATTERN}${escaped}="
done
# Always include python and r-base if present
PATTERN="python=|r-base=${PATTERN}"

# Export full environment from container
TMPFILE=$(mktemp /tmp/full-export.XXXXXX.yml)
trap 'rm -f "$TMPFILE"' EXIT

$RUNTIME run --rm "${IMAGE_TAG}" micromamba env export -n base --no-builds > "$TMPFILE"

# Extract only requested packages with pinned versions
grep -E "^\s+- (${PATTERN})" "$TMPFILE" || {
    echo "Warning: no matching packages found in export" >&2
    exit 0
}
