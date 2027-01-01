#!/usr/bin/env python3
"""Takes the songs that Hakawy-me keeps in its folder "private" into this copy of the game:

    python3 tools/sounds/take_private.py <folder of the Hakawy-me repository>

They belong to their singers. They go into the folder "private" here, which git leaves alone, so
they are only in the game that is built on this computer. Never put them into a repository or a
build that others can get. The game does without them where they are missing: see
game/own_songs.gd. Needs ffmpeg.
"""

from __future__ import annotations

import json
import sys
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

from take_sounds import GAME, MUSIC, PARTY_SONG, VOICE, WORKERS, Job, make

HOME = GAME / "private"
RADIO = MUSIC["radio_1"][1]
RADIO_OF_PARTY = MUSIC["party_1"][1]
# Nobody listens to one song for longer than this, and it should not end in the middle of a word.
LONGEST = 120
FADE = 3

# What is played where: the folder and name here, to the kind of song there and which one of them.
SONGS = {
    "theme": ("theme", 0),
    "parties/birthday-song": ("eidmilad", 0),
    "parties/mother-song": ("eidom", 0),
    "parties/engagement-song": ("zaffa", 0),
    "parties/graduation-song": ("farah", 1),
    "parties/sebou-song": ("zaffa", 1),
    "parties/aragoz-song": ("ara", 0),
    "parties/cassette-song": ("dj", 0),
    "parties/duffs-song": ("nuba", 0),
    "parties/singer-song": ("farah", 0),
    "parties/badria-song": ("badria", 0),
    "radio_party/farah": ("farah", 2),
    "radio_party/nuba": ("nuba", 1),
    "people/guest": ("badria", 1),
    "people/ara": ("ara", 1),
    "people/nub": ("nuba", 1),
    "people/shaby": ("farah", 2),
    "people/fol": ("fol", 0),
    "people/candy": ("candy", 0),
    "people/lift": ("lift", 0),
    "people/oil": ("oil", 0),
    "people/roba": ("roba", 0),
}
LOUDNESS = {"theme": MUSIC["theme"][1], "parties": PARTY_SONG, "radio": RADIO, "radio_party": RADIO_OF_PARTY, "people": PARTY_SONG, "call": VOICE}
# The singers of the old days are on the radio, the newer ones belong to a party.
ERAS = {"old": "radio", "new": "radio_party"}
# What people shout at the match, for the night that has no song.
MATCH = "match_ahly"


def cut(start: float, end: float) -> str:
    return f"atrim={start}:{end},asetpts=PTS-STARTPTS,afade=t=out:st={end - start - FADE}:d={FADE},"


def job(source: Path, name: str, clip: tuple[float, float] | None = None) -> Job:
    return Job(source, HOME / f"{name}.ogg", LOUDNESS[name.split("/")[0]], cut(*clip) if clip else "")


def jobs(private: Path) -> list[Job]:
    songs = json.loads((private / "songs.json").read_text(encoding="utf-8"))
    nights = json.loads((private / "nights.json").read_text(encoding="utf-8"))

    def files(kind: str) -> list[Path]:
        return [private / "songs" / song["file"] for song in songs if song["k"] == kind]

    made = [job(files(kind)[number], name) for name, (kind, number) in SONGS.items()]
    made += [job(file, f"call/{number + 1}") for number, file in enumerate(files("call"))]
    for night in nights:
        source = private / "nights" / night["file"]
        clip = (0, min(night["len"], LONGEST)) if night["len"] > LONGEST or "clip" in night else None
        name = "parties/match-song" if night["k"] == MATCH else f"{ERAS[night.get('era', 'old')]}/{night['k']}"
        made.append(job(source, name, clip))
    return made


def write_names(private: Path) -> None:
    """What the radio shows while one of these plays: see game/own_songs.gd."""
    nights = json.loads((private / "nights.json").read_text(encoding="utf-8"))
    names = {night["k"]: f"{night['song']}، {night['singer']}" for night in nights if night["k"] != MATCH}
    (HOME / "names.json").write_text(json.dumps(names, ensure_ascii=False, indent="\t") + "\n", encoding="utf-8")


def main() -> None:
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    found = jobs(Path(sys.argv[1]) / "private")
    missing = [str(one.source) for one in found if not one.source.exists()]
    if missing:
        sys.exit("These are not there:\n" + "\n".join(missing))
    with ThreadPoolExecutor(WORKERS) as pool:
        for told in pool.map(make, found):
            print(told)
    write_names(Path(sys.argv[1]) / "private")
    print(f"{len(found)} songs in {HOME}. Keep them on this computer.")


if __name__ == "__main__":
    main()
