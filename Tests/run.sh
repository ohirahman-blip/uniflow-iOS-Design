#!/bin/zsh
set -eu
ROOT="${0:A:h:h}"
CACHE_DIR="$(mktemp -d "${TMPDIR:-/tmp/}uniflow-tests.XXXXXX")"
trap 'rm -rf "$CACHE_DIR"' EXIT
xcrun swiftc -swift-version 5 -module-cache-path "$CACHE_DIR/modules" "$ROOT"/UniFlow/Core/*.swift "$ROOT/Tests/main.swift" -o "$CACHE_DIR/tests"
cp "$ROOT/UniFlow/Resources/UniRules.js" "$CACHE_DIR/"
"$CACHE_DIR/tests"
