#!/usr/bin/env python3
"""Takes the sounds of Hakawy-me, the game this one grew out of, and makes them fit together:

    python3 tools/sounds/take_sounds.py <folder of the Hakawy-me repository> [part of a file name ...]

With parts of names it only makes the sounds whose new name has one of them in it. The songs in
its folder "private" belong to others, and this game is public: take_private.py brings them for
this computer only.

The recordings stay what they are. They only lose the silence around them, which would spoil
their timing, and get the loudness of their kind, because they were made at very different ones.
Needs ffmpeg and node. Loudness is the highest 0.4 seconds, in LUFS.
"""

from __future__ import annotations

import json
import re
import subprocess
import sys
import tempfile
from concurrent.futures import ThreadPoolExecutor
from dataclasses import dataclass
from pathlib import Path

GAME = Path(__file__).resolve().parents[2]
ART = GAME / "art/sounds"
VOICES = GAME / "packs/cairo/sound/people"
PARTIES = GAME / "packs/cairo/sound/parties"
CARDS = GAME / "packs/cairo/sound/cards"
BRANCH = "origin/main"
# Where the game itself is in that repository.
INSIDE = "assets/game"
# Nothing may be louder than this, in dBFS, whatever its loudness should be.
CEILING = -1.5
WORKERS = 6

VOICE = -14.0
# Name here: (name there, loudness). What the player does is quiet, what happens is louder.
EFFECTS = {
    "tap": ("s_clink", -28.0),
    "paper": ("s_card", -24.0),
    "glass": ("s_glass", -25.0),
    "clink": ("s_clink", -24.0),
    "spoon": ("s_spoon", -24.0),
    "pour": ("s_pour", -23.0),
    "shisha": ("s_shisha", -24.0),
    "coins": ("s_coin", -20.0),
    "sulk": ("s_dice", -23.0),
    "crash": ("s_crash", -18.0),
    "win": ("s_win", -17.0),
    "cheer": ("s_cheer", -19.0),
    "clap": ("s_clap", -21.0),
    "open": ("s_open", -21.0),
    "motor": ("s_motor", -21.0),
    "hoof": ("s_hoof", -21.0),
    "hawi": ("s_hawi", -18.0),
}
MUSIC = {
    "theme": ("theme", -18.0),
    "radio_1": ("r_2", -26.0),
    "radio_2": ("r_1", -26.0),
    "radio_3": ("r_4", -26.0),
    "radio_4": ("r_3", -26.0),
    "party_1": ("m_farah", -23.0),
    "party_2": ("m_nuba", -23.0),
}
# People talking in the background. The end of the recording is mixed into its beginning.
CROWDS = {"murmur_day": ("s_amb0", -30.0), "murmur_night": ("s_amb1", -30.0)}
CROWD_OVERLAP = 1.8

# The drum is not a recording there either: a tone that falls. (from Hz, to Hz, volume, seconds)
DRUM = {"doum": (150, 62, 0.9, 0.28, -18.0), "tak": (420, 240, 0.4, 0.09, -21.0)}
DRUM_FALL = 0.12

# What somebody says, as it is called there and here. See game/shift_sounds.gd.
GUEST_MOMENTS = {"hi": "hi", "ask": "ask", "ok": "ok", "bad": "bad", "again": "again", "wait": "wait", "tip": "tip"}
STAFF_MOMENTS = {
    "waiter": ["giveM", "giveF", "busy", "combo", "gone", "cat", "ball", "dark", "light", "fast", "calm", "big"],
    "boss": ["start", "day", "ready", "perfect", "pour", "rush", "win", "lose", "grew"],
    "coal": ["shisha", "rush", "idle", "intro"],
}
# The woman who only speaks in proverbs: what she says there, and when she says it here.
PROVERBS = {"in": "ask", "work": "ok", "gone": "bad", "talk": "again", "wait": "wait", "money": "tip"}
# The health inspector and the street magician: numbers of their lines.
VISITORS = {
    "seha": {"hello": [1], "good": [2, 6], "bad": [4, 3]},
    "hawi": {"hello": [7, 1], "good": [4, 3], "bad": [5]},
}

