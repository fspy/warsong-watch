# Warsong Watch

Kill-on-sight list, guild watch and live sync for **World of Warcraft: Forever**
(Interface 16001), built for the Warsong Legacy guild.

> Status: `0.3.0` — list, guilds, live sync, automatic detection and recent
> encounters. Seen data is local for now; map pins and seen sync are next.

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

- Click the **horn** on the minimap. `/ww` toggles the window (same as Open Warsong Watch); `/ww settings` opens settings.
- Right-click the horn, or use Game Menu → Options → AddOns → Warsong Watch for
  settings.
- **Kill on Sight**: add a name, use your current target, pick reasons with the
  toggle chips, save. Class and level are captured from your target (secret
  values are skipped); adding a name by hand, the **Class** dropdown lets you
  pick it from the client's classes with their class icons ("Unknown" clears
  it). Both are shown in the list, tooltip and synced records. The
  location where you added them is recorded too — map when available, zone or
  instance name otherwise — shown next to who added them and synced. Click a row to edit; right-click or × to remove.
- **Encounters**: enemies seen on nameplates/target/focus/mouseover appear here
  with class, level, guild, last seen, times seen, wins/losses, zone and who saw
  them. Filters Today / 7 days / All; click to add to Kill on Sight.
- **Guilds**: add a guild by name or from your target's guild.
- **Sync**: on/off, sync guild (default Warsong Legacy), mode (guild /
  party-raid / named peers), peer names, status and “Sync now”.
  Guild broadcast goes to every guild member running Warsong Watch; it pauses
  when you are not in the sync guild. There is no channel and no default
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
every one of those events, prints the first occurrence, and `/ww debug` lists
them with the macro text and `TargetUnit` call that ran just before, so a
report says which protected function was refused. For the full chain, run
`/console taintLog 2`, reproduce, and read
`World of Warcraft/_forever_/Logs/taint.log`.

## Roadmap

- [x] Window, minimap button, options panel, no slash commands
- [x] Kill-on-sight list and guild watch, reasons, private notes
- [x] Live sync: guild-pinned broadcast, party/raid, named peers; class, level,
      added-at and location travel with records
- [x] Automatic detection and recent encounters (nameplates, target, focus,
      mouseover; Forever has no combat-log payload)
- [x] Last seen / seen by on detected players (local)
- [x] Alerts: chat, sound, popup
- [ ] Seen-data sync, optional map pins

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
