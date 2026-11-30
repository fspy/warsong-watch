-- WW Chat Probe: a temporary, standalone addon that measures which chat types
-- WoW Forever accepts from addon code. It is not part of Warsong Watch and is
-- never packaged (it lives under tools/).
--
-- Every test prints its label, then whether ADDON_ACTION_BLOCKED / FORBIDDEN
-- named this addon within two seconds. A chat line received back (CHAT_MSG_*)
-- is printed as well, when the client echoes the sender's own message.

local ADDON = ...
local P = "[WWP]"
local WINDOW = 2        -- seconds to wait for a block event after a send
local KEY_TIMEOUT = 30  -- seconds a key capture stays armed

local function out(text)
	DEFAULT_CHAT_FRAME:AddMessage("|cffffcc00[WWP]|r " .. tostring(text))
end

local function chatLocked()
	if not (C_ChatInfo and C_ChatInfo.InChatMessagingLockdown) then
		return false
	end
	return C_ChatInfo.InChatMessagingLockdown() and true or false
end

local function combatted()
	return InCombatLockdown and InCombatLockdown() or false
end

-- Block and delivery reporting -------------------------------------------------

local attempt
local attemptSeq = 0
local sendSeq = 0

local function finish(seq)
	if not attempt or attempt.seq ~= seq or attempt.done then
		return
	end
	attempt.done = true
	local done = attempt
	attempt = nil
	if done.blocks > 0 then
		out(("%s: BLOCKED (%d block event(s))"):format(done.label, done.blocks))
	else
		out(("%s: no block event in %ds."):format(done.label, WINDOW))
	end
end

local function probeAddon(name)
	name = tostring(name or ""):lower()
	return name == tostring(ADDON):lower() or name == "wwchatprobe"
end

local events = CreateFrame("Frame")
for _, event in ipairs({
	"ADDON_ACTION_BLOCKED", "ADDON_ACTION_FORBIDDEN",
	"MACRO_ACTION_BLOCKED", "MACRO_ACTION_FORBIDDEN",
	"CHAT_MSG_GUILD", "CHAT_MSG_PARTY", "CHAT_MSG_PARTY_LEADER",
	"CHAT_MSG_RAID", "CHAT_MSG_RAID_LEADER", "CHAT_MSG_CHANNEL",
	"CHAT_MSG_WHISPER_INFORM", "CHAT_MSG_SAY",
}) do
	events:RegisterEvent(event)
end
events:SetScript("OnEvent", function(_, event, first, second)
	if event:find("BLOCKED") or event:find("FORBIDDEN") then
		local addon, func = first, second
		if event:find("^MACRO") then
			addon, func = "macro", first
		end
		local mine = probeAddon(addon)
		out(("block event: %s %s (%s)%s"):format(
			event, tostring(func), tostring(addon), mine and " <- this addon" or ""))
		if mine and attempt and not attempt.done then
			attempt.blocks = attempt.blocks + 1
		end
		return
	end
	if type(first) == "string" and first:find(P, 1, true) then
		out(("delivered back: %s — %s"):format(event, first))
	end
end)

-- Sending ---------------------------------------------------------------------

local function resolveChannel(name)
	name = tostring(name or "")
	local id = tonumber(name)
	if not id and GetChannelName then
		local ok, got = pcall(GetChannelName, name)
		if ok and type(got) == "number" then
			id = got
		end
	end
	if type(id) ~= "number" or id <= 0 then
		return nil
	end
	return id
end

local function channelName(id)
	local list = GetChannelList and { GetChannelList() } or {}
	for index = 1, #list, 3 do
		if list[index] == id then
			return list[index + 1]
		end
	end
	return nil
end

local function validate(dest)
	local kind = tostring(dest):lower()
	if kind == "guild" and not (IsInGuild and IsInGuild()) then
		return false, "not in a guild"
	end
	if kind == "party" and not (IsInGroup and IsInGroup()) then
		return false, "not in a group"
	end
	if kind == "raid" and not (IsInRaid and IsInRaid()) then
		return false, "not in a raid"
	end
	local channel = tostring(dest):match("^[Cc][Hh][Aa][Nn][Nn][Ee][Ll]:(.+)$")
	if channel and not resolveChannel(channel) then
		return false, ("channel %q is not joined (see /wwprobe status)"):format(channel)
	end
	if kind:match("^channel:") and not channel then
		return false, "channel name missing"
	end
	if kind ~= "guild" and kind ~= "party" and kind ~= "raid" and kind ~= "say"
		and not kind:match("^channel:") then
		return false, "unknown destination " .. tostring(dest)
	end
	return true
end

