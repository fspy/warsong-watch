# Warsong Watch

Kill-on-sight list, guild watch and live sync for **World of Warcraft: Forever**
(Interface 16001), built for the Warsong Legacy guild.

> Status: `0.8.0` — list, guilds, live sync, synced sightings, a floating
> enemies window with display options and saved size, configurable
> alerts/announcements, and a redesigned alert card with custom sounds.

## Install

**Manual**

Copy the `WarsongWatch` folder into:

```
World of Warcraft/_forever_/Interface/AddOns/
```

**WoWUp**

Install from the **repository URL**, not a direct zip URL:

1. Open WoWUp → Addons → **Install from URL**.
2. Paste `https://github.com/fspy/warsong-watch`.

WoWUp's GitHub provider needs a tagged release with a packaged zip. Each release
ships:

- `WarsongWatch-<version>-forever.zip` — the addon, `WarsongWatch/` at the zip root
- `release.json` — tells WowUp the zip is the `forever` flavor for interface 16001

The `-forever` suffix is what WowUp matches for the Forever client; without it
(or without `release.json`) the asset is reported as missing. A **direct zip
URL** also installs, but WowUp marks it ignored and will not update it.

> WoWUp's GitHub provider uses the asset filename as the “latest version” string,
> while the game and the installed addon use `## Version` from the TOC. For the
> cleanest version display and auto-update, publish the same zip to Wago or
> CurseForge and add the project IDs to the TOC.

Manual download: [latest release](https://github.com/fspy/warsong-watch/releases/latest).

## Using it

- Click the **horn** on the minimap. `/ww` toggles the window (same as the horn);
  `/ww enemies` toggles the floating enemies list; `/ww settings` opens settings.
- Right-click the horn, use `/ww settings`, or use the **Open Warsong Watch
  settings** button on Game Menu → Options → AddOns → Warsong Watch. Settings
  are the **Settings** tab in the main window.
- **Kill on Sight**: add a name, use your current target, pick reasons with the
  toggle chips, save. Class and level are captured from your target (secret
  values are skipped); adding a name by hand, the **Class** dropdown lets you
  pick it from the client's classes with their class icons ("Unknown" clears
  it). Both are shown in the list, tooltip and synced records. The
  location where you added them is recorded too — map when available, zone or
  instance name otherwise — shown in the tooltip and synced. Click a row to edit; right-click or × to remove.
  A sighting updates the row's guild/class/level and adds a last-seen column
  (time and location); guildmates' sightings arrive through sync, so the list
  stays current even when someone else sees the target. Right-clicking a player
  target/focus frame also has **Add to Kill on Sight** (or **Edit** if already
  listed).
- **Encounters**: enemies seen on nameplates/target/focus/mouseover appear here
  with class, level, guild, last seen, times seen, wins/losses, zone and who saw
  them. Filters Today / 7 days / All; click to add to Kill on Sight; right-click
  opens the same Kill-on-Sight/guild menu as the floating window.
- **Enemies list**: the floating window is shown by default and shows enemies
  currently around plus KOS names seen in the last 15 minutes (including
  sightings shared by guildmates).
  Click a name to target it; right-click to add/edit Kill on Sight, watch the
  guild, or remove it from encounters. Drag the title bar to move it; drag the
  bottom-right corner to resize. Class icons, class-colored row backgrounds,
  TGT/KOS/GLD markers, level colors, outline text, the guild column (off by
  default), window scale and width are set in **Enemies window** in Settings.
  It remembers its position and size, can be hidden from options or with
  `/ww enemies`, and reopens on a new KOS/watched-guild/any-enemy alert
  (“Reopen on new sightings”, on by default).
- **Guilds**: add a guild by name or from your target's guild. Last-seen member,
  time and location are shown in the tooltip.
- **Alerts**: choose per event (Kill on Sight, watched guild, any enemy, stealth,
  targeting you) whether to show a chat line, play a sound and show a popup.
  The popup is floating text with a kind-colored icon and title, the player's
  name in their class color, and guild/location underneath (heavy shadows, no
  panel). Stealth warnings use the
  enemy's Stealth/Vanish/Shadowmeld/Prowl cast; “targeting you” uses the enemy's
  target token within nameplate range and stays local — it is not announced to
  party, guild or a channel. An option pauses alerts while you are on a flight
  path/taxi.
- **Alert sounds**: click the sound name on an alert row in Settings to pick its
  sound per event — the imported Spy sounds, client SoundKits, or Off. To use
  your own, put `kos`, `guild`, `enemy`, `stealth` or `targeting` `.ogg` (or
  `.mp3`) files in `Interface/AddOns/WarsongWatchSounds/`; the file for an event
  replaces that event's entry. If a chosen file is missing, the event falls back
  to a client SoundKit instead of going silent. `scripts/import-spy-sounds.sh`
  copies Spy's sounds into that folder for a local install.
- **Announcements**: send short alerts to party/raid, guild chat, or a custom
  channel. Enemy sightings default to KOS-only; choose All enemies to include
  ordinary players. Forever refuses addon guild and custom-channel posts without
  a hardware event, so both are held and sent on your next key press (the
  keyboard is armed before combat). Party and raid are automatic; channel posts
  are spaced 20 seconds apart to avoid the server's channel throttle.
