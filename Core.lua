-- Warsong Watch: kill-on-sight list, guild watch and encounter tracking.
--
-- This file owns the saved data and the small helpers the UI and the sync
-- engine share. Records are kept after removal as tombstones (deleted=true)
-- so a stale peer cannot resurrect them; the UI hides them.

local ADDON, NS = ...
_G.WarsongWatch = NS

NS.ADDON = ADDON
local function addonVersion()
	local getter = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
	if getter then
		local ok, version = pcall(getter, ADDON, "Version")
		if ok and type(version) == "string" and version ~= "" then
			return version
		end
	end
	return "0.4.1"
end
NS.VERSION = addonVersion()
NS.PREFIXES = { "WSW1", "WSW2", "WSW3", "WSW4" }
NS.PROTOCOL = 1

NS.Reasons = {
	{ key = "ganker", label = "Ganker" },
	{ key = "camper", label = "Corpse camper" },
	{ key = "town", label = "Town killer" },
	{ key = "group", label = "Group ganker" },
	{ key = "stealth", label = "Stealth camper" },
	{ key = "runner", label = "Flight risk" },
	{ key = "toxic", label = "Toxic" },
	{ key = "ninja", label = "Ninja" },
	{ key = "scammer", label = "Scammer" },
	{ key = "griefer", label = "Griefer" },
	{ key = "wpvp", label = "World PvP" },
	{ key = "bg", label = "Battleground" },
	{ key = "duel", label = "Duel cheat" },
	{ key = "faction", label = "Faction target" },
	{ key = "guildkos", label = "Guild KOS" },
	{ key = "other", label = "Other" },
}

NS.ReasonByKey = {}
for index, reason in ipairs(NS.Reasons) do
	reason.index = index
	NS.ReasonByKey[reason.key] = reason
end

local DEFAULTS = {
	version = 1,
	kos = {},
	guilds = {},
	seen = {},
	sync = {
		enabled = true,
		mode = "guild",         -- guild | group | peers
		guild = "Warsong Legacy",
		peers = {},
		lastSync = 0,
		seq = 0,
		version = 2,
	},
	options = {
		minimap = true,
		minimapAngle = 200,
		sound = true,
		popup = true,
	},
	diagnostics = {
		blocked = {},
	},
}

local function fillDefaults(target, defaults)
	for key, value in pairs(defaults) do
		if type(value) == "table" then
			if type(target[key]) ~= "table" then
				target[key] = {}
			end
			fillDefaults(target[key], value)
		elseif target[key] == nil then
			target[key] = value
		end
	end
end

function NS:InitDB()
	if type(WarsongWatchDB) ~= "table" then
		WarsongWatchDB = {}
	end
	local previousSync = type(WarsongWatchDB.sync) == "table"
		and tonumber(WarsongWatchDB.sync.version) or 1
	fillDefaults(WarsongWatchDB, DEFAULTS)
	NS.db = WarsongWatchDB
	if previousSync < 2 then
		NS.db.sync.enabled = true
		NS.db.sync.mode = "guild"
		NS.db.sync.guild = "Warsong Legacy"
		NS.db.sync.channel = nil
		NS.db.sync.version = 2
	end
end

function NS:NextSeq()
	local nextSeq = (NS.db.sync.seq or 0) + 1
	NS.db.sync.seq = nextSeq
	return nextSeq
end

function NS:LocalChange(kind, key)
	local entry = kind == "P" and NS:KOSEntry(key) or NS:GuildEntry(key)
	if not entry then
		return
	end
	entry.author = NS:PlayerFullName() or "?"
	entry.seq = NS:NextSeq()
	entry.changed = NS:Now()
	if NS.Sync then
		NS.Sync:QueueRecord(kind, key)
	end
end

function NS:Now()
	return (GetServerTime and GetServerTime()) or time()
end

-- Names ----------------------------------------------------------------------
-- Forever characters carry a surname, handed back as UnitName's second value.
-- Chat and whisper targets use "First Surname" with a space.

