# Playing with others

Two phones play domino with each other through Firestore, in the Firebase project `hakawy-el-ahawy`.
There is no server of our own: one of the two phones is the host. It mixes the tiles, deals, and is the
referee. The other phone checks everything by the same rules.

## What goes over the line

Each phone has one letter that only it writes, see `engine/online/far_letter.gd`. It always has the whole
round in it, so nothing can be missed: the last letter is enough.

- The host deals. Its letter has the seven tiles of the guest and a seal (sha256) of all the others.
- Each one writes down their turns. A tile that the guest will draw is told to them in advance.
- Who begins is not for the host to say: the winner of the last round does, or the highest double.
- At the end of a round the host opens the heap. The guest looks if it fits the seal, and plays the whole
  round again with it. If anything was wrong, the match is over and the guest has won.

Nothing else leaves the phone: no name, no address, no free text. What people are called and what they
say to each other are numbers of ready-made names and lines.

## Who is the host

The lot decides, for friends and for strangers: it depends on the millisecond in which the second one sat
down, by the clock of the server. Whoever could choose would always be the host.

What this does not prevent: the phone of the host mixes the tiles and knows them all. A changed copy of the
game could show them, or deal itself better ones. It could also leave and try again until it is the host.
Only a server that deals could prevent that. There is no money and no fame in these matches.

Nor is there anything against a script that sits down at many tables to annoy people. If that happens,
Firebase App Check is the next step.

## The key

The game needs the web key of the project. It is no password, everybody who has the game could find it,
but it does not belong into a public repository. It is put into `online.json`, which git ignores:

```json
{"key": "..."}
```

GitHub makes this file from the secret `FIREBASE_KEY` when it builds the game, and Codemagic from its variable
of the same name. Without it everything works as before, only the button to the telephone is not there.

## Setting up the project

1. Open a Firestore database, named `(default)`. Its place can never be changed.
2. Put up the rules: `firebase deploy --only firestore:rules --project hakawy-el-ahawy`
3. Authentication: turn on the anonymous sign-in, and nothing else.
4. Register a web app. Its `apiKey` is the key above.

The rules in `firestore.rules` are all that protects the tables. Change them together with
`engine/online/far_table.gd`, and with `tests/fake_firestore.gd`, which pretends to be the server. Then put
them up and try them on the real one:

```bash
python3 tools/online/try_rules.py
```

## What it costs

Nothing, up to 50,000 reads and 20,000 writes a day. A phone looks for news every 1.6 seconds, so a match
of ten minutes is about 750 reads and 100 writes for both together. That is enough for about 60 matches a
day. Somebody who waits for anybody needs about 35 reads a minute. After that Firestore refuses until the next day, and the game says that there is no line.

When older games can no longer play with a new one, raise `FarTable.VERSION`. Players of different versions
are then told that one of them has to update.