- **Sync**: on/off, sync guild (default Warsong Legacy), mode (guild /
  party-raid / named peers), peer names, status and “Sync now”. Sightings of
  KOS names and watched-guild members are shared as merge-only observations,
  so last-seen time/location and the target's guild/class/level update for
  everyone without overwriting list edits or removals.
  Guild broadcast goes to every guild member running Warsong Watch; it pauses
  when you are not in the sync guild. Sync itself has no channel and no default
  channel name.
- **Removal is limited to the player who added a record.** Everyone else sees
  the entry without the × / right-click remove, and the dialog hides Remove;
  a synced delete from anyone but the adder is ignored, so a guildmate's list
  cannot be removed remotely. Records from older builds with no recorded adder
  stay removable so nothing gets stuck.
- Notes are private and never leave your client.
- `/ww debug` prints client diagnostics: active addon restrictions, detection
  state, and any action the client refused for this addon.

## “Blocked from an action only available to the Blizzard UI”

The client fires that popup (ADDON_ACTION_BLOCKED / ADDON_ACTION_FORBIDDEN)
when code running as an addon calls a protected function. The addon records
those events, but only prints a chat line when the refusal names Warsong Watch
itself. Refusals from other addons stay in `/ww debug` under “blocked
elsewhere”, so they no longer look like Warsong Watch errors.

The `SetPassThroughButtons` refusal while opening the world map or quest log is
an OpenMap bug, not Warsong Watch: OpenMap's own changelog lists it as fixed in
v0.8.15. If it persists, update OpenMap and fully restart the client; `/ww
debug` will still show it under the other-addon section. For the full taint
chain, run `/console taintLog 2`, reproduce, and read
`World of Warcraft/_forever_/Logs/taint.log`.

## Roadmap

- [x] Window, minimap button, options panel, no slash commands
- [x] Kill-on-sight list and guild watch, reasons, private notes
- [x] Live sync: guild-pinned broadcast, party/raid, named peers; class, level,
      added-at and location travel with records
- [x] Automatic detection and recent encounters (nameplates, target, focus,
      mouseover; Forever has no combat-log payload)
- [x] Last seen / seen by on detected players
- [x] Alerts: per-event chat, sound, popup; stealth and targeting warnings; taxi pause
- [x] Synced sightings: last seen, location, guild, class and level
- [x] Floating enemies window and shared right-click Kill-on-Sight menu
- [x] Enemies window display options, saved size/scale, resize and auto-reopen
- [x] Announcements to party/raid, guild and a custom channel (key-press queued)
- [x] Settings inside the main window; KOS/Guild column headers
- [x] Prettier “player seen” alert popup with class/kind styling
- [x] Custom per-event alert sounds, with a Spy import script

## Development

The repo lives outside the game (for example `~/code/warsong-watch`); the copy
under `Interface/AddOns` belongs to WoWUp. The UI smoke test stubs the WoW
widget API so the list/dialog logic can run outside the game:

```
lua5.1 tools/smoke.lua
```

Local workflow:

- `scripts/deploy.sh [AddOns path]` — copy the working tree into AddOns for a
  manual in-game test.
- `scripts/import-spy-sounds.sh [AddOns path]` — copy Spy's alert sounds into
  `AddOns/WarsongWatchSounds/` (outside this repo; Spy is All Rights Reserved).
- `scripts/uninstall.sh [AddOns path]` — remove that copy before WoWUp installs
  or updates.
- `scripts/package.sh [version]` — build `dist/WarsongWatch-<version>-forever.zip`
  and `dist/release.json`. The version defaults to the TOC version and must
  match it.
- `scripts/serve.sh [port]` — serve `dist/` for a local “Install from URL”.

WoWUp:

- Addons → Install from URL → `https://github.com/fspy/warsong-watch`; it picks
  the newest tagged release.
- Remove a `deploy.sh` copy with `uninstall.sh` before letting WoWUp manage the
  addon; otherwise WoWUp sees an unmatched manual install.
- Every tag is a normal/latest release. There is no separate GitHub beta channel
  (WoWUp's GitHub provider has no per-addon channels); the `0.x` line is the
  testing line.

## Versioning

Everything below `v1.0.0` is the testing line. Tags are pushed as normal
releases and become the latest version everyone on WoWUp receives; testers just
update from the repo. `v1.0.0` marks the first stable release.

CI runs on every push and pull request:

- `luac5.1 -p` on every Lua file
- TOC version format (`X.Y.Z`) and every TOC file exists
- the UI smoke test

## Releasing

Releases are tag-driven; every tag is published as a normal/latest release.

```
git tag vX.Y.Z
git push origin vX.Y.Z
```

The workflow checks that the tag matches `## Version:` in the TOC, builds
`WarsongWatch-<version>-forever.zip` containing `WarsongWatch/`, writes the
matching `release.json`, and attaches only those two assets. No prereleases,
no channel switching.

It also announces the release on Discord: an embed with the version, that
version's CHANGELOG section and a direct download link. The webhook lives in
the `DISCORD_WEBHOOK` repository secret; without it the step is skipped:

```
gh secret set DISCORD_WEBHOOK --repo fspy/warsong-watch
```

## License

MIT. See [LICENSE](LICENSE).
