#!/usr/bin/env bash
# Writes the game as a project for Xcode, which works on any computer:
#   tools/make_xcode_project.sh <new folder>
set -euo pipefail
cd "$(dirname "$0")/.."

mkdir -p "$1"
godot --headless --path . --export-release "iOS" "$1/hakawy.xcodeproj"
# The first picture must cover the screen. Left to itself, Godot puts it in the middle as it is.
grep --recursive --include="Launch Screen.storyboard" --quiet 'contentMode="scaleAspectFill"' "$1"
