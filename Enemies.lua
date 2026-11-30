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

-- Trim to the pixel width instead of a fixed character count, so resizing the
-- window shows more of the name and narrow windows ellipsize cleanly.
local function fitText(fontString, text, maxWidth)
	text = tostring(text or "")
	fontString:SetText(text)
	if not maxWidth or maxWidth <= 0 or not fontString.GetStringWidth then
		return
	end
	if (fontString:GetStringWidth() or 0) <= maxWidth then
		return
	end
	local ellipsis = "…"
	local low, high = 0, #text
	while low < high do
		local mid = math.floor((low + high + 1) / 2)
		fontString:SetText(text:sub(1, mid) .. ellipsis)
		if (fontString:GetStringWidth() or 0) <= maxWidth then
			low = mid
		else
			high = mid - 1
		end
	end
	fontString:SetText(text:sub(1, low) .. ellipsis)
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

local function setOutline(fontString, outline)
	if not fontString then
		return
	end
	local path, size, flags = fontString:GetFont()
	if not path then
		return
	end
	local wanted = outline and "OUTLINE" or ""
	if (flags or "") ~= wanted then
		fontString:SetFont(path, size, wanted)
	end
end

-- Level color by difficulty relative to the player, the same scale the quest
-- log uses. Stores only plain numbers; the target's level comes from detection.
function Enemies:LevelColor(level)
	if type(level) ~= "number" then
		return C_GREY[1], C_GREY[2], C_GREY[3]
	end
	if GetQuestDifficultyColor then
		local ok, first, second, third = pcall(GetQuestDifficultyColor, level)
		if ok and type(first) == "table" then
			return first.r or C_GREY[1], first.g or C_GREY[2], first.b or C_GREY[3]
		elseif ok and type(first) == "number" then
			return first, second, third
		end
	end
	local player = UnitLevel and UnitLevel("player")
	if type(player) == "number" and player > 0 then
		local delta = level - player
		if delta >= 5 then
			return 1, 0.1, 0.1
		elseif delta >= 3 then
			return 1, 0.5, 0
		elseif delta >= 0 then
			return 1, 0.82, 0
		elseif delta >= -3 then
			return 0.25, 0.9, 0.25
		end
	end
	return C_GREY[1], C_GREY[2], C_GREY[3]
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

	row.icon = row:CreateTexture(nil, "ARTWORK")
	row.icon:SetSize(16, 16)
	row.icon:SetPoint("LEFT", 4, 0)
	row.icon:Hide()

	row.level = label(row, "", "GameFontHighlightSmall", C_GREY)
	row.level:SetPoint("LEFT", 4, 0)
	row.level:SetWidth(22)
	row.level:SetJustifyH("RIGHT")

	row.name = label(row, "", "GameFontNormal", C_TEXT)
	row.name:SetPoint("LEFT", 30, 0)
	row.name:SetJustifyH("LEFT")
	if row.name.SetWordWrap then
		row.name:SetWordWrap(false)
	end

	row.guild = label(row, "", "GameFontHighlightSmall", C_GREY)
	row.guild:SetWidth(80)
	row.guild:SetJustifyH("LEFT")
	if row.guild.SetWordWrap then
		row.guild:SetWordWrap(false)
	end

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
		local base = self.baseBg
		if base then
			self.bg:SetColorTexture(base[1], base[2], base[3], math.min(0.35, base[4] + 0.08))
		else
			self.bg:SetColorTexture(1, 1, 1, 0.07)
		end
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
		local base = self.baseBg
		if base then
			self.bg:SetColorTexture(base[1], base[2], base[3], base[4])
		else
			self.bg:SetColorTexture(1, 1, 1, 0.02)
		end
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

	local options = NS.db.options.enemies or {}
	local icons = options.classIcons == true
	local classBackground = options.classBackground == true
	local markers = options.markers ~= false
	local showGuild = options.showGuild == true
	local levelColors = options.levelColors == true
	local levelX = icons and 24 or 4
	local nameX = icons and 48 or 30

	local list = (NS.Detect and NS.Detect.EnemyList and NS.Detect:EnemyList()) or {}
	local content = self.content
	local width = math.max(200, (self.scroll:GetWidth() or 0) - 4)
	local tagWidth = markers and 30 or 0
	local room = math.max(40, width - nameX - 48 - tagWidth)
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
			local br, bg, bb, ba = 1, 1, 1, index % 2 == 0 and 0.04 or 0.012
			if classBackground and item.class then
				br, bg, bb = NS:ClassColor(item.class)
				ba = index % 2 == 0 and 0.16 or 0.11
			end
			row.baseBg = { br, bg, bb, ba }
			row.bg:SetColorTexture(br, bg, bb, ba)
			row.item = item

			row.icon:SetShown(icons)
			row.level:SetPoint("LEFT", levelX, 0)
			row.name:SetPoint("LEFT", nameX, 0)
			if icons then
				if NS.UI and NS.UI.SetClassIcon then
					NS.UI:SetClassIcon(row.icon, item.class)
				else
					local cr, cg, cb = NS:ClassColor(item.class)
					row.icon:SetColorTexture(cr, cg, cb)
				end
			end

			row.level:SetText(item.level and tostring(item.level) or "")
			if levelColors and item.level then
				local lr, lg, lb = self:LevelColor(item.level)
				row.level:SetTextColor(lr, lg, lb)
			else
				row.level:SetTextColor(C_GREY[1], C_GREY[2], C_GREY[3])
			end

			-- The name wins: give the guild only the width it needs and shrink it
			-- before shortening the name. Only a name wider than the whole row
			-- is cut.
			row.name:SetText(tostring(item.name or ""))
			row.guild:SetText(tostring(item.guild or ""))
			local nameFull = row.name.GetStringWidth
				and (row.name:GetStringWidth() or 0) or (#tostring(item.name or "") * 7)
			local guildFull = row.guild.GetStringWidth
				and (row.guild:GetStringWidth() or 0) or (#tostring(item.guild or "") * 6)
			local guildWidth = 0
			if showGuild and item.guild and item.guild ~= "" then
				guildWidth = math.min(80, guildFull)
				if room - guildWidth < nameFull then
					guildWidth = math.max(0, room - nameFull)
				end
				if guildWidth < 24 then
					guildWidth = 0
				end
			end
			local nameWidth = room - guildWidth
			row.guild:SetWidth(guildWidth)
			row.guild:SetShown(guildWidth > 0)
			fitText(row.name, item.name, nameWidth)
			if guildWidth > 0 then
				fitText(row.guild, item.guild, guildWidth)
			end

			local r, g, b = NS:ClassColor(item.class)
			if item.targeting then
				row.name:SetTextColor(1, 0.25, 0.25)
			else
				row.name:SetTextColor(r, g, b)
			end

			local tag = ""
			if item.targeting then
				tag = "TGT"
			elseif item.kos then
				tag = "KOS"
			elseif item.guildKOS then
				tag = "GLD"
			end
			row.tag:SetShown(markers)
			row.tag:SetWidth(markers and 30 or 0)
			row.tag:SetPoint("RIGHT", row.time, "LEFT", markers and -4 or 0, 0)
			row.tag:SetText(markers and tag or "")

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

function Enemies:ApplyFonts()
	local outline = NS.db.options.enemies.outline == true
	for _, row in ipairs(self.rows or {}) do
		setOutline(row.level, outline)
		setOutline(row.name, outline)
		setOutline(row.guild, outline)
		setOutline(row.tag, outline)
		setOutline(row.time, outline)
	end
	setOutline(self.title, outline)
	setOutline(self.count, outline)
	setOutline(self.empty, outline)
end

function Enemies:SaveSize()
	local frame = self.frame
	if not frame then
		return
	end
	local options = NS.db.options.enemies
	options.width = math.floor((frame:GetWidth() or 0) + 0.5)
	options.height = math.floor((frame:GetHeight() or 0) + 0.5)
	if NS.Options and NS.Options.SyncEnemies then
		NS.Options:SyncEnemies()
	end
end

function Enemies:ApplyLook()
	local frame = self.frame
	if not frame then
		return
	end
	if InCombatLockdown and InCombatLockdown() then
		self.pendingLook = true
		return
	end
	self.pendingLook = nil
	local options = NS.db.options.enemies
	frame:SetScale(options.scale or 1)
	frame:SetSize(options.width or 300, options.height or 350)
	self:ApplyFonts()
	self:Refresh()
end

-- PLAYER_REGEN_ENABLED fires before the lockdown fully lifts, so a protected
-- show/hide, size or scale change that was deferred during combat is retried
-- until it can be applied. This is also where a frame left in the native moving
-- state is detached from the cursor.
function Enemies:ProcessPending()
	local frame = self.frame
	if not frame then
		return
	end
	if InCombatLockdown and InCombatLockdown() then
		if self.pendingShown ~= nil or self.pendingLook or (frame.IsMoving and frame:IsMoving()) or frame:IsShown() then
			C_Timer.After(0.2, function()
				Enemies:ProcessPending()
			end)
		end
		return
	end
	if frame.IsMoving and frame:IsMoving() then
		frame:StopMovingOrSizing()
		self:SavePosition()
	end
	if self.pendingLook then
		self.pendingLook = nil
		self:ApplyLook()
	end
	if self.pendingShown ~= nil then
		local shown = self.pendingShown
		self.pendingShown = nil
		self:SetShown(shown)
	end
	self:Refresh()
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
		C_Timer.After(0.2, function()
			Enemies:ProcessPending()
		end)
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

	local function dragUpdate(self)
		local drag = self.drag
		if not drag then
			self:SetScript("OnUpdate", nil)
			return
		end
		if InCombatLockdown and InCombatLockdown() then
			self.drag = nil
			self:SetScript("OnUpdate", nil)
			Enemies:SavePosition()
			return
		end
		if IsMouseButtonDown and not IsMouseButtonDown("LeftButton") then
			self.drag = nil
			self:SetScript("OnUpdate", nil)
			Enemies:SavePosition()
			return
		end
		local scale = frame:GetEffectiveScale() or 1
		local x, y = GetCursorPosition()
		x, y = x / scale, y / scale
		frame:ClearAllPoints()
		frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT",
			drag.left + (x - drag.x), drag.top + (y - drag.y))
	end

	local header = CreateFrame("Button", nil, frame)
	header:SetPoint("TOPLEFT", 8, -8)
	header:SetPoint("TOPRIGHT", -30, -8)
	header:SetHeight(24)
	header:SetScript("OnMouseDown", function(self, button)
		if button ~= "LeftButton" then
			return
		end
		-- StartMoving/StopMovingOrSizing are protected in combat; this frame
		-- owns secure buttons. Move it by hand so a drag that runs into combat
		-- can simply stop instead of leaving the window glued to the cursor.
		if InCombatLockdown and InCombatLockdown() then
			return
		end
		local scale = frame:GetEffectiveScale() or 1
		local x, y = GetCursorPosition()
		x, y = x / scale, y / scale
		self.drag = {
			x = x,
			y = y,
			left = frame:GetLeft() or 0,
			top = frame:GetTop() or 0,
		}
		self:SetScript("OnUpdate", dragUpdate)
	end)
	header:SetScript("OnMouseUp", function(self)
		if not self.drag then
			return
		end
		self.drag = nil
		self:SetScript("OnUpdate", nil)
		if not (InCombatLockdown and InCombatLockdown()) then
			Enemies:SavePosition()
		end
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
	scroll:SetPoint("BOTTOMRIGHT", -26, 20)
	self.scroll = scroll
	local content = CreateFrame("Frame", nil, scroll)
	content:SetSize(1, 1)
	scroll:SetScrollChild(content)
	self.content = content

	local function resizeUpdate(self)
		local pad = self.resize
		if not pad then
			self:SetScript("OnUpdate", nil)
			return
		end
		if InCombatLockdown and InCombatLockdown() then
			self.resize = nil
			self:SetScript("OnUpdate", nil)
			Enemies:SaveSize()
			return
		end
		if IsMouseButtonDown and not IsMouseButtonDown("LeftButton") then
			self.resize = nil
			self:SetScript("OnUpdate", nil)
			Enemies:SaveSize()
			return
		end
		local x, y = GetCursorPosition()
		local width = pad.width + (x - pad.x) / pad.scale
		local height = pad.height - (y - pad.y) / pad.scale
		frame:SetSize(
			math.max(280, math.min(700, width)),
			math.max(160, math.min(900, height)))
		Enemies:Refresh()
	end

	local grip = CreateFrame("Button", nil, frame)
	grip:SetSize(12, 12)
	grip:SetPoint("BOTTOMRIGHT", -3, 3)
	grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
	grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
	grip:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText("Drag to resize")
		GameTooltip:Show()
	end)
	grip:SetScript("OnLeave", function()
		GameTooltip:Hide()
	end)
	grip:SetScript("OnMouseDown", function(self, button)
		if button ~= "LeftButton" then
			return
		end
		if InCombatLockdown and InCombatLockdown() then
			return
		end
		local x, y = GetCursorPosition()
		self.resize = {
			x = x,
			y = y,
			width = frame:GetWidth() or 300,
			height = frame:GetHeight() or 350,
			scale = frame:GetEffectiveScale() or 1,
		}
		self:SetScript("OnUpdate", resizeUpdate)
	end)
	grip:SetScript("OnMouseUp", function(self)
		if not self.resize then
			return
		end
		self.resize = nil
		self:SetScript("OnUpdate", nil)
		if not (InCombatLockdown and InCombatLockdown()) then
			Enemies:SaveSize()
		end
	end)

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
		Enemies:ProcessPending()
	end)
	self.events = events

	C_Timer.NewTicker(1, function()
		if frame:IsShown() then
			Enemies:Refresh()
		end
	end)

	self:ApplyLook()
	self:UpdateVisibility()
end
