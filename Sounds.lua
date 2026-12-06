-- Warsong Watch: alert sounds.
--
-- Each alert kind picks an entry from this library (settings → Alerts → Sound).
-- File entries look in Interface\AddOns\WarsongWatchSounds\ first, then the
-- addon's Media\Sounds\ folder, then fall back to the event's client SoundKit.
-- The external folder survives addon updates (the same trick Spy uses).

local ADDON, NS = ...
local Sounds = {}
NS.Sounds = Sounds

local OVERRIDE_FOLDER = "Interface\\AddOns\\WarsongWatchSounds\\"
local BUNDLED_FOLDER = "Interface\\AddOns\\WarsongWatch\\Media\\Sounds\\"
local CHANNEL = "SFX"

-- SoundKit names verified on the Forever client. Used when the selected file
-- is missing and as the per-event fallback.
local DEFAULT_KIT = {
	kos = "RAID_WARNING",
	guild = "IG_QUEST_LIST_COMPLETE",
	enemy = "IG_MAINMENU_OPTION_CHECKBOX_ON",
	stealth = "INTERFACE_SOUND_LOST_TARGET_UNIT",
	targeting = "RAID_WARNING",
}

-- The picker's choices. `file` is a base name in WarsongWatchSounds; the
-- import script fills kos/guild/enemy/stealth/targeting from Spy.
local LIBRARY = {
	{ key = "file-kos", label = "KOS sound", file = "kos" },
	{ key = "file-guild", label = "Guild sound", file = "guild" },
	{ key = "file-enemy", label = "Enemy sound", file = "enemy" },
	{ key = "file-stealth", label = "Stealth sound", file = "stealth" },
	{ key = "file-targeting", label = "Targeting sound", file = "targeting" },
	{ key = "kit-warning", label = "Raid warning", kit = "RAID_WARNING" },
	{ key = "kit-ready", label = "Ready check", kit = "READY_CHECK" },
	{ key = "kit-quest", label = "Quest complete", kit = "IG_QUEST_LIST_COMPLETE" },
	{ key = "kit-tell", label = "Whisper", kit = "TELL_MESSAGE" },
	{ key = "kit-click", label = "Click", kit = "IG_MAINMENU_OPTION_CHECKBOX_ON" },
	{ key = "kit-lost", label = "Target lost", kit = "INTERFACE_SOUND_LOST_TARGET_UNIT" },
}

local byKey = {}
for _, entry in ipairs(LIBRARY) do
	byKey[entry.key] = entry
end

Sounds.Defaults = {
	kos = "file-kos",
	guild = "file-guild",
	enemy = "file-enemy",
	stealth = "file-stealth",
	targeting = "file-targeting",
}

function Sounds:Library()
	return LIBRARY
end

function Sounds:Entry(key)
	return byKey[key]
end

function Sounds:DefaultKey(kind)
	return self.Defaults[kind]
end

local function tryFile(path)
	if not (PlaySoundFile and path) then
		return false
	end
	local ok, willPlay = pcall(PlaySoundFile, path, CHANNEL)
	return ok and willPlay == true
end

local function tryKit(name)
	local kit = SOUNDKIT and name and SOUNDKIT[name]
	if not kit then
		return false
	end
	local ok = pcall(PlaySound, kit)
	return ok
end

function Sounds:PlayFile(base)
	if type(base) ~= "string" or base == "" then
		return false
	end
	return tryFile(OVERRIDE_FOLDER .. base .. ".ogg")
		or tryFile(OVERRIDE_FOLDER .. base .. ".mp3")
		or tryFile(BUNDLED_FOLDER .. base .. ".ogg")
		or tryFile(BUNDLED_FOLDER .. base .. ".mp3")
end

function Sounds:PlayKey(key)
	local entry = byKey[key]
	if not entry then
		return false
	end
	if entry.file then
		return self:PlayFile(entry.file)
	end
	if entry.kit then
		return tryKit(entry.kit)
	end
	return false
end

function Sounds:PlayDefault(kind)
	return tryKit(DEFAULT_KIT[kind] or "IG_MAINMENU_OPTION_CHECKBOX_ON")
end

-- Resolve the event's chosen sound, falling back to its SoundKit so an alert is
-- never silent just because a custom file was removed.
function Sounds:PlayFor(kind)
	local options = NS.db and NS.db.options
	local key = options and options.soundFiles and options.soundFiles[kind]
	key = key or self.Defaults[kind]
	if key and self:PlayKey(key) then
		return true
	end
	return self:PlayDefault(kind)
end
