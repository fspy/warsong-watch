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
	function w:RegisterForClicks() end
	function w:RegisterForDrag() end
	function w:SetMovable() end
	function w:EnableMouse() end
	function w:SetFrameStrata() end
	function w:Raise() end
	function w:SetToplevel() end
	function w:SetClampedToScreen() end
	function w:StartMoving() end
	function w:StopMovingOrSizing() end
	function w:GetEffectiveScale() return 1 end
	function w:GetCenter() return 500, 500 end
	function w:SetText(text) self.textValue = text or "" end
	function w:GetText() return self.textValue end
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
	function w:SetTextColor() end
	function w:SetSpacing() end
	function w:SetScrollChild(child) self.scrollChild = child end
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

DEFAULT_CHAT_FRAME = { AddMessage = function(_, text) print(text) end }
GameTooltip = {
	SetOwner = function() end,
	AddLine = function() end,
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
SOUNDKIT = { IG_MAINMENU_OPTION_CHECKBOX_ON = 1 }
function PlaySound() end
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

local addonTable = {}
local function loadAddon(path)
	local chunk = assert(loadfile(path))
	chunk("WarsongWatch", addonTable)
end

loadAddon("Core.lua")
loadAddon("Sync.lua")
loadAddon("Detect.lua")
loadAddon("UI.lua")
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
local guildPage = NS.UI.pages.guilds
print("guild rows", #guildPage.rows, "count", guildPage.count:GetText())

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
print("OK5")

print("=== COMMANDS ===")
print("version", NS.VERSION)
assert(NS.VERSION == "0.4.1", "version mismatch")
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
