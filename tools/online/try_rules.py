#!/usr/bin/env python3
"""Tries the rules of the tables on the real server, after every change of firestore.rules:

    python3 tools/online/try_rules.py

What the game does must work, and everything else must be refused. It needs the key in online.json, see
docs/online.md. Three phones sign in for this and are taken away again. One table stays, because nobody
may take away a table where two sit: the rules let it go after a day.
"""

from __future__ import annotations

import json
import random
import sys
import urllib.error
import urllib.request
from pathlib import Path
from typing import Any, NamedTuple

GAME = Path(__file__).resolve().parents[2]
SIGN_IN = "https://identitytoolkit.googleapis.com/v1/accounts:"
SERVER = "https://firestore.googleapis.com/v1/"
ROOT = "projects/hakawy-el-ahawy/databases/(default)/documents"
ROOM = "rooms/1-0"
PATIENCE = 20
GOOD = 200
DENIED = 403
NOT_THERE = 404
LONG = "x" * 6001
LONG_AGO = {"timestampValue": "2020-01-01T00:00:00Z"}

Json = dict[str, Any]


class Phone(NamedTuple):
    token: str
    uid: str


class Server:
    def __init__(self, key: str) -> None:
        self._key = key
        self.problems: list[str] = []

    def ask(self, url: str, body: Json | None = None, phone: Phone | None = None) -> tuple[int, Json]:
        headers = {"Content-Type": "application/json", "X-Goog-Api-Key": self._key}
        if phone:
            headers["Authorization"] = f"Bearer {phone.token}"
        data = None if body is None else json.dumps(body).encode()
        try:
            with urllib.request.urlopen(urllib.request.Request(url, data, headers), timeout=PATIENCE) as answer:
                return answer.status, json.loads(answer.read() or b"{}")
        except urllib.error.HTTPError as error:
            return error.code, {}

    def sign_in(self) -> Phone:
        code, data = self.ask(SIGN_IN + "signUp", {"returnSecureToken": True})
        if code != GOOD:
            sys.exit(f"Nobody can sign in: {code}")
        return Phone(data["idToken"], data["localId"])

    def forget(self, phone: Phone) -> None:
        self.ask(SIGN_IN + "delete", {"idToken": phone.token})

    def write(self, phone: Phone | None, *writes: Json) -> int:
        return self.ask(f"{SERVER}{ROOT}:commit", {"writes": list(writes)}, phone)[0]

    def look(self, phone: Phone | None, path: str) -> int:
        return self.ask(f"{SERVER}{ROOT}/{path}", None, phone)[0]

    def find(self, phone: Phone | None, parent: str, query: Json) -> int:
        return self.ask(f"{SERVER}{ROOT}{parent}:runQuery", {"structuredQuery": query}, phone)[0]

    def allows(self, what: str, code: int, good: int = GOOD) -> None:
        self._note("allowed", what, code, code == good)

    def refuses(self, what: str, code: int) -> None:
        self._note("refused", what, code, code == DENIED)

    def _note(self, wanted: str, what: str, code: int, is_right: bool) -> None:
        print(f"{'ok ' if is_right else 'BAD'} {wanted}  {what}{'' if is_right else f': {code}'}")
        if not is_right:
            self.problems.append(what)


def put(path: str, fields: Json, stamp: str = "", exists: bool | None = None) -> Json:
    """The same as Firestore.put in the game."""
    dressed = {
        name: value if isinstance(value, dict) else {"integerValue": str(value)} if isinstance(value, int) else {"stringValue": value}
        for name, value in fields.items()
    }
    made: Json = {"update": {"name": f"{ROOT}/{path}", "fields": dressed}, "updateMask": {"fieldPaths": list(fields)}}
    if stamp:
        made["updateTransforms"] = [{"fieldPath": stamp, "setToServerValue": "REQUEST_TIME"}]
    if exists is not None:
        made["currentDocument"] = {"exists": exists}
    return made


def remove(path: str) -> Json:
    return {"delete": f"{ROOT}/{path}"}


def any_table() -> str:
    return f"tables/{random.randint(10000, 99999)}"


def opened_by(phone: Phone, **others: Any) -> Json:
    return {"a": phone.uid, "a_name": "123", "a_letter": "", "kind": 0, "version": 1, **others}


def taken_by(phone: Phone, **others: Any) -> Json:
    return {"b": phone.uid, "b_name": "405", "b_letter": "", **others}


def try_opening(server: Server, table: str, first: Phone, third: Phone) -> None:
    fields = opened_by(first)
    server.allows("to ask for a number nobody has", server.look(first, table), NOT_THERE)
    server.refuses("to open a table without signing in", server.write(None, put(table, fields, "made", False)))
    server.refuses("to open one in the name of another", server.write(first, put(table, opened_by(third), "made", False)))
    server.refuses("a letter that is too long", server.write(first, put(table, opened_by(first, a_letter=LONG), "made", False)))
    server.refuses("a field too many", server.write(first, put(table, opened_by(first, text="hello"), "made", False)))
    server.refuses("a name that is written", server.write(first, put(table, opened_by(first, a_name="Ali"), "made", False)))
    server.refuses("an own time", server.write(first, put(table, opened_by(first, made=LONG_AGO), "", False)))
    del fields["kind"]
    server.refuses("a field too few", server.write(first, put(table, fields, "made", False)))
    server.refuses("a number that is none", server.write(first, put("tables/abc", opened_by(first), "made", False)))
    server.allows("to open a table", server.write(first, put(table, opened_by(first), "made", False)))
    server.refuses("to open it a second time", server.write(third, put(table, opened_by(third), "made")))


