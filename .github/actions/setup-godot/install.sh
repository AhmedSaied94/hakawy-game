#!/usr/bin/env bash
# Downloads Godot $VERSION to ~/godot, and the files named in $TEMPLATES to where Godot looks
# for export templates. Stops if a download is not the file it should be.
set -euo pipefail

releases="https://github.com/godotengine/godot/releases/download/$VERSION-stable"
downloads="$(mktemp --directory)"
trap 'rm -rf "$downloads"' EXIT

fetch() { # <file name> <sha256>
	curl --fail --silent --show-error --location --retry 3 --output "$downloads/$1" "$releases/$1"
	echo "$2  $downloads/$1" | sha256sum --check
}

editor="Godot_v$VERSION-stable_linux.x86_64"
fetch "$editor.zip" "$SHA256"
mkdir -p "$HOME/godot"
unzip -q -o "$downloads/$editor.zip" -d "$HOME/godot"
mv "$HOME/godot/$editor" "$HOME/godot/godot"

if [[ -n "$TEMPLATES" ]]; then
	archive="Godot_v$VERSION-stable_export_templates.tpz"
	fetch "$archive" "$TEMPLATES_SHA256"
	target="$HOME/.local/share/godot/export_templates/$VERSION.stable"
	mkdir -p "$target"
	for file in version.txt $TEMPLATES; do
		unzip -q -o -j "$downloads/$archive" "templates/$file" -d "$target"
	done
fi