local function surnameSeparator()
	local constants = Constants and Constants.CharacterNameSeparatorConsts
	local separator = constants and constants.CHARACTERNAME_SURNAME_SEPARATOR
	if type(separator) == "string" and separator ~= "" then
		return separator
	end
	return " "
end

function NS:JoinSurname(first, surname)
	if type(first) ~= "string" or first == "" then
		return nil
	end
	if issecretvalue and issecretvalue(first) then
		return nil
	end
	if type(surname) ~= "string" or surname == "" then
		return first
	end
	if issecretvalue and issecretvalue(surname) then
		return first
	end
	local tail = surnameSeparator() .. surname
	if first:sub(-#tail) == tail then
		return first
	end
	return first .. tail
end

function NS:PlayerFullName()
	local reader = UnitNameUnmodified or UnitName
	local first, surname = reader("player")
	return NS:JoinSurname(first, surname)
end

function NS:UnitFullName(unit)
	local first, surname = UnitName(unit)
	if type(first) ~= "string" or first == "" or first == UNKNOWNOBJECT then
		return nil
	end
	return NS:JoinSurname(first, surname)
end

function NS:UnitGuild(unit)
	local guild = GetGuildInfo(unit)
	if issecretvalue and issecretvalue(guild) then
		return nil
	end
	if type(guild) ~= "string" or guild == "" then
		return nil
	end
	return guild
end

function NS:NormalizeName(name)
	if type(name) ~= "string" then
		return nil
	end
	name = name:gsub("^%s+", ""):gsub("%s+$", "")
	if name == "" or name == UNKNOWNOBJECT then
		return nil
	end
	return name
end

function NS:NormalizeGuild(name)
	name = NS:NormalizeName(name)
	if not name then
		return nil
	end
	return name, name:lower()
end

-- Records --------------------------------------------------------------------

function NS:KOSEntry(name)
	return name and NS.db.kos[name] or nil
end

function NS:IsKOS(name)
	local entry = NS:KOSEntry(name)
	return entry ~= nil and not entry.deleted
end

-- Removal rule ----------------------------------------------------------------
-- Only the player who added a record may remove it: KOS entries and watched
-- guilds are personal calls. A synced tombstone from anyone else is ignored
-- (Sync:Apply), and records from builds without an adder stay removable so a
-- list cannot get stuck.

function NS:CanRemove(entry)
	if not entry then
		return false, nil
	end
	local adder = entry.addedBy
	if type(adder) ~= "string" or adder == "" or adder == "?" then
		return true, nil
	end
	local me = NS:PlayerFullName()
	if me and adder:lower() == me:lower() then
		return true, adder
	end
	return false, adder
end

function NS:RemoveDenied(entry)
	local _, adder = self:CanRemove(entry)
	return ("Only %s, who added this, can remove it."):format(adder or "the player who added it")
end

function NS:AddKOS(name, reasonKey, note, classFile, guild, level)
	name = NS:NormalizeName(name)
	if not name then
		return nil, "Enter a character name."
	end
	local entry = NS.db.kos[name]
	local isNew = entry == nil
	local wasDeleted = entry ~= nil and entry.deleted == true
	if not entry then
		entry = {
			addedBy = NS:PlayerFullName() or "?",
			addedAt = NS:Now(),
		}
		NS.db.kos[name] = entry
	end
	if isNew or wasDeleted then
		local mapID = NS:CurrentMapID()
		if mapID and NS:MapName(mapID) then
			entry.map = mapID
			entry.zone = nil
		else
			entry.map = nil
			entry.zone = NS:CurrentZoneName()
		end
	end
	entry.deleted = nil
	entry.reasons = entry.reasons or {}
	if reasonKey and NS.ReasonByKey[reasonKey] then
		entry.reasons[reasonKey] = true
	end
	if note and note ~= "" then
		entry.note = note
	end
	if classFile then
		entry.class = classFile
	end
	if guild and guild ~= "" then
		entry.guild = guild
	end
	if level then
		entry.level = level
	end
	entry.changed = NS:Now()
	NS:NotifyChange()
	return entry
end

function NS:RemoveKOS(name)
	local entry = NS:KOSEntry(name)
	if not entry or entry.deleted then
		return false
	end
	if not NS:CanRemove(entry) then
		return false, NS:RemoveDenied(entry)
	end
	entry.deleted = true
	NS:LocalChange("P", name)
	NS:NotifyChange()
	return true
end

function NS:SetKOSNote(name, note)
	local entry = NS:KOSEntry(name)
	if not entry then
		return
	end
	entry.note = note ~= "" and note or nil
	NS:NotifyChange()
end

-- Replace the whole reason set and optional note/guild for a player.
function NS:SaveKOS(name, guild, reasons, note, classFile, level)
	local entry, err = NS:AddKOS(name, nil, nil, classFile, nil, level)
	if not entry then
		return nil, err
	end
	entry.reasons = {}
	for key in pairs(reasons or {}) do
		if NS.ReasonByKey[key] then
			entry.reasons[key] = true
		end
	end
	entry.note = (note and note ~= "") and note or nil
	entry.guild = (guild and guild ~= "") and guild or nil
	if classFile then
		entry.class = classFile
	end
	if level then
		entry.level = level
	end
	NS:LocalChange("P", name)
	NS:NotifyChange()
	return entry
end

function NS:GuildKey(name)
	local _, key = NS:NormalizeGuild(name)
	return key
end

function NS:GuildEntry(name)
	local key = NS:GuildKey(name)
	return key and NS.db.guilds[key] or nil
end

function NS:IsGuildKOS(name)
	local entry = NS:GuildEntry(name)
	return entry ~= nil and not entry.deleted
end

function NS:AddGuild(name, reasonKey)
	local display, key = NS:NormalizeGuild(name)
	if not display then
		return nil, "Enter a guild name."
	end
	local entry = NS.db.guilds[key]
	if not entry then
		entry = {
			name = display,
			addedBy = NS:PlayerFullName() or "?",
			addedAt = NS:Now(),
		}
		NS.db.guilds[key] = entry
	end
	entry.deleted = nil
	entry.reasons = entry.reasons or {}
	if reasonKey and NS.ReasonByKey[reasonKey] then
		entry.reasons[reasonKey] = true
	end
	entry.changed = NS:Now()
	NS:NotifyChange()
	return entry
end

function NS:RemoveGuild(name)
	local entry = NS:GuildEntry(name)
	if not entry or entry.deleted then
		return false
	end
	if not NS:CanRemove(entry) then
		return false, NS:RemoveDenied(entry)
	end
	local key = NS:GuildKey(name)
	entry.deleted = true
	NS:LocalChange("G", key)
	NS:NotifyChange()
	return true
end

function NS:SaveGuild(name, reasons)
	local entry, err = NS:AddGuild(name)
	if not entry then
		return nil, err
	end
	entry.reasons = {}
	for key in pairs(reasons or {}) do
		if NS.ReasonByKey[key] then
			entry.reasons[key] = true
		end
	end
	NS:LocalChange("G", NS:GuildKey(name))
	NS:NotifyChange()
	return entry
end

-- Lists ----------------------------------------------------------------------

local function reasonLabels(reasons)
	local labels = {}
	for _, reason in ipairs(NS.Reasons) do
		if reasons[reason.key] then
			labels[#labels + 1] = reason.label
		end
	end
	return labels
end

NS.ReasonLabels = reasonLabels

function NS:KOSList(filter)
	filter = type(filter) == "string" and filter:lower() or ""
	local list = {}
	for name, entry in pairs(NS.db.kos) do
		if not entry.deleted then
			if filter == ""
				or name:lower():find(filter, 1, true)
				or (entry.guild or ""):lower():find(filter, 1, true) then
				list[#list + 1] = { name = name, entry = entry }
			end
		end
	end
	table.sort(list, function(left, right)
		return (left.entry.addedAt or 0) > (right.entry.addedAt or 0)
	end)
	return list
end

function NS:GuildList(filter)
	filter = type(filter) == "string" and filter:lower() or ""
	local list = {}
	for key, entry in pairs(NS.db.guilds) do
		if not entry.deleted then
			if filter == "" or (entry.name or key):lower():find(filter, 1, true) then
				list[#list + 1] = { key = key, entry = entry }
			end
		end
	end
	table.sort(list, function(left, right)
		return (left.entry.name or ""):lower() < (right.entry.name or ""):lower()
	end)
	return list
end

function NS:SeenList(filter)
	filter = type(filter) == "string" and filter:lower() or ""
	local list = {}
	for name, entry in pairs(NS.db.seen) do
		if filter == "" or name:lower():find(filter, 1, true) then
			list[#list + 1] = { name = name, entry = entry }
		end
	end
	table.sort(list, function(left, right)
		return (left.entry.lastSeen or 0) > (right.entry.lastSeen or 0)
	end)
	return list
end

function NS:Counts()
	local kos, guilds = 0, 0
	for _, entry in pairs(NS.db.kos) do
		if not entry.deleted then
			kos = kos + 1
		end
	end
	for _, entry in pairs(NS.db.guilds) do
		if not entry.deleted then
			guilds = guilds + 1
		end
	end
	return kos, guilds
end

-- Presentation helpers -------------------------------------------------------

function NS:ClassColor(classFile)
	local color = classFile and RAID_CLASS_COLORS and RAID_CLASS_COLORS[classFile]
	if color then
		return color.r, color.g, color.b
	end
	return 1, 0.82, 0
end

function NS:ClassFile(unit)
	local _, classFile = UnitClass(unit)
	if issecretvalue and issecretvalue(classFile) then
		return nil
	end
	return classFile
end

function NS:UnitLevelSafe(unit)
	local level = UnitLevel(unit)
	if issecretvalue and issecretvalue(level) then
		return nil
	end
	level = tonumber(level)
	if not level or level <= 0 or level > 255 then
		return nil
	end
	return level
end

function NS:CurrentMapID()
	if C_Map and C_Map.GetBestMapForUnit then
		local ok, mapID = pcall(C_Map.GetBestMapForUnit, "player")
		if ok and type(mapID) == "number" and mapID > 0 then
			if not (issecretvalue and issecretvalue(mapID)) then
				return mapID
			end
		end
	end
	return nil
end

function NS:MapName(mapID)
	if type(mapID) ~= "number" or mapID <= 0 then
		return nil
	end
	if C_Map and C_Map.GetMapInfo then
		local ok, info = pcall(C_Map.GetMapInfo, mapID)
		if ok and type(info) == "table" and type(info.name) == "string" and info.name ~= "" then
			return info.name
		end
	end
	return nil
end

function NS:CurrentZoneName()
	local name
	if GetRealZoneText then
		local ok, value = pcall(GetRealZoneText)
		if ok and type(value) == "string" and value ~= "" then
			name = value
		end
	end
	if not name and GetInstanceInfo then
		local ok, instanceName = pcall(GetInstanceInfo)
		if ok and type(instanceName) == "string" and instanceName ~= "" then
			name = instanceName
		end
	end
	if not name and GetZoneText then
		local ok, value = pcall(GetZoneText)
		if ok and type(value) == "string" and value ~= "" then
			name = value
		end
	end
	if not name and GetSubZoneText then
		local ok, value = pcall(GetSubZoneText)
		if ok and type(value) == "string" and value ~= "" then
			name = value
		end
	end
	if issecretvalue and issecretvalue(name) then
		return nil
	end
	return name
end

function NS:LocationName(entry)
	if not entry then
		return nil
	end
	return NS:MapName(entry.map) or entry.zone
end

function NS:TimeAgo(stamp)
	if not stamp then
		return ""
	end
	local delta = math.max(0, time() - stamp)
	if delta < 60 then
		return "just now"
	elseif delta < 3600 then
		return ("%dm ago"):format(math.floor(delta / 60))
	elseif delta < 86400 then
		return ("%dh ago"):format(math.floor(delta / 3600))
	elseif delta < 30 * 86400 then
		return ("%dd ago"):format(math.floor(delta / 86400))
	end
	return date("%Y-%m-%d", stamp)
end

-- Client diagnostics ----------------------------------------------------------
-- Forever refuses some protected actions and reports them as
-- ADDON_ACTION_BLOCKED / ADDON_ACTION_FORBIDDEN ("<addon> has been blocked from
-- an action only available to the Blizzard UI"). Keep what the client refused,
-- print the first occurrence of each, and show everything with /ww debug.
-- The macro and targeting trace says what ran just before a refusal.

NS.Blocked = {}
NS.Trace = {}

local function recordBlocked(event, addon, func)
	addon = tostring(addon or "?")
	func = tostring(func or "?")
	local now = time()
	local list = NS.Blocked
	local entry
	for index = #list, 1, -1 do
		local item = list[index]
		if item.event == event and item.addon == addon and item.func == func then
			entry = item
			break
		end
	end
	local isNew = entry == nil
	if not entry then
		entry = { event = event, addon = addon, func = func, first = now, count = 0 }
		list[#list + 1] = entry
		while #list > 8 do
			table.remove(list, 1)
		end
	end
	entry.when = now
	entry.count = (entry.count or 0) + 1

	if NS.db then
		NS.db.diagnostics = NS.db.diagnostics or {}
		local saved = NS.db.diagnostics.blocked
		if type(saved) ~= "table" then
			saved = {}
			NS.db.diagnostics.blocked = saved
		end
		local match
		for _, item in ipairs(saved) do
			if item.event == event and item.addon == addon and item.func == func then
				match = item
				break
			end
		end
		if not match then
			match = { event = event, addon = addon, func = func, first = now }
			saved[#saved + 1] = match
			while #saved > 8 do
				table.remove(saved, 1)
			end
		end
		match.last = now
		match.count = (match.count or 0) + 1
		match.version = NS.VERSION
	end

	return entry, isNew
end

local blockWatcher = CreateFrame("Frame")
for _, event in ipairs({ "ADDON_ACTION_BLOCKED", "ADDON_ACTION_FORBIDDEN", "MACRO_ACTION_BLOCKED", "MACRO_ACTION_FORBIDDEN" }) do
	pcall(blockWatcher.RegisterEvent, blockWatcher, event)
end
blockWatcher:SetScript("OnEvent", function(_, event, first, second)
	local addon, func = first, second
	if event:find("^MACRO") then
		addon, func = "macro", first
	end
	local entry, isNew = recordBlocked(event, addon, func)
	if isNew then
		DEFAULT_CHAT_FRAME:AddMessage(("|cffff4444[Warsong Watch]|r the client refused %s (%s, %s). /ww debug has the details."):format(entry.func, entry.addon, entry.event))
	end
end)

-- What the client actually ran: the macro text, then the targeting call. Both
-- hooks only copy plain locals; the bookkeeping is deferred, so no addon code
-- runs inside the secure macro/targeting dispatch (that is what taints it).
local function traceLater(what)
	C_Timer.After(0, function()
		table.insert(NS.Trace, 1, { what = what, when = time() })
		NS.Trace[6] = nil
	end)
end
if C_Macro and C_Macro.RunMacroText then
	pcall(hooksecurefunc, C_Macro, "RunMacroText", function(text)
		traceLater("macro " .. tostring(text):gsub("\n", " ; "))
	end)
end
if TargetUnit then
	pcall(hooksecurefunc, "TargetUnit", function(name, exact)
		traceLater(("TargetUnit(%s, %s)"):format(tostring(name), tostring(exact)))
	end)
end

local function activeRestrictions()
	local labels = {}
	if C_RestrictedActions and C_RestrictedActions.IsAddOnRestrictionActive and Enum and Enum.AddOnRestrictionType then
		for label, value in pairs(Enum.AddOnRestrictionType) do
			local ok, active = pcall(C_RestrictedActions.IsAddOnRestrictionActive, value)
			if ok and active then
				labels[#labels + 1] = tostring(label)
			end
		end
		table.sort(labels)
	end
	return #labels > 0 and table.concat(labels, ", ") or "none"
end

function NS:PrintDebug()
	local function out(text)
		DEFAULT_CHAT_FRAME:AddMessage("|cff00d4ff[WW debug]|r " .. tostring(text))
	end
	out(("v%s  ·  client restrictions: %s"):format(tostring(NS.VERSION), activeRestrictions()))

	local detect = NS.Detect
	if detect then
		local plates = 0
		for _ in pairs(detect.plates or {}) do
			plates = plates + 1
		end
		out(("detect: %d unit reads, %d nameplates tracked, last %s %s"):format(
			detect.scans or 0, plates,
			tostring(detect.lastUnit or "nothing"),
			detect.lastScanAt and ("%ds ago"):format(math.max(0, time() - detect.lastScanAt)) or "never"))
	end

	if #NS.Blocked == 0 then
		out("blocked by the client: nothing this session")
	else
		local taintHint = false
		for index = #NS.Blocked, 1, -1 do
			local entry = NS.Blocked[index]
			out(("blocked: %s %s (%s) %ds ago x%d"):format(entry.event, entry.func, entry.addon,
				math.max(0, time() - (entry.when or 0)), entry.count or 1))
			if entry.func:find("SetRaidTarget") or entry.func:find("FocusUnit") or entry.func == "UNKNOWN()" then
				taintHint = true
			end
		end
		if taintHint then
			out("those are taint findings: /console taintLog 2, reproduce, then Logs/taint.log names the origin")
		end
	end

	if #NS.Trace == 0 then
		out("macro/target trace: nothing since login")
	else
		for index = #NS.Trace, 1, -1 do
			local entry = NS.Trace[index]
			out(("ran %ds ago: %s"):format(math.max(0, time() - (entry.when or 0)), entry.what))
		end
	end
end

-- Change notification --------------------------------------------------------

function NS:NotifyChange()
	if NS.UI then
		NS.UI:Refresh()
	end
end

function NS:Toggle()
	if NS.UI then
		NS.UI:Toggle()
	end
end

function NS:OpenOptions()
	if NS.Options and NS.Options.Open then
		NS.Options:Open()
	end
end

-- /ww toggles the window, /ww settings opens options, /ww debug prints client
-- diagnostics.
--
-- Do NOT reassign the SlashCmdList global (the old `SlashCmdList = SlashCmdList
-- or {}`): the client reads that global from secure code inside the macro
-- dispatch (ChatFrameUtil ImportAllListsToHash, called by EditBox:SendText), so
-- assigning to it taints every macro command — a `/tm` macro's SetRaidTarget is
-- refused with ADDON_ACTION_FORBIDDEN naming this addon. Writing a key is fine.
SLASH_WARSONGWATCH1 = "/ww"
SLASH_WARSONGWATCH2 = "/warsongwatch"
local function warsongWatchCommand(message)
	message = (message or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
	if message == "" or message == "toggle" then
		NS:Toggle()
	elseif message == "show" or message == "window" then
		if NS.UI then
			NS.UI:Show()
		end
	elseif message == "options" or message == "settings" then
		NS:OpenOptions()
	elseif message == "debug" or message == "diag" then
		NS:PrintDebug()
	else
		DEFAULT_CHAT_FRAME:AddMessage(("|cff00d4ffWarsong Watch|r v%s — /ww toggles the window (same as Open Warsong Watch), /ww settings opens settings, /ww debug shows client diagnostics."):format(NS.VERSION))
	end
end

-- Blizzard owns SlashCmdList by the time addons load; only add the key.
if SlashCmdList then
	SlashCmdList["WARSONGWATCH"] = warsongWatchCommand
end

-- Boot -----------------------------------------------------------------------

local frame = CreateFrame("Frame")
frame:RegisterEvent("ADDON_LOADED")
frame:SetScript("OnEvent", function(_, event, addon)
	if event == "ADDON_LOADED" and addon == ADDON then
		NS:InitDB()
		if NS.Sync then
			NS.Sync:Initialize()
		end
		if NS.Detect then
			NS.Detect:Initialize()
		end
		if NS.UI then
			NS.UI:Initialize()
		end
		if NS.Minimap then
			NS.Minimap:Initialize()
		end
		if NS.Options then
			NS.Options:Initialize()
		end
	end
end)
