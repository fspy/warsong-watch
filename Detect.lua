-- Warsong Watch: automatic detection, recent encounters and live alerts.
--
-- Forever has no combat-log payload for addons, so an enemy is "seen" when his
-- nameplate, target, focus or mouseover token is readable. Values the client
-- keeps secret (battleground names/class/level) are skipped, never guessed.
--
-- Wins come from PARTY_KILL (our killing blow or our pet's); losses from the
-- death recap. Sightings are local and, for KOS/guild-watch names, shared with
-- the sync engine as merge-only observations.

local ADDON, NS = ...
local Detect = {}
NS.Detect = Detect

local SCAN_INTERVAL = 1
local SIGHTING_GAP = 60          -- a >60 s gap counts as a new sighting
local CLEANUP_INTERVAL = 2
local GUID_LIMIT = 2000
local ACTIVE_TTL = 15            -- seconds a nearby enemy stays in the floating list
local TARGET_STALE = 2.5         -- seconds without "targeting me" before it clears
local GONE_WINDOW = 1.5          -- seconds a vanished nameplate can still be credited
local OBSERVE_INTERVAL = 120     -- minimum gap between sighting syncs per name
local ALERT_COOLDOWN = {
	kos = 300,
	guild = 300,
	enemy = 300,
	stealth = 120,
	targeting = 30,
}

-- Spy's proven Forever spell IDs: Stealth ranks, Vanish, Shadowmeld, Prowl.
local STEALTH_SPELLS = {
	[1784] = true, [1785] = true, [1786] = true, [1787] = true,
	[1856] = true, [1857] = true, [58984] = true,
}
local PROWL_SPELLS = { [5215] = true, [6783] = true, [9913] = true }
local WATCHED_UNITS = { target = true, focus = true, mouseover = true }

local function readable(value)
	if value == nil then
		return nil
	end
	if issecretvalue and issecretvalue(value) then
		return nil
	end
	return value
end

local function isWatchedUnit(unit)
	return type(unit) == "string"
		and (WATCHED_UNITS[unit] or unit:find("^nameplate%d+$") ~= nil)
end

function Detect:Initialize()
	if self.initialized then
		return
	end
	self.initialized = true
	self.plates = {}
	self.plateInfo = {}
	self.gonePlates = {}
	self.guidNames = {}
	self.guidCount = 0
	self.alertAt = {}
	self.observed = {}
	self.active = {}
	self.activeByUnit = {}
	self.targetingAt = {}
	self.targetingAlerted = {}
	self.castAt = {}
	self.stats = {}
	self.dirty = false

	local frame = CreateFrame("Frame")
	self.frame = frame
	frame:RegisterEvent("NAME_PLATE_UNIT_ADDED")
	frame:RegisterEvent("NAME_PLATE_UNIT_REMOVED")
	frame:RegisterEvent("PLAYER_TARGET_CHANGED")
	frame:RegisterEvent("UPDATE_MOUSEOVER_UNIT")
	frame:RegisterEvent("PLAYER_ENTERING_WORLD")
	frame:RegisterEvent("PARTY_KILL")
	frame:RegisterEvent("PLAYER_DEAD")
	frame:RegisterEvent("UNIT_SPELLCAST_SUCCEEDED")
	frame:SetScript("OnEvent", function(_, event, ...)
		if event == "NAME_PLATE_UNIT_ADDED" then
			local unit = ...
			if type(unit) == "string" then
				Detect.plates[unit] = true
				Detect.gonePlates[unit] = nil
				Detect:ScanUnit(unit)
			end
		elseif event == "NAME_PLATE_UNIT_REMOVED" then
			local unit = ...
			if type(unit) == "string" then
				Detect.plates[unit] = nil
				local info = Detect.plateInfo[unit]
				if info then
					Detect.gonePlates[unit] = {
						name = info.name,
						enemy = info.enemy,
						guild = info.guild,
						at = GetTime(),
					}
				end
				Detect.plateInfo[unit] = nil
			end
		elseif event == "PLAYER_TARGET_CHANGED" then
			Detect:ScanUnit("target")
		elseif event == "UPDATE_MOUSEOVER_UNIT" then
			Detect:ScanUnit("mouseover")
		elseif event == "PLAYER_ENTERING_WORLD" then
			Detect.plates = {}
			Detect.plateInfo = {}
			Detect.gonePlates = {}
			Detect.active = {}
			Detect.activeByUnit = {}
			Detect.targetingAt = {}
		elseif event == "PARTY_KILL" then
			local attackerGUID, targetGUID = ...
			Detect:PartyKillEvent(attackerGUID, targetGUID)
		elseif event == "PLAYER_DEAD" then
			C_Timer.After(1, function()
				Detect:CheckDeathRecap()
			end)
		elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
			local unit, castGUID, spellID = ...
			Detect:SpellCast(unit, spellID)
		end
	end)

	C_Timer.NewTicker(SCAN_INTERVAL, function()
		Detect:ScanVisible()
	end)
	C_Timer.NewTicker(CLEANUP_INTERVAL, function()
		Detect:Cleanup()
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
	self:Cleanup()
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

function Detect:VisibleHere(unit)
	if type(unit) ~= "string" then
		return false
	end
	if unit:find("^nameplate%d+$") then
		return true
	end
	local ok, value = pcall(UnitIsVisible, unit)
	if not ok then
		return true
	end
	local visible = readable(value)
	return visible ~= false
end

function Detect:DropActive(unit)
	local key = self.activeByUnit[unit]
	if not key then
		return
	end
	self.activeByUnit[unit] = nil
	if self.active[key] and self.active[key].token == unit then
		self.active[key] = nil
	end
end

function Detect:TouchActive(unit, name, guid, classFile, level, guild, faction, race, isEnemy, kos, guildKOS, mapID, zone)
	local now = NS:Now()
	local key = guid or name
	local entry = self.active[key]
	if not entry then
		entry = { firstSeen = now, name = name }
		self.active[key] = entry
	end
	entry.name = name
	entry.guid = guid
	entry.token = unit
	entry.class = classFile or entry.class
	entry.level = level or entry.level
	entry.guild = guild or entry.guild
	entry.faction = faction or entry.faction
	entry.race = race or entry.race
	entry.enemy = isEnemy == true or kos or guildKOS
	entry.kos = kos and true or nil
	entry.guildKOS = guildKOS and true or nil
	entry.lastSeen = now
	entry.map = mapID
	entry.zone = zone
	entry.goneAt = nil
	self.activeByUnit[unit] = key
	return entry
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
		self.plateInfo[unit] = nil
		return
	end
	if not readable(UnitIsPlayer(unit)) then
		self.plateInfo[unit] = nil
		return
	end

	local name = NS:UnitFullName(unit)
	if not name then
		self.plateInfo[unit] = nil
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
	self.plateInfo[unit] = {
		name = name,
		enemy = isEnemy == true,
		guild = guild,
		class = classFile,
		level = level,
	}

	local kos = NS:IsKOS(name)
	local guildKOS = guild and NS:IsGuildKOS(guild) or false
	if not isEnemy and not kos and not guildKOS then
		self:DropActive(unit)
		return
	end

	-- A focused/targeted player can stay selected while in another zone or far
	-- away. Do not record that as a sighting here, and never send our own zone
	-- as their location.
	if not self:VisibleHere(unit) then
		self:DropActive(unit)
		return
	end

	local mapID = NS:CurrentMapID()
	local zone = NS:CurrentZoneName()
	self:TouchActive(unit, name, guid, classFile, level, guild, faction, race, isEnemy, kos, guildKOS, mapID, zone)
	self:RecordSighting(name, classFile, level, guild, faction, race, isEnemy, kos, guildKOS, mapID, zone)

	if kos then
		self:Alert("kos", "P:" .. name, name, guild)
	elseif guildKOS then
		self:Alert("guild", "G:" .. tostring(guild), name, guild)
	elseif isEnemy then
		self:Alert("enemy", "E:" .. name, name, guild)
	end

	if isEnemy or kos or guildKOS then
		self:CheckTargeting(unit, name, guild)
	end
end

function Detect:RecordSighting(name, classFile, level, guild, faction, race, isEnemy, kos, guildKOS, mapID, zone)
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
	local previous = {
		guild = seen.guild,
		class = seen.class,
		level = seen.level,
		map = seen.map,
		zone = seen.zone,
	}
	local newSighting = not seen.lastSeen or now - seen.lastSeen > SIGHTING_GAP
	if newSighting then
		seen.count = (seen.count or 0) + 1
	end
	seen.lastSeen = math.max(seen.lastSeen or 0, now)
	seen.class = classFile or seen.class
	seen.level = level or seen.level
	seen.guild = guild or seen.guild
	seen.faction = faction or seen.faction
	seen.race = race or seen.race
	local seenBy = NS:PlayerFullName() or seen.seenBy
	seen.seenBy = seenBy

	if mapID and NS:MapName(mapID) then
		seen.map = mapID
		seen.zone = nil
	else
		seen.map = nil
		seen.zone = zone or seen.zone
	end

	local metadataChanged = previous.guild ~= seen.guild
		or previous.class ~= seen.class
		or previous.level ~= seen.level
		or previous.map ~= seen.map
		or previous.zone ~= seen.zone

	local kosEntry = NS:KOSEntry(name)
	if kosEntry and not kosEntry.deleted then
		if not kosEntry.lastSeen or now > kosEntry.lastSeen then
			kosEntry.lastSeen = now
			kosEntry.seenBy = seenBy
			if mapID and NS:MapName(mapID) then
				kosEntry.seenMap = mapID
				kosEntry.seenZone = nil
			elseif zone then
				kosEntry.seenZone = zone
				kosEntry.seenMap = nil
			end
		end
		-- A sighting fills in the target's guild/class/level; the list used to
		-- keep "unknown" forever once a name was added by hand.
		if guild and guild ~= "" and kosEntry.guild ~= guild then
			kosEntry.guild = guild
			metadataChanged = true
		end
		if classFile and kosEntry.class ~= classFile then
			kosEntry.class = classFile
		end
		if level and kosEntry.level ~= level then
			kosEntry.level = level
		end
	end

	if guild then
		local guildEntry = NS:GuildEntry(guild)
		if guildEntry and not guildEntry.deleted then
			if not guildEntry.lastSeen or now >= guildEntry.lastSeen then
				guildEntry.lastSeen = now
				guildEntry.lastMember = name
				guildEntry.seenBy = seenBy
				if mapID and NS:MapName(mapID) then
					guildEntry.seenMap = mapID
					guildEntry.seenZone = nil
				elseif zone then
					guildEntry.seenZone = zone
					guildEntry.seenMap = nil
				end
			end
		end
	end

	self.dirty = true
	local force = newSighting or metadataChanged
	if kos then
		self:QueueObservation("P", name, force)
	end
	if guildKOS and guild then
		self:QueueObservation("G", guild, force)
	end
end

function Detect:QueueObservation(kind, key, force)
	if not (NS.Sync and NS.Sync.QueueObservation and NS.Sync:Enabled()) then
		return
	end
	local now = NS:Now()
	local id = kind .. ":" .. tostring(key):lower()
	local last = self.observed[id]
	if not force and last and now - last < OBSERVE_INTERVAL then
		return
	end
	self.observed[id] = now
	NS.Sync:QueueObservation(kind, key)
end

function Detect:IsTargeting(name)
	local at = self.targetingAt[name]
	return at ~= nil and (GetTime() - at) <= TARGET_STALE
end

function Detect:CheckTargeting(unit, name, guild)
	if not name then
		return
	end
	local ok, same = pcall(UnitIsUnit, unit .. "target", "player")
	if not ok or not readable(same) then
		return
	end
	if same ~= true then
		return
	end
	local now = GetTime()
	local was = self.targetingAt[name]
	self.targetingAt[name] = now
	if was and now - was <= TARGET_STALE then
		return
	end
	local alerted = self.targetingAlerted[name]
	if alerted and now - alerted < ALERT_COOLDOWN.targeting then
		return
	end
	self.targetingAlerted[name] = now
	self:Alert("targeting", "T:" .. name, name, guild)
end

function Detect:SpellCast(unit, spellID)
	if not isWatchedUnit(unit) then
		return
	end
	local name = NS:UnitFullName(unit)
	local gone = false
	if not name then
		local last = self.gonePlates[unit]
		if last and GetTime() - last.at <= GONE_WINDOW then
			name, gone = last.name, true
		end
	end
	if not name then
		return
	end
	if not gone and not self:VisibleHere(unit) then
		return
	end
	local info = gone and self.gonePlates[unit] or self.plateInfo[unit]
	spellID = readable(spellID)
	if type(spellID) ~= "number" then
		return
	end
	local kind = STEALTH_SPELLS[spellID] and "stealth"
		or (PROWL_SPELLS[spellID] and "prowl" or nil)
	if not kind then
		return
	end
	local enemy = info and info.enemy
	local exists, existsValue = pcall(UnitExists, unit)
	if exists and readable(existsValue) then
		local enemyOK, enemyValue = pcall(UnitIsEnemy, "player", unit)
		if enemyOK then
			local readableEnemy = readable(enemyValue)
			if readableEnemy ~= nil then
				enemy = readableEnemy
			end
		end
	end
	if enemy ~= true then
		return
	end
	local key = name .. ":" .. spellID
	local now = GetTime()
	if self.castAt[key] and now - self.castAt[key] < 2 then
		return
	end
	self.castAt[key] = now
	local guild = (info and info.guild) or (NS.db.seen[name] and NS.db.seen[name].guild)
	if gone and self.gonePlates[unit] and now - self.gonePlates[unit].at > GONE_WINDOW then
		return
	end
	self:Alert("stealth", "S:" .. name, name, guild, kind == "prowl" and "Prowl" or nil)
end

function Detect:Alert(kind, key, name, guild, titleOverride)
	if not name then
		return
	end
	key = key or (kind .. ":" .. name)
	local options = NS.db and NS.db.options
	if not options then
		return
	end
	local kinds = options.alertKinds or {}
	if kinds[kind] == false then
		return
	end
	if options.pauseOnTaxi ~= false and NS:OnTaxi() then
		return
	end
	local now = GetTime()
	local cooldown = ALERT_COOLDOWN[kind] or 300
	if self.alertAt[key] and now - self.alertAt[key] < cooldown then
		return
	end
	self.alertAt[key] = now

	local titles = {
		kos = "Kill on Sight",
		guild = "Guild watch",
		enemy = "Enemy seen",
		stealth = "Stealth",
		targeting = "Targeting you",
	}
	local title = titleOverride or titles[kind] or "Alert"
	if (not guild or guild == "") and NS.db.kos[name] then
		guild = NS.db.kos[name].guild
	end
	local text = name
	if guild and guild ~= "" then
		text = text .. " <" .. guild .. ">"
	end
	local seen = NS.db.seen[name]
	local where = (seen and NS:LocationName(seen))
		or (NS.db.kos[name] and NS:SeenLocationName(NS.db.kos[name]))
	if where then
		text = text .. " — " .. where
	end

	if options.alertChat ~= false then
		DEFAULT_CHAT_FRAME:AddMessage(("|cffff4444[Warsong Watch]|r %s: %s"):format(title, text))
	end
	local popupKinds = options.popupKinds or {}
	if options.popup and popupKinds[kind] ~= false and NS.UI then
		local classFile = (seen and seen.class)
			or (NS.db.kos[name] and NS.db.kos[name].class)
		NS.UI:ShowAlert({
			title = title,
			name = name,
			guild = guild,
			where = where,
			kind = kind,
			class = classFile,
		})
	end
	local soundKinds = options.soundKinds or {}
	if options.sound and soundKinds[kind] ~= false then
		if NS.Sounds then
			NS.Sounds:PlayFor(kind)
		elseif SOUNDKIT and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON then
			pcall(PlaySound, SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
		end
	end
	if NS.BroadcastAlert then
		NS:BroadcastAlert(("%s: %s"):format(title, text), kind)
	end
	-- A new sighting of a Kill-on-Sight target, a watched guild member or any
	-- enemy brings the enemies window back if the player had closed it. The
	-- kind checks above mean this only runs for alerts that are enabled.
	if NS.Enemies and NS.db.options.enemies.autoShow ~= false
		and (kind == "kos" or kind == "guild" or kind == "enemy") then
		NS.Enemies:Show()
	end
	self.stats[kind] = (self.stats[kind] or 0) + 1
end

function Detect:EnemyList()
	local now = NS:Now()
	local list, present = {}, {}
	for _, entry in pairs(self.active) do
		if entry.enemy and entry.name then
			present[entry.name] = true
			list[#list + 1] = {
				name = entry.name,
				class = entry.class,
				level = entry.level,
				guild = entry.guild,
				lastSeen = entry.lastSeen,
				where = NS:MapName(entry.map) or entry.zone,
				kos = entry.kos,
				guildKOS = entry.guildKOS,
				targeting = self:IsTargeting(entry.name),
				active = true,
			}
		end
	end
	local cutoff = now - 15 * 60
	for name, entry in pairs(NS.db.kos) do
		if not entry.deleted and entry.lastSeen and entry.lastSeen >= cutoff and not present[name] then
			list[#list + 1] = {
				name = name,
				class = entry.class,
				level = entry.level,
				guild = entry.guild,
				lastSeen = entry.lastSeen,
				where = NS:SeenLocationName(entry),
				kos = true,
				seenBy = entry.seenBy,
				active = false,
			}
		end
	end
	table.sort(list, function(left, right)
		if (left.active == true) ~= (right.active == true) then
			return left.active == true
		end
		if (left.targeting == true) ~= (right.targeting == true) then
			return left.targeting == true
		end
		if (left.kos == true) ~= (right.kos == true) then
			return left.kos == true
		end
		if (left.lastSeen or 0) ~= (right.lastSeen or 0) then
			return (left.lastSeen or 0) > (right.lastSeen or 0)
		end
		return (left.name or "") < (right.name or "")
	end)
	return list
end

function Detect:Cleanup()
	local now = NS:Now()
	local clock = GetTime()
	for key, entry in pairs(self.active) do
		if not entry.lastSeen or now - entry.lastSeen > ACTIVE_TTL then
			self.active[key] = nil
		end
	end
	for unit, key in pairs(self.activeByUnit) do
		if not self.active[key] then
			self.activeByUnit[unit] = nil
		end
	end
	for unit, gone in pairs(self.gonePlates) do
		if clock - gone.at > GONE_WINDOW * 4 then
			self.gonePlates[unit] = nil
		end
	end
	for name, at in pairs(self.targetingAt) do
		if clock - at > TARGET_STALE then
			self.targetingAt[name] = nil
		end
	end
	for key, at in pairs(self.castAt) do
		if clock - at > 10 then
			self.castAt[key] = nil
		end
	end
	for key, at in pairs(self.targetingAlerted) do
		if clock - at > 600 then
			self.targetingAlerted[key] = nil
		end
	end
	for key, at in pairs(self.alertAt) do
		if clock - at > 3600 then
			self.alertAt[key] = nil
		end
	end
	for key, at in pairs(self.observed) do
		if now - at > 3600 then
			self.observed[key] = nil
		end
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
	seen.lastSeen = math.max(seen.lastSeen or 0, NS:Now())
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
	seen.lastSeen = math.max(seen.lastSeen or 0, NS:Now())
	self.dirty = true
end

function Detect:Flush()
	if not self.dirty then
		return
	end
	self.dirty = false
	if NS.UI and NS.UI.frame and NS.UI.frame:IsShown() then
		NS.UI:Refresh()
	elseif NS.Enemies and NS.Enemies.frame and NS.Enemies.frame:IsShown() then
		NS.Enemies:Refresh()
	end
end
