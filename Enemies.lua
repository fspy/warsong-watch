-- Warsong Watch: the floating enemies list.
--
-- Shows enemy players currently around (nameplates/target/focus/mouseover) and
-- KOS names seen in the last 15 minutes, including sightings shared by guild
-- members. A row is a secure action button: left-click targets, right-click
-- opens the same KOS/guild menu as the Encounters tab.

local ADDON, NS = ...
local Enemies = {}
NS.Enemies = Enemies

local C_RED = { 0.78, 0.18, 0.16 }
local C_GREY = { 0.62, 0.62, 0.62 }
local C_TEXT = { 0.92, 0.89, 0.82 }
local MAX_ROWS = 30
local ROW_HEIGHT = 26

local function makeBackdrop(frame)
	if not frame.SetBackdrop then
		return
	end
	frame:SetBackdrop({
		bgFile = "Interface\\Buttons\\WHITE8X8",
		edgeFile = "Interface\\Buttons\\WHITE8X8",
		tile = false,
		edgeSize = 1,
		insets = { left = 1, right = 1, top = 1, bottom = 1 },
	})
	if frame.SetBackdropColor then
		frame:SetBackdropColor(0.035, 0.035, 0.045, 0.80)
	end
	if frame.SetBackdropBorderColor then
		frame:SetBackdropBorderColor(C_RED[1], C_RED[2], C_RED[3], 0.45)
	end
end

local function label(parent, text, font, color)
	local widget = parent:CreateFontString(nil, "OVERLAY", font or "GameFontHighlight")
	widget:SetText(text or "")
	if color then
		widget:SetTextColor(unpack(color))
	end
	return widget
end

local function shortText(text, limit)
	text = tostring(text or "")
	if #text <= limit then
		return text
	end
	return text:sub(1, limit - 1) .. "…"
end

local function shortTime(stamp)
	if not stamp then
		return ""
	end
	local delta = math.max(0, time() - stamp)
	if delta < 60 then
		return "now"
	elseif delta < 3600 then
		return ("%dm"):format(math.floor(delta / 60))
	elseif delta < 86400 then
		return ("%dh"):format(math.floor(delta / 3600))
	elseif delta < 30 * 86400 then
		return ("%dd"):format(math.floor(delta / 86400))
	end
	return date("%m-%d", stamp)
end

function Enemies:TargetMacro(name)
	name = tostring(name or ""):gsub("[%c]", " "):gsub("^%s+", ""):gsub("%s+$", "")
	if name == "" then
		return "/targetexact nil"
	end
	return "/targetexact " .. name
end

function Enemies:SavePosition()
	local frame = self.frame
	if not frame then
		return
	end
	local point, _, _, x, y = frame:GetPoint(1)
	NS.db.options.enemies.point = point or "TOPLEFT"
	NS.db.options.enemies.x = x or 0
	NS.db.options.enemies.y = y or 0
end

