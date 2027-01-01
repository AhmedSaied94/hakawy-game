#!/usr/bin/env bash
# Reads all pictures, sounds and scripts of a fresh copy of the project:  tools/import.sh
# Godot itself reports success even when a script is broken, so this looks at what it says.
set -euo pipefail
cd "$(dirname "$0")/.."

log="$(mktemp)"
trap 'rm -f "$log"' EXIT
timeout 300 godot --headless --path . --import 2>&1 | tee "$log"
if grep --quiet ERROR "$log"; then
	echo "Something in the project is broken, see above." >&2
	exit 1
fi
