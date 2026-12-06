# Changelog

## 0.8.1

- Alert sounds now ship inside the addon (`Media/Sounds/`) instead of relying on
  a parallel `WarsongWatchSounds` folder. They play on the Master channel so
  they follow the master volume rather than the effects slider.
- The sounds are Spy's, credited in `Media/Sounds/ATTRIBUTION.md`; the MIT
  license covers the code, not those audio files.

## 0.8.0

- The “player seen” alert is now floating text over the world instead of a
  panel: a kind-colored icon and title, the player's name large and in their
  class color, and guild/location underneath, held together by heavy text
  shadows. It fades in and still fades out after five seconds.
- Custom alert sounds, with a per-event picker in Settings: the imported Spy
  sounds, client SoundKits, or Off. Each event tries
  `Interface/AddOns/WarsongWatchSounds/<event>.ogg` (then `.mp3`) and falls back
  to its SoundKit, so a missing file never silences an alert. Sounds survive
  addon updates and are not bundled. `scripts/import-spy-sounds.sh` copies
  Spy's sounds into that folder.
- The class picker in Add/Edit now has a solid dark background and text
  shadows; some UI skins made the old backdrop nearly transparent.
- Removed the redundant “Open Warsong Watch” button from Settings. It toggled
  the window closed because Settings already lives in that window.

## 0.7.1

- Fixed the "attempt to compare local 'first' (a secret string value, while
  execution tainted by 'WarsongWatch')" error when a nameplate was read from a
  tainted path. `UnitFullName` now rejects a secret name before any comparison;
  `JoinSurname` and `NormalizeName` use the same order.

## 0.7.0

- Settings moved into the main window. The Game Menu → Options → AddOns page
  is now a title, a short description and an “Open Warsong Watch settings”
  button; the real controls are the new **Settings** tab in the main window.
  `/ww settings` and the minimap right-click open that tab.
- Kill on Sight and Guilds lists have column headers (Level, Name, Guild,
  Reasons, Last seen, Where; Name, Reasons, Added).
- The enemies list has a **Guild column** option, off by default. With it off,
  the name gets the guild’s width; with it on, the guild only takes the space
  the name does not need.
- “Targeting you” alerts stay local (chat line, sound, popup). They are no
  longer sent to party/raid, guild or channel announcements.

## 0.6.1

- Custom-channel announcements are rate-limited to one post every 20 seconds
  per channel, and the limit is checked again at send time. Extra alerts stay
  local instead of earning “The number of messages that can be sent to this
  channel is limited”. This stays under the server's rolling channel throttle;
  queued channel posts still expire after 30 seconds.

## 0.6.0

- Announcements now call the client's chat API directly. On Forever the global
  `SendChatMessage` is only a deprecated fallback, and a send through a local,
  a `pcall` or that wrapper can be refused as an anonymous/insecure caller.
- Guild and custom-channel chat need a hardware event on Forever (measured in
  game, open world and combat). Both are held and sent on the player's next key
  press. The keyboard listener is armed at load and stays armed, because
  `EnableKeyboard`/`SetPropagateKeyboardInput` are protected in combat; it lets
  the keys through, so movement and abilities keep working.
- Party/raid announcements are sent directly. During a chat-messaging lockdown
  (encounter, M+, rated PvP, restricted instance map) they are queued and sent
  once it lifts. Held alerts expire after 30s instead of arriving stale, and
  `/ww debug` lists a pending announcement queue.
- Enemies window options: class icons, class-colored row backgrounds, TGT/KOS/
  GLD row markers, level colors by difficulty, outline text, window scale and
  width. The window can be dragged by its title bar and resized from the
  bottom-right corner; size, scale and position are saved. The name and guild
  columns trim to the window width, so a wider window shows more of each name.
- Kill-on-Sight rows no longer wrap into the next row: last-seen time and
  location are separate columns, long names/guilds/reasons are trimmed with an
  ellipsis, and the “added by” text moved to the tooltip. Watched-guild rows
  get the same trimming.