def try_sitting_down(server: Server, table: str, first: Phone, second: Phone, third: Phone) -> None:
    server.allows("to look at a free table", server.look(second, table))
    server.refuses("to go through all tables", server.find(third, "", {"from": [{"collectionId": "tables"}], "limit": 3}))
    server.refuses("to write the letter of another", server.write(third, put(table, {"a_letter": "x"}, "", True)))
    server.refuses("to take the table of another away", server.write(third, remove(table)))
    server.refuses("to choose the lot", server.write(second, put(table, taken_by(second, sat=LONG_AGO), "", True)))
    server.refuses("to seat somebody else", server.write(third, put(table, taken_by(second), "sat", True)))
    server.refuses("to sit down with oneself", server.write(first, put(table, taken_by(first), "sat", True)))
    server.refuses("to change the other letter on the way", server.write(second, put(table, taken_by(second, a_letter="x"), "sat", True)))
    server.allows("to sit down", server.write(second, put(table, taken_by(second), "sat", True)))
    server.refuses("a third one who sits down", server.write(third, put(table, taken_by(third), "sat", True)))
    server.refuses("a third one who looks", server.look(third, table))


def try_playing(server: Server, table: str, first: Phone, second: Phone) -> None:
    server.allows("to look at the own table", server.look(second, table))
    server.allows("the letter of the first", server.write(first, put(table, {"a_letter": "{}"}, "", True)))
    server.allows("the letter of the second", server.write(second, put(table, {"b_letter": "{}"}, "", True)))
    server.refuses("the first in the other letter", server.write(first, put(table, {"b_letter": "x"}, "", True)))
    server.refuses("the second in the other letter", server.write(second, put(table, {"a_letter": "x"}, "", True)))
    server.refuses("to draw the lot again", server.write(second, put(table, {"b_letter": ""}, "sat", True)))
    server.refuses("a letter that gets too long", server.write(first, put(table, {"a_letter": LONG}, "", True)))
    server.refuses("another field later", server.write(first, put(table, {"a_letter": "", "more": "x"}, "", True)))
    server.refuses("the first who takes the table away", server.write(first, remove(table)))
    server.refuses("the second who takes it away", server.write(second, remove(table)))


def try_waiting(server: Server, table: str, first: Phone, second: Phone) -> None:
    own, number = f"{ROOM}/waiting/{first.uid}", table.removeprefix("tables/")
    latest = {"from": [{"collectionId": "waiting"}], "orderBy": [{"field": {"fieldPath": "at"}, "direction": "DESCENDING"}]}
    server.allows("a note that one waits", server.write(first, put(own, {"table": number}, "at")))
    server.refuses("a note for another", server.write(second, put(own, {"table": number}, "at")))
    server.refuses("a note with an own time", server.write(first, put(own, {"table": number, "at": LONG_AGO})))
    server.refuses("a note with a text", server.write(first, put(own, {"table": "hello"}, "at")))
    server.refuses("a room that is none", server.write(first, put(f"rooms/x/waiting/{first.uid}", {"table": number}, "at")))
    server.allows("to see the last few who wait", server.find(second, f"/{ROOM}", {**latest, "limit": 3}))
    server.refuses("to see many who wait", server.find(second, f"/{ROOM}", {**latest, "limit": 100}))
    server.refuses("to see all who wait", server.find(second, f"/{ROOM}", latest))
    server.refuses("to see them without signing in", server.find(None, f"/{ROOM}", {**latest, "limit": 3}))
    server.refuses("to take the note of another away", server.write(second, remove(own)))
    server.allows("to take the own note away", server.write(first, remove(own)))


def try_the_rest(server: Server, phone: Phone) -> None:
    table = any_table()
    server.refuses("any other document", server.write(phone, put("other/x", {"a": "1"})))
    server.allows("to open another table", server.write(phone, put(table, opened_by(phone), "made", False)))
    server.allows("to take it away", server.write(phone, remove(table), remove(f"{ROOM}/waiting/{phone.uid}")))


def main() -> None:
    server = Server(json.loads((GAME / "online.json").read_text(encoding="utf-8"))["key"])
    first, second, third = (server.sign_in() for _ in range(3))
    table = any_table()
    try:
        try_opening(server, table, first, third)
        try_sitting_down(server, table, first, second, third)
        try_playing(server, table, first, second)
        try_waiting(server, table, first, second)
        try_the_rest(server, third)
    finally:
        for phone in (first, second, third):
            server.forget(phone)
    print(f"{table} stays for a day.")
    if server.problems:
        sys.exit(f"{len(server.problems)} problems: {', '.join(server.problems)}")
    print("The rules are as they should be.")


if __name__ == "__main__":
    main()
