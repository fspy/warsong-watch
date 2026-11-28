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
  values are skipped) and shown in the list, tooltip and synced records. The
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
- Notes are private and never leave your client.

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
- `scripts/package.sh [tag]` — build `dist/WarsongWatch-<tag>-forever.zip` and
  `dist/release.json`. The tag defaults to the TOC version; `0.3.0-beta.2`
  works for a beta.
- `scripts/serve.sh [port]` — serve `dist/` for a local “Install from URL”.

WoWUp:

- **Stable**: Addons → Install from URL → `https://github.com/fspy/warsong-watch`;
  it picks the latest stable tagged release.
- **Beta**: WoWUp's GitHub provider uses the client-wide default channel and
  ignores prereleases on Stable. Change WoWUp's default channel to Beta, or
  install the beta zip from the release page / local serve URL (direct zip
  installs do not update).
- Remove a `deploy.sh` copy with `uninstall.sh` before letting WoWUp manage the
  addon; otherwise WoWUp sees an unmatched manual install.

**WoWUp channel labels (GitHub sources).** WoWUp takes the addon's channel from
the client-wide default channel (`installation.defaultAddonChannelType`) and
disables per-addon channel changes for GitHub. A stable release can therefore be
labelled “Beta” if the default channel was switched to Beta to see a prerelease.
Set the default back to **Stable** and reinstall/refresh the addon; the release
itself carries `prerelease: false`. For true per-addon channels, publish to
Wago or CurseForge. If your WoWUp build exposes no installation-wide default
channel selector either, GitHub prereleases cannot be selected at all: use the
direct beta zip / local `scripts/serve.sh` URL, or move beta distribution to
Wago/CurseForge where channels are per addon.

CI runs on every push and pull request:

- `luac5.1 -p` on every Lua file
- TOC version format (`X.Y.Z`) and every TOC file exists
- the UI smoke test

## Releasing

Releases are tag-driven; the TOC carries the base version.

**Stable**

```
git tag vX.Y.Z
git push origin vX.Y.Z
```

**Beta (testers)**

```
git tag vX.Y.Z-beta.1
git push origin vX.Y.Z-beta.1
```

A tag containing `-` is published as a **prerelease** and is not marked latest.
In WoWUp, switch the addon channel to **Beta** to see it; stable users stay on
the last `vX.Y.Z` release.

The workflow checks that the tag's base (`X.Y.Z`) matches `## Version:` in the
TOC, builds `WarsongWatch-<tag>-forever.zip` containing `WarsongWatch/`, writes
the matching `release.json`, and attaches only those two assets. The beta zip
name includes `-beta.N`, so WoWUp sees it as a distinct version.

## License

MIT. See [LICENSE](LICENSE).
