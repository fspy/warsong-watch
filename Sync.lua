-- Warsong Watch: live sync.
--
-- Measured lanes on Forever:
--   * guild/party/raid addon messages: 10 burst per prefix, then ~1/s; four
--     prefixes give 40 burst and ~4/s. One send reaches every member.
--   * whisper: no per-prefix throttle; one send per peer.
--   * custom channel: 10 burst, then ~0.18/s — discovery only, never bulk.
--
-- Wire format is text, one author per message, records separated by ';':
--   W1|H|<author>|<since>
--   W1|R|<kind>|<author>|<record>
--   W1|D|<kind>|<author>|<record>;<record>;...
-- record: n=<name>|r=<reason mask>|s=<seq>|t=<changed>|b=<addedBy>|g=<guild>|d=1

local ADDON, NS = ...
local Sync = {}
NS.Sync = Sync

local PREFIXES = NS.PREFIXES
local PREFIX_SET = {}
for _, prefix in ipairs(PREFIXES) do
	PREFIX_SET[prefix] = true
end

local MAX_MESSAGE = 250
local WHISPER_INTERVAL = 0.1
local HELLO_INTERVAL = 240
local HELLO_REPLY_COOLDOWN = 5
local HELLO_OVERLAP = 3600
local DIFF_MESSAGE_CAP = 200
local BASE36 = "0123456789abcdefghijklmnopqrstuvwxyz"

local REASON_BIT = {}
for index, reason in ipairs(NS.Reasons) do
	REASON_BIT[reason.key] = index - 1
end

