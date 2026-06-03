#!/usr/bin/env bash
# Detect CUDA requirements from pixi.toml.
# Usage: source detect_cuda_requirements.sh [pixi.toml path]
# Outputs: $CUDA_VERSION (empty if no CUDA requirement)
#
# After detecting CUDA version, query the image registry for available tags:
# https://github.com/prefix-dev/pixi-docker/pkgs/container/pixi
# Select a tag matching: {os}-cuda-{cuda-version} or {version}-{os}-cuda-{cuda-version}

MANIFEST_PATH="${1:-pixi.toml}"

if [ ! -f "$MANIFEST_PATH" ]; then
    CUDA_VERSION=""
    echo "No manifest found, using default image"
    return 0
fi

# Check for system-requirements.cuda in pixi.toml
CUDA_LINE=$(grep -E "^\s*cuda\s*=" "$MANIFEST_PATH" 2>/dev/null | head -1)

if [ -n "$CUDA_LINE" ]; then
    # Extract CUDA version (e.g., "cuda = "12" -> CUDA_VERSION=12)
    CUDA_VERSION=$(echo "$CUDA_LINE" | sed 's/.*cuda\s*=\s*"\([^"]*\)".*/\1/' | sed 's/.*cuda\s*=\s*\([^,]*\).*/\1/')
    echo "CUDA requirement detected: $CUDA_VERSION"
    echo "Check https://github.com/prefix-dev/pixi-docker/pkgs/container/pixi for matching image tags"
else
    CUDA_VERSION=""
    echo "No CUDA requirement, using default image: ghcr.io/prefix-dev/pixi:latest"
fi