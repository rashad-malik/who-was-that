# Maintaining Who Was That

## Install for development

Link the repo's addon folder into the Forever AddOns folder, so the game loads your working
copy. Run these **from the repo's root folder**. The AddOns path below is the default install
location; change it if your game is installed elsewhere.

In an **administrator** Command Prompt (not PowerShell; `mklink` is a cmd built-in):

```cmd
mklink /J "C:\Program Files (x86)\World of Warcraft\_forever_\Interface\AddOns\WhoWasThat" "%CD%\WhoWasThat"
```

From PowerShell the same thing is:

```powershell
New-Item -ItemType Junction -Path "C:\Program Files (x86)\World of Warcraft\_forever_\Interface\AddOns\WhoWasThat" -Target "$PWD\WhoWasThat"
```

After changing Lua files, `/reload` in game. After adding or renaming a file, restart the
game (the TOC is only read at start-up).

## Tests and lint

Needs Docker Desktop running. From the repo root:

```powershell
.\tools\test.ps1                 # API usage list, luacheck, busted: the same as CI
.\tools\test.ps1 -Only busted    # just the tests
.\tools\test.ps1 -Rebuild        # rebuild the Lua 5.1 image (first run builds it anyway)
```

### The API usage list

`tools/api_usage.txt` lists every Blizzard API, event and UI global we use. `.luacheckrc`
builds `Compat.lua`'s allowed globals from it, and gives no other addon file any game globals
at all, so luacheck fails if:

- `Compat.lua` uses something that isn't in the list, or
- any other file calls the game directly.

After editing the list, regenerate the in-game copy that `/wwt check` uses:

```powershell
.\tools\test.ps1 -Only usage   # tells you if it's stale
docker run --rm -v "${PWD}:/src" whowasthat-lua lua5.1 tools/check_usage.lua --write
```

