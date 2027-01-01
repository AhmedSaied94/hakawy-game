#!/usr/bin/env bash
# Runs every test file at the same time, each in a game of its own with an empty data folder:
#   tests/run_all.sh
set -euo pipefail
cd "$(dirname "$0")/.."

data="$(mktemp --directory)"
trap 'rm -rf "$data"' EXIT
export data

run() {
	mkdir -p "$data/$1"
	local status=0
	XDG_DATA_HOME="$data/$1" timeout 180 godot --headless --path . --script tests/run.gd -- "$1" >"$data/$1.log" 2>&1 || status=$?
	# A file that cannot be read has no tests, and so no failures either.
	if [[ $status == 0 ]] && grep --quiet --extended-regexp '^[1-9][0-9]* tests, 0 failures$' "$data/$1.log"; then
		echo "ok    $1  $(grep "tests," "$data/$1.log")"
	else
		echo "FAIL  $1 (ended with $status)"
		cat "$data/$1.log"
		return 1
	fi
}
export -f run

find tests -name 'test_*.gd' ! -name test_case.gd -printf '%f\n' | sed 's/\.gd$//' | sort |
	xargs --max-procs="$(nproc)" --replace bash -c 'run {}'
