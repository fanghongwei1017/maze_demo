#!/usr/bin/env sh
set -e

DIR="$(cd "$(dirname "$0")" && pwd)"

if command -v godot >/dev/null 2>&1; then
    exec godot --path "$DIR"
fi

echo "Godot 4.6+ was not found in PATH."
echo "Open project.godot with Godot 4.6+ instead."
exit 1
