# WW Chat Probe

A temporary, standalone addon for measuring which chat sends WoW Forever accepts
from addon code. It is **not part of Warsong Watch** and is never packaged
(`tools/` is excluded from the zip).

The question it answers, for each chat type:

| Context | What it means |
| --- | --- |
| `update` | sent from a frame `OnUpdate` — **no hardware event** |
| `timer` | sent from a `C_Timer` callback — **no hardware event** |
| `key` | sent from the `OnKeyDown` of a keyboard-enabled frame — hardware event |
| `mouse` | sent from `OnMouseDown` on the probe box — hardware event |
| `anyclick` | sent from the `OnMouseDown` of a full-screen frame — hardware event |

The important comparison is `update`/`timer` (what an automatic addon can do on
its own) against `key`/`mouse` (what it can do after the player's input). The
`anyclick` test is the mechanism a MessageQueue-style autosender would use.

## Install

```bash
scripts/deploy-probe.sh
```

or copy `tools/chatprobe/` to
`World of Warcraft/_forever_/Interface/AddOns/WWChatProbe/`, then `/reload`.
Remove it with `scripts/deploy-probe.sh --remove`.

The addon prints `[WWP] loaded` and registers `/wwprobe`.

## Test procedure

Run these in the open world, out of combat, in a guild and in a group. Every
message is prefixed `[WWP]`; guild/party/raid members will see it.

```
/wwprobe status
/wwprobe update guild        <- critical: our announcement queue uses OnUpdate
/wwprobe timer guild         <- reproduces the report's C_Timer test
/wwprobe key guild           <- then press any key
/wwprobe mouse guild         <- then click the probe box
/wwprobe update party
/wwprobe timer party
/wwprobe key party
/wwprobe update raid         <- if you can be in a raid
/wwprobe key channel:WARSONGLEGACY   <- a real custom channel you have joined
/wwprobe anyclick channel:WARSONGLEGACY
```

Then repeat the hardware tests in combat and inside a dungeon/encounter, when
`/wwprobe status` says `chat lockdown: true`:

```
/wwprobe status              <- should show combat/lockdown state
/wwprobe key guild           <- run before pulling, then press a key in combat
/wwprobe mouse guild
```

Keyboard capture is protected in combat (`EnableKeyboard` / `SetPropagateKeyboardInput`
cannot be called then), so the in-combat key test only works if the listener was
armed before combat. Out of combat, the probe sets
`SetPropagateKeyboardInput(true)` so keys should still reach the game; if your
character stops responding to keys while the probe is armed, use the game menu
to reload and report that.

## Reading the result

For each send the probe prints:

- `sending <label> (lockdown=false, combat=false)`
- `BLOCKED (n block event(s))` when the client fired
  `ADDON_ACTION_BLOCKED`/`FORBIDDEN` naming `WWChatProbe` within 2s, or
  `no block event in 2s`.
- `delivered back: CHAT_MSG_* — [WWP] ...` when the client echoes the message
  back to the sender. A missing echo is not proof of failure (the sender is not
  always sent their own channel/chat line); the block event is the signal.

Record the results:

| Context | GUILD | PARTY | RAID | CHANNEL |
| --- | --- | --- | --- | --- |
| `timer` (no HW) | | | | |
| `update` (no HW) | | | | |
| `key` (HW) | | | | |
| `mouse` (HW) | | | | |
| `anyclick` (HW) | | | | |

Also note the `InChatMessagingLockdown` / combat state at the time, and any
`block event: ... (UNKNOWN())` line. `UNKNOWN()` is the anonymous-caller name
the client reports, not the chat type; the probe prints the label before the
send so the order identifies which attempt was refused.

## Observed on 2026-11-30 (Forever 1.60.1)

- `/wwprobe key guild` worked, including in combat when the listener was armed
  before combat.
- No other guild test got a guild line out: `update`, `timer`, `mouse` and
  `anyclick` all failed for GUILD. (Mouse tests are therefore not a usable
  hardware-event source here; keyboard is.)
- The channel tests were not concluded in that session.

Consequence for Warsong Watch: guild announcements are queued and sent from an
always-armed keyboard listener (`SetPropagateKeyboardInput(true)`), which is why
the listener is enabled at load and never disabled.

## Why this exists

A PT-BR report measured, via `C_Timer.After`, that PARTY and WHISPER pass but
GUILD, CHANNEL, SAY, YELL and EMOTE are blocked without input, which contradicts
the wiki's hardware-event list (only SAY/YELL/CHANNEL). Attune's source also
treats a deferred GUILD send as blocked. The open questions this probe answers
are:

1. Is GUILD really blocked from `OnUpdate` too, or only from `C_Timer`?
2. Does a keypress/mousedown from addon code provide the hardware event GUILD
   needs?
3. Does the `anyclick` pump work on Forever, and is the click eaten?
4. Is RAID allowed like PARTY?
5. Does a real custom channel behave like channel id 1?
