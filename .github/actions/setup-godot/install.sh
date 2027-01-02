#!/usr/bin/env bash
# Downloads Godot $VERSION to ~/godot, and the files named in $TEMPLATES to where Godot looks
# for export templates, on Linux or on a Mac. Stops if a download is not the file it should be.
set -euo pipefail

releases="https://github.com/godotengine/godot/releases/download/$VERSION-stable"
downloads="$(mktemp -d)"
trap 'rm -rf "$downloads"' EXIT

fetch() { # <file name> <sha256>
	curl --fail --silent --show-error --location --retry 3 --output "$downloads/$1" "$releases/$1"
	echo "$2  $downloads/$1" | shasum --algorithm 256 --check
}

if [[ "$(uname)" == Darwin ]]; then
	editor="Godot_v$VERSION-stable_macos.universal"
	program="Godot.app/Contents/MacOS/Godot"
	data="$HOME/Library/Application Support/Godot"
else
	editor="Godot_v$VERSION-stable_linux.x86_64"
	program="$editor"
	data="$HOME/.local/share/godot"
fi
fetch "$editor.zip" "$SHA256"
mkdir -p "$HOME/godot"
unzip -q -o "$downloads/$editor.zip" -d "$HOME/godot"
ln -sf "$program" "$HOME/godot/godot"

if [[ -n "$TEMPLATES" ]]; then
	archive="Godot_v$VERSION-stable_export_templates.tpz"
	fetch "$archive" "$TEMPLATES_SHA256"
	target="$data/export_templates/$VERSION.stable"
	mkdir -p "$target"
	for file in version.txt $TEMPLATES; do
		unzip -q -o -j "$downloads/$archive" "templates/$file" -d "$target"
	done
fi
