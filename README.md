# Warsong Watch

Kill-on-sight list, guild watch and live sync for **World of Warcraft: Forever**
(Interface 16001), built for the Warsong Legacy guild.

> Status: `0.2.0` — list, guilds, live sync (guild-pinned, no channel).
> Automatic detection and recent encounters are the next milestone.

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

- Click the **horn** on the minimap. No slash commands.
- Right-click the horn, or use Game Menu → Options → AddOns → Warsong Watch for
  settings.
- **Kill on Sight**: add a name, use your current target, pick reasons with the
  toggle chips, save. Class and level are captured from your target (secret
  values are skipped) and shown in the list, tooltip and synced records. The
  location where you added them is recorded too — map when available, zone or
  instance name otherwise — shown next to who added them and synced. Click a row to edit; right-click or × to remove.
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
- [ ] Automatic detection and recent encounters (nameplates, target, focus,
      mouseover; Forever has no combat-log payload)
- [ ] Last seen / seen by on detected players (local first, sync later)
- [ ] Alerts, tooltips, optional map pins

## Development

The repository root is the addon folder. The UI smoke test stubs the WoW widget
API so the list/dialog logic can run outside the game:

```
lua5.1 tools/smoke.lua
```

CI runs on every push and pull request:

- `luac5.1 -p` on every Lua file
- TOC version format (`X.Y.Z`) and every TOC file exists
- the UI smoke test

## Releasing

Releases are tag-driven and the zip is versioned from the TOC:

1. Bump `## Version:` in `WarsongWatch.toc`.
2. Commit.
3. Tag and push:

```
git tag vX.Y.Z
git push origin vX.Y.Z
```

The release workflow checks that the tag matches the TOC version, builds
`WarsongWatch-X.Y.Z-forever.zip` containing `WarsongWatch/`, writes the
`release.json` flavor metadata WowUp reads, and attaches only those two assets
to the GitHub release. Nothing is shipped without a matching tag.

## License

MIT. See [LICENSE](LICENSE).