# The songs of the big nights, and of whoever performs there. See game/party/party_sounds.gd.
PARTY_SONG = -21.0
PARTY_SONGS = {
    "birthday": "m_birth",
    "sebou": "m_sebou",
    "engagement": "s_zaffa",
    "graduation": "m_farah",
    "mother": "m_mom",
    "aragoz": "s_hawi",
    "cassette": "song_dj",
    "duffs": "m_nuba",
    "singer": "m_farah",
    "badria": "song_b",
}
# What is said there: name here to (who, number of the line) there.
PARTY_LINES = {
    "birthday-poem": ("boss", 46),
    "birthday-happy": ("hurry", 27),
    "birthday-sad": ("hurry", 28),
    "sebou-happy": ("n2", 11),
    "sebou-sad": ("n2", 12),
    "engagement-happy": ("bride", "ده أحلى من اللي كنت بحلم بيه!"),
    "engagement-sad": ("groom", 12),
    "graduation-happy": ("n6", 22),
    "graduation-sad": ("n6", 23),
    "mother-happy": ("regular", "العيد ده ليّا أنا؟ ربنا ما يحرمني منكم يا ولاد قلبي."),
    "mother-sad": ("n4", 28),
    "match-happy": ("zam", 6),
    "match-sad": ("ahly", 3),
    "duffs-hi": ("nub", 1),
    "duffs-bye": ("nub", 2),
    "singer-hi": ("shaby", 1),
    "singer-bye": ("shaby", 2),
    "cassette-hi": ("dj", 8),
    "cassette-bye": ("dj", 15),
    "badria-bye": ("guest", 4),
    "start": ("mtc", 1),
    "attack": ("mtc", 2),
    "goal": ("mtc", 3),
    "miss": ("mtc", 4),
    "penalty": ("mtc", 5),
    "whistle": ("mtc", 6),
    "ours": ("ahly", 2),
    "theirs": ("zam", 2),
    "quarrel": ("zik2", 2),
    "shove-1": ("ahly", 5),
    "shove-2": ("zam", 5),
    "peace": ("bos2", 2),
    "friends": ("ahly", 6),
    "legend": ("bos2", 6),
}
# And between two nights: the card and the line of it.
CARD_LINES = {
    "party-birthday-1": ("hurry", 26),
    "party-sebou-1": ("n2", 10),
    "party-sebou-3": ("boss", 39),
    "party-match-1": ("zik2", 1),
    "party-match-3": ("bos2", 1),
    "party-engagement-1": ("groom", 11),
    "party-engagement-3": ("boss", 56),
    "party-graduation-1": ("n6", 21),
    "party-mother-1": ("n4", 27),
    "move-arrival-3": ("sultan", 1),
    "move-tea_war-1": ("sultan", 2),
    "move-poach-2": ("sultan", 3),
    "move-rumor-2": ("sultan", 4),
    "move-chairs-1": ("sultan", 5),
    "move-retire-1": ("sultan", 6),
    "move-trays-1": ("sultan", 7),
    "beaten-3": ("sultan", 8),
}

READ_LINES = """
const fs = require('fs'), vm = require('vm'), box = {};
vm.createContext(box);
for (const [file, name] of [['lines.js', 'LINES'], ['vo.js', 'VO']])
  vm.runInContext(fs.readFileSync(process.argv[1] + '/' + file, 'utf8') + `;globalThis.${name}=${name};`, box);
console.log(JSON.stringify({ lines: box.LINES, spoken: box.VO }));
"""


@dataclass(frozen=True)
class Job:
    """One sound: where it comes from, where it goes and how loud it should be."""

    source: Path
    target: Path
    loudness: float
    before: str = ""


def run(*command: str) -> str:
    done = subprocess.run(command, capture_output=True, text=True, stdin=subprocess.DEVNULL, check=False)
    if done.returncode:
        sys.exit(f"{' '.join(command[:3])}... failed:\n{done.stderr[-600:]}")
    return done.stdout + done.stderr


