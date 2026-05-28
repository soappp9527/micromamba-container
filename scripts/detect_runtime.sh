#!/usr/bin/env bash
# Detect available container runtime (docker or podman) and set build flags.
# Usage: source detect_runtime.sh
# Outputs: $RUNTIME, $BUILD_FLAGS

if command -v docker &>/dev/null && docker info &>/dev/null; then
    RUNTIME="docker"
    BUILD_FLAGS=""
elif command -v podman &>/dev/null && podman info &>/dev/null; then
    RUNTIME="podman"
    BUILD_FLAGS="--format docker"
else
    echo "Error: docker or podman required" >&2
    exit 1
fi
