# Who Was That

A small addon for **WoW: Forever** that keeps a record of the players you group with, by
name and GUID, so you can find them later, even if they change their name.

Every character has a **GUID**: a fixed ID like `Player-6945-00977D4A` that stays the same
when they rename. Who Was That keeps each player's full name together with their GUID, so
the record still points at the right person weeks later.

![The Log: search, filters, selection, stars, Copy and Save now](docs/screenshots/log.png)

![The target card: name, class, level, guild and GUID, with Keep and Copy](docs/screenshots/card.png)

![The copy box: one player per line, name and GUID, ready for Ctrl+C](docs/screenshots/copy.png)

## What it records

| Who | How | Kept for |
|---|---|---|
| Players you group with (party and raid) | Automatically | 30 days by default (you choose: 7 days to forever) |
| Players you target | On the **This session** list only | Until you log out or reload |
| Players who whisper you | On the **This session** list only | Until you log out or reload |
| Anyone you **star** | When you click the star | Forever, with an optional note |

For each player it keeps their full name, class, race, level and guild **as you saw them at
the time** (the window always says "as of" a date), plus up to five recent sightings: when,
where, and how you met. Two settings let you keep targets and whispers in the log too; both
are off unless you switch them on.

## What it doesn't do

- **It never connects to the internet or sends your data to anyone.** There's no account,
  no upload, no sharing.
- **It never talks to other players.** No chat messages, no addon messages.
- **It doesn't automate anything.** It only reads what the game shows you and remembers it.
- **It doesn't record strangers.** No chat channels, no players you just walk past or
  mouse over. Only people you group with, plus targets and whispers for this session.
- **In battlegrounds it only records your team.** Players you target there aren't
  recorded, and anyone the game hides is skipped.

## Where your data lives

In WoW's normal saved-data file on your own PC:

```
World of Warcraft\_forever_\WTF\Account\<your account>\SavedVariables\WhoWasThat.lua
```

**Delete all data** in the settings removes every saved player, star and note (your settings
stay). Deleting that file with the game closed removes everything, settings included.

**Good to know:** WoW only writes addon data to disk when you log out or reload. If the
game crashes, anything recorded since your last logout or reload is lost. The **Save now**
button in the window reloads your interface to save straight away; use it after a group you
want to be sure is kept.

## How to use it

- **`/wwt`** or right-click the **minimap button** opens the window. It has three tabs:
  - **Log**: everyone you've grouped with, newest first, split into days. Filter by
    Grouped, Targeted, Whispered or Starred.
  - **This session**: players you've targeted or who whispered you since you logged in.
  - **Starred**: players you're keeping for good, with your notes.
- **Search** finds players by name (first name or surname), earlier names, guild, place,
  class or note. It forgives typos and suggests close names when nothing matches.
- **Hover** a player to see everything recorded about them, including their GUID.
- Click the **minimap button** (or `/wwt card`) for the **target card**: it shows who
  you're targeting right now, with their GUID, and buttons to keep or copy them.
- **Right-click** a player's portrait or name in chat for **Keep (star)**.

### Copying players

1. Tick the players you want: click their rows, Shift+click to select a range, or hover a
   grouped player and choose **Select their group** to tick everyone from that group.
2. Click **Copy N players** at the bottom.
3. Press **Ctrl+C** (Cmd+C on a Mac). Addons aren't allowed to copy to your clipboard
   directly, so the text is selected and ready for you.
4. Paste it wherever you need it. Each player is one line:

```
Fredward Lightsmith Player-6945-00977D4A
Mirabella Gildenblade Player-6947-007924B4
```

To copy one player, hover their row and click **Copy**.

### Stars and notes

Click the star on any player to keep them forever. A small box asks why you're keeping them;
the note is optional (up to 250 characters) and only you can see it. Hover the note icon to
read it, or choose **Edit note**. If you unstar someone with a note, you can keep the note
while they go back to the normal clean-up.

## Settings

Open them from the gear in the window, or **Options → AddOns → Who Was That**:

- How long to keep players: 7, 14, 30, 60 or 90 days, or forever. Starred players are
  always kept.
- Skip short groups (on by default): only keep players who stay in your group for 10
  seconds. Useful with layer-swap addons, which group you with strangers for a moment.
- Also keep players you target in the log (off by default).
- Also keep players who whisper you in the log (off by default).
- Show the minimap button.
- Delete all data.

**Key bindings** (Options → Key Bindings → Who Was That): open the window, show the target
card, and star your target.

## Commands

| Command | What it does |
|---|---|
| `/wwt` | Open or close the window |
| `/wwt card` | Show or hide the target card |
| `/wwt check` | A quick check of the game and your saved data (handy for bug reports) |
| `/wwt help` | List the commands |

## Licence

MIT. See [LICENSE](LICENSE).
