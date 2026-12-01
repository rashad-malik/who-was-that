# Changelog

## Unreleased

- Records the players you group with (party and raid): name, class, race, level and guild
  as seen at the time, and up to five recent sightings with place and time.
- Remembers earlier names when a player renames.
- The main window (`/wwt`) with the Log: newest first, split into days, with filters.
  Hover a player for full details and their GUID.
- Tick players to select them: click a row, Shift+click for a range, "Select all" for
  everyone in view, or "Select their group" on a grouped player.
- Copy players for a report, one per line as `Full Name Player-xxxx-xxxxxxxx`: the
  selection from the footer, or one player from their row.
- Old players are removed after 30 days, a few seconds after login. Starred players are
  always kept.
- "Save now" writes your data to disk straight away.
- Saved data with versioning, ready for the features to come.
- `/wwt check`: a quick report of what the game gives the addon, including a name test.
- `/wwt help` lists the commands.