- A Kill-on-Sight target, watched guild member or any enemy alert reopens the
  enemies window if it was closed (“Reopen on new sightings”; on by default).
- Fixed the window getting stuck on the cursor when combat started during a
  drag: movement and resizing no longer use the protected `StartMoving`/
  `StartSizing`; a drag that runs into combat simply stops, and deferred
  show/hide/size changes are retried until the lockdown lifts.

## 0.5.2

- Right-clicking a player target now includes a Warsong Watch section with
  “Add to Kill on Sight” (or “Edit Kill on Sight” if the player is already
  listed). It uses the game's unit menu, so it works on target/focus and other
  player unit frames; class, level and guild fill in when available.


## 0.5.1

- The floating enemies window is smaller by default (300×350), with a thinner
  flat red border and a more transparent dark background for a cleaner look.
  Existing v0.5.0 windows using the old 340×420 default are resized once.
- Rows use lighter alternating backgrounds and shorter name/guild labels; the
  full values remain in the tooltip.


## 0.5.0

- Sightings now sync. When a guildmate sees a Kill-on-Sight target or watched
  guild member, their guild, class, level, last-seen time and location update
  everyone's list. Observations are merge-only, rate-limited, and ignored by
  older clients; they cannot overwrite reasons, the adder or a removal.
- The Kill-on-Sight list shows a last-seen column and tooltip (time, who saw
  them, location), and a sighting fills in the target's guild/class/level even
  when the name was added by hand. Guild tooltips include the last member and
  where. Adding a KOS entry seeds it from the encounter record when available.
- New floating Enemies window, shown by default and toggled with
  `/ww enemies` or options: nearby enemies plus KOS names seen in the last 15
  minutes, including sightings shared by guildmates. Click a name to target
  (secure `/targetexact` macro); right-click opens the Kill-on-Sight/guild menu.
  The Encounters tab uses the same right-click menu.
- Per-event alert settings for Kill on Sight, watched guild, any enemy, stealth
  and targeting you: chat line, sound and popup each have their own checkbox.
  Stealth warnings follow Stealth/Vanish/Shadowmeld/Prowl casts; targeting-you
  warnings use the enemy's target token. Optional pause while on a flight
  path/taxi.
- Announcements can go to party/raid, guild chat, or a custom channel. Enemy
  sightings announce KOS-only by default; "All enemies" includes ordinary
  players. Forever blocks addon posts in public channels, so a channel
  announcement is put in the chat box for Enter.
- The blocked-action report only prints refusals naming Warsong Watch. Other
  addons' refusals (including OpenMap's `SetPassThroughButtons`) stay in
  `/ww debug` under "blocked elsewhere" instead of being echoed to chat.
- Options panel now has an alert matrix, announcement destinations, a show/hide
  toggle for the enemies window, and a test-alert button.
- The enemies window defers show/hide and dragging during combat (secure
  buttons), registers one click action per row, and only records sightings for
  units actually visible around you; focused/targeted players in another zone
  no longer refresh the list with your own location. Hidden windows no longer
  rebuild every tab twice a second.


## 0.4.2

- Releases are announced on the guild Discord. The release workflow posts an
  embed with the version, the matching CHANGELOG section and a direct download
  link, using the `DISCORD_WEBHOOK` repository secret (skipped when unset).


## 0.4.1

- Only the player who added a record can remove it. The row's × and
  right-click remove, and the dialog's Remove button, are hidden for everyone
  else, and an attempt says who added it. Synced tombstones are checked the
  same way: a delete from anyone but the adder is dropped, so a guildmate's
  list entry cannot be removed remotely either. Records from older builds with
  no recorded adder stay removable so nothing gets stuck.


## 0.4.0

- Class picker in the add/edit dialog: a dropdown of the client's classes with
  their class icons, so a player added by name can be given a class by hand.
  The target's class still fills it in when you add your current target;
  "Unknown" clears it. Class, level and location are all shown under the name.


## 0.3.5

