# Changelog

## v0.2.0 (2026-12-01)

- New setting, on by default: Skip short groups. Players are only kept once they've been
  in your group for 10 seconds, so layer-swap invites don't fill the log.
- Long descriptions on the settings page now wrap instead of running off the edge.

## v0.1.0 (2026-12-01)

First release.

- Records the players you group with (party and raid): name, class, race, level and guild
  as seen at the time, and up to five recent sightings with place and time.
- Remembers earlier names when a player renames.
- The main window (`/wwt`) with the Log: newest first, split into days, with filters.
  Hover a player for full details and their GUID.
- The This session tab: players you target or who whisper you since login, kept in
  memory only. Two settings can also keep them in the log (both off by default).
- The target card follows your target: full name, class, level, guild and GUID, with
  Keep and Copy. Open it from the minimap button (click) or `/wwt card`.
- A minimap button (drag it around the edge) and an entry in the addons button.
- "Keep (star)" on player right-click menus.
- Key bindings: open the window, show the target card, star your target.
- Battlegrounds: your team is recorded like any other group. Targets there aren't
  recorded, and anyone the game hides is skipped.
- Settings (gear in the window, or Options > AddOns): how long to keep players, keeping
  targets and whispers in the log, the minimap button, and Delete all data.
- Search: one box finds players by name (first or surname), earlier names, guild, place,
  class or note. Forgives typos and missing letters, ranks the best matches first,
  highlights what matched, and suggests close names when nothing matches.
- Tick players to select them: click a row, Shift+click for a range, "Select all" for
  everyone in view, or "Select their group" on a grouped player.
- Copy players, one per line as `Full Name Player-xxxx-xxxxxxxx`: the
  selection from the footer, or one player from their row.
- Star anyone to keep them forever, with an optional note (up to 250 characters). Edit
  notes from the row; hover the note icon to read it. Unstarring someone with a note asks
  whether to keep it.
- The Starred tab lists everyone you've starred, with their notes.
- Calmer tooltips: they appear once the mouse rests, swap in place, sit beside the
  window and fade in and out.
- Old players are removed after 30 days, a few seconds after login. Starred players are
  always kept.
- "Save now" writes your data to disk straight away.
- Saved data with versioning, ready for the features to come.
- `/wwt check`: a quick report of what the game gives the addon, including a name test.
- `/wwt help` lists the commands.