def unpack(repository: Path, folder: Path) -> None:
    """The newest version of that game, without touching the folder it is in."""
    archive = subprocess.run(["git", "-C", str(repository), "archive", f"{BRANCH}:{INSIDE}"], capture_output=True, check=True)
    subprocess.run(["tar", "-x", "-C", str(folder)], input=archive.stdout, check=True)


def measure(source: Path, before: str) -> tuple[float, float]:
    """Highest loudness and highest peak. Silence is added, or a click would be too short to measure."""
    told = run("ffmpeg", "-hide_banner", "-nostats", "-i", str(source), "-af", f"{before}apad=pad_dur=0.5,ebur128=peak=true", "-f", "null", "-")
    loudness = max(float(value) for value in re.findall(r" M:\s*(-?[\d.]+)", told))
    peak = float(re.findall(r"Peak:\s+(-?[\d.]+) dBFS", told)[-1])
    return loudness, peak


def make(job: Job) -> str:
    loudness, peak = measure(job.source, job.before)
    gain = job.loudness - loudness
    chain = f"{job.before}volume={gain:.2f}dB"
    if peak + gain > CEILING:
        # Rather a little less lively than broken.
        chain += f",alimiter=limit={10 ** (CEILING / 20):.3f}:level=false:attack=2:release=60"
    job.target.parent.mkdir(parents=True, exist_ok=True)
    codec = ["-c:a", "libvorbis", "-q:a", "4"] if job.target.suffix == ".ogg" else ["-c:a", "libmp3lame", "-b:a", "64k"]
    run("ffmpeg", "-v", "error", "-y", "-i", str(job.source), "-af", chain, "-map_metadata", "-1", *codec, str(job.target))
    return f"{job.target.relative_to(GAME)}  {gain:+.1f} dB"


TRIM = (
    "silenceremove=start_periods=1:start_threshold=-48dB:start_silence=0.01,areverse,"
    "silenceremove=start_periods=1:start_threshold=-52dB:start_silence=0.06,areverse,"
)


def effect_jobs(sounds: Path) -> list[Job]:
    jobs = [Job(sounds / f"{name}.mp3", ART / f"{here}.ogg", loud, TRIM) for here, (name, loud) in EFFECTS.items()]
    jobs += [Job(sounds / f"{name}.mp3", ART / f"{here}.ogg", loud) for here, (name, loud) in MUSIC.items()]
    return jobs


def crowd_jobs(sounds: Path, folder: Path) -> list[Job]:
    jobs = []
    for here, (name, loud) in CROWDS.items():
        loop = folder / f"{here}.wav"
        cut = (
            f"[0]atrim=start={CROWD_OVERLAP},asetpts=PTS-STARTPTS[rest];[0]atrim=end={CROWD_OVERLAP}[first];"
            f"[rest][first]acrossfade=d={CROWD_OVERLAP}:c1=qsin:c2=qsin"
        )
        run("ffmpeg", "-v", "error", "-y", "-i", str(sounds / f"{name}.mp3"), "-filter_complex", cut, str(loop))
        jobs.append(Job(loop, ART / f"{here}.ogg", loud))
    return jobs


def drum_jobs(folder: Path) -> list[Job]:
    jobs = []
    for here, (high, low, volume, seconds, loud) in DRUM.items():
        ratio = low / high
        fall = f"{high}*{DRUM_FALL}/log({ratio})*(pow({ratio},min(t,{DRUM_FALL})/{DRUM_FALL})-1)+{low}*max(0,t-{DRUM_FALL})"
        tone = f"sin(2*PI*({fall}))*{volume}*pow({0.001 / volume},t/{seconds})"
        beat = folder / f"{here}.wav"
        run("ffmpeg", "-v", "error", "-y", "-f", "lavfi", "-i", f"aevalsrc='{tone}':s=32000:d={seconds + 0.02}", str(beat))
        jobs.append(Job(beat, ART / f"{here}.ogg", loud))
    return jobs


