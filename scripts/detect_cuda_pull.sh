#!/usr/bin/env bash
# Check if installing packages via conda would pull heavy DL/CUDA dependencies.
# Usage: detect_cuda_pull.sh <package1> [package2] ...
# Exit 0: All safe to install via conda
# Exit 1: One or more will pull heavy DL/CUDA -> use pip instead

set -euo pipefail

if [ $# -eq 0 ]; then
    echo "Error: no packages specified" >&2
    echo "Usage: detect_cuda_pull.sh <package1> [package2] ..." >&2
    exit 1
fi

PACKAGES=("$@")

SCRIPT_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
source "$SCRIPT_DIR/detect_runtime.sh"

# Detect base image from Dockerfile for platform consistency
if [ -f Dockerfile ]; then
    BASE_IMAGE=$(grep "^FROM " Dockerfile | head -1 | awk '{print $2}')
    echo "Using base image from Dockerfile: $BASE_IMAGE"
else
    echo "No Dockerfile found, using default CPU image."
    BASE_IMAGE="172.16.50.43/seq_toolbox/micromamba:debian12-slim"
fi

echo "Checking dependencies for ${#PACKAGES[@]} package(s): ${PACKAGES[*]}..."

# Run dry-run in a temporary container with a 5-minute timeout to prevent hanging
OUTPUT=$($RUNTIME run --rm "$BASE_IMAGE" \
    timeout 300 micromamba install "${PACKAGES[@]}" --dry-run -n base 2>&1 || true)

# Heavy patterns that indicate DL/CUDA bloat
HEAVY_PATTERNS="pytorch|tensorflow|jax|cuda-toolkit|cudatoolkit|libtorch|libcublas|libcudnn|nccl"

if echo "$OUTPUT" | grep -qiE "$HEAVY_PATTERNS"; then
    echo "⚠️ WARNING: Installing these packages via conda will pull heavy DL/CUDA dependencies."
    echo "   This adds 4-6GB to your image. Use pip instead."
    echo "   Matched packages:"
    echo "$OUTPUT" | grep -iE "$HEAVY_PATTERNS" | head -10
    exit 1
else
    echo "✅ All packages are safe to install via conda."
    exit 0
fi