local function sendTo(dest, message)
	local kind = tostring(dest):lower()
	if kind == "guild" then
		C_ChatInfo.SendChatMessage(message, "GUILD")
	elseif kind == "party" then
		C_ChatInfo.SendChatMessage(message, "PARTY")
	elseif kind == "raid" then
		C_ChatInfo.SendChatMessage(message, "RAID")
	elseif kind == "say" then
		C_ChatInfo.SendChatMessage(message, "SAY")
	elseif kind:match("^channel:") then
		local name = tostring(dest):match("^[Cc][Hh][Aa][Nn][Nn][Ee][Ll]:(.+)$")
		local id = resolveChannel(name)
		if not id then
			error("channel not joined: " .. tostring(name))
		end
		C_ChatInfo.SendChatMessage(message, "CHANNEL", nil, id)
	else
		error("unknown destination: " .. tostring(dest))
	end
end

local function sendNow(dest, label)
	sendSeq = sendSeq + 1
	local message = ("%s %s #%d %s"):format(P, label, sendSeq, date("%H:%M:%S"))
	attemptSeq = attemptSeq + 1
	local seq = attemptSeq
	if attempt and not attempt.done then
		attempt.done = true
	end
	attempt = { seq = seq, label = label, blocks = 0, done = false }
	out(("sending %s (lockdown=%s, combat=%s)"):format(
		label, tostring(chatLocked()), tostring(combatted())))
	local ok, err = pcall(sendTo, dest, message)
	if not ok then
		out("send error: " .. tostring(err))
	end
	C_Timer.After(WINDOW, function()
		finish(seq)
	end)
end

-- Key capture -----------------------------------------------------------------

local keyFrame = CreateFrame("Frame")
keyFrame:SetSize(1, 1)
keyFrame:SetPoint("TOPLEFT")
keyFrame:Hide()

local pendingKey
local keyTimer

local function stopKey(reason)
	if keyTimer then
		keyTimer:Cancel()
		keyTimer = nil
	end
	pendingKey = nil
	keyFrame:Hide()
	if not combatted() then
		pcall(keyFrame.EnableKeyboard, keyFrame, false)
	end
	if reason then
		out("key listener stopped: " .. reason)
	end
end

keyFrame:SetScript("OnKeyDown", function(_, key)
	if not pendingKey then
		return
	end
	local dest = pendingKey
	local label = "key " .. dest
	out(("key %q captured (lockdown=%s, combat=%s)"):format(
		tostring(key), tostring(chatLocked()), tostring(combatted())))
	sendNow(dest, label)
	stopKey()
end)

local function startKey(dest)
	if combatted() then
		out("in combat: EnableKeyboard is protected here. Run this out of combat,")
		out("then enter combat and press a key to test whether capture survives it.")
		return
	end
	stopKey()
	pendingKey = dest
	keyFrame:Show()
	keyFrame:EnableKeyboard(true)
	keyFrame:SetPropagateKeyboardInput(true)
	out(("listening for your next key press (%s). Keys should still reach the game."):format(dest))
	keyTimer = C_Timer.NewTimer(KEY_TIMEOUT, function()
		keyTimer = nil
		stopKey(("%ds with no key event; capture may be suppressed"):format(KEY_TIMEOUT))
	end)
end

-- Mouse capture ---------------------------------------------------------------

local mouseFrame
local function mouse()
	if mouseFrame then
		return mouseFrame
	end
	mouseFrame = CreateFrame("Frame", nil, UIParent)
	mouseFrame:SetSize(340, 90)
	mouseFrame:SetPoint("CENTER")
	mouseFrame:SetFrameStrata("DIALOG")
	mouseFrame:EnableMouse(true)
	local bg = mouseFrame:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints()
	bg:SetColorTexture(0.08, 0.08, 0.08, 0.95)
	local text = mouseFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	text:SetPoint("CENTER", 0, 8)
	text:SetText("WW probe: click this box to send")
	local hint = mouseFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	hint:SetPoint("CENTER", 0, -10)
	hint:SetTextColor(0.7, 0.7, 0.7)
	hint:SetText("the click is a hardware event")
	mouseFrame:SetScript("OnMouseDown", function(self)
		local dest = self.dest
		self:Hide()
		if dest then
			sendNow(dest, "mouse " .. dest)
		end
	end)
	return mouseFrame
end

local function startMouse(dest)
	local frame = mouse()
	frame.dest = dest
	frame:Show()
	out(("click the probe box to send to %s (mouse down is a hardware event)"):format(dest))
end

local clickFrame
local function startAnyClick(dest)
	if not clickFrame then
		clickFrame = CreateFrame("Frame", nil, UIParent)
		clickFrame:SetAllPoints(UIParent)
		clickFrame:SetFrameStrata("TOOLTIP")
		clickFrame:SetFrameLevel((UIParent:GetFrameLevel() or 0) + 1000)
		clickFrame:EnableMouse(true)
		clickFrame:SetScript("OnMouseDown", function(self)
			local target = self.dest
			self:Hide()
			if target then
				sendNow(target, "anyclick " .. target)
			end
		end)
	end
	clickFrame.dest = dest
	clickFrame:Show()
	out(("next click anywhere sends to %s. That click is eaten; /wwprobe stop cancels."):format(dest))
