#!/usr/bin/env python3
"""Gives every spoken line of a pack its recording from Hakawy-me, wherever the same person says
exactly the same words there:

    python3 tools/sounds/take_lines.py <folder of the Hakawy-me repository> <pack folder> ...
    python3 tools/sounds/take_lines.py --missing <folder of that repository> <pack folder> ...

What is said over a game of domino or cards is written in game/tables/table_talk.gd, and its
recordings belong to the pack of Cairo.

The words name the recording: "sound/lines/<who>-<start of their MD5>.mp3", see Content.line. So a
sentence that is changed needs its recording to be taken again, and one that is said twice is there
once. Recordings that nobody says anymore are removed, so nothing else can be kept in that folder.
Delete one to have it made again. With --missing nothing is made: it lists what is said without a
recording.
"""

from __future__ import annotations

import hashlib
import json
import re
import sys
import tempfile
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
from typing import Any, Iterator

from take_sounds import TRIM, VOICE, WORKERS, Job, make, unpack

NAME_LENGTH = 12
# Who was recorded as somebody else there when new lines were added.
ALSO = {"waiter": ["zik2"], "boss": ["bos2"]}
CAIRO = "cairo"
DIGITS = "0123456789abcdefghijklmnopqrstuvwxyz"
# One [who, words] as it is written in the scripts there.
SCRIPT_LINE = r"\['(\w+)', '((?:[^'\\]|\\.)*)'\]"
# The files of a pack in which somebody talks.
TALKING = ["nights.json", "moves.json", "street.json", "parties.json", "accounts.json"]

TABLE_TALK = "game/tables/table_talk.gd"

# These are played by their names: see game/party/party_sounds.gd.
BY_NAME = ["poem", "happy", "sad"]

Line = tuple[str, str]


def read_lines(there: Path) -> dict[Line, Path]:
    """What was recorded there: who says what, and the file."""
    text = (there / "lines.js").read_text(encoding="utf-8")
    lines: dict[str, list[str]] = json.loads(text[text.index("{") : text.rindex("};") + 1])
    newer = (there / "evtext.js").read_text(encoding="utf-8")
    for who, listed in re.findall(r"^  (\w+): \[('.*')\]", newer, re.MULTILINE):
        lines[who] = [words.replace("\\'", "'") for words in re.findall(r"'((?:[^'\\]|\\.)*)'", listed)]
    found: dict[Line, Path] = {}
    for who, listed in lines.items():
        for i, words in enumerate(listed):
            file = there / f"a/l_{who}_{i + 1:03d}.mp3"
            if file.exists():
                found[who, words] = file
    more = (there / "more.js").read_text(encoding="utf-8")
    later: dict[str, list[str]] = json.loads(more[more.index("{") : more.rindex("}") + 1])
    for who, listed in later.items():
        for i, words in enumerate(listed):
            file = there / f"a/l_x_{who}_{i + 1:03d}.mp3"
            if file.exists():
                found.setdefault((who, words), file)
    return found


def named_by_words(there: Path, line: Line) -> Path:
    """The newest recordings there are named by who says what, as __talk.id in talk.js does it."""
    number = 2166136261
    for sign in "|".join(line):
        number = (number ^ ord(sign)) * 16777619 % 2**32
    name = ""
    while number:
        number, digit = divmod(number, len(DIGITS))
        name = DIGITS[digit] + name
    return there / f"a/k_{name}.mp3"


def said_in(thing: Any, people: set[str]) -> Iterator[Line]:
    """Every [who, words] in the data of a pack."""
    if isinstance(thing, list) and len(thing) == 2 and all(isinstance(part, str) for part in thing):
        # Two people are a group and say nothing.
        if thing[0] in people and thing[1] not in people:
            yield thing[0], thing[1]
    elif isinstance(thing, list):
        for part in thing:
            yield from said_in(part, people)
    elif isinstance(thing, dict):
        for key, part in thing.items():
            if key not in BY_NAME:
                yield from said_in(part, people)


def read(file: Path) -> Any:
    return json.loads(file.read_text(encoding="utf-8")) if file.exists() else {}


def said_at_the_table(script: str) -> Iterator[Line]:
    """Every [who, words] of TableTalk.LINES."""
    who = ""
    for row in script[script.index("const LINES") :].splitlines():
        if person := re.match(r'\t"(\w+)": \{', row):
            who = person[1]
        elif re.match(r"\t\t[A-Z]+: \[", row):
            for words in re.findall(r'"([^"]+)"', row):
                yield who, words


def first_nights(there: Path) -> dict[Line, Path]:
    """The first stories were recorded night by night and not person by person."""
    found: dict[Line, Path] = {}
    talks = re.findall(r"\bl: \[(.*?)\], q:", (there / "nights.js").read_text(encoding="utf-8"))
    for n, talk in enumerate(talks):
        for i, (who, words) in enumerate(re.findall(SCRIPT_LINE, talk)):
            file = there / f"a/v_{n + 1:02d}-{i + 1}.mp3"
            if file.exists():
                found[who, words.replace("\\'", "'")] = file
    return found


def find(line: Line, recorded: dict[Line, Path], there: Path) -> Path | None:
    who, words = line
    for name in [who, *ALSO.get(who, [])]:
        if (name, words) in recorded:
            return recorded[name, words]
        if (newest := named_by_words(there, (name, words))).exists():
            return newest
    return None


def target(pack: Path, line: Line) -> Path:
    fingerprint = hashlib.md5(line[1].encode("utf-8"), usedforsecurity=False).hexdigest()
    return pack / f"sound/lines/{line[0]}-{fingerprint[:NAME_LENGTH]}.mp3"


def clean(pack: Path, wanted: set[Path]) -> int:
    """Removes what this tool made for words that are not there anymore."""
    old = [file for file in (pack / "sound/lines").glob("*.mp3") if file not in wanted]
    for file in old:
        file.unlink()
        file.with_name(file.name + ".import").unlink(missing_ok=True)
    return len(old)


def main() -> None:
    only_missing = "--missing" in sys.argv
    folders = [Path(part).resolve() for part in sys.argv[1:] if part != "--missing"]
    if len(folders) < 2:
        sys.exit(__doc__)
    game = Path(__file__).resolve().parents[2]
    cairo = game / "packs" / CAIRO
    with tempfile.TemporaryDirectory() as name:
        there = Path(name)
        unpack(folders[0], there)
        recorded = read_lines(there) | first_nights(there)
        jobs: list[Job] = []
        for pack in folders[1:]:
            people = {*read(cairo / "people.json"), *read(pack / "people.json")}
            said = dict.fromkeys(line for file in TALKING for line in said_in(read(pack / file), people))
            if pack == cairo:
                talk = (game / TABLE_TALK).read_text(encoding="utf-8")
                said |= dict.fromkeys(said_at_the_table(talk))
            files = {line: find(line, recorded, there) for line in said}
            if only_missing:
                for (who, words), file in files.items():
                    if file is None:
                        print(f"{pack.name}\t{who}\t{words}")
                continue
            own = [Job(file, target(pack, line), VOICE, TRIM) for line, file in files.items() if file]
            gone = clean(pack, {job.target for job in own})
            print(f"{pack.name}: {len(own)} of {len(said)} lines are recorded, {gone} old ones removed")
            jobs += [job for job in own if not job.target.exists()]
        with ThreadPoolExecutor(WORKERS) as pool:
            list(pool.map(make, jobs))
    if not only_missing:
        print(f"{len(jobs)} new recordings")


if __name__ == "__main__":
    main()
