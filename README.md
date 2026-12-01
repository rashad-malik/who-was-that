# Who Was That

A small addon for **WoW: Forever** that remembers the players you group with, by name and
GUID, so you can report bad behaviour to your community later, even if the player renames.

> Early development. Features arrive in stages; this page grows with them.

## What it does

- Remembers the players you group with (party and raid) for 30 days, or however long you choose.
- Keeps a short "this session" list of players you target or who whisper you. That list is
  cleared when you log out.
- Lets you star anyone you want to keep for good, with an optional note.
- Copies players as `Full Name Player-xxxx-xxxxxxxx`, one per line, ready to paste into a report.

## What it doesn't do

- It never connects to the internet or sends your data anywhere.
- It never sends chat or addon messages to other players, and doesn't automate anything.
- It doesn't save strangers. It only saves people you group with, people you star, and
  (only if you switch it on) people you target or who whisper you.

## Where your data lives

In the normal WoW saved-variables file on your own PC:
`WTF\Account\<your account>\SavedVariables\WhoWasThat.lua`.

## Commands

| Command | What it does |
|---|---|
| `/wwt` | Open or close the window |
| `/wwt card` | Show or hide the target card |
| `/wwt check` | A quick check of the game and your saved data |
| `/wwt help` | List the commands |

## Licence

MIT