end

-- Deferred (no hardware event) ------------------------------------------------

local function startTimer(dest)
	out(("C_Timer: sending to %s in 1s with no hardware event"):format(dest))
	C_Timer.After(1, function()
		sendNow(dest, "timer " .. dest)
	end)
end

local function startUpdate(dest)
	local frame = CreateFrame("Frame")
	local waited = 0
	frame:SetScript("OnUpdate", function(self, elapsed)
		waited = waited + (elapsed or 0)
		if waited < 1 then
			return
		end
		self:SetScript("OnUpdate", nil)
		self:Hide()
		sendNow(dest, "update " .. dest)
	end)
	out(("frame update: sending to %s in ~1s with no hardware event"):format(dest))
end

-- Status ----------------------------------------------------------------------

local function printStatus()
	out(("addon: %s"):format(tostring(ADDON)))
	out(("C_ChatInfo.SendChatMessage: %s"):format(
		tostring(C_ChatInfo and C_ChatInfo.SendChatMessage ~= nil)))
	out(("SendChatMessage global: %s"):format(tostring(SendChatMessage ~= nil)))
	local ok, fallback = pcall(GetCVarBool, "loadDeprecationFallbacks")
	out(("loadDeprecationFallbacks: %s"):format(ok and tostring(fallback) or "?"))
	out(("combat: %s   chat lockdown: %s"):format(tostring(combatted()), tostring(chatLocked())))
	if C_ChatInfo and C_ChatInfo.AreOutgoingAddonChatMessagesRestricted then
		local restricted = C_ChatInfo.AreOutgoingAddonChatMessagesRestricted()
		out(("outgoing addon chat restricted by realm: %s"):format(tostring(restricted)))
	end
	out(("guild: %s"):format(tostring(GetGuildInfo and GetGuildInfo("player") or "?")))
	out(("group: %s   raid: %s   leader: %s"):format(
		tostring(IsInGroup and IsInGroup() or false),
		tostring(IsInRaid and IsInRaid() or false),
		tostring(UnitIsGroupLeader and UnitIsGroupLeader("player") or false)))
	local names = {}
	local list = GetChannelList and { GetChannelList() } or {}
	for index = 1, #list, 3 do
		names[#names + 1] = ("%s=%s"):format(tostring(list[index]), tostring(list[index + 1]))
	end
	out("channels: " .. (#names > 0 and table.concat(names, ", ") or "none"))
end

-- Commands --------------------------------------------------------------------

local function help()
	out("usage: /wwprobe <command> <destination>")
	out("  destinations: guild | party | raid | say | channel:<name-or-id>")
	out("  update <dest>   send from a frame update (no hardware event)")
	out("  timer <dest>    send after 1s with C_Timer (no hardware event)")
	out("  key <dest>      send on your next key press (hardware event)")
	out("  mouse <dest>    click the probe box to send (hardware event)")
	out("  anyclick <dest> next click anywhere sends; that click is eaten")
	out("  status          client, guild, group and channel state")
	out("  stop            cancel a pending key/mouse capture")
	out("  Test key in and out of combat: run it before combat, then pull a mob.")
end

local function parse(message)
	local command, rest = tostring(message):match("^(%S*)%s*(.-)$")
	command = command:lower()
	rest = rest:gsub("^%s+", ""):gsub("%s+$", "")
	return command, rest
end

local KNOWN = { timer = true, update = true, key = true, mouse = true, anyclick = true }

local function run(message)
	local command, dest = parse(message)
	if command == "" or command == "help" then
		help()
		return
	end
	if command == "status" then
		printStatus()
		return
	end
	if command == "stop" then
		stopKey("stopped")
		if mouseFrame then mouseFrame:Hide() end
		if clickFrame then clickFrame:Hide() end
		return
	end
	if not KNOWN[command] then
		out(("unknown command %q; /wwprobe for help"):format(command))
		return
	end
	if dest == "" then
		out("missing destination; /wwprobe for help")
		return
	end
	local ok, why = validate(dest)
	if not ok then
		out(why)
		return
	end
	if command == "timer" then
		startTimer(dest)
	elseif command == "update" then
		startUpdate(dest)
	elseif command == "key" then
		startKey(dest)
	elseif command == "mouse" then
		startMouse(dest)
	elseif command == "anyclick" then
		startAnyClick(dest)
	end
end

if SlashCmdList then
	SlashCmdList["WWCHATPROBE"] = run
end
SLASH_WWCHATPROBE1 = "/wwprobe"

out("loaded. /wwprobe for the test commands.")