def voice_jobs(there: Path) -> list[Job]:
    told = json.loads(subprocess.run(["node", "-e", READ_LINES, str(there)], capture_output=True, text=True, check=True).stdout)
    lines, spoken = told["lines"], told["spoken"]
    jobs: list[Job] = []

    def add(who: str, moment: str, files: list[Path]) -> None:
        jobs.extend(Job(file, VOICES / f"{who}-{moment}-{i + 1}.mp3", VOICE, TRIM) for i, file in enumerate(files))

    def recordings(who: str, words: str | list[str]) -> list[Path]:
        texts = [words] if isinstance(words, str) else words
        return [there / f"a/l_{who}_{lines[who].index(text) + 1:03d}.mp3" for text in texts]

    for who, moments in spoken["CUST"].items():
        for moment, here in GUEST_MOMENTS.items():
            if moment in moments:
                add(who, here, recordings(who, moments[moment]))
    for who, moments in STAFF_MOMENTS.items():
        for moment in moments:
            add(who, moment.lower(), recordings(who, spoken["STAFF"][who][moment]))
    waiter = spoken["STAFF"]["waiter"]
    for drink, words in waiter["order"].items():
        add("waiter", f"order_{drink}", recordings("waiter", [words, *waiter["order2"].get(drink, [])]))
    for who, moments in VISITORS.items():
        for moment, numbers in moments.items():
            add(who, moment, [there / f"a/l_{who}_{number:03d}.mp3" for number in numbers])
    for moment, here in PROVERBS.items():
        add("amthal", here, [there / f"a/s_am{number:02d}.mp3" for number in proverbs(there)[moment]])
    return jobs


def party_jobs(there: Path) -> list[Job]:
    told = json.loads(subprocess.run(["node", "-e", READ_LINES, str(there)], capture_output=True, text=True, check=True).stdout)

    def recording(who: str, line: int | str) -> Path:
        number = line if isinstance(line, int) else told["lines"][who].index(line) + 1
        return there / f"a/l_{who}_{number:03d}.mp3"

    poems = {"engagement": "pEng", "sebou": "pSeb", "graduation": "pGrad", "mother": "pMom"}
    fates = told["spoken"]["FATE"]
    jobs = [Job(there / f"a/{song}.mp3", PARTIES / f"{here}-song.mp3", PARTY_SONG, TRIM) for here, song in PARTY_SONGS.items()]
    jobs += [Job(recording(*line), PARTIES / f"{here}.mp3", VOICE, TRIM) for here, line in PARTY_LINES.items()]
    jobs += [Job(recording(*fates[key]), PARTIES / f"{here}-poem.mp3", VOICE, TRIM) for here, key in poems.items()]
    jobs += [Job(recording(*line), CARDS / f"{here}.mp3", VOICE, TRIM) for here, line in CARD_LINES.items()]
    return jobs


def proverbs(there: Path) -> dict[str, list[int]]:
    """Numbers of the recorded proverbs for each moment. They are counted through the whole list."""
    listed = re.search(r"const L = `(.*?)`", (there / "amthal.js").read_text(encoding="utf-8"), re.DOTALL)
    if listed is None:
        sys.exit("amthal.js has no list of proverbs")
    numbers: dict[str, list[int]] = {}
    count = 0
    for row in listed[1].split("\n"):
        moment, sayings = row.split(":", 1)
        amount = len(sayings.split(";"))
        numbers[moment] = list(range(count + 1, count + amount + 1))
        count += amount
    return numbers


def main() -> None:
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    wanted = sys.argv[2:]
    with tempfile.TemporaryDirectory() as name:
        folder = Path(name)
        unpack(Path(sys.argv[1]), folder)
        sounds = folder / "a"
        jobs = effect_jobs(sounds) + crowd_jobs(sounds, folder) + drum_jobs(folder) + voice_jobs(folder) + party_jobs(folder)
        jobs = [job for job in jobs if not wanted or any(part in str(job.target.relative_to(GAME)) for part in wanted)]
        with ThreadPoolExecutor(WORKERS) as pool:
            for told in pool.map(make, jobs):
                print(told)
    print(f"{len(jobs)} sounds")


if __name__ == "__main__":
    main()
