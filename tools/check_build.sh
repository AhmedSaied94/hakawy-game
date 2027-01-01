#!/usr/bin/env bash
# Starts a built game as a new player would, and waits until it downloaded two packs:
#   tools/check_build.sh <game> [more words for the game]
#
# They are only worth downloading if Cairo, which is inside the game, could be read. So their
# arrival shows that the build is whole, that it starts, and that it finds its packs online.
# The second one is only fetched after the game looked into the first and kept it.
set -euo pipefail

readonly LIMIT=120
data="$(mktemp --directory)"
# Where Linux and where Windows keep the data of a game.
appdata="$data"
if command -v cygpath >/dev/null; then
	appdata="$(cygpath --windows "$data")"
fi
XDG_DATA_HOME="$data" APPDATA="$appdata" "$@" --headless >"$data/log" 2>&1 &
game=$!
# Windows keeps the files of a game locked for a moment after it ends.
trap 'kill $game 2>/dev/null || true; rm -rf "$data" 2>/dev/null || true' EXIT

for ((second = 0; second < LIMIT; second++)); do
	sleep 1
	if ! kill -0 $game 2>/dev/null; then
		echo "The game ended by itself." >&2
		break
	fi
	if grep --quiet --extended-regexp 'ERROR|turned away' "$data/log"; then
		echo "The game reported an error, or could not use a pack." >&2
		break
	fi
	if (($(find "$data" -name '*.zip' | wc -l) >= 2)); then
		echo "The game runs, and its first two packs arrived after $((second + 1)) seconds."
		exit 0
	fi
done
echo "The build is not fine. What the game said:" >&2
cat "$data/log" >&2
exit 1