local function to36(value)
	value = math.floor(tonumber(value) or 0)
	if value <= 0 then
		return "0"
	end
	local out = {}
	while value > 0 do
		local digit = value % 36
		out[#out + 1] = BASE36:sub(digit + 1, digit + 1)
		value = math.floor(value / 36)
	end
	return table.concat(out):reverse()
end

local function from36(text)
	if type(text) ~= "string" or text == "" then
		return nil
	end
	local value = 0
	for index = 1, #text do
		local digit = BASE36:find(text:sub(index, index), 1, true)
		if not digit then
			return nil
		end
		value = value * 36 + (digit - 1)
	end
	return value
end

local function escape(text)
	return (tostring(text or ""):gsub("[%%|;=\n\r]", function(char)
		return ("%%%02X"):format(char:byte())
	end))
end

local function unescape(text)
	return (tostring(text or ""):gsub("%%(%x%x)", function(hex)
		return string.char(tonumber(hex, 16))
	end))
end

local function encodeReasons(set)
	local mask = 0
	for key in pairs(set or {}) do
		local bit = REASON_BIT[key]
		if bit then
			mask = mask + 2 ^ bit
		end
	end
	return ("%04x"):format(mask)
end

local function decodeReasons(hex)
	local mask = tonumber(hex, 16) or 0
	local set = {}
	for index, reason in ipairs(NS.Reasons) do
		local bit = index - 1
		if math.floor(mask / 2 ^ bit) % 2 == 1 then
			set[reason.key] = true
		end
	end
	return set
end

local function addonSend(prefix, message, chatType, target)
	local ok, first, second = pcall(C_ChatInfo.SendAddonMessage, prefix, message, chatType, target)
	if not ok then
		return -1
	end
	if type(second) == "number" then
		return second
	end
	if type(first) == "number" then
		return first
	end
	return -1
end

local function trim(text)
	return (tostring(text or ""):gsub("^%s+", ""):gsub("%s+$", ""))
end

function Sync:Enabled()
	return NS.db and NS.db.sync and NS.db.sync.enabled ~= false
end

function Sync:Mode()
	return (NS.db and NS.db.sync and NS.db.sync.mode) or "guild"
end

function Sync:Peers()
	local set = {}
	local peers = NS.db and NS.db.sync and NS.db.sync.peers
	if type(peers) ~= "table" then
		return set
	end
	for name, on in pairs(peers) do
		if on and type(name) == "string" and name ~= "" then
			set[name] = true
		end
	end
	return set
end

function Sync:PeerCount()
	local count = 0
	for _ in pairs(self:Peers()) do
		count = count + 1
	end
	return count
end

function Sync:PeersText()
	local names = {}
	for name in pairs(self:Peers()) do
		names[#names + 1] = name
	end
	table.sort(names)
	return table.concat(names, ", ")
end

function Sync:SetPeers(text)
	local set = {}
	local me = NS:PlayerFullName()
	for name in tostring(text or ""):gmatch("[^,;]+") do
		name = trim(name)
		if name ~= "" and name ~= me then
			set[name] = true
		end
	end
	NS.db.sync.peers = set
end

function Sync:InPinnedGuild()
	local pin = NS.db and NS.db.sync and NS.db.sync.guild
	if not pin or pin == "" then
		return true
	end
	local guild = GetGuildInfo and GetGuildInfo("player")
	if issecretvalue and issecretvalue(guild) then
		return false
	end
	if type(guild) ~= "string" or guild == "" then
		return false
	end
	return guild:lower() == pin:lower()
end

function Sync:ActiveChatType()
	if not self:Enabled() then
		return nil
	end
	local mode = self:Mode()
	if mode == "guild" then
		if self:InPinnedGuild() and IsInGuild and IsInGuild() then
			return "GUILD"
		end
		return nil
	end
	if mode == "group" then
		if IsInRaid and IsInRaid() then
			return "RAID"
		end
		if IsInGroup and IsInGroup() then
			return "PARTY"
		end
	end
	return nil
end

-- Queue -----------------------------------------------------------------------

function Sync:Enqueue(chatType, target, message, priority)
	if type(message) ~= "string" or #message > MAX_MESSAGE then
		return
	end
	local entry = {
		chatType = chatType,
		target = target,
		message = message,
		tries = 0,
	}
	if priority == 1 then
		self.outbox[#self.outbox + 1] = entry
	else
		self.bulk[#self.bulk + 1] = entry
	end
end

local function removeAt(list, index)
	table.remove(list, index)
end

function Sync:DropTarget(target)
	for _, list in ipairs({ self.outbox, self.bulk }) do
		for index = #list, 1, -1 do
			if list[index].target == target then
				table.remove(list, index)
			end
		end
	end
end

function Sync:PickPrefix(now)
	for offset = 1, #PREFIXES do
		local index = ((self.cursor - 1 + offset - 1) % #PREFIXES) + 1
		if (self.prefixUntil[index] or 0) <= now then
			self.cursor = (index % #PREFIXES) + 1
			return PREFIXES[index], index
		end
	end
end

function Sync:Pump()
	if not self:Enabled() then
		return
	end
	local list, priority
	if #self.outbox > 0 then
		list, priority = self.outbox, 1
	elseif #self.bulk > 0 then
		list, priority = self.bulk, 2
	else
		return
	end
	local entry = list[1]
	local now = GetTime()

	if entry.chatType == "WHISPER" then
		if now < self.nextWhisperAt then
			return
		end
		local result = addonSend(PREFIXES[1], entry.message, "WHISPER", entry.target)
		if result == 0 then
			removeAt(list, 1)
			self.nextWhisperAt = now + WHISPER_INTERVAL
			self.stats.sent = self.stats.sent + 1
		elseif result == 12 or result == 5 then
			removeAt(list, 1)
			self:DropTarget(entry.target)
			self.stats.offline = (self.stats.offline or 0) + 1
		elseif result == 3 or result == 8 then
			entry.tries = entry.tries + 1
			self.nextWhisperAt = now + 1
			if entry.tries > 10 then
				removeAt(list, 1)
			end
		elseif result == 11 then
			entry.tries = entry.tries + 1
			self.nextWhisperAt = now + 2
			if entry.tries > 5 then
				removeAt(list, 1)
			end
		else
			removeAt(list, 1)
			self.stats.errors = (self.stats.errors or 0) + 1
		end
		return
	end

	local prefix, index = self:PickPrefix(now)
	if not prefix then
		return
	end
	local result = addonSend(prefix, entry.message, entry.chatType)
	if result == 0 then
		removeAt(list, 1)
		self.stats.sent = self.stats.sent + 1
	elseif result == 3 then
		self.prefixUntil[index] = now + 1
		entry.tries = entry.tries + 1
		if entry.tries > 20 then
			removeAt(list, 1)
		end
	elseif result == 8 then
		self.prefixUntil[index] = now + 10
		entry.tries = entry.tries + 1
		if entry.tries > 5 then
			removeAt(list, 1)
		end
	elseif result == 7 or result == 12 then
		removeAt(list, 1)
	elseif result == 11 then
		self.prefixUntil[index] = now + 2
		entry.tries = entry.tries + 1
		if entry.tries > 5 then
			removeAt(list, 1)
		end
	else
		removeAt(list, 1)
		self.stats.errors = (self.stats.errors or 0) + 1
	end
end

-- Records ---------------------------------------------------------------------

function Sync:BuildRecord(kind, key)
	local entry, name
	if kind == "P" then
		entry = NS:KOSEntry(key)
		name = key
	else
		entry = NS:GuildEntry(key)
		if entry then
			name = entry.name or key
		end
	end
	if not entry then
		return nil
	end
	local author = entry.author or entry.addedBy or NS:PlayerFullName() or "?"
	local fields = {
		"n=" .. escape(name),
		"r=" .. encodeReasons(entry.reasons or {}),
		"s=" .. to36(entry.seq or 0),
		"t=" .. to36(entry.changed or NS:Now()),
		"a=" .. to36(entry.addedAt or entry.changed or NS:Now()),
	}
	if entry.addedBy then
		fields[#fields + 1] = "b=" .. escape(entry.addedBy)
	end
	if entry.deleted then
		fields[#fields + 1] = "d=1"
	end
	if kind == "P" and entry.guild and entry.guild ~= "" then
		fields[#fields + 1] = "g=" .. escape(entry.guild)
	end
	if kind == "P" and entry.class then
		fields[#fields + 1] = "c=" .. escape(entry.class)
	end
	if kind == "P" and entry.level then
		fields[#fields + 1] = "l=" .. to36(entry.level)
	end
	if kind == "P" then
		if entry.map then
			fields[#fields + 1] = "m=" .. to36(entry.map)
		elseif entry.zone then
			fields[#fields + 1] = "z=" .. escape(entry.zone)
		end
	end
	if entry.lastSeen then
		fields[#fields + 1] = "ls=" .. to36(entry.lastSeen)
	end
	if entry.seenBy then
		fields[#fields + 1] = "lb=" .. escape(entry.seenBy)
	end
	if entry.seenMap then
		fields[#fields + 1] = "sm=" .. to36(entry.seenMap)
	elseif entry.seenZone then
		fields[#fields + 1] = "sz=" .. escape(entry.seenZone)
	end
	if kind == "G" and entry.lastMember then
		fields[#fields + 1] = "mem=" .. escape(entry.lastMember)
	end
	return table.concat(fields, "|"), author
end

local function parseRecord(text)
	local fields = {}
	for part in tostring(text or ""):gmatch("[^|]+") do
		local key, value = part:match("^(%a+)=(.*)$")
		if key then
			fields[key] = value
		end
	end
	if not fields.n then
		return nil
	end
	local record = {
		name = unescape(fields.n),
		reasons = decodeReasons(fields.r),
		seq = from36(fields.s) or 0,
		changed = from36(fields.t) or 0,
		addedAt = fields.a and from36(fields.a) or nil,
		addedBy = fields.b and unescape(fields.b) or nil,
		guild = fields.g and unescape(fields.g) or nil,
		class = fields.c and unescape(fields.c) or nil,
		level = fields.l and from36(fields.l) or nil,
		zone = fields.z and unescape(fields.z) or nil,
		deleted = fields.d == "1",
		map = fields.m and from36(fields.m) or nil,
		lastSeen = fields.ls and from36(fields.ls) or nil,
		seenBy = fields.lb and unescape(fields.lb) or nil,
		seenMap = fields.sm and from36(fields.sm) or nil,
		seenZone = fields.sz and unescape(fields.sz) or nil,
		lastMember = fields.mem and unescape(fields.mem) or nil,
	}
	if record.class and (not RAID_CLASS_COLORS or not RAID_CLASS_COLORS[record.class]) then
		record.class = nil
	end
	if record.level and (record.level < 1 or record.level > 255) then
		record.level = nil
	end
	if record.map and (record.map < 1 or record.map > 10000000) then
		record.map = nil
	end
	if record.seenMap and (record.seenMap < 1 or record.seenMap > 10000000) then
		record.seenMap = nil
	end
	if record.lastSeen and (record.lastSeen <= 0 or record.lastSeen > NS:Now() + 300) then
		record.lastSeen = nil
	end
	if record.addedAt and (record.addedAt <= 0 or record.addedAt > NS:Now() + 300) then
		record.addedAt = nil
	end
	if record.name == "" or #record.name > 64 then
		return nil
	end
	if record.addedBy and #record.addedBy > 64 then
		record.addedBy = nil
	end
	if record.guild and #record.guild > 64 then
		record.guild = nil
	end
	if record.zone and (record.zone == "" or #record.zone > 64) then
		record.zone = nil
	end
	if record.seenBy and (record.seenBy == "" or #record.seenBy > 64) then
		record.seenBy = nil
	end
	if record.seenZone and (record.seenZone == "" or #record.seenZone > 64) then
		record.seenZone = nil
	end
	if record.lastMember and (record.lastMember == "" or #record.lastMember > 64) then
		record.lastMember = nil
	end
	return record
end

-- Observations are small, merge-only sightings. They deliberately carry no
-- reasons, seq or adder: they update when and where a name was last seen.
local function parseObservation(text)
	local fields = {}
	for part in tostring(text or ""):gmatch("[^|]+") do
		local key, value = part:match("^(%a+)=(.*)$")
		if key then
			fields[key] = value
		end
	end
	if not fields.n or not fields.t then
		return nil
	end
	local record = {
		name = unescape(fields.n),
		lastSeen = from36(fields.t),
		seenBy = fields.b and unescape(fields.b) or nil,
		guild = fields.g and unescape(fields.g) or nil,
		class = fields.c and unescape(fields.c) or nil,
		level = fields.l and from36(fields.l) or nil,
		seenMap = fields.m and from36(fields.m) or nil,
		seenZone = fields.z and unescape(fields.z) or nil,
		lastMember = fields.mem and unescape(fields.mem) or nil,
	}
	if record.name == "" or #record.name > 64 then
		return nil
	end
	if not record.lastSeen or record.lastSeen <= 0 or record.lastSeen > NS:Now() + 300 then
		return nil
	end
	if record.class and (not RAID_CLASS_COLORS or not RAID_CLASS_COLORS[record.class]) then
		record.class = nil
	end
	if record.level and (record.level < 1 or record.level > 255) then
		record.level = nil
	end
	if record.seenMap and (record.seenMap < 1 or record.seenMap > 10000000) then
		record.seenMap = nil
	end
	if record.seenBy and (record.seenBy == "" or #record.seenBy > 64) then
		record.seenBy = nil
	end
	if record.guild and (record.guild == "" or #record.guild > 64) then
		record.guild = nil
	end
	if record.seenZone and (record.seenZone == "" or #record.seenZone > 64) then
		record.seenZone = nil
	end
	if record.lastMember and (record.lastMember == "" or #record.lastMember > 64) then
		record.lastMember = nil
	end
	return record
end

function Sync:QueueRecord(kind, key)
	if not self:Enabled() then
		return
	end
	local record, author = self:BuildRecord(kind, key)
	if not record then
		return
	end
	local message = ("W1|R|%s|%s|%s"):format(kind, escape(author), record)
	if #message > MAX_MESSAGE then
		return
	end
	local chatType = self:ActiveChatType()
	if chatType then
		self:Enqueue(chatType, nil, message, 1)
	else
		for peer in pairs(self:Peers()) do
			self:Enqueue("WHISPER", peer, message, 1)
		end
	end
end

-- A sighting is smaller than an edit and may be sent often, so it travels as
-- its own merge-only operation. Receivers only move last-seen forward.
function Sync:QueueObservation(kind, key)
	if not self:Enabled() then
		return
	end
	local fields, name, observer
	if kind == "P" then
		local entry = NS:KOSEntry(key)
		if not entry or entry.deleted or not entry.lastSeen then
			return
		end
		name = key
		observer = NS:PlayerFullName() or entry.seenBy or "?"
		fields = {
			"n=" .. escape(name),
			"t=" .. to36(entry.lastSeen),
			"b=" .. escape(observer),
		}
		if entry.seenMap then
			fields[#fields + 1] = "m=" .. to36(entry.seenMap)
		elseif entry.seenZone then
			fields[#fields + 1] = "z=" .. escape(entry.seenZone)
		end
		if entry.guild and entry.guild ~= "" then
			fields[#fields + 1] = "g=" .. escape(entry.guild)
		end
		if entry.class then
			fields[#fields + 1] = "c=" .. escape(entry.class)
		end
		if entry.level then
			fields[#fields + 1] = "l=" .. to36(entry.level)
		end
	else
		local entry = NS:GuildEntry(key)
		if not entry or entry.deleted or not entry.lastSeen then
			return
		end
		name = entry.name or key
		observer = NS:PlayerFullName() or entry.seenBy or "?"
		fields = {
			"n=" .. escape(name),
			"t=" .. to36(entry.lastSeen),
			"b=" .. escape(observer),
		}
		if entry.lastMember then
			fields[#fields + 1] = "mem=" .. escape(entry.lastMember)
		end
		if entry.seenMap then
			fields[#fields + 1] = "m=" .. to36(entry.seenMap)
		elseif entry.seenZone then
			fields[#fields + 1] = "z=" .. escape(entry.seenZone)
		end
	end
	local message = ("W1|O|%s|%s|%s"):format(kind, escape(observer), table.concat(fields, "|"))
	if #message > MAX_MESSAGE then
		return
	end
	local chatType = self:ActiveChatType()
	if chatType then
		self:Enqueue(chatType, nil, message, 2)
	else
		for peer in pairs(self:Peers()) do
			self:Enqueue("WHISPER", peer, message, 2)
		end
	end
	self.stats.observedSent = (self.stats.observedSent or 0) + 1
end

function Sync:SendHello(force)
	if not self:Enabled() then
		return
	end
	local now = GetTime()
	if not force and self.lastHelloAt and now - self.lastHelloAt < 20 then
		return
	end
	self.lastHelloAt = now

	local since = NS.db.sync.lastSync or 0
	if since > 0 then
		since = math.max(0, since - HELLO_OVERLAP)
	end
	local message = ("W1|H|%s|%s"):format(escape(NS:PlayerFullName() or "?"), to36(since))
	local chatType = self:ActiveChatType()
	if chatType then
		self:Enqueue(chatType, nil, message, 1)
		return
	end
	for peer in pairs(self:Peers()) do
		self:Enqueue("WHISPER", peer, message, 1)
	end
end

-- The return leg of a HELLO: the responder tells the requester how far it has
-- synced, and the requester sends its own records back. Without this a login
-- only pulls the other side's list.
function Sync:SendState(target)
	local since = NS.db.sync.lastSync or 0
	if since > 0 then
		since = math.max(0, since - HELLO_OVERLAP)
	end
	self:Enqueue("WHISPER", target, ("W1|S|%s"):format(to36(since)), 1)
end

-- HELLO / DIFF ----------------------------------------------------------------

function Sync:SendDiff(target, since)
	local groups = {}
	local function add(kind, key)
		local entry = kind == "P" and NS:KOSEntry(key) or NS:GuildEntry(key)
		if not entry then
			return
		end
		-- A sighting is worth catching up too, even though it does not bump the
		-- edit timestamp: use the newest of the two for the diff cutoff.
		local changed = math.max(entry.changed or 0, entry.lastSeen or 0)
		if changed <= (since or 0) then
			return
		end
		local record, author = self:BuildRecord(kind, key)
		if not record then
			return
		end
		local groupKey = kind .. "|" .. author
		local group = groups[groupKey]
		if not group then
			group = { kind = kind, author = author, records = {} }
			groups[groupKey] = group
		end
		group.records[#group.records + 1] = record
	end

	for name in pairs(NS.db.kos) do
		add("P", name)
	end
	for key in pairs(NS.db.guilds) do
		add("G", key)
	end

	local plain = {}
	local messages = 0
	for _, group in pairs(groups) do
		local header = ("W1|D|%s|%s|"):format(group.kind, escape(group.author))
		local current = header
		for _, record in ipairs(group.records) do
			local piece = (#current > #header and ";" or "") .. record
			if #current + #piece > MAX_MESSAGE then
				plain[#plain + 1] = current
				messages = messages + 1
				if messages >= DIFF_MESSAGE_CAP then
					self:SendBulk(target, plain)
					return
				end
				current = header .. record
			else
				current = current .. piece
			end
		end
		if #current > #header then
			plain[#plain + 1] = current
			messages = messages + 1
			if messages >= DIFF_MESSAGE_CAP then
				self:SendBulk(target, plain)
				return
			end
		end
	end
	self:SendBulk(target, plain)
end

-- Compress the whole diff, split the compressed bytes, reassemble on the other
-- side. A single record is smaller than the compression header, so local
-- changes stay plain.
function Sync:SendBulk(target, messages)
	if #messages == 0 then
		return
	end
	local payload = table.concat(messages, "\n")
	if #payload > 400 and C_EncodingUtil
		and C_EncodingUtil.CompressString and C_EncodingUtil.EncodeBase64 then
		local ok, deflated = pcall(C_EncodingUtil.CompressString, payload, "Deflate")
		if ok and type(deflated) == "string" then
			local ok2, encoded = pcall(C_EncodingUtil.EncodeBase64, deflated)
			if ok2 and type(encoded) == "string" and #encoded < #payload then
				local id = to36(time()) .. "-" .. to36(math.random(1, 9999))
				local size = 200
				local total = math.ceil(#encoded / size)
				if total <= 80 then
					for part = 1, total do
						local chunk = encoded:sub((part - 1) * size + 1, part * size)
						self:Enqueue("WHISPER", target,
							("W1|Z|%s|%d|%d|%s"):format(id, part, total, chunk), 2)
					end
					return
				end
			end
		end
	end
	for _, message in ipairs(messages) do
		self:Enqueue("WHISPER", target, message, 2)
	end
end

function Sync:HandleHello(sender, since)
	if type(sender) ~= "string" or sender == "" or sender == NS:PlayerFullName() then
		return
	end
	self.peers[sender] = true
	local now = GetTime()
	local last = self.helloReplyAt[sender]
	if last and now - last < HELLO_REPLY_COOLDOWN then
		return
	end
	self.helloReplyAt[sender] = now
	self:SendState(sender)
	C_Timer.After(0.5 + math.random() * 1.5, function()
		self:SendDiff(sender, since or 0)
	end)
end

-- Merge -----------------------------------------------------------------------

function Sync:Apply(kind, author, text)
	if kind ~= "P" and kind ~= "G" then
		return false
	end
	author = unescape(author)
	if author == "" or #author > 64 then
		return false
	end
	local record = parseRecord(text)
	if not record or record.changed <= 0 or record.changed > NS:Now() + 300 then
		return false
	end

	local entry, key
	if kind == "P" then
		key = record.name
		entry = NS.db.kos[key]
	else
		key = record.name:lower()
		entry = NS.db.guilds[key]
	end

	-- Only the player who added a record may remove it. The sender is the one
	-- deleting, so its name has to be the record's adder; a tombstone from
	-- anyone else is dropped instead of hiding a guildmate's entry.
	if record.deleted then
		local adder = record.addedBy or (entry and entry.addedBy)
		if type(adder) == "string" and adder ~= "" and adder ~= "?"
			and adder:lower() ~= author:lower() then
			self.stats.denied = (self.stats.denied or 0) + 1
			return false
		end
	end

	if kind == "P" then
		if not entry then
			entry = {}
			NS.db.kos[key] = entry
		end
	else
		if not entry then
			entry = { name = record.name }
			NS.db.guilds[key] = entry
		else
			entry.name = record.name
		end
	end

	-- Seen data is merge-only and independent of the edit ordering below: a
	-- sighting that arrives after a newer edit must still move last-seen ahead.
	if not record.deleted then
		if record.lastSeen and record.lastSeen >= (entry.lastSeen or 0) then
			entry.lastSeen = record.lastSeen
			entry.seenBy = record.seenBy or entry.seenBy
			if kind == "P" then
				if record.seenMap then
					entry.seenMap = record.seenMap
					entry.seenZone = nil
				elseif record.seenZone then
					entry.seenZone = record.seenZone
					entry.seenMap = nil
				end
			elseif record.lastMember then
				entry.lastMember = record.lastMember
			end
		end
		if kind == "P" then
			NS:UpdateSeenFromRecord(record, record.seenBy or author)
		elseif record.lastMember and not entry.lastMember then
			entry.lastMember = record.lastMember
		end
	end

	if entry.author == author and (entry.seq or -1) >= record.seq then
		if entry.author == author and entry.seq == record.seq then
			entry.reasons = entry.reasons or {}
			for reason in pairs(record.reasons) do
				entry.reasons[reason] = true
			end
		end
		return false
	end
	if entry.author and entry.author ~= author and entry.changed and record.changed < entry.changed then
		return false
	end
	if entry.author and entry.author ~= author and entry.changed == record.changed then
		entry.reasons = entry.reasons or {}
		for reason in pairs(record.reasons) do
			entry.reasons[reason] = true
		end
		return false
	end

	entry.author = author
	entry.seq = record.seq
	entry.changed = record.changed
	if record.addedAt then
		entry.addedAt = record.addedAt
	elseif not entry.addedAt then
		entry.addedAt = record.changed
	end
	entry.reasons = record.reasons
	entry.addedBy = record.addedBy or entry.addedBy or author
	entry.deleted = record.deleted or nil
	if kind == "P" then
		-- An older edit that predates our newest sighting must not put a stale
		-- guild/class/level back over what the sighting learned.
		local staleSighting = entry.lastSeen and (record.lastSeen or 0) < entry.lastSeen
		if record.guild and (not staleSighting or not entry.guild) then
			entry.guild = record.guild
		end
		if record.class and (not staleSighting or not entry.class) then
			entry.class = record.class
		end
		if record.level and (not staleSighting or not entry.level) then
			entry.level = record.level
		end
		if record.zone then
			entry.zone = record.zone
		end
	end
	if record.map then
		entry.map = record.map
	end
	if kind == "G" and record.lastMember
		and (not entry.lastSeen or (record.lastSeen and record.lastSeen >= entry.lastSeen)) then
		entry.lastMember = record.lastMember
	end

	NS.db.sync.lastSync = math.max(NS.db.sync.lastSync or 0, record.changed)
	self.stats.received = self.stats.received + 1
	self.dirty = true
	return true
end

function Sync:ApplyObservation(kind, author, text, sender)
	if kind ~= "P" and kind ~= "G" then
		return false
	end
	author = unescape(author or "")
	if author == "" then
		author = tostring(sender or "")
	end
	local record = parseObservation(text)
	if not record then
		return false
	end
	local observer = record.seenBy or author or sender or "?"

	if kind == "P" then
		local entry = NS.db.kos[record.name]
		if entry and not entry.deleted then
			local newer = not entry.lastSeen or record.lastSeen >= entry.lastSeen
			if newer then
				entry.lastSeen = math.max(entry.lastSeen or 0, record.lastSeen)
				entry.seenBy = observer
				if record.seenMap then
					entry.seenMap = record.seenMap
					entry.seenZone = nil
				elseif record.seenZone then
					entry.seenZone = record.seenZone
					entry.seenMap = nil
				end
			end
			if newer then
				if record.guild then
					entry.guild = record.guild
				end
				if record.class then
					entry.class = record.class
				end
				if record.level then
					entry.level = record.level
				end
			end
		end
		NS:UpdateSeenFromRecord(record, observer)
	else
		local entry = NS.db.guilds[record.name:lower()]
		if entry and not entry.deleted then
			if not entry.lastSeen or record.lastSeen >= entry.lastSeen then
				entry.lastSeen = math.max(entry.lastSeen or 0, record.lastSeen)
				entry.seenBy = observer
				if record.lastMember then
					entry.lastMember = record.lastMember
				end
				if record.seenMap then
					entry.seenMap = record.seenMap
					entry.seenZone = nil
				elseif record.seenZone then
					entry.seenZone = record.seenZone
					entry.seenMap = nil
				end
			end
		end
		if record.lastMember then
			NS:UpdateSeenFromRecord({
				name = record.lastMember,
				lastSeen = record.lastSeen,
				seenBy = observer,
				seenMap = record.seenMap,
				seenZone = record.seenZone,
				guild = record.name,
			}, observer)
		end
	end

	self.stats.observed = (self.stats.observed or 0) + 1
	self.dirty = true
	return true
end

function Sync:Receive(prefix, message, chatType, sender)
	if not PREFIX_SET[prefix] or type(message) ~= "string" then
		return
	end
	if type(sender) ~= "string" or sender == "" or sender == NS:PlayerFullName() then
		return
	end
	self:ProcessMessage(message, sender)
end

function Sync:ProcessMessage(message, sender)
	local operation, rest = message:match("^W1|([A-Z])|(.*)$")
	if not operation then
		return
	end

	if operation == "H" then
		local _, since = rest:match("^([^|]*)|(.*)$")
		local value = from36(since) or 0
		self:HandleHello(sender, value)
		return
	end

	if operation == "S" then
		local since = from36((rest:match("^([^|]+)") or "")) or 0
		C_Timer.After(0.5 + math.random() * 1.5, function()
			self:SendDiff(sender, since)
		end)
		return
	end

	if operation == "R" then
		local kind, author, record = rest:match("^([PG])|([^|]*)|(.*)$")
		if kind and author and record then
			if self:Apply(kind, author, record) then
				self.dirty = true
			end
		end
		return
	end

	if operation == "D" then
		local kind, author, records = rest:match("^([PG])|([^|]*)|(.*)$")
		if not kind or not author or not records then
			return
		end
		for record in records:gmatch("[^;]+") do
			self:Apply(kind, author, record)
		end
		self.dirty = true
		return
	end

	if operation == "O" then
		local kind, author, record = rest:match("^([PG])|([^|]*)|(.*)$")
		if kind and author and record then
			self:ApplyObservation(kind, author, record, sender)
		end
		return
	end

	if operation == "Z" then
		self:ReceiveCompressed(sender, rest)
		return
	end
end

function Sync:ReceiveCompressed(sender, rest)
	if not (C_EncodingUtil and C_EncodingUtil.DecodeBase64 and C_EncodingUtil.DecompressString) then
		return
	end
	local id, part, total, data = rest:match("^([^|]+)|(%d+)|(%d+)|(.*)$")
	part, total = tonumber(part), tonumber(total)
	if not id or not part or not total or part < 1 or part > total
		or total > 80 or #data > 240 then
		return
	end

	self.incoming = self.incoming or {}
	local transfers = 0
	for _ in pairs(self.incoming) do
		transfers = transfers + 1
	end
	if transfers >= 32 then
		return
	end
	local key = sender .. "|" .. id
	local buffer = self.incoming[key]
	if not buffer then
		buffer = { total = total, parts = {}, got = 0 }
		self.incoming[key] = buffer
		C_Timer.After(60, function()
			if self.incoming and self.incoming[key] == buffer then
				self.incoming[key] = nil
			end
		end)
	end
	if buffer.total ~= total or buffer.parts[part] then
		return
	end
	buffer.parts[part] = data
	buffer.got = buffer.got + 1
	if buffer.got < buffer.total then
		return
	end
	self.incoming[key] = nil

	local parts = {}
	for index = 1, buffer.total do
		parts[index] = buffer.parts[index]
		if not parts[index] then
			return
		end
	end
	local ok, decoded = pcall(C_EncodingUtil.DecodeBase64, table.concat(parts))
	if not ok or type(decoded) ~= "string" then
		return
	end
	local ok2, text = pcall(C_EncodingUtil.DecompressString, decoded, "Deflate")
	if not ok2 or type(text) ~= "string" or #text > 262144 then
		return
	end
	for line in text:gmatch("[^\n]+") do
		self:ProcessMessage(line, sender)
	end
end

-- Status ----------------------------------------------------------------------

function Sync:Status()
	local mode = self:Mode()
	local names = { guild = "Guild", group = "Party / raid", peers = "Named peers" }
	local chatType = self:ActiveChatType()
	local peers = self:PeerCount()
	local pinned = NS.db.sync.guild or ""
	local paused = mode == "guild" and not self:InPinnedGuild()
	local lane = chatType or (peers > 0 and "WHISPER" or "none")
	local queued = #self.outbox + #self.bulk
	local lastSync = NS.db.sync.lastSync or 0
	local text
	if paused then
		text = ("Paused — you are not in %s"):format(pinned ~= "" and pinned or "the sync guild")
	else
		text = ("%s · %s · queued %d · sent %d / received %d · last sync %s"):format(
			names[mode] or mode,
			lane == "WHISPER" and ("whisper (" .. peers .. ")") or tostring(lane),
			queued,
			self.stats.sent,
			self.stats.received,
			lastSync > 0 and NS:TimeAgo(lastSync) or "never")
	end
	return {
		enabled = self:Enabled(),
		mode = mode,
		guild = pinned,
		paused = paused,
		lane = lane,
		peers = peers,
		queued = queued,
		sent = self.stats.sent,
		received = self.stats.received,
		lastSync = lastSync,
		text = text,
	}
end

function Sync:SetMode(mode)
	if mode ~= "guild" and mode ~= "group" and mode ~= "peers" then
		return
	end
	NS.db.sync.mode = mode
	self:SendHello(true)
	if NS.UI then
		NS.UI:Refresh()
	end
end

function Sync:SetEnabled(enabled)
	NS.db.sync.enabled = enabled and true or false
	if enabled then
		self:SendHello(true)
	else
		self.outbox = {}
		self.bulk = {}
	end
	if NS.UI then
		NS.UI:Refresh()
	end
end

-- Lifecycle -------------------------------------------------------------------

function Sync:FlushDirty()
	if self.dirty then
		self.dirty = false
		if NS.UI and NS.UI.frame and NS.UI.frame:IsShown() then
			NS.UI:Refresh()
		elseif NS.Enemies and NS.Enemies.frame and NS.Enemies.frame:IsShown() then
			NS.Enemies:Refresh()
		end
	end
end

function Sync:UpgradeRecords()
	local myName = NS:PlayerFullName() or "?"
	local function upgrade(entry)
		if not entry.changed or not entry.author or not entry.seq then
			entry.author = entry.author or entry.addedBy or myName
			entry.changed = entry.changed or NS:Now()
			entry.seq = entry.seq or NS:NextSeq()
		end
	end
	for _, entry in pairs(NS.db.kos) do
		upgrade(entry)
	end
	for _, entry in pairs(NS.db.guilds) do
		upgrade(entry)
	end
end

function Sync:Initialize()
	if self.initialized then
		return
	end
	self.initialized = true
	self.outbox = {}
	self.bulk = {}
	self.queue = nil
	self.prefixUntil = {}
	self.cursor = 1
	self.peers = {}
	self.helloReplyAt = {}
	self.stats = { sent = 0, received = 0, errors = 0, offline = 0, observed = 0, observedSent = 0 }
	self.nextWhisperAt = 0
	self:UpgradeRecords()

	for _, prefix in ipairs(PREFIXES) do
		pcall(C_ChatInfo.RegisterAddonMessagePrefix, prefix)
	end

	local frame = CreateFrame("Frame")
	frame:RegisterEvent("CHAT_MSG_ADDON")
	frame:RegisterEvent("PLAYER_ENTERING_WORLD")
	frame:SetScript("OnEvent", function(_, event, ...)
		if event == "CHAT_MSG_ADDON" then
			local prefix, message, chatType, sender = ...
			Sync:Receive(prefix, message, chatType, sender)
		elseif event == "PLAYER_ENTERING_WORLD" then
			if not Sync.entered then
				Sync.entered = true
				C_Timer.After(8, function()
					Sync:SendHello(true)
				end)
			end
		end
	end)

	C_Timer.NewTicker(0.05, function()
		Sync:Pump()
	end)
	C_Timer.NewTicker(0.5, function()
		Sync:FlushDirty()
	end)
	C_Timer.NewTicker(HELLO_INTERVAL, function()
		Sync:SendHello()
	end)
end
