#!/usr/bin/env bash
set -euo pipefail
project_dir="$(cd "$(dirname "$0")/.." && pwd)"
cd "$project_dir"
mkdir -p build/valtz-check
cp tests/check-valtz.swift build/valtz-check/main.swift
swiftc Sources/ComfyQueueBar/ValtzModels.swift build/valtz-check/main.swift -o build/valtz-check/check
build/valtz-check/check
