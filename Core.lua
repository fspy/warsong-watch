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
	return "0.8.0"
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
		alertChat = true,
		alertKinds = {
			kos = true,
			guild = true,
			enemy = false,
			stealth = true,
			targeting = true,
		},
		soundKinds = {
			kos = true,
			guild = true,
			enemy = false,
			stealth = true,
			targeting = true,
		},
		soundFiles = {},
		popupKinds = {
			kos = true,
			guild = true,
			enemy = false,
			stealth = true,
			targeting = true,
		},
		pauseOnTaxi = true,
		enemies = {
			shown = true,
			point = "TOPLEFT",
			x = 24,
			y = -180,
			width = 300,
			height = 350,
			classIcons = false,
			classBackground = false,
			markers = true,
			showGuild = false,
			levelColors = false,
			outline = false,
			scale = 1,
			autoShow = true,
		},
		announce = {
			mode = "kos",       -- off | kos | all
			group = false,
			guild = false,
			channel = false,
			channelName = "",
		},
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
	if issecretvalue and issecretvalue(first) then
		return nil
	end
	if type(first) ~= "string" or first == "" then
		return nil
	end
	if issecretvalue and issecretvalue(surname) then
		return first
	end
	if type(surname) ~= "string" or surname == "" then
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
	-- Nameplates in a tainted call path can hand back a secret string. Compare
	-- against it and Lua throws, so reject it before any equality test.
	if issecretvalue and issecretvalue(first) then
		return nil
	end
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
	if issecretvalue and issecretvalue(name) then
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
		-- A target already in the encounter list keeps its last sighting.
		local seen = NS.db.seen[name]
		if seen then
			if seen.lastSeen then
				entry.lastSeen = seen.lastSeen
				entry.seenBy = seen.seenBy
				entry.seenMap = seen.map
				entry.seenZone = seen.zone
			end
			entry.guild = entry.guild or seen.guild
			entry.class = entry.class or seen.class
			entry.level = entry.level or seen.level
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

