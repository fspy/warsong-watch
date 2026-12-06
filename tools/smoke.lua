-- Offline smoke test for Warsong Watch: stubs the WoW widget API, loads the
-- addon, fires ADDON_LOADED and exercises the list/guild UI paths.

local now = 1000
local timers = {}

local function widget(kind)
	local w = {
		kind = kind,
		shown = true,
		width = 200,
		height = 100,
		textValue = "",
		checked = false,
		scripts = {},
	}
	function w:SetSize(a, b) self.width, self.height = a, b end
	function w:SetWidth(a) self.width = a end
	function w:SetHeight(a) self.height = a end
	function w:GetWidth() return self.width end
	function w:GetHeight() return self.height end
	function w:SetPoint() end
	function w:ClearAllPoints() end
	function w:SetAllPoints() end
	function w:SetScript(name, fn) self.scripts[name] = fn end
	function w:GetScript(name) return self.scripts[name] end
	function w:HookScript(name, fn) self.scripts[name] = fn end
	function w:RegisterEvent(event)
		self.events = self.events or {}
		self.events[event] = true
	end
	function w:RegisterForClicks(...)
		self.clicks = { ... }
	end
	function w:RegisterForDrag() end
	function w:SetMovable() end
	function w:EnableMouse() end
	function w:EnableKeyboard() end
	function w:SetPropagateKeyboardInput() end
	function w:SetNormalTexture() end
	function w:SetHighlightTexture() end
	function w:SetPushedTexture() end
	function w:SetMinMaxValues() end
	function w:SetValueStep() end
	function w:SetObeyStepOnDrag() end
	function w:SetValue(value) self.value = value end
	function w:GetValue() return self.value end
	function w:SetFrameStrata() end
	function w:Raise() end
	function w:SetToplevel() end
	function w:SetClampedToScreen() end
	function w:StartMoving() end
	function w:StopMovingOrSizing() end
	function w:IsMoving() return false end
	function w:GetLeft() return 0 end
	function w:GetTop() return 0 end
	function w:SetScale(value) self.scale = value end
	function w:GetScale() return self.scale or 1 end
	function w:GetEffectiveScale() return self.scale or 1 end
	function w:GetCenter() return 500, 500 end
	function w:SetText(text) self.textValue = text or "" end
	function w:GetText() return self.textValue end
	function w:GetFont() return "Fonts\\FRIZQT__.TTF", 12, self.fontFlags or "" end
	function w:SetFont(path, size, flags) self.fontFlags = flags end
	function w:GetFontString() return self end
	function w:SetAlpha() end
	function w:SetChecked(value) self.checked = value and true or false end
	function w:GetChecked() return self.checked end
	function w:SetAutoFocus() end
	function w:SetMaxLetters() end
	function w:SetTextInsets() end
	function w:SetFocus() end
	function w:ClearFocus() end
	function w:HasFocus() return false end
	function w:HighlightText() end
	function w:Show() self.shown = true end
	function w:Hide() self.shown = false end
	function w:SetShown(value) self.shown = value and true or false end
	function w:IsShown() return self.shown end
	function w:GetPoint() return "CENTER", nil, nil, 0, 0 end
	function w:CreateTexture() return widget("Texture") end
	function w:CreateFontString() return widget("FontString") end
	function w:SetTexture() end
	function w:SetTexCoord() end
	function w:SetBlendMode() end
	function w:SetColorTexture() end
	function w:SetHighlightTexture() end
	function w:SetJustifyH() end
	function w:SetTextColor(r, g, b) self.color = { r, g, b } end
	function w:SetSpacing() end
	function w:SetScrollChild(child) self.scrollChild = child end
	function w:SetAttribute(name, value)
		self.attributes = self.attributes or {}
		self.attributes[name] = value
	end
	function w:GetAttribute(name)
		return self.attributes and self.attributes[name]
	end
	function w:SetFrameLevel(level) self.frameLevel = level end
	function w:GetFrameLevel() return self.frameLevel or 1 end
	function w:SetParent(parent) self.parent = parent end
	function w:GetParent() return self.parent end
	function w:SetBackdrop() end
	function w:SetResizeBounds() end
	return w
end

UIParent = widget("Frame")
UISpecialFrames = {}
SlashCmdList = {}
local slashTable = SlashCmdList
tinsert = table.insert
Minimap = widget("Frame")