- Fixes the "ADDON_ACTION_FORBIDDEN SetRaidTarget" popup on `/tm` macros.
  `taint.log` showed the macro dispatch (RunMacroText -> EditBox:SendText ->
  ImportAllListsToHash) reading the global `SlashCmdList`, tainted by this
  addon's `SlashCmdList = SlashCmdList or {}` assignment; every command in a
  macro then counted as tainted, and `/tm`'s protected `SetRaidTarget` was
  refused and blamed on WarsongWatch. The global is no longer reassigned, only
  the `WARSONGWATCH` key is added.
- The entry dialog is no longer listed in `UISpecialFrames`: `CloseSpecialWindows`
  reads those named globals inside `securecall`, and this addon's frame tainted
  it (same taint.log run, `UIParentPanelManager:1109`). ESC still closes the
  dialog from its edit boxes.


## 0.3.4

- The macro / TargetUnit trace is recorded on the next frame instead of inside
  the secure macro dispatch. Nothing of ours now runs synchronously in the
  click-to-mark path, so a `/tm` macro's `SetRaidTarget` cannot be tainted by
  the tracer.
- `/ww debug` says when a refusal is a taint finding and how to capture the
  origin with `/console taintLog 2`.


## 0.3.3

- Diagnostics for the client's "blocked from an action only available to the
  Blizzard UI" popup: the addon now records every ADDON_ACTION_BLOCKED /
  ADDON_ACTION_FORBIDDEN / MACRO_ACTION_* the client fires, prints the first
  occurrence of each, and `/ww debug` lists them with the macro / TargetUnit
  that ran just before, plus detection state and active client restrictions.


## 0.3.2

- `/ww` now toggles the main window, exactly like the "Open Warsong Watch"
  button in options. `/ww show` opens it, `/ww settings` opens options.


## 0.3.1

- `/ww` opens the main window; `/ww settings` (or `/ww options`) opens the
  options panel; `/ww toggle` toggles, `/ww show` is an alias for open.


## 0.3.0

- Automatic detection from nameplates, target, focus and mouseover; secret
  battleground values are skipped.
- Seen records: class, level, guild, faction, race, first/last seen, times seen,
  zone, wins/losses and the character that saw them.
- Encounters tab: Today / 7 days / All filters, search, add to Kill on Sight,
  remove, tooltips.
- KOS and guild entries get local last-seen / seen-by when detected.
- Alerts: chat line, sound and popup (options), 5-minute cooldown per name/guild.
- Wins from PARTY_KILL (our killing blow or pet); losses from the death recap.

## 0.2.0

- Live sync: guild-pinned broadcast by default, party/raid and named peers as options.
- HELLO/DIFF catch-up by server time, per-author sequence, tombstones, reasons,
  added-by and guild name.
- Bulk diffs compressed with the client's Deflate + Base64, split and reassembled;
  plain fallback when compression is unavailable or not smaller.
- Four message prefixes for broadcast (40 burst, then ~4/s); whispers for peers.
- No channel and no default channel name; guild sync pauses outside the pinned guild.
- Sync tab: on/off, sync guild, mode, peers, status, sync now; 1 s status refresh.
- Added-at timestamps travel with records (`a=`), so synced rows show how long
  ago the player was added; older records fall back to the last change time.
- Player class and level captured from the target, shown in the list/tooltip and
  carried in sync records (validated on receipt; secret values skipped).
- KOS entries record the location where they were added: mapID when the client
  resolves one, otherwise the zone/instance name (`GetRealZoneText`,
  `GetInstanceInfo`). Shown in the row meta, tooltip and edit dialog; synced as
  `m=` or `z=`.


## 0.1.0

- Main window with Encounters / Kill on Sight / Guilds / Sync tabs.
- Minimap horn button (left: open, right: options); no slash commands.
- Options panel under Game Menu → Options → AddOns.
- Kill-on-sight list and guild watch: add by name or target, edit, remove.
- Reason picker as toggle chips (selected is red with a check; click again to remove).
- Private notes, class colors, tooltips, search, counts.