To check the list against the Forever API reference locally, download its
[`docs/api.json`](https://github.com/Atraeau/WoW-Addons/blob/main/docs/api.json) and run:

```powershell
.\tools\test.ps1 -ApiJson C:\path\to\api.json
```

`tools/api_baseline.txt` holds the signatures we last checked against. After fixing a
change, refresh it with `lua tools/check_api.lua path/to/api.json --write-baseline`.

## Releasing

Releases are built and uploaded by GitHub Actions (`.github/workflows/release.yml`) when a
tag starting with `v` is pushed. It runs the same checks as CI first, then BigWigs packager
builds the zip and uploads it to CurseForge and to a GitHub release.

### One-time setup

1. Create the project on CurseForge (game: World of Warcraft, flavour: WoW Forever).
2. Put its project ID in the TOC: `## X-Curse-Project-ID: 123456`.
3. Create a CurseForge API token (CurseForge → My Profile → API Tokens) and add it to the
   repo: `gh secret set CF_API_KEY` (paste the token when asked).

The release fails early, with a clear message, if either the ID or the secret is missing,
instead of the packager quietly skipping the upload.

### Cutting a release

1. In `CHANGELOG.md`, rename `## Unreleased` to the new version, e.g. `## v0.2.0`, and
   start a new empty `## Unreleased` above it. The whole file is used as the changelog.
2. Commit, then tag and push:
   ```powershell
   git tag v0.2.0
   git push origin main v0.2.0
   ```
3. Watch it: `gh run watch`, or the repo's **Actions** tab on GitHub.
4. In the "Package and upload" log, check it says `Game version: 1.60.1` and that the zip
   name ends in `-forever`. Then check the file on the CurseForge project's **Files** page.

Use `-beta` or `-alpha` in the tag (`v0.2.0-beta1`) for test builds: CurseForge marks them
as beta or alpha releases.

To check what would be packaged without uploading anything, see the packager's `-d` option
(skip upload) in its README; the zip should contain only the `WhoWasThat` folder.

The packager is pinned to the v2.7.0 commit in `release.yml`. Older versions don't know WoW:
Forever, and a moving tag like `@v2` has filed Forever uploads as retail before. To update
it, pin the new release's commit and check the "Game version" line on the next release.

## After a game patch

1. Check the new interface number in game:
   `/run print((select(4, GetBuildInfo())))`
2. If it changed, update `## Interface:` in `WhoWasThat/WhoWasThat_Camelot.toc` (and the TOC
   test in `tests/toc_spec.lua`).
3. Run `/wwt check` in game. Anything missing shows in red; check the name test and the
   GUID tests still look right.
4. Read the weekly **API watch** issue on GitHub, if one was opened: it lists any API or
   event we use that has gone or changed, compared with the Forever API reference.
5. Fix things in `Compat.lua` (the only file that talks to the game), update
   `tools/api_usage.txt` if needed, run the tests, and release.

The API watch workflow (`.github/workflows/api-watch.yml`) runs every Monday and can be run
by hand from the Actions tab. After dealing with a change, refresh the saved signatures with
`lua tools/check_api.lua path/to/api.json --write-baseline` so the issue isn't raised again.

## Saved data

`WhoWasThatDB.version` is the saved data's version. To change its shape, add a new step to
`MIGRATIONS` in `Core/DB.lua` (never edit one that has shipped), bump `DB.VERSION`, and add
a test that loads data in the old shape. Data from a newer version than the addon knows is
left untouched, and nothing is recorded or edited until the addon is updated.

## TOC file name

The addon ships a single `WhoWasThat_Camelot.toc` ("Camelot" is Forever's game type):

- The Forever client prefers a `_Camelot` TOC.
- The retail client ignores it, so retail players never see the addon as "out of date".
- BigWigs packager (v2.7.0 and later) reads the `_Camelot` suffix as Forever, so uploads are
  filed under the right game version.

`## AllowLoadGameType: camelot` isn't needed: the suffix already does that job.

## How it works

| File | What it does |
|---|---|
| `Compat.lua` | The only file that talks to the game. Fix patches here. |
| `Locale/enUS.lua` | Every piece of text the player sees. |
| `Core/Names.lua` | Turns the game's name spellings into "First Last". |
| `Core/Signals.lua` | Tiny message bus between the core and the UI. |
| `Core/DB.lua` | Saved data shape, defaults and migrations. |
| `Core/Store.lua` | Recording players, sightings, group sessions, stars, notes, pruning. |
| `Core/Session.lua` | The This session list (targets and whispers), memory only. |
| `Core/Format.lua` | Text for the UI: days, times, "Rogue 26 · <Guild>". |
| `Core/ListModel.lua` | What the Log shows: filter, order, day headings. |
| `Core/Search.lua` | Fuzzy search: cached search text, ranking, typos, highlighting. |
| `Core/Recording.lua` | Whether we're recording or paused, and why. |
| `Core/Capture.lua` | Scans the group; records targets and whisperers. |
| `Core/Diagnostics.lua` | `/wwt check`. |
| `UI/Theme.lua` | Colours, fonts, flat buttons, chips, stars, dialogs. |
| `UI/Tips.lua` | Our tooltip: rest delay, swap in place, fade. Timings at the top. |
| `UI/ScrollList.lua` | Virtual list: ScrollBox, or our own fallback. |
| `UI/Rows.lua` | Day heading and player rows, hover details. |
| `UI/Window.lua` | The main window. |
| `UI/Card.lua` | The target card, including the paused notice. |
| `UI/MinimapButton.lua` | The minimap button (snaps to the edge after a drag). |
| `UI/Integrations.lua` | Addon compartment, right-click menus, key bindings. |
| `UI/SettingsPanel.lua` | The settings page (in the game's Settings, or its own window). |
| `Bindings.xml` | Key bindings; the game loads it by itself (not in the TOC). |
| `Core/Commands.lua` | `/wwt`. |
| `Core/Main.lua` | Start-up, recording state, pruning. Loaded last. |
| `Core/ApiUsage.lua` | Generated from `tools/api_usage.txt`. Don't edit by hand. |

Pure modules (`Names`, `DB`, `Store`, `Format`, `ListModel`, `Search`, `Selection`,
`CopyFormat`, `Recording`) take everything as arguments and are tested directly. The rest are tested against the fake game in
`tests/helpers/fake_wow.lua`.
