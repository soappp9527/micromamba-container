#!/usr/bin/env bash
# Scan an R package's DESCRIPTION file (local or URL) for dependencies.
# Usage: scan_r_deps.sh <path-or-url-to-DESCRIPTION>
#
# Outputs a sorted list of dependency names with 'r-' prefix for conda-forge.
# Handles multiline fields (Imports/Depends) and strips version constraints.

set -euo pipefail

INPUT="${1:-}"

if [ -z "$INPUT" ]; then
    echo "Error: no DESCRIPTION file or URL specified" >&2
    echo "Usage: scan_r_deps.sh <path-or-url>" >&2
    exit 1
fi

# Fetch DESCRIPTION content
if [[ "$INPUT" == http* ]]; then
    CONTENT=$(curl -sfL "$INPUT" 2>/dev/null) || {
        echo "Error: failed to fetch DESCRIPTION from URL: $INPUT" >&2
        exit 1
    }
else
    if [ ! -f "$INPUT" ]; then
        echo "Error: file not found: $INPUT" >&2
        exit 1
    fi
    CONTENT=$(cat "$INPUT")
fi

# 1. Flatten multiline fields (lines starting with space/tab are continuations)
# 2. Extract Imports and Depends fields
# 3. Split by comma, strip version constraints, trim whitespace
# 4. Add 'r-' prefix and sort unique

echo "$CONTENT" | \
    awk '/^[^ \t]/{if(s)print s; s=$0; next} {s=s" "$0} END{print s}' | \
    grep -E "^(Imports|Depends):" | \
    sed 's/^[^:]*: //' | \
    tr ',' '\n' | \
    sed 's/(.*)//g; s/^[ \t]*//; s/[ \t]*$//' | \
    grep -v '^$' | \
    sort -u | \
    sed 's/^/r-/'
