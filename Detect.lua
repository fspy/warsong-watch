-- Warsong Watch: automatic detection and recent encounters.
--
-- Forever has no combat-log payload for addons, so an enemy is "seen" when his
-- nameplate, target, focus or mouseover token is readable. Values the client
-- keeps secret (battleground names/class/level) are skipped, never guessed.
--
-- Wins come from PARTY_KILL (our killing blow or our pet's); losses from the
-- death recap. The seen record stays local for now.

local ADDON, NS = ...
local Detect = {}
NS.Detect = Detect

local SCAN_INTERVAL = 1
local SIGHTING_GAP = 60          -- a >60 s gap counts as a new sighting
local ALERT_COOLDOWN = 300
local CLEANUP_INTERVAL = 2
local GUID_LIMIT = 2000

local function readable(value)
	if value == nil then
		return nil
	end
	if issecretvalue and issecretvalue(value) then
		return nil
	end
	return value
end

function Detect:Initialize()
	if self.initialized then
		return
	end
	self.initialized = true
	self.plates = {}
	self.guidNames = {}
	self.guidCount = 0
	self.alertAt = {}
	self.dirty = false

	local frame = CreateFrame("Frame")
	frame:RegisterEvent("NAME_PLATE_UNIT_ADDED")
	frame:RegisterEvent("NAME_PLATE_UNIT_REMOVED")
	frame:RegisterEvent("PLAYER_TARGET_CHANGED")
	frame:RegisterEvent("UPDATE_MOUSEOVER_UNIT")
	frame:RegisterEvent("PLAYER_ENTERING_WORLD")
	frame:RegisterEvent("PARTY_KILL")
	frame:RegisterEvent("PLAYER_DEAD")
	frame:SetScript("OnEvent", function(_, event, ...)
		if event == "NAME_PLATE_UNIT_ADDED" then
			local unit = ...
			if type(unit) == "string" then
				Detect.plates[unit] = true
				Detect:ScanUnit(unit)
			end
		elseif event == "NAME_PLATE_UNIT_REMOVED" then
			local unit = ...
			if type(unit) == "string" then
				Detect.plates[unit] = nil
			end
		elseif event == "PLAYER_TARGET_CHANGED" then
			Detect:ScanUnit("target")
		elseif event == "UPDATE_MOUSEOVER_UNIT" then
			Detect:ScanUnit("mouseover")
		elseif event == "PLAYER_ENTERING_WORLD" then
			Detect.plates = {}
		elseif event == "PARTY_KILL" then
			local attackerGUID, targetGUID = ...
			Detect:PartyKillEvent(attackerGUID, targetGUID)
		elseif event == "PLAYER_DEAD" then
			C_Timer.After(1, function()
				Detect:CheckDeathRecap()
			end)
		end
	end)

	C_Timer.NewTicker(SCAN_INTERVAL, function()
		Detect:ScanVisible()
	end)
	C_Timer.NewTicker(CLEANUP_INTERVAL, function()
		Detect:Flush()
	end)
end

function Detect:ScanVisible()
	for unit in pairs(self.plates) do
		local ok, exists = pcall(UnitExists, unit)
		if ok and readable(exists) then
			self:ScanUnit(unit)
		else
			self.plates[unit] = nil
		end
	end
	self:ScanUnit("target")
	self:ScanUnit("focus")
	self:ScanUnit("mouseover")
end

function Detect:RememberGUID(guid, name)
	if type(guid) ~= "string" or guid == "" or type(name) ~= "string" then
		return
	end
	if not self.guidNames[guid] then
		self.guidCount = self.guidCount + 1
		if self.guidCount > GUID_LIMIT then
			self.guidNames = {}
			self.guidCount = 0
		end
	end
	self.guidNames[guid] = name
end

function Detect:NameFromGUID(guid)
	guid = readable(guid)
	if type(guid) ~= "string" then
		return nil
	end
	local name = self.guidNames[guid]
	if name then
		return name
	end
	if not guid:find("^Player%-") then
		return nil
	end
	if GetPlayerInfoByGUID then
		local ok, _, _, _, _, _, rawName, rawSurname = pcall(GetPlayerInfoByGUID, guid)
		if ok then
			rawName = readable(rawName)
			rawSurname = readable(rawSurname)
			if type(rawName) == "string" and rawName ~= "" then
				name = NS:JoinSurname(rawName, rawSurname)
				if name then
					self:RememberGUID(guid, name)
					return name
				end
			end
		end
	end
	return nil
end

function Detect:ScanUnit(unit)
	if type(unit) ~= "string" then
		return
	end
	self.scans = (self.scans or 0) + 1
	self.lastUnit = unit
	self.lastScanAt = time()
	local ok, exists = pcall(UnitExists, unit)
	if not ok or not readable(exists) then
		return
	end
	if not readable(UnitIsPlayer(unit)) then
		return
	end

	local name = NS:UnitFullName(unit)
	if not name then
		return
	end
	local guid = readable(UnitGUID(unit))
	if type(guid) == "string" then
		self:RememberGUID(guid, name)
	end

	local isEnemy = readable(UnitIsEnemy("player", unit))
	local classFile = NS:ClassFile(unit)
	local level = NS:UnitLevelSafe(unit)
	local guild = NS:UnitGuild(unit)
	local faction = readable(UnitFactionGroup(unit))
	local race
	if UnitRace then
		local raceOK, _, raceFile = pcall(UnitRace, unit)
		if raceOK then
			race = readable(raceFile)
		end
	end

	local kos = NS:IsKOS(name)
	local guildKOS = guild and NS:IsGuildKOS(guild) or false
	if not isEnemy and not kos and not guildKOS then
		return
	end

	self:RecordSighting(name, classFile, level, guild, faction, race)
	if kos then
		self:Alert("P:" .. name, "Kill on Sight", name, guild)
	elseif guildKOS then
		self:Alert("G:" .. guild, "Guild watch", name, guild)
	end
end

function Detect:RecordSighting(name, classFile, level, guild, faction, race)
	local now = NS:Now()
	local seen = NS.db.seen[name]
	if not seen then
		seen = {
			firstSeen = now,
			count = 0,
			wins = 0,
			losses = 0,
		}
		NS.db.seen[name] = seen
	end
	if not seen.lastSeen or now - seen.lastSeen > SIGHTING_GAP then
		seen.count = (seen.count or 0) + 1
	end
	seen.lastSeen = now
	seen.class = classFile or seen.class
	seen.level = level or seen.level
	seen.guild = guild or seen.guild
	seen.faction = faction or seen.faction
	seen.race = race or seen.race
	seen.seenBy = NS:PlayerFullName() or seen.seenBy

	local mapID = NS:CurrentMapID()
	if mapID and NS:MapName(mapID) then
		seen.map = mapID
		seen.zone = nil
	else
		seen.map = nil
		seen.zone = NS:CurrentZoneName() or seen.zone
	end

	local kos = NS:KOSEntry(name)
	if kos and not kos.deleted then
		kos.lastSeen = now
		kos.seenBy = seen.seenBy
	end
	if guild then
		local guildEntry = NS:GuildEntry(guild)
		if guildEntry and not guildEntry.deleted then
			guildEntry.lastSeen = now
			guildEntry.lastMember = name
			guildEntry.seenBy = seen.seenBy
		end
	end

	self.dirty = true
end

function Detect:Alert(key, title, name, guild)
	local now = GetTime()
	if self.alertAt[key] and now - self.alertAt[key] < ALERT_COOLDOWN then
		return
	end
	self.alertAt[key] = now

	local text = name
	if guild and guild ~= "" then
		text = text .. " <" .. guild .. ">"
	end
	local where = NS:LocationName(NS.db.seen[name])
	if where then
		text = text .. " — " .. where
	end
	DEFAULT_CHAT_FRAME:AddMessage(("|cffff4444[Warsong Watch]|r %s: %s"):format(title, text))
	if NS.db.options.popup and NS.UI then
		NS.UI:ShowAlert(title, text)
	end
	if NS.db.options.sound and SOUNDKIT and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON then
		pcall(PlaySound, SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
	end
end

function Detect:IsMineGUID(guid)
	guid = readable(guid)
	if type(guid) ~= "string" then
		return false
	end
	return guid == readable(UnitGUID("player")) or guid == readable(UnitGUID("pet"))
end

function Detect:PartyKillEvent(attackerGUID, targetGUID)
	if not self:IsMineGUID(attackerGUID) then
		return
	end
	local name = self:NameFromGUID(targetGUID)
	if not name then
		return
	end
	if not NS.db.seen[name] then
		self:RecordSighting(name)
	end
	local seen = NS.db.seen[name]
	if not seen then
		return
	end
	seen.wins = (seen.wins or 0) + 1
	seen.lastResult = "win"
	seen.lastSeen = NS:Now()
	self.dirty = true
end

function Detect:CheckDeathRecap()
	if not (C_DeathRecap and C_DeathRecap.GetRecapEvents) then
		return
	end
	local ok, events = pcall(C_DeathRecap.GetRecapEvents)
	if not ok or type(events) ~= "table" then
		return
	end
	if issecrettable and issecrettable(events) then
		return
	end
	local event = events[1]
	if type(event) ~= "table" or (issecrettable and issecrettable(event)) then
		return
	end
	local stamp = readable(event.timestamp)
	if type(stamp) == "number" and stamp > 1000000000 and math.abs(time() - stamp) > 60 then
		return
	end
	local sourceGUID = readable(event.sourceGUID)
	if sourceGUID and not sourceGUID:find("^Player%-") and not self.guidNames[sourceGUID] then
		return
	end
	local name = self:NameFromGUID(sourceGUID)
	if not name then
		local sourceName = readable(event.sourceName)
		if type(sourceName) == "string" and sourceName ~= "" and NS.db.seen[sourceName] then
			name = sourceName
		end
	end
	if not name then
		return
	end
	if not NS.db.seen[name] then
		self:RecordSighting(name)
	end
	local seen = NS.db.seen[name]
	if not seen then
		return
	end
	seen.losses = (seen.losses or 0) + 1
	seen.lastResult = "loss"
	seen.lastSeen = NS:Now()
	self.dirty = true
end

function Detect:Flush()
	if not self.dirty then
		return
	end
	self.dirty = false
	if NS.UI and NS.UI.frame and NS.UI.frame:IsShown() then
		NS.UI:Refresh()
	end
end
