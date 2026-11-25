#!/usr/bin/env bash
# Rusel - Quickshell runner script

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" &>/dev/null && pwd)"

# Kill any existing instance of this shell if running
quickshell kill -p "$SCRIPT_DIR/shell.qml" 2>/dev/null || true

# Run quickshell pointing to this directory
if [ "$1" == "--daemon" ] || [ "$1" == "-d" ]; then
    quickshell -p "$SCRIPT_DIR/shell.qml" -d
else
    quickshell -p "$SCRIPT_DIR/shell.qml"
fi