-- Merge a sighting record (local detection or a peer's observation) into the
-- seen table and, for KOS names, into the list entry itself. This never touches
-- reasons, addedBy, seq or tombstones: a sighting is not an edit.
function NS:UpdateSeenFromRecord(record, observer)
	if not record or not record.name then
		return
	end
	local stamp = tonumber(record.lastSeen)
	if not stamp or stamp <= 0 then
		return
	end
	local seen = NS.db.seen[record.name]
	if not seen then
		seen = {
			firstSeen = stamp,
			count = 1,
			wins = 0,
			losses = 0,
		}
		NS.db.seen[record.name] = seen
	end
	local newer = stamp >= (seen.lastSeen or 0)
	if newer then
		seen.lastSeen = stamp
		seen.seenBy = observer or record.seenBy or seen.seenBy
		if record.seenMap then
			seen.map = record.seenMap
			seen.zone = nil
		elseif record.seenZone then
			seen.zone = record.seenZone
			seen.map = nil
		end
		if record.guild and record.guild ~= "" then
			seen.guild = record.guild
		end
		if record.class then
			seen.class = record.class
		end
		if record.level then
			seen.level = record.level
		end
	end
end

local function trimText(text)
	return (tostring(text or ""):gsub("^%s+", ""):gsub("%s+$", ""))
end

-- Announcement channels. Forever requires a hardware event for guild and
-- custom-channel posts, so both go through the keyboard queue below. This
-- lookup finds the joined channel by number or by the start of its name.
function NS:FindChannel(name)
	name = trimText(name):gsub("^/", "")
	if name == "" or not GetChannelList then
		return nil
	end
	local wanted = tonumber(name)
	local lowerName = name:lower()
	local list = { GetChannelList() }
	for pass = 1, 2 do
		for index = 1, #list, 3 do
			local id = list[index]
			local channelName = list[index + 1]
			local disabled = list[index + 2]
			if type(id) == "number" and type(channelName) == "string" and disabled ~= true then
				local matches
				if wanted then
					matches = id == wanted
				elseif pass == 1 then
					matches = channelName:lower() == lowerName
				else
					matches = channelName:lower():sub(1, #name) == lowerName
				end
				if matches then
					return id, channelName
				end
			end
		end
	end
	return nil
end

local channelWarnAt = 0

-- Group, guild and channel messages: call the client's chat API directly. On Forever the
-- global SendChatMessage is only a deprecated fallback (absent when
-- loadDeprecationFallbacks is off), and a send made through a local, a pcall or
-- that wrapper is treated as an anonymous/insecure caller and refused with
-- UNKNOWN().
--
-- GUILD and CHANNEL are refused unless the call runs inside a hardware event
-- (measured in game, open world and combat), so those alerts wait for the
-- player's next key press. PARTY and RAID need no hardware event; they only
-- wait out a chat messaging lockdown (an encounter, M+, rated PvP, or a
-- restricted instance map). The keyboard has to be taken before combat:
-- EnableKeyboard and SetPropagateKeyboardInput are protected in combat.
local ANNOUNCE_TTL = 30   -- seconds a held alert still makes sense
local ANNOUNCE_GAP = 0.5  -- seconds between sends, to stay off the chat throttle
local ANNOUNCE_MAX = 8    -- held alerts; past this the oldest is dropped

NS.AnnounceQueue = {}

local function chatLocked()
	if not (C_ChatInfo and C_ChatInfo.InChatMessagingLockdown) then
		return false
	end
	return C_ChatInfo.InChatMessagingLockdown() and true or false
end

local function destinationValid(chatType)
	if chatType == "GUILD" then
		return IsInGuild and IsInGuild()
	elseif chatType == "RAID" then
		return IsInRaid and IsInRaid()
	elseif chatType == "PARTY" then
		return IsInGroup and IsInGroup()
	end
	return false
end

local nextSendAt = 0
-- The server throttles public channels (roughly two posts per rolling 30s on
-- retail; Forever reports the same notice). Space custom-channel posts well
-- apart and drop the extras instead of earning the throttle message.
local ANNOUNCE_CHANNEL_GAP = 20
local channelQueuedAt = {}
local channelSentAt = {}

local function prune(now)
	local queue = NS.AnnounceQueue
	while queue[1] and now - queue[1].at > ANNOUNCE_TTL do
		table.remove(queue, 1)
	end
	return #queue
end

local function deliver(item)
	if not (C_ChatInfo and C_ChatInfo.SendChatMessage) then
		return false
	end
	if item.chatType == "CHANNEL" then
		local id = NS:FindChannel(item.channel)
		if not id then
			return false
		end
		local now = GetTime()
		local sent = channelSentAt[item.channel]
		if sent and now - sent < ANNOUNCE_CHANNEL_GAP then
			return false
		end
		C_ChatInfo.SendChatMessage(item.message, "CHANNEL", nil, id)
		channelSentAt[item.channel] = now
		return true
	end
	if destinationValid(item.chatType) then
		C_ChatInfo.SendChatMessage(item.message, item.chatType)
		return true
	end
	return false
end

-- PARTY/RAID: once a chat lockdown lifts, send them from a frame update.
local announceFlush = CreateFrame("Frame")
NS.AnnounceFlush = announceFlush
announceFlush:Hide()

announceFlush:SetScript("OnUpdate", function()
	local now = GetTime()
	local queue = NS.AnnounceQueue
	if prune(now) == 0 then
		announceFlush:Hide()
		return
	end
	if chatLocked() or now < nextSendAt then
		return
	end
	local item = queue[1]
	if item.needsEvent then
		return
	end
	table.remove(queue, 1)
	nextSendAt = now + ANNOUNCE_GAP
	deliver(item)
end)

-- GUILD/CHANNEL: the hardware event. The frame is armed at load and stays armed, so it
-- is always in place before combat. Propagate leaves the player's keys alone;
-- the frame only acts while the queue holds something to send.
local announceKeys = CreateFrame("Frame")
NS.AnnounceKeys = announceKeys
announceKeys:SetSize(1, 1)
announceKeys:SetPoint("TOPLEFT")
announceKeys:Show()
announceKeys:EnableKeyboard(true)
if announceKeys.SetPropagateKeyboardInput then
	announceKeys:SetPropagateKeyboardInput(true)
end
announceKeys:SetScript("OnKeyDown", function()
	local queue = NS.AnnounceQueue
	if #queue == 0 then
		return
	end
	local now = GetTime()
	if prune(now) == 0 or chatLocked() or now < nextSendAt then
		return
	end
	local item = table.remove(queue, 1)
	nextSendAt = now + ANNOUNCE_GAP
	deliver(item)
	if #queue == 0 and announceFlush:IsShown() then
		announceFlush:Hide()
	end
end)

local function queueGroupMessage(message, chatType, needsEvent, channel)
	local queue = NS.AnnounceQueue
	for index = 1, #queue do
		local item = queue[index]
		if item.message == message and item.chatType == chatType and item.channel == channel then
			return
		end
	end
	if #queue >= ANNOUNCE_MAX then
		table.remove(queue, 1)
	end
	queue[#queue + 1] = {
		message = message,
		chatType = chatType,
		channel = channel,
		needsEvent = needsEvent,
		at = GetTime(),
	}
	if not announceFlush:IsShown() then
		announceFlush:Show()
	end
end

local function sendGroupMessage(message, chatType)
	if not (C_ChatInfo and C_ChatInfo.SendChatMessage) then
		return false
	end
	if chatType == "GUILD" or chatLocked() then
		queueGroupMessage(message, chatType, chatType == "GUILD")
		return false
	end
	C_ChatInfo.SendChatMessage(message, chatType)
	return true
end

function NS:QueueChannelMessage(text)
	local setting = NS.db and NS.db.options and NS.db.options.announce
	local name = trimText(setting and setting.channelName):gsub("^/", "")
	if name == "" then
		return false
	end
	local id, channelName = NS:FindChannel(name)
	if not id then
		local now = time()
		if now - channelWarnAt > 60 then
			channelWarnAt = now
			DEFAULT_CHAT_FRAME:AddMessage(("|cffff4444[Warsong Watch]|r channel %q is not joined; announcement not sent."):format(name))
		end
		return false
	end
	local now = GetTime()
	local queued = channelQueuedAt[channelName]
	if queued and now - queued < ANNOUNCE_CHANNEL_GAP then
		return false
	end
	channelQueuedAt[channelName] = now
	queueGroupMessage(text, "CHANNEL", true, channelName)
	DEFAULT_CHAT_FRAME:AddMessage(("|cff00d4ff[Warsong Watch]|r announcement queued for %s; it will send with your next key press."):format(channelName))
	return true
end

function NS:BroadcastAlert(text, kind)
	-- A “targeting you” warning is for the player being targeted; it is not
	-- useful in party, guild or channel chat.
	if kind == "targeting" then
		return
	end
	local options = NS.db and NS.db.options
	local announce = options and options.announce
	if not announce then
		return
	end
	local mode = announce.mode or "kos"
	if mode == "off" then
		return
	end
	if kind == "enemy" and mode ~= "all" then
		return
	end
	local message = "[WW] " .. tostring(text or "")
	if announce.group then
		if IsInRaid and IsInRaid() then
			sendGroupMessage(message, "RAID")
		elseif IsInGroup and IsInGroup() then
			sendGroupMessage(message, "PARTY")
		end
	end
	if announce.guild and IsInGuild and IsInGuild() then
		sendGroupMessage(message, "GUILD")
	end
	if announce.channel then
		NS:QueueChannelMessage(message)
	end
end

function NS:TestAlert()
	local text = "Test alert - Warsong Watch is working."
	if NS.db.options.alertChat ~= false then
		DEFAULT_CHAT_FRAME:AddMessage("|cffff4444[Warsong Watch]|r Test: " .. text)
	end
	if NS.UI then
		NS.UI:ShowAlert({ title = "Test alert", name = "Warsong Watch is working.", kind = "kos" })
	end
	if NS.Sounds then
		NS.Sounds:PlayFor("kos")
	elseif SOUNDKIT and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON then
		pcall(PlaySound, SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
	end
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

-- Sightings keep their own location so the place a name was added stays intact.
function NS:SeenLocationName(entry)
	if not entry then
		return nil
	end
	return NS:MapName(entry.seenMap) or entry.seenZone
end

function NS:OnTaxi()
	if not UnitOnTaxi then
		return false
	end
	local ok, onTaxi = pcall(UnitOnTaxi, "player")
	if not ok or (issecretvalue and issecretvalue(onTaxi)) then
		return false
	end
	return onTaxi == true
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

local function isOwnAddon(addon)
	if type(addon) ~= "string" then
		return false
	end
	local lower = addon:lower()
	return lower == tostring(NS.ADDON):lower() or lower == "warsongwatch"
end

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
		entry = {
			event = event,
			addon = addon,
			func = func,
			first = now,
			count = 0,
			foreign = addon ~= "macro" and not isOwnAddon(addon),
		}
		list[#list + 1] = entry
		while #list > 12 do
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
			match = {
				event = event,
				addon = addon,
				func = func,
				first = now,
				foreign = entry.foreign,
			}
			saved[#saved + 1] = match
			while #saved > 12 do
				table.remove(saved, 1)
			end
		end
		match.last = now
		match.count = (match.count or 0) + 1
		match.version = NS.VERSION
		match.foreign = entry.foreign
	end

	return entry, isNew
end

local blockWatcher = CreateFrame("Frame")
NS.BlockWatcher = blockWatcher
for _, event in ipairs({ "ADDON_ACTION_BLOCKED", "ADDON_ACTION_FORBIDDEN", "MACRO_ACTION_BLOCKED", "MACRO_ACTION_FORBIDDEN" }) do
	pcall(blockWatcher.RegisterEvent, blockWatcher, event)
end
blockWatcher:SetScript("OnEvent", function(_, event, first, second)
	local addon, func = first, second
	local isMacro = event:find("^MACRO") ~= nil
	if isMacro then
		addon, func = "macro", first
	end
	local entry, isNew = recordBlocked(event, addon, func)
	if not isNew then
		return
	end
	-- Another addon's protected call is not ours to report in chat. Keep it in
	-- /ww debug only, so e.g. OpenMap's SetPassThroughButtons refusal does not
	-- look like a Warsong Watch error. Macro refusals are printed because they
	-- are the case this diagnostic exists for.
	local own = isOwnAddon(addon) or isMacro
	if own then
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
	if #NS.AnnounceQueue > 0 then
		out(("announcements: %d held (chat lockdown or waiting for a key press)"):format(#NS.AnnounceQueue))
	end

	local ownCount, foreignCount = 0, 0
	for _, entry in ipairs(NS.Blocked) do
		if entry.foreign then
			foreignCount = foreignCount + 1
		else
			ownCount = ownCount + 1
		end
	end
	if ownCount == 0 then
		out("blocked by the client for this addon: nothing this session")
	else
		local taintHint = false
		for index = #NS.Blocked, 1, -1 do
			local entry = NS.Blocked[index]
			if not entry.foreign then
				out(("blocked: %s %s (%s) %ds ago x%d"):format(entry.event, entry.func, entry.addon,
					math.max(0, time() - (entry.when or 0)), entry.count or 1))
				if entry.func:find("SetRaidTarget") or entry.func:find("FocusUnit") or entry.func == "UNKNOWN()" then
					taintHint = true
				end
			end
		end
		if taintHint then
			out("those are taint findings: /console taintLog 2, reproduce, then Logs/taint.log names the origin")
		end
	end
	if foreignCount > 0 then
		out(("%d refusal(s) from other addons are hidden from chat; recent:"):format(foreignCount))
		local shown = 0
		for index = #NS.Blocked, 1, -1 do
			local entry = NS.Blocked[index]
			if entry.foreign then
				out(("  other addon: %s %s (%s) %ds ago x%d"):format(entry.event, entry.func, entry.addon,
					math.max(0, time() - (entry.when or 0)), entry.count or 1))
				shown = shown + 1
				if shown >= 3 then
					break
				end
			end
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
	elseif message == "enemies" then
		if NS.Enemies then
			NS.Enemies:Toggle()
		end
	else
		DEFAULT_CHAT_FRAME:AddMessage(("|cff00d4ffWarsong Watch|r v%s — /ww toggles the window, /ww enemies toggles the enemies list, /ww settings opens settings, /ww debug shows client diagnostics."):format(NS.VERSION))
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
		if NS.Enemies then
			NS.Enemies:Initialize()
		end
		if NS.Minimap then
			NS.Minimap:Initialize()
		end
		if NS.Options then
			NS.Options:Initialize()
		end
	end
end)