local frames = {}
function CreateFrame(kind, name, parent, template)
	local frame = widget(kind)
	frame.parent = parent
	frame.template = template
	frames[#frames + 1] = frame
	if name then
		_G[name] = frame
	end
	return frame
end

local chatLines = {}
DEFAULT_CHAT_FRAME = {
	AddMessage = function(_, text)
		chatLines[#chatLines + 1] = text
		print(text)
	end,
}
local sentChat = {}
function SendChatMessage(message, chatType, language, channel)
	sentChat[#sentChat + 1] = {
		message = message,
		chatType = chatType,
		language = language,
		channel = channel,
	}
end
GameTooltip = {
	SetOwner = function() end,
	AddLine = function() end,
	SetText = function() end,
	Show = function() end,
	Hide = function() end,
}

function GetTime() return now end
function time() return 1700000000 end
function date(fmt) return "2026-11-27" end
function GetServerTime() return 1700000000 end

function UnitName(unit) return "Mage", "Spy" end
UnitNameUnmodified = function(unit) return "Mage", "Spy" end
function UnitClass(unit) return "Mage", "MAGE" end
function UnitLevel(unit) return 60 end
C_Map = {
	GetBestMapForUnit = function() return 1420 end,
	GetMapInfo = function(id) return { name = "Tanaris", mapID = id } end,
}
function GetRealZoneText() return "Tanaris" end
function GetInstanceInfo() return "The Deadmines" end
function GetGuildInfo(unit) return "Warsong Legacy" end
function UnitGUID(unit)
	if unit == "player" then return "Player-2" end
	return "Player-1"
end
function UnitExists(unit) return true end
function UnitIsPlayer(unit) return true end
function UnitIsEnemy(a, b) return true end
function UnitRace(unit) return "Human", "Human" end
function UnitFactionGroup(unit) return "Alliance" end
function GetPlayerInfoByGUID(guid)
	return "Human", "MAGE", 8, 1, "Alliance", "Mage", "Spy"
end
C_DeathRecap = {
	GetRecapEvents = function()
		return { { sourceGUID = "Enemy-1", sourceName = "Enemy" } }
	end,
}
SOUNDKIT = {
	IG_MAINMENU_OPTION_CHECKBOX_ON = 1,
	IG_QUEST_LIST_COMPLETE = 2,
	RAID_WARNING = 3,
	INTERFACE_SOUND_LOST_TARGET_UNIT = 4,
	READY_CHECK = 5,
	TELL_MESSAGE = 6,
}
local playedFiles, playedKits, playedChannels, availableFiles = {}, {}, {}, {}
function PlaySound(kit) playedKits[#playedKits + 1] = kit end
function PlaySoundFile(path, channel)
	if availableFiles[path] then
		playedFiles[#playedFiles + 1] = path
		playedChannels[#playedChannels + 1] = channel
		return true
	end
	return false
end
issecrettable = function() return false end
function UIFrameFadeOut() end

RAID_CLASS_COLORS = {
	MAGE = { r = 0.25, g = 0.78, b = 0.92 },
}

UNKNOWNOBJECT = "Unknown"
issecretvalue = function() return false end

C_Timer = {}
function C_Timer.After(delay, fn)
	timers[#timers + 1] = { at = now + delay, fn = fn }
end
function C_Timer.NewTicker(interval, fn)
	local ticker = { interval = interval, fn = fn, cancelled = false }
	function ticker:Cancel()
		self.cancelled = true
	end
	return ticker
end

C_ChatInfo = {
	RegisterAddonMessagePrefix = function() return true end,
	SendAddonMessage = function() return 0 end,
	InChatMessagingLockdown = function() return false end,
	SendChatMessage = function(message, chatType, language, channel)
		sentChat[#sentChat + 1] = {
			message = message,
			chatType = chatType,
			language = language,
			channel = channel,
		}
	end,
}
C_EncodingUtil = {
	CompressString = function(text) return text end,
	DecompressString = function(text) return text end,
	EncodeBase64 = function(text) return text end,
	DecodeBase64 = function(text) return text end,
}
function IsInGuild() return true end
function IsInGroup() return true end
function IsInRaid() return false end
function InCombatLockdown() return false end
function UnitIsUnit(left, right) return false end
function UnitIsVisible() return true end
function UnitOnTaxi() return false end
function GetChannelList() return nil end
function GetChannelName() return 0 end
function GetZoneText() return "Tanaris" end
function GetSubZoneText() return "" end
LOCALIZED_CLASS_NAMES_MALE = {
	MAGE = "MAGE",
	PRIEST = "PRIEST",
	WARRIOR = "WARRIOR",
}
CLASS_ICON_TCOORDS = {
	MAGE = { 0, 1, 0, 1 },
	PRIEST = { 0, 1, 0, 1 },
	WARRIOR = { 0, 1, 0, 1 },
}

Settings = {
	RegisterCanvasLayoutCategory = function(panel, name)
		return { GetID = function() return 42 end }
	end,
	RegisterAddOnCategory = function() end,
	OpenToCategory = function() end,
}
InterfaceOptionsFrame_OpenToCategory = function() end

MenuUtil = {
	CreateContextMenu = function(owner, generator)
		generator(owner, {
			CreateButton = function() end,
		})
	end,
}

local menuCallbacks = {}
Menu = {
	ModifyMenu = function(tag, callback)
		menuCallbacks[tag] = menuCallbacks[tag] or {}
		menuCallbacks[tag][#menuCallbacks[tag] + 1] = callback
	end,
}

local addonTable = {}
local function loadAddon(path)
	local chunk = assert(loadfile(path))
	chunk("WarsongWatch", addonTable)
end

loadAddon("Core.lua")
loadAddon("Sounds.lua")
loadAddon("Sync.lua")
loadAddon("Detect.lua")
loadAddon("UI.lua")
loadAddon("Enemies.lua")
loadAddon("Menu.lua")
loadAddon("Minimap.lua")
loadAddon("Options.lua")

local NS = WarsongWatch
assert(NS, "namespace missing")

-- Fire ADDON_LOADED through the frame created in Core.
local frame
for _, value in ipairs(frames) do
	if value.events and value.events.ADDON_LOADED and value.scripts and value.scripts.OnEvent then
		frame = value
	end
end
assert(frame, "event frame missing")
frame.scripts.OnEvent(frame, "ADDON_LOADED", "WarsongWatch")

assert(NS.db, "db not initialised")
print("db version", NS.db.version)

NS:Toggle()
assert(NS.UI.frame, "main frame not built")
print("frame shown", NS.UI.frame:IsShown())

local entry, err = NS:AddKOS("Mage Spy", "ganker", nil, "MAGE", "Warsong Legacy")
assert(entry, err)
print("kos entry", entry.addedBy, entry.reasons.ganker, entry.guild)
print("isKOS", NS:IsKOS("Mage Spy"))
print("counts", NS:Counts())

NS:AddGuild("Warsong Legacy", "guildkos")
print("guild kos", NS:IsGuildKOS("Warsong Legacy"))

NS.UI:Refresh()
local kosPage = NS.UI.pages.kos
print("kos rows", #kosPage.rows, "empty shown", kosPage.empty:IsShown(), "count", kosPage.count:GetText())
assert(kosPage.rows[1].seenTime, "KOS seen time column missing")
assert(kosPage.rows[1].seenWhere, "KOS seen location column missing")
assert(not kosPage.rows[1].meta:IsShown(), "KOS adder column should be tooltip-only")
local guildPage = NS.UI.pages.guilds
print("guild rows", #guildPage.rows, "count", guildPage.count:GetText())
assert(guildPage.rows[1].meta:IsShown(), "guild adder column missing")

NS.UI:SetTab("guilds")
NS.UI:SetTab("sync")
NS.UI:SetTab("encounters")
NS.UI:SetTab("kos")

NS:RemoveKOS("Mage Spy")
print("isKOS after remove", NS:IsKOS("Mage Spy"))
NS.UI:Refresh()
print("kos rows after remove", #kosPage.rows, "empty shown", kosPage.empty:IsShown())

NS:RemoveGuild("Warsong Legacy")
print("guild after remove", NS:IsGuildKOS("Warsong Legacy"))

print("OK")

print("=== DIALOG ===")
NS:AddKOS("Tester Two", "camper", nil, nil, nil)
NS.UI:OpenEntryDialog("kos", "Tester Two", false, nil)
local dialog = NS.UI.dialog
assert(dialog:IsShown(), "dialog not shown")
assert(dialog.grid.selected.camper, "existing reason not checked")
dialog.grid.selected.camper = nil
dialog.grid.selected.ganker = true
dialog.grid:Refresh()
NS.UI:SaveEntryDialog()
local entry2 = NS:KOSEntry("Tester Two")
print("reasons after edit", entry2.reasons.camper, entry2.reasons.ganker)
assert(entry2.reasons.ganker == true)
assert(entry2.reasons.camper == nil)

NS.UI:OpenEntryDialog("kos", "Tester Two", false, nil)
dialog.grid:Clear()
NS.UI:SaveEntryDialog()
print("reasons after clear", next(NS:KOSEntry("Tester Two").reasons))

NS.UI:OpenEntryDialog("guild", "Warsong Legacy", true, nil)
dialog.nameBox:SetText("Warsong Legacy")
dialog.grid.selected.guildkos = true
NS.UI:SaveEntryDialog()
print("guild reasons", NS:GuildEntry("Warsong Legacy").reasons.guildkos)

print("=== CLASS PICKER ===")
NS.UI:OpenEntryDialog("kos", "Tester Two", false, nil)
NS.UI:ToggleClassPicker()
assert(NS.UI.classPicker:IsShown(), "class picker did not open")
assert(#NS.UI.classPicker.rows > 1, "class picker has no classes")
NS.UI:ToggleClassPicker()
assert(not NS.UI.classPicker:IsShown(), "class picker did not close")
NS.UI:SetDialogClass("MAGE")
assert(dialog.classFile == "MAGE", "class not set on the dialog")
assert(dialog.classText:GetText() == "MAGE", "class button text")
NS.UI:SaveEntryDialog()
print("class saved", NS:KOSEntry("Tester Two").class)
assert(NS:KOSEntry("Tester Two").class == "MAGE")

NS.UI:OpenEntryDialog("kos", "Tester Two", false, nil)
assert(dialog.classFile == "MAGE", "dialog did not load the saved class")
NS.UI:SetDialogClass(nil)
NS.UI:SaveEntryDialog()
print("class cleared", NS:KOSEntry("Tester Two").class)
assert(NS:KOSEntry("Tester Two").class == nil)

NS.UI:OpenEntryDialog("guild", "Warsong Legacy", true, nil)
assert(not dialog.classButton:IsShown(), "class picker shown for a guild")
NS.UI:RemoveFromDialog()
print("removed via dialog", NS:IsKOS("Tester Two"))
print("OK2")

print("=== SYNC ===")
local B36 = "0123456789abcdefghijklmnopqrstuvwxyz"
local function b36(value)
	value = math.floor(tonumber(value) or 0)
	if value <= 0 then return "0" end
	local out = {}
	while value > 0 do
		local digit = value % 36
		out[#out + 1] = B36:sub(digit + 1, digit + 1)
		value = math.floor(value / 36)
	end
	return table.concat(out):reverse()
end

local prefix = NS.PREFIXES[1]
local t = b36(1700000000)
NS.Sync:Receive(prefix, ("W1|R|P|Peer One|n=Remote Person|r=0001|s=1|t=%s|c=MAGE|l=1o|m=" .. b36(1420) .. "|a=" .. b36(1699999000)):format(t), "GUILD", "Peer One")
local remote = NS:KOSEntry("Remote Person")
assert(remote, "remote record not created")
assert(remote.reasons.ganker, "remote reason missing")
assert(remote.addedBy == "Peer One", "remote addedBy missing")
assert(remote.class == "MAGE" and remote.level == 60, "remote class/level missing")
assert(remote.map == 1420, "remote map missing")
assert(NS:MapName(remote.map) == "Tanaris", "map name")
assert(remote.addedAt == 1699999000, "remote addedAt missing")
print("remote", remote.addedBy, remote.reasons.ganker, remote.class, remote.level, NS:MapName(remote.map), NS:TimeAgo(remote.addedAt))

print("=== REMOVAL RULE ===")
-- Only the adder may remove: locally ...
local deniedOK, deniedErr = NS:RemoveKOS("Remote Person")
assert(not deniedOK and deniedErr and deniedErr:find("Peer One"), "non-adder removed a record")
print("denied", deniedErr)
assert(NS:IsKOS("Remote Person"), "record disappeared")
-- ... and on the receiving side (a tombstone from someone who did not add it).
NS.Sync:Receive(prefix, ("W1|R|P|Peer Two|n=Remote Person|r=0001|s=3|t=%s|b=Peer One|d=1"):format(b36(1700000002)), "GUILD", "Peer Two")
assert(not remote.deleted, "tombstone from a non-adder was applied")
print("peer-two tombstone ignored")
-- The dialog does not offer Remove to anyone but the adder.
NS.UI:OpenEntryDialog("kos", "Remote Person", false)
assert(not NS.UI.dialog.remove:IsShown(), "remove button shown to a non-adder")
NS:AddKOS("Own Person", "ganker")
NS.UI:OpenEntryDialog("kos", "Own Person", false)
assert(NS.UI.dialog.remove:IsShown(), "remove button hidden from the adder")
assert(NS:RemoveKOS("Own Person") == true, "adder could not remove their own record")

NS.Sync:Receive(prefix, ("W1|R|P|Peer One|n=Remote Person|r=0001|s=2|t=%s|d=1"):format(b36(1700000001)), "GUILD", "Peer One")
assert(remote.deleted, "tombstone not applied")
print("tombstone", remote.deleted, "isKOS", NS:IsKOS("Remote Person"))

local status = NS.Sync:Status()
print("status", status.text)
assert(NS.db.sync.channel == nil, "channel should not be set")
assert(status.mode == "guild")

local realGuild = GetGuildInfo
GetGuildInfo = function() return "Other Guild" end
assert(NS.Sync:Status().paused, "guild pin should pause")
print("paused outside pin")
GetGuildInfo = realGuild

NS:SaveKOS("Local Person", nil, { ganker = true }, "note", "PRIEST", 42)
assert(#NS.Sync.outbox + #NS.Sync.bulk > 0, "local change not queued")
local localEntry = NS:KOSEntry("Local Person")
assert(localEntry.class == "PRIEST" and localEntry.level == 42, "local class/level missing")
assert(localEntry.addedAt and localEntry.addedAt > 0, "local addedAt missing")
print("queued local change", #NS.Sync.outbox + #NS.Sync.bulk, localEntry.class, localEntry.level)

NS.Sync:SetPeers("Peer One, Peer Two")
assert(NS.Sync:PeerCount() == 2, "peer parsing")
print("peers", NS.Sync:PeersText())

print("OK3")

print("=== DUNGEON LOCATION ===")
local oldMap = C_Map.GetBestMapForUnit
C_Map.GetBestMapForUnit = function() return nil end
GetRealZoneText = function() return "The Deadmines" end
NS:AddKOS("Dungeon Person", "ganker")
local dungeon = NS:KOSEntry("Dungeon Person")
assert(dungeon.map == nil and dungeon.zone == "The Deadmines", "dungeon zone missing")
assert(NS:LocationName(dungeon) == "The Deadmines", "dungeon location name")
print("dungeon", dungeon.zone, NS:LocationName(dungeon))
C_Map.GetBestMapForUnit = oldMap
GetRealZoneText = function() return "Tanaris" end
print("OK4")

print("=== DETECTION ===")
NS:AddKOS("Mage Spy", "ganker")
NS.Detect:ScanUnit("target")
local seen = NS.db.seen["Mage Spy"]
assert(seen, "seen entry missing")
assert(seen.class == "MAGE" and seen.level == 60 and seen.guild == "Warsong Legacy", "seen fields")
assert(seen.count == 1 and seen.seenBy == "Mage Spy", "seen count/seenBy")
local kos = NS:KOSEntry("Mage Spy")
assert(kos.lastSeen and kos.seenBy == "Mage Spy", "KOS last seen")
print("seen", seen.class, seen.level, seen.guild, seen.count, kos.seenBy)

NS.Detect:PartyKillEvent("Player-2", "Player-1")
assert(seen.wins == 1, "win not counted")
NS.Detect:RecordSighting("Enemy", "WARRIOR", 50, "Other Guild", "Horde", "Orc")
NS.Detect:RememberGUID("Enemy-1", "Enemy")
NS.Detect:CheckDeathRecap()
assert(NS.db.seen["Enemy"].losses == 1, "loss not counted")
print("win/loss", seen.wins, NS.db.seen["Enemy"].losses)

NS.UI:RefreshEncounters()
local encounters = NS.UI.pages.encounters
print("encounter rows", #encounters.rows, "count", encounters.count:GetText())

local oldUnitName = UnitName
local oldVisible = UnitIsVisible
UnitName = function() return "Hidden", "Target" end
NS:AddKOS("Hidden Target")
local visibilityCalls = 0
UnitIsVisible = function() visibilityCalls = visibilityCalls + 1; return false end
NS.Detect:ScanUnit("target")
assert(visibilityCalls == 1, "visibility was not checked")
assert(NS.db.seen["Hidden Target"] == nil, "invisible focus was recorded as a sighting")
UnitIsVisible = function() return true end
NS.Detect:ScanUnit("target")
assert(NS.db.seen["Hidden Target"] ~= nil, "visible target was not recorded")
UnitName = oldUnitName
UnitIsVisible = oldVisible
print("visibility gate ok")

-- Secret values: unit reads can hand back a secret string in a tainted path,
-- and retail Forever throws if it is compared. The guard must come first.
local oldIsSecret = issecretvalue
issecretvalue = function(value) return value == "Secretname" end
UnitName = function() return "Secretname", nil end
assert(NS:UnitFullName("nameplate1") == nil, "secret name leaked through UnitFullName")
assert(NS:JoinSurname("Secretname", nil) == nil, "secret name leaked through JoinSurname")
issecretvalue = oldIsSecret
UnitName = oldUnitName
print("secret name guard ok")

NS.Detect.plateInfo["target"] = { name = "Mage Spy", enemy = true, guild = "Warsong Legacy" }
NS.Detect.gonePlates = {}
UnitName = function() return nil end
local beforeStale = #chatLines
NS.Detect:SpellCast("target", 1784)
assert(#chatLines == beforeStale, "stale plate name used for a stealth alert")
UnitName = oldUnitName
print("stale plate name ignored")
print("OK5")

print("=== COMMANDS ===")
print("version", NS.VERSION)
assert(NS.VERSION == "0.8.1", "version mismatch")
assert(SlashCmdList == slashTable, "addon replaced the SlashCmdList global")
assert(#UISpecialFrames == 0, "addon put a frame into UISpecialFrames")
NS.UI.frame:Hide()
SlashCmdList["WARSONGWATCH"]("")
assert(NS.UI.frame:IsShown(), "/ww did not open the window")
SlashCmdList["WARSONGWATCH"]("")
assert(not NS.UI.frame:IsShown(), "/ww did not toggle the window")
SlashCmdList["WARSONGWATCH"]("settings")
SlashCmdList["WARSONGWATCH"]("debug")

local watcher
for _, frame in ipairs(frames) do
	if frame.events and frame.events["ADDON_ACTION_BLOCKED"] then
		watcher = frame
	end
end
assert(watcher and watcher.scripts.OnEvent, "no blocked-action watcher")
watcher.scripts.OnEvent(watcher, "ADDON_ACTION_BLOCKED", "WarsongWatch", "TargetUnit()")
assert(#NS.Blocked == 1 and NS.Blocked[1].func == "TargetUnit()", "blocked action not recorded")
print("blocked recorded", NS.Blocked[1].event, NS.Blocked[1].addon, NS.Blocked[1].func)
print("OK6")

print("=== SIGHTING SYNC ===")
NS:AddKOS("Sync Target", "ganker")
local syncTarget = NS:KOSEntry("Sync Target")
syncTarget.seenBy = "Mage Spy"
local observation = "n=Sync Target|t=" .. b36(1700000010)
	.. "|b=Peer One|g=New Guild|m=" .. b36(1420) .. "|c=MAGE|l=" .. b36(60)
local editWatermark = NS.db.sync.lastSync or 0
NS.Sync:ApplyObservation("P", "Peer One", observation, "Peer One")
assert((NS.db.sync.lastSync or 0) == editWatermark, "observation advanced the edit watermark")
assert(syncTarget.lastSeen == 1700000010, "observation last-seen missing")
assert(syncTarget.seenBy == "Peer One", "observation seen-by missing")
assert(syncTarget.seenMap == 1420, "observation location missing")
assert(syncTarget.guild == "New Guild", "observation guild missing")
assert(syncTarget.class == "MAGE" and syncTarget.level == 60, "observation class/level missing")
assert(syncTarget.reasons.ganker == true, "observation clobbered reasons")
assert(NS.db.seen["Sync Target"].lastSeen == 1700000010, "seen record not updated")
print("observation", syncTarget.seenBy, NS:SeenLocationName(syncTarget), syncTarget.guild)

NS.Sync:ApplyObservation("P", "Peer Two", "n=Sync Target|t=" .. b36(1700000005) .. "|b=Peer Two", "Peer Two")
assert(syncTarget.lastSeen == 1700000010 and syncTarget.seenBy == "Peer One", "stale observation overwrote newer")

syncTarget.deleted = true
NS.Sync:ApplyObservation("P", "Peer One", "n=Sync Target|t=" .. b36(1700000020) .. "|b=Peer One", "Peer One")
assert(syncTarget.deleted == true, "observation resurrected a tombstone")
syncTarget.deleted = nil

local built = NS.Sync:BuildRecord("P", "Sync Target")
assert(built and built:find("ls=", 1, true), "record does not carry last seen")
assert(built:find("sm=", 1, true), "record does not carry seen location")

NS.db.seen["Seeded"] = {
	lastSeen = 1700000030,
	seenBy = "Peer One",
	map = 1420,
	guild = "Seeded Guild",
	class = "MAGE",
	level = 60,
}
NS:AddKOS("Seeded", "ganker")
local seeded = NS:KOSEntry("Seeded")
assert(seeded.lastSeen == 1700000030 and seeded.seenBy == "Peer One", "add did not seed last seen")
assert(seeded.seenMap == 1420 and seeded.guild == "Seeded Guild", "add did not seed seen data")
print("seeded", seeded.seenBy, NS:SeenLocationName(seeded), seeded.guild)

NS.Sync.bulk = {}
NS.Sync.outbox = {}
NS.Sync:QueueObservation("P", "Sync Target")
local queuedObs = NS.Sync.bulk[1] or NS.Sync.outbox[1]
assert(queuedObs and queuedObs.message:find("^W1|O|P|"), "observation not queued")

NS:AddKOS("Observed Target")
NS.Sync:ProcessMessage("W1|O|P|Peer One|n=Observed Target|t=" .. b36(1700000040)
	.. "|b=Peer One|g=ObsGuild|m=" .. b36(1420), "Peer One")
local observed = NS:KOSEntry("Observed Target")
assert(observed.lastSeen == 1700000040 and observed.seenBy == "Peer One", "observation message not applied")
assert(observed.guild == "ObsGuild" and observed.seenMap == 1420, "observation message fields")

NS.Sync:ProcessMessage("W1|R|P|Peer One|n=Observed Target|r=0001|s=1|t=" .. b36(1700000050)
	.. "|ls=" .. b36(1700000060) .. "|lb=Peer One|sm=" .. b36(1420)
	.. "|g=ObsGuild", "Peer One")
assert(observed.lastSeen == 1700000060, "edit record did not carry last seen")
print("observed", queuedObs.message:match("^W1|O|P|"), observed.lastSeen)

print("=== ENEMIES WINDOW ===")
NS.Detect.active["guid-test"] = {
	name = "Near Enemy",
	enemy = true,
	kos = true,
	lastSeen = NS:Now(),
	map = 1420,
	zone = nil,
	class = "MAGE",
	level = 60,
	guild = "Warsong Legacy",
	token = "target",
}
local enemyList = NS.Detect:EnemyList()
assert(#enemyList >= 1 and enemyList[1].name, "enemy list empty")
NS.Enemies:Show()
assert(NS.Enemies.frame:IsShown(), "enemies window did not show")
NS.Enemies.scroll:SetWidth(500)
NS.Enemies:Refresh()
assert(NS.Enemies.rows[1].item and NS.Enemies.rows[1].item.name, "enemy row not filled")
assert(NS.Enemies:TargetMacro("Mage Spy") == "/targetexact Mage Spy", "target macro")
assert(NS.Enemies.rows[1].clicks and #NS.Enemies.rows[1].clicks == 1
	and NS.Enemies.rows[1].clicks[1] == "AnyUp", "secure row should register AnyUp only")

-- Display options
local enemyOptions = NS.db.options.enemies
local enemyRow = NS.Enemies.rows[1]
enemyOptions.classIcons = true
NS.Enemies:Refresh()
assert(enemyRow.icon:IsShown(), "class icon not shown")
enemyOptions.classIcons = false
NS.Enemies:Refresh()
assert(not enemyRow.icon:IsShown(), "class icon not hidden")
enemyOptions.markers = false
NS.Enemies:Refresh()
assert(not enemyRow.tag:IsShown(), "row markers not hidden")
enemyOptions.markers = true
NS.Enemies:Refresh()
assert(enemyRow.tag:IsShown() and enemyRow.tag:GetText() == "KOS", "row marker missing")
enemyOptions.levelColors = false
NS.Enemies:Refresh()
local greyLevel = enemyRow.level.color[1]
enemyOptions.levelColors = true
NS.Enemies:Refresh()
assert(enemyRow.level.color[1] ~= greyLevel, "level color not applied")
enemyOptions.classBackground = true
NS.Enemies:Refresh()
assert(enemyRow.baseBg and enemyRow.baseBg[1] ~= 1, "class background not applied")
enemyOptions.classBackground = false
NS.Enemies:Refresh()
assert(enemyRow.baseBg[1] == 1, "class background not cleared")
enemyOptions.showGuild = false
NS.Enemies:Refresh()
assert(not enemyRow.guild:IsShown(), "guild column shown by default")
enemyOptions.showGuild = true
NS.Enemies:Refresh()
assert(enemyRow.guild:IsShown(), "guild column not shown")
enemyOptions.showGuild = false
NS.Enemies:Refresh()
enemyOptions.outline = true
NS.Enemies:ApplyFonts()
assert(enemyRow.name.fontFlags == "OUTLINE", "outline not applied")
enemyOptions.outline = false
NS.Enemies:ApplyFonts()
assert(enemyRow.name.fontFlags == "", "outline not cleared")
enemyOptions.width = 420
enemyOptions.height = 400
enemyOptions.scale = 1.25
NS.Enemies:ApplyLook()
assert(NS.Enemies.frame:GetWidth() == 420 and NS.Enemies.frame:GetHeight() == 400, "window size not applied")
assert(NS.Enemies.frame:GetScale() == 1.25, "window scale not applied")
enemyOptions.width = 300
enemyOptions.height = 350
enemyOptions.scale = 1
NS.Enemies:ApplyLook()

-- A new sighting reopens a window the player closed
NS.Enemies:Hide()
assert(not NS.Enemies.frame:IsShown(), "enemies window did not hide")
NS.Detect:Alert("kos", "kos:auto", "Near Enemy", "Warsong Legacy")
assert(NS.Enemies.frame:IsShown(), "alert did not reopen the enemies window")
enemyOptions.autoShow = false
NS.Enemies:Hide()
NS.Detect:Alert("kos", "kos:auto2", "Near Enemy", "Warsong Legacy")
assert(not NS.Enemies.frame:IsShown(), "auto-show did not respect the option")
enemyOptions.autoShow = true

local oldCombat = InCombatLockdown
InCombatLockdown = function() return true end
NS.Enemies:SetShown(false)
assert(NS.db.options.enemies.shown == false and NS.Enemies.pendingShown == false, "combat hide not deferred")
InCombatLockdown = function() return false end
NS.Enemies.events.scripts.OnEvent(NS.Enemies.events, "PLAYER_REGEN_ENABLED")
assert(NS.Enemies.pendingShown == nil, "deferred hide not applied")
assert(not NS.Enemies.frame:IsShown(), "deferred hide did not hide the frame")
NS.Enemies:Show()
InCombatLockdown = oldCombat
NS.Enemies:Hide()
SlashCmdList["WARSONGWATCH"]("enemies")
assert(NS.Enemies.frame:IsShown(), "/ww enemies did not show the window")
NS.UI:ShowSettings()
assert(NS.UI.activeTab == "settings" and NS.UI.pages.settings:IsShown(), "settings tab did not open")
assert(NS.Options.widthSlider and NS.Options.scaleSlider, "settings controls not built")
NS.UI:SetTab("kos")
print("enemy list", #enemyList, NS.Enemies:TargetMacro("Near Enemy"))

print("=== UNIT MENU ===")
assert(NS.MenuRegistered, "unit menu not registered")
local targetMenu = menuCallbacks["MENU_UNIT_TARGET"]
assert(targetMenu and #targetMenu > 0, "target menu callback missing")
local menuEntries = {}
local menuDescription = {
	CreateDivider = function() end,
	CreateTitle = function(_, text) menuEntries.title = text end,
	CreateButton = function(_, text, onClick)
		menuEntries[#menuEntries + 1] = { text = text, onClick = onClick }
	end,
}
targetMenu[1](nil, menuDescription, { unit = "target" })
assert(menuEntries.title == "Warsong Watch", "menu title missing")
local menuButton = menuEntries[#menuEntries]
assert(menuButton and menuButton.text == "Edit Kill on Sight", "KOS edit entry missing")
menuButton.onClick()
assert(NS.UI.dialog:IsShown(), "menu did not open the KOS dialog")
NS.UI.dialog:Hide()

local oldMenuUnitName = UnitName
UnitName = function() return "Menu", "Target" end
menuEntries = {}
targetMenu[1](nil, menuDescription, { unit = "target" })
menuButton = menuEntries[#menuEntries]
assert(menuButton and menuButton.text == "Add to Kill on Sight", "KOS add entry missing")
menuButton.onClick()
assert(NS.UI.dialog:IsShown(), "add entry did not open the dialog")
assert(NS.UI.dialog.nameBox:GetText() == "Menu Target", "add entry lost the unit name")
NS.UI.dialog:Hide()
UnitName = oldMenuUnitName
print("unit menu ok")

print("=== ANNOUNCEMENTS ===")
local function pressKey()
	now = now + 1
	NS.AnnounceKeys.scripts.OnKeyDown(NS.AnnounceKeys, "W")
end

NS.db.options.announce.mode = "kos"
NS.db.options.announce.group = true
NS.db.options.announce.guild = true
NS.db.options.announce.channel = false
local beforeSent = #sentChat
NS:BroadcastAlert("KOS: Test", "kos")
assert(#sentChat == beforeSent + 1, "party announcement missing")
assert(sentChat[#sentChat].chatType == "PARTY", "party announcement missing")
assert(#NS.AnnounceQueue == 1, "guild announcement not queued")
assert(NS.AnnounceQueue[1].chatType == "GUILD", "guild announcement not queued")
now = now + 1
NS.AnnounceFlush.scripts.OnUpdate(NS.AnnounceFlush, 0)
assert(#sentChat == beforeSent + 1, "guild announcement sent without a hardware event")
pressKey()
assert(#sentChat == beforeSent + 2, "guild announcement not sent on a key press")
assert(sentChat[#sentChat].chatType == "GUILD", "guild announcement not sent on a key press")
assert(#NS.AnnounceQueue == 0, "queue not drained after a key press")

beforeSent = #sentChat
NS:BroadcastAlert("Targeting: Test", "targeting")
assert(#sentChat == beforeSent and #NS.AnnounceQueue == 0, "targeting alert was announced")

beforeSent = #sentChat
NS:BroadcastAlert("Enemy: Test", "enemy")
assert(#sentChat == beforeSent, "enemy announced in KOS-only mode")
NS.db.options.announce.mode = "all"
NS:BroadcastAlert("Enemy: Test", "enemy")
assert(#sentChat == beforeSent + 1, "all-enemy party announcement missing")
assert(#NS.AnnounceQueue == 1, "all-enemy guild announcement not queued")
pressKey()
assert(#sentChat == beforeSent + 2, "all-enemy guild announcement missing")
NS.db.options.announce.mode = "off"
beforeSent = #sentChat
NS:BroadcastAlert("KOS: Test", "kos")
assert(#sentChat == beforeSent, "announcement sent while off")

local oldChannelList = GetChannelList
GetChannelList = function() return 1, "WorldDefense", false, 2, "World", false end
NS.db.options.announce.mode = "kos"
NS.db.options.announce.group = false
NS.db.options.announce.guild = false
NS.db.options.announce.channel = true
NS.db.options.announce.channelName = "World"
beforeSent = #sentChat
NS:BroadcastAlert("KOS: Channel", "kos")
assert(#sentChat == beforeSent, "channel announcement sent without a hardware event")
assert(#NS.AnnounceQueue == 1, "channel announcement not queued")
assert(NS.AnnounceQueue[1].chatType == "CHANNEL", "channel announcement not queued")
assert(NS.AnnounceQueue[1].channel == "World", "channel name not stored")
pressKey()
assert(#sentChat == beforeSent + 1, "channel announcement not sent on a key press")
assert(sentChat[#sentChat].chatType == "CHANNEL", "channel chat type missing")
assert(sentChat[#sentChat].channel == 2, "channel target id missing")
NS:BroadcastAlert("KOS: Channel 2", "kos")
assert(#NS.AnnounceQueue == 0 and #sentChat == beforeSent + 1, "channel announcement not rate limited")
GetChannelList = oldChannelList
NS.db.options.announce.channel = false
NS.db.options.announce.channelName = ""

-- Chat locked (an encounter): PARTY waits for the lock, GUILD for a key press.
local oldLockdown = C_ChatInfo.InChatMessagingLockdown
local locked = true
C_ChatInfo.InChatMessagingLockdown = function() return locked end
NS.db.options.announce.group = true
NS.db.options.announce.guild = true
beforeSent = #sentChat
NS:BroadcastAlert("KOS: Locked", "kos")
assert(#sentChat == beforeSent, "announcement sent while chat is locked")
assert(#NS.AnnounceQueue == 2, "party/guild announcements were not queued")
NS:BroadcastAlert("KOS: Locked", "kos")
assert(#NS.AnnounceQueue == 2, "duplicate announcement queued twice")
pressKey()
assert(#sentChat == beforeSent, "hardware-event send while chat is locked")
locked = false
now = now + 1
NS.AnnounceFlush.scripts.OnUpdate(NS.AnnounceFlush, 0)
assert(#sentChat == beforeSent + 1, "queued party announcement not flushed")
assert(#NS.AnnounceQueue == 1, "guild announcement should still wait for a key")
now = now + 1
NS.AnnounceFlush.scripts.OnUpdate(NS.AnnounceFlush, 0)
assert(#sentChat == beforeSent + 1, "guild announcement sent without a hardware event")
pressKey()
assert(#sentChat == beforeSent + 2, "queued guild announcement not sent on a key press")
assert(#NS.AnnounceQueue == 0, "queue not drained")

-- A held alert that outlived the encounter is dropped, not posted late.
locked = true
beforeSent = #sentChat
NS:BroadcastAlert("KOS: Stale", "kos")
assert(#NS.AnnounceQueue == 2, "stale test announcement not queued")
now = now + 60
locked = false
NS.AnnounceFlush.scripts.OnUpdate(NS.AnnounceFlush, 0)
assert(#sentChat == beforeSent, "expired announcement was posted")
assert(#NS.AnnounceQueue == 0, "expired announcements not dropped")
C_ChatInfo.InChatMessagingLockdown = oldLockdown
print("announcements", #sentChat, #NS.AnnounceQueue)

print("=== ALERTS ===")
NS.db.options.announce.mode = "off"
NS.db.options.pauseOnTaxi = false
NS.db.options.alertChat = true
NS.db.options.sound = false
NS.db.options.popup = false
NS.db.options.alertKinds.stealth = true
NS.db.options.alertKinds.targeting = true
NS.Detect.alertAt = {}
local beforeChat = #chatLines
NS.Detect:Alert("stealth", "S:Stealth Test", "Stealth Test", "Test Guild")
assert(#chatLines == beforeChat + 1, "stealth alert missing")
assert(chatLines[#chatLines]:find("Stealth", 1, true), "stealth alert text")
NS.Detect:Alert("stealth", "S:Stealth Test", "Stealth Test", "Test Guild")
assert(#chatLines == beforeChat + 1, "stealth alert ignored its cooldown")

UnitOnTaxi = function() return true end
NS.db.options.pauseOnTaxi = true
NS.Detect:Alert("stealth", "S:Taxi Test", "Taxi Test", "Test Guild")
assert(#chatLines == beforeChat + 1, "taxi did not pause alerts")
UnitOnTaxi = function() return false end
NS.db.options.pauseOnTaxi = false

NS.Detect.plateInfo["target"] = { name = "Mage Spy", enemy = true, guild = "Warsong Legacy" }
NS.Detect.castAt = {}
NS.Detect.alertAt = {}
beforeChat = #chatLines
NS.Detect:SpellCast("target", 1784)
assert(#chatLines == beforeChat + 1, "stealth cast did not alert")
assert(chatLines[#chatLines]:find("Stealth", 1, true), "stealth cast alert text")

local oldUnitIsUnit = UnitIsUnit
UnitIsUnit = function(left, right) return left == "targettarget" and right == "player" end
NS.Detect.targetingAt = {}
NS.Detect.targetingAlerted = {}
NS.Detect.alertAt = {}
beforeChat = #chatLines
NS.Detect:CheckTargeting("target", "Mage Spy", "Warsong Legacy")
assert(#chatLines == beforeChat + 1, "targeting alert missing")
assert(chatLines[#chatLines]:find("Targeting you", 1, true), "targeting alert text")
NS.Detect:CheckTargeting("target", "Mage Spy", "Warsong Legacy")
assert(#chatLines == beforeChat + 1, "targeting alert repeated immediately")
UnitIsUnit = oldUnitIsUnit
print("alerts", #chatLines)

print("=== ALERT SOUNDS ===")
local folder = "Interface\\AddOns\\WarsongWatch\\Media\\Sounds\\"
availableFiles[folder .. "kos.ogg"] = true
assert(NS.Sounds:PlayFor("kos"), "custom kos sound did not play")
assert(playedFiles[#playedFiles] == folder .. "kos.ogg", "wrong custom sound path")
assert(playedChannels[#playedChannels] == "Master", "wrong sound channel")
availableFiles[folder .. "kos.ogg"] = nil
availableFiles[folder .. "kos.mp3"] = true
assert(NS.Sounds:PlayFor("kos"), "mp3 fallback did not play")
assert(playedFiles[#playedFiles] == folder .. "kos.mp3", "mp3 fallback path")
availableFiles[folder .. "kos.mp3"] = nil
NS.db.options.soundFiles.kos = "kit-ready"
assert(NS.Sounds:PlayFor("kos"), "chosen SoundKit did not play")
assert(playedKits[#playedKits] == SOUNDKIT.READY_CHECK, "wrong SoundKit")
NS.db.options.soundFiles.kos = nil
assert(NS.Sounds:PlayFor("targeting"), "sound kit fallback failed")
assert(playedKits[#playedKits] == SOUNDKIT.RAID_WARNING, "wrong fallback SoundKit")
assert(NS.Options.soundButtons and NS.Options.soundButtons.kos, "sound picker buttons missing")
assert(NS.Options.soundButtons.kos:GetText() == "KOS sound", "sound button label")
NS.Options:SetSound("kos", "kit-ready")
assert(NS.Options.soundButtons.kos:GetText() == "Ready check", "sound label did not update")
NS.Options:SetSound("kos", nil)
assert(NS.Options.soundButtons.kos:GetText() == "Off", "off label")
NS.Options:SetSound("kos", "file-kos")
NS.UI:ShowAlert({
	title = "Stealth",
	name = "Mage Spy",
	guild = "Warsong Legacy",
	where = "Tanaris",
	kind = "stealth",
	class = "MAGE",
})
assert(NS.UI.alert.title:GetText() == "Stealth", "alert title")
assert(NS.UI.alert.name:GetText() == "Mage Spy", "alert name")
assert(NS.UI.alert.detail:GetText() == "<Warsong Legacy> · Tanaris", "alert detail")
print("sounds", #playedFiles)

print("=== FOREIGN BLOCK FILTER ===")
beforeChat = #chatLines
local beforeBlocked = #NS.Blocked
NS.BlockWatcher.scripts.OnEvent(NS.BlockWatcher, "ADDON_ACTION_BLOCKED", "OpenMap", "Frame:SetPassThroughButtons()")
assert(#chatLines == beforeChat, "foreign addon block was echoed to chat")
assert(#NS.Blocked == beforeBlocked + 1, "foreign addon block not recorded for /ww debug")
assert(NS.Blocked[#NS.Blocked].foreign == true, "foreign block not marked")
NS.BlockWatcher.scripts.OnEvent(NS.BlockWatcher, "ADDON_ACTION_BLOCKED", "WarsongWatch", "Frame:SetPassThroughButtons()")
assert(#chatLines == beforeChat + 1, "own block did not print")
local beforeMacroChat = #chatLines
NS.BlockWatcher.scripts.OnEvent(NS.BlockWatcher, "MACRO_ACTION_BLOCKED", "SetRaidTarget()")
assert(#chatLines == beforeMacroChat + 1, "macro refusal did not print")
NS:PrintDebug()
print("blocked filter", #NS.Blocked)
print("OK7")
