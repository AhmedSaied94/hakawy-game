# The iPhone build

Only a Mac can build for iPhones. GitHub has too few of them: a build waited for 15 minutes and was given up.
So [Codemagic](https://codemagic.io) makes this one, as `codemagic.yaml` says. Everything else is still built
and checked by GitHub, and that includes the project for Xcode, so most mistakes are found there on every branch.

## Connecting it, once

1. Sign in on codemagic.io with the GitHub account that owns the game. A personal account is free and needs no
   card: 250 minutes on a Mac in a month.
2. Add an application: GitHub, allow it only this repository, and choose the project type "Other".
3. In the settings of the application, under Environment variables, add `FIREBASE_KEY` to a new group `hakawy`,
   and mark it as secret. See [online.md](online.md) for the key.
4. Under Webhooks, create the webhook. Without it, builds only start by hand.

## When it builds

After a push to `main`, or to a branch named `iphone/...` to try something before. Any other branch can be built
by hand with "Start new build". When the free minutes of a month are used up, the next builds wait for the
1st of the month.

## What comes out

`hakawy-unsigned.ipa`, kept for 30 days. There is no Apple developer account yet, so nobody can just install it:
it has to be signed first. Whoever has a Mac can make the same file with `tools/build_iphone.sh`.