function Enemies:CreateRow(parent, index)
	local row = CreateFrame("Button", nil, parent, "SecureActionButtonTemplate")
	row:SetHeight(ROW_HEIGHT)
	pcall(row.RegisterForClicks, row, "AnyUp")
	pcall(row.SetAttribute, row, "type1", "macro")
	pcall(row.SetAttribute, row, "macrotext", "/targetexact nil")
	row.macroName = nil

	row.bg = row:CreateTexture(nil, "BACKGROUND")
	row.bg:SetAllPoints()
	row.bg:SetColorTexture(1, 1, 1, 0.02)

	row.level = label(row, "", "GameFontHighlightSmall", C_GREY)
	row.level:SetPoint("LEFT", 4, 0)
	row.level:SetWidth(22)
	row.level:SetJustifyH("RIGHT")

	row.name = label(row, "", "GameFontNormal", C_TEXT)
	row.name:SetPoint("LEFT", 30, 0)
	row.name:SetJustifyH("LEFT")

	row.guild = label(row, "", "GameFontHighlightSmall", C_GREY)
	row.guild:SetWidth(80)
	row.guild:SetJustifyH("LEFT")

	row.tag = label(row, "", "GameFontHighlightSmall", C_RED)
	row.tag:SetWidth(30)
	row.tag:SetJustifyH("LEFT")

	row.time = label(row, "", "GameFontHighlightSmall", C_GREY)
	row.time:SetPoint("RIGHT", -4, 0)
	row.time:SetWidth(32)
	row.time:SetJustifyH("RIGHT")

	row.tag:SetPoint("RIGHT", row.time, "LEFT", -4, 0)
	row.guild:SetPoint("RIGHT", row.tag, "LEFT", -4, 0)
	row.name:SetPoint("RIGHT", row.guild, "LEFT", -4, 0)

	row:SetScript("OnEnter", function(self)
		self.bg:SetColorTexture(1, 1, 1, 0.07)
		local item = self.item
		if not item then
			return
		end
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		local r, g, b = NS:ClassColor(item.class)
		GameTooltip:AddLine(item.name, r, g, b, true)
		if item.guild and item.guild ~= "" then
			GameTooltip:AddLine(item.guild, 0.7, 0.7, 0.7, true)
		end
		local className = item.class
			and (LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[item.class] or item.class)
		local parts = {}
		if item.level then
			parts[#parts + 1] = "Level " .. item.level
		end
		if className then
			parts[#parts + 1] = className
		end
		if #parts > 0 then
			GameTooltip:AddLine(table.concat(parts, " · "), 0.8, 0.8, 0.8, true)
		end
		if item.kos then
			GameTooltip:AddLine("Kill on Sight", 1, 0.35, 0.3, true)
		elseif item.guildKOS then
			GameTooltip:AddLine("Watched guild member", 1, 0.55, 0.25, true)
		end
		if item.targeting then
			GameTooltip:AddLine("Targeting you", 1, 0.25, 0.25, true)
		end
		if item.active then
			GameTooltip:AddLine("Nearby now", 0.7, 0.7, 0.7, true)
		else
			GameTooltip:AddLine(("Last seen %s%s"):format(
				NS:TimeAgo(item.lastSeen),
				item.seenBy and (" by " .. item.seenBy) or ""), 0.7, 0.7, 0.7, true)
		end
		if item.where then
			GameTooltip:AddLine("At " .. item.where, 0.7, 0.7, 0.7, true)
		end
		GameTooltip:AddLine("Click to target  ·  Right-click for the menu", 0.6, 0.6, 0.6, true)
		GameTooltip:Show()
	end)
	row:SetScript("OnLeave", function(self)
		self.bg:SetColorTexture(1, 1, 1, 0.02)
		GameTooltip:Hide()
	end)
	row:SetScript("PreClick", function(self, button, down)
		if button ~= "RightButton" or down then
			return
		end
		local item = self.item
		if not item then
			return
		end
		NS.UI:ShowEnemyMenu(self, item.name, {
			seen = true,
			class = item.class,
			level = item.level,
			guild = item.guild,
		})
	end)

	row.id = index
	return row
end

function Enemies:Refresh()
	local frame = self.frame
	if not frame or not frame:IsShown() then
		return
	end
	-- Secure action buttons cannot be changed in combat. Freezing the list keeps
	-- a click from targeting the previous name in that row.
	if InCombatLockdown and InCombatLockdown() then
		return
	end

	local list = (NS.Detect and NS.Detect.EnemyList and NS.Detect:EnemyList()) or {}
	local content = self.content
	local width = math.max(240, (self.scroll:GetWidth() or 0) - 4)
	content:SetWidth(width)
	content:SetHeight(math.max(1, #list * ROW_HEIGHT))
	self.count:SetText(#list > MAX_ROWS and ("%d (+%d)"):format(MAX_ROWS, #list - MAX_ROWS) or ("%d enemy(s)"):format(#list))
	self.empty:SetShown(#list == 0)

	for index = 1, MAX_ROWS do
		local row = self.rows[index]
		local item = list[index]
		if item then
			row:SetWidth(width)
			row:ClearAllPoints()
			row:SetPoint("TOPLEFT", 0, -(index - 1) * ROW_HEIGHT)
			row:Show()
			row.bg:SetColorTexture(1, 1, 1, index % 2 == 0 and 0.04 or 0.012)
			row.item = item
			row.level:SetText(item.level and tostring(item.level) or "")
			row.name:SetText(shortText(item.name, 12))
			local r, g, b = NS:ClassColor(item.class)
			if item.targeting then
				row.name:SetTextColor(1, 0.25, 0.25)
			else
				row.name:SetTextColor(r, g, b)
			end
			row.guild:SetText(shortText(item.guild, 11))
			local tag = ""
			if item.targeting then
				tag = "TGT"
			elseif item.kos then
				tag = "KOS"
			elseif item.guildKOS then
				tag = "GLD"
			end
			row.tag:SetText(tag)
			row.time:SetText(item.active and "now" or shortTime(item.lastSeen))
			row.macroName = item.name
			pcall(row.RegisterForClicks, row, "AnyUp")
			pcall(row.SetAttribute, row, "type1", "macro")
			pcall(row.SetAttribute, row, "macrotext", self:TargetMacro(item.name))
		else
			row:Hide()
			row.item = nil
		end
	end
end

-- The frame owns secure action buttons, so showing/hiding it is a protected
-- action. Defer the change until combat ends instead of letting the client
-- refuse it (and then reporting our own refusal in chat).
function Enemies:SetShown(shown)
	shown = shown and true or false
	NS.db.options.enemies.shown = shown
	if not self.frame then
		return
	end
	if InCombatLockdown and InCombatLockdown() then
		self.pendingShown = shown
		return
	end
	self.pendingShown = nil
	self.frame:SetShown(shown)
	if shown then
		self:Refresh()
	end
end

function Enemies:UpdateVisibility()
	if not self.frame then
		return
	end
	self:SetShown(NS.db.options.enemies.shown ~= false)
end

function Enemies:Show()
	self:SetShown(true)
end

function Enemies:Hide()
	self:SetShown(false)
end

function Enemies:Toggle()
	self:SetShown(NS.db.options.enemies.shown == false)
end

function Enemies:Initialize()
	if self.frame then
		return
	end
	-- Secure action buttons cannot be prepared during combat; try again after it.
	if InCombatLockdown and InCombatLockdown() then
		C_Timer.After(1, function()
			Enemies:Initialize()
		end)
		return
	end
	local options = NS.db.options.enemies
	-- Treat the short-lived 0.5.0-release defaults as the old size, not a
	-- deliberate resize (the window has no resize handle).
	if options.width == 340 then
		options.width = 300
	end
	if options.height == 420 then
		options.height = 350
	end
	options.width = options.width or 300
	options.height = options.height or 350

	local frame = CreateFrame("Frame", "WarsongWatchEnemiesFrame", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
	frame:SetSize(options.width, options.height)
	frame:SetFrameStrata("HIGH")
	frame:SetClampedToScreen(true)
	frame:SetMovable(true)
	frame:EnableMouse(true)
	makeBackdrop(frame)
	frame:Hide()
	self.frame = frame

	local point = options.point or "TOPLEFT"
	frame:SetPoint(point, UIParent, point, options.x or 24, options.y or -180)

	local header = CreateFrame("Button", nil, frame)
	header:SetPoint("TOPLEFT", 8, -8)
	header:SetPoint("TOPRIGHT", -30, -8)
	header:SetHeight(24)
	header:RegisterForDrag("LeftButton")
	header:SetScript("OnDragStart", function()
		if InCombatLockdown and InCombatLockdown() then
			return
		end
		frame:StartMoving()
	end)
	header:SetScript("OnDragStop", function()
		if InCombatLockdown and InCombatLockdown() then
			return
		end
		frame:StopMovingOrSizing()
		Enemies:SavePosition()
	end)

	self.title = label(frame, "Enemies", "GameFontNormal", C_TEXT)
	self.title:SetPoint("TOPLEFT", 10, -10)

	self.count = label(frame, "", "GameFontHighlightSmall", C_GREY)
	self.count:SetPoint("TOPRIGHT", -34, -12)
	self.count:SetWidth(104)
	self.count:SetJustifyH("RIGHT")

	local close = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
	close:SetPoint("TOPRIGHT", -2, -2)
	close:SetScript("OnClick", function()
		Enemies:Hide()
	end)

	local divider = frame:CreateTexture(nil, "ARTWORK")
	divider:SetColorTexture(C_RED[1], C_RED[2], C_RED[3], 0.55)
	divider:SetPoint("TOPLEFT", 8, -32)
	divider:SetPoint("TOPRIGHT", -8, -32)
	divider:SetHeight(1)

	local scroll = CreateFrame("ScrollFrame", nil, frame, "UIPanelScrollFrameTemplate")
	scroll:SetPoint("TOPLEFT", 8, -38)
	scroll:SetPoint("BOTTOMRIGHT", -26, 8)
	self.scroll = scroll
	local content = CreateFrame("Frame", nil, scroll)
	content:SetSize(1, 1)
	scroll:SetScrollChild(content)
	self.content = content

	self.empty = label(frame, "No enemies nearby.", "GameFontDisable", C_GREY)
	self.empty:SetPoint("CENTER", frame, "CENTER", 0, 0)
	self.empty:SetJustifyH("CENTER")

	self.rows = {}
	for index = 1, MAX_ROWS do
		self.rows[index] = self:CreateRow(content, index)
	end

	local events = CreateFrame("Frame")
	events:RegisterEvent("PLAYER_REGEN_ENABLED")
	events:SetScript("OnEvent", function()
		if frame.IsMoving and frame:IsMoving() then
			frame:StopMovingOrSizing()
			Enemies:SavePosition()
		end
		if Enemies.pendingShown ~= nil then
			local shown = Enemies.pendingShown
			Enemies.pendingShown = nil
			Enemies:SetShown(shown)
		else
			Enemies:Refresh()
		end
	end)
	self.events = events

	C_Timer.NewTicker(1, function()
		if frame:IsShown() then
			Enemies:Refresh()
		end
	end)

	self:UpdateVisibility()
end
