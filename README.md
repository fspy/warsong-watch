# Warsong Watch

Kill-on-sight list, guild watch and live sync for **World of Warcraft: Forever**
(Interface 16001), built for the Warsong Legacy guild.

> Status: `0.1.0` is the list UI, minimap button and options. Automatic
> detection and live sync are the next milestones.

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
  toggle chips, save. Click a row to edit; right-click or × to remove.
- **Guilds**: add a guild by name or from your target's guild.
- Notes are private and never leave your client.

## Roadmap

- [x] Window, minimap button, options panel, no slash commands
- [x] Kill-on-sight list and guild watch, reasons, private notes
- [ ] Automatic detection and recent encounters (nameplates, target, focus,
      mouseover; Forever has no combat-log payload)
- [ ] Live sync: party/raid/guild broadcast with 4 prefixes; whisper for named
      peers; channel HELLO for discovery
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
