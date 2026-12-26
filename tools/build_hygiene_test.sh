#!/usr/bin/env bash
# Build-artifact hygiene guard.
#
# The regression this exists to prevent: c3f48c5 untracked 145 generated
# outputs and hardened .gitignore; 15a2279 reverted the ignore rules; f7400b5
# committed the 145 outputs again. A .gitignore does not protect files Git
# already tracks, so this checks both the index and the rules themselves.
set -euo pipefail

cd "$(dirname "$0")/.."

fail=0

if git ls-files -- build/ | grep -q .; then
    echo "FAIL: generated build files are tracked:"
    git ls-files -- build/ | sed 's/^/  /'
    fail=1
fi

tracked_artifacts="$(git ls-files | grep -E '(^|/)[^/]+\.(o|d|elf|so|img|iso|bin|lock|log|rbc)$' || true)"
if [ -n "$tracked_artifacts" ]; then
    echo "FAIL: generated artifacts are tracked:"
    printf '%s\n' "$tracked_artifacts" | sed 's/^/  /'
    fail=1
fi

for file in \
    build/probe.o \
    build/probe.d \
    build/probe.elf \
    build/probe.so \
    build/probe.img \
    build/probe.iso \
    build/probe.bin
do
    if ! git check-ignore -q --no-index "$file"; then
        echo "FAIL: $file is not ignored"
        fail=1
    fi
done

if [ "$fail" -ne 0 ]; then
    exit 1
fi

echo "PASS: generated artifact hygiene"
