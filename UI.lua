-- Warsong Watch: the window. No slash commands; the minimap button and the
-- options panel open it.

local ADDON, NS = ...
local UI = {}
NS.UI = UI

local C_BG = { 0.05, 0.05, 0.06, 0.96 }
local C_RED = { 0.78, 0.18, 0.16 }
local C_GREY = { 0.62, 0.62, 0.62 }
local C_TEXT = { 0.92, 0.89, 0.82 }
local C_GREEN = { 0.45, 0.85, 0.45 }

local TABS = {
	{ key = "encounters", label = "Encounters" },
	{ key = "kos", label = "Kill on Sight" },
	{ key = "guilds", label = "Guilds" },
	{ key = "sync", label = "Sync" },
	{ key = "settings", label = "Settings" },
}

local function makeBackdrop(frame)
	if not frame.SetBackdrop then
		return
	end
	frame:SetBackdrop({
		bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background-Dark",
		edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
		tile = true,
		tileSize = 32,
		edgeSize = 24,
		insets = { left = 8, right = 8, top = 8, bottom = 8 },
	})
end

local function button(parent, text, width, height, onClick)
	local widget = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
	widget:SetSize(width or 80, height or 24)
	widget:SetText(text or "")
	if onClick then
		widget:SetScript("OnClick", onClick)
	end
	return widget
end

local function editBox(parent, width, placeholder)
	local box = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
	box:SetSize(width or 180, 22)
	box:SetAutoFocus(false)
	box:SetMaxLetters(64)
	box:SetTextInsets(7, 7, 0, 0)
	box:SetScript("OnEscapePressed", function(self)
		self:ClearFocus()
	end)
	if placeholder then
		local hint = box:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
		hint:SetPoint("LEFT", 8, 0)
		hint:SetText(placeholder)
		box.hint = hint
		box:SetScript("OnTextChanged", function(self)
			hint:SetShown(self:GetText() == "")
		end)
	end
	return box
end

local function label(parent, text, font, color)
	local text_ = parent:CreateFontString(nil, "OVERLAY", font or "GameFontHighlight")
	text_:SetText(text or "")
	if color then
		text_:SetTextColor(unpack(color))
	end
	return text_
end

-- Trim to the pixel width with an ellipsis. FontStrings do not ellipsize on
-- their own, and a wrapped cell in a fixed-height row bleeds into the next row.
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

-- Reason checkboxes ----------------------------------------------------------
-- A grid of real checkboxes: the tick is the selected state, and clicking a
-- ticked reason removes it. No hidden dropdown state.

local function createReasonGrid(parent, columns, width)
	local grid = { buttons = {}, selected = {} }
	columns = columns or 2
	width = width or 200
	for index, reason in ipairs(NS.Reasons) do
		local column = (index - 1) % columns
		local row = math.floor((index - 1) / columns)
		local key = reason.key
		local chip = CreateFrame("Button", nil, parent)
		chip:SetSize(width, 22)
		chip:SetPoint("TOPLEFT", column * (width + 8), -row * 26)

		chip.bg = chip:CreateTexture(nil, "BACKGROUND")
		chip.bg:SetAllPoints()
		chip.bg:SetColorTexture(0.12, 0.12, 0.13, 0.9)

		chip.label = chip:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		chip.label:SetPoint("LEFT", 8, 0)
		chip.label:SetPoint("RIGHT", -24, 0)
		chip.label:SetJustifyH("LEFT")
		chip.label:SetText(reason.label)

		chip.check = chip:CreateTexture(nil, "OVERLAY")
		chip.check:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
		chip.check:SetSize(16, 16)
		chip.check:SetPoint("RIGHT", -6, 0)
		chip.check:Hide()

		chip:SetScript("OnClick", function()
			if grid.selected[key] then
				grid.selected[key] = nil
			else
				grid.selected[key] = true
			end
			grid:Refresh()
		end)
		chip:SetScript("OnEnter", function(self)
			if not grid.selected[key] then
				self.bg:SetColorTexture(0.2, 0.2, 0.22, 0.95)
			end
		end)
		chip:SetScript("OnLeave", function()
			grid:Refresh()
		end)

		grid.buttons[key] = chip
	end

	function grid:Refresh()
		for key, chip in pairs(self.buttons) do
			if self.selected[key] then
				chip.bg:SetColorTexture(0.42, 0.1, 0.09, 0.95)
				chip.label:SetTextColor(1, 0.93, 0.86)
				chip.check:Show()
			else
				chip.bg:SetColorTexture(0.12, 0.12, 0.13, 0.9)
				chip.label:SetTextColor(0.76, 0.76, 0.76)
				chip.check:Hide()
			end
		end
	end

	function grid:Set(reasons)
		self.selected = {}
		for key in pairs(self.buttons) do
			if reasons and reasons[key] then
				self.selected[key] = true
			end
		end
		self:Refresh()
	end

	function grid:Get()
		local result = {}
		for key, on in pairs(self.selected) do
			if on then
				result[key] = true
			end
		end
		return result
	end

	function grid:Clear()
		self.selected = {}
		self:Refresh()
	end

	grid:Refresh()
	return grid
end

-- Class picker ----------------------------------------------------------------
-- The class is picked from a menu of the classes this client knows, with the
-- class icon from the character-create sheet (CLASS_ICON_TCOORDS), so adding a
-- name by hand no longer leaves it unknown. "Unknown" stays the first entry:
-- a secret class read is never guessed.

local CLASS_ICON_SHEET = "Interface\\GLUES\\CHARACTERCREATE\\UI-CHARACTERCREATE-CLASSES"
local CLASS_ORDER = {
	"WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE",
	"WARLOCK", "DRUID", "DEATHKNIGHT", "MONK", "DEMONHUNTER", "EVOKER",
}

local function classLabel(classFile)
	local names = LOCALIZED_CLASS_NAMES_MALE
	return (names and names[classFile]) or classFile
end

function UI:SetClassIcon(texture, classFile)
	texture:SetTexCoord(0, 1, 0, 1)
	local coords = classFile and CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[classFile]
	if coords then
		texture:SetTexture(CLASS_ICON_SHEET)
		texture:SetTexCoord(unpack(coords))
	elseif classFile then
		local r, g, b = NS:ClassColor(classFile)
		texture:SetColorTexture(r, g, b)
	else
		texture:SetColorTexture(0.35, 0.35, 0.38, 1)
	end
end

-- The classes this client actually has, in the familiar order.
function UI:KnownClasses()
	local known, seen = {}, {}
	for _, classFile in ipairs(CLASS_ORDER) do
		if not LOCALIZED_CLASS_NAMES_MALE or LOCALIZED_CLASS_NAMES_MALE[classFile] then
			known[#known + 1] = classFile
			seen[classFile] = true
		end
	end
	local extra = {}
	for classFile in pairs(LOCALIZED_CLASS_NAMES_MALE or {}) do
		if not seen[classFile] and (not RAID_CLASS_COLORS or RAID_CLASS_COLORS[classFile]) then
			extra[#extra + 1] = classFile
		end
	end
	table.sort(extra)
	for _, classFile in ipairs(extra) do
		known[#known + 1] = classFile
	end
	return known
end

function UI:BuildClassPicker()
	if self.classPicker then
		return self.classPicker
	end
	local picker = CreateFrame("Frame", nil, self.dialog, BackdropTemplateMixin and "BackdropTemplate" or nil)
	picker:SetWidth(210)
	picker:SetFrameStrata("FULLSCREEN_DIALOG")
	picker:SetClampedToScreen(true)
	makeBackdrop(picker)
	-- A solid layer under the rows: the dialog backdrop texture can be nearly
	-- transparent with some UI skins, which left the class-colored text floating
	-- over the world.
	picker.background = picker:CreateTexture(nil, "BACKGROUND")
	picker.background:SetPoint("TOPLEFT", 8, -8)
	picker.background:SetPoint("BOTTOMRIGHT", -8, 8)
	picker.background:SetColorTexture(0.02, 0.02, 0.03, 0.97)
	picker:Hide()
	picker.rows = {}

	local choices = { false }
	for _, classFile in ipairs(self:KnownClasses()) do
		choices[#choices + 1] = classFile
	end
	for index, classFile in ipairs(choices) do
		local row = CreateFrame("Button", nil, picker)
		row:SetHeight(22)
		row:SetPoint("TOPLEFT", 6, -6 - (index - 1) * 22)
		row:SetPoint("TOPRIGHT", -6, -6 - (index - 1) * 22)
		row.classFile = classFile or nil

		row.bg = row:CreateTexture(nil, "BACKGROUND")
		row.bg:SetAllPoints()
		row.bg:SetColorTexture(1, 1, 1, 0)

		row.icon = row:CreateTexture(nil, "ARTWORK")
		row.icon:SetSize(18, 18)
		row.icon:SetPoint("LEFT", 4, 0)
		self:SetClassIcon(row.icon, classFile)

		row.text = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		row.text:SetPoint("LEFT", row.icon, "RIGHT", 8, 0)
		row.text:SetPoint("RIGHT", -22, 0)
		row.text:SetJustifyH("LEFT")
		row.text:SetText(classFile and classLabel(classFile) or "Unknown")
		if row.text.SetShadowColor then
			row.text:SetShadowColor(0, 0, 0, 1)
			row.text:SetShadowOffset(1, -1)
		end
		if classFile then
			row.text:SetTextColor(NS:ClassColor(classFile))
		else
			row.text:SetTextColor(0.65, 0.65, 0.65)
		end

		row.check = row:CreateTexture(nil, "OVERLAY")
		row.check:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
		row.check:SetSize(14, 14)
		row.check:SetPoint("RIGHT", -6, 0)
		row.check:Hide()

		row:SetScript("OnEnter", function(self)
			self.bg:SetColorTexture(1, 1, 1, 0.08)
		end)
		row:SetScript("OnLeave", function(self)
			self.bg:SetColorTexture(1, 1, 1, 0)
		end)
		row:SetScript("OnClick", function(self)
			UI:SetDialogClass(self.classFile)
			picker:Hide()
		end)

		picker.rows[index] = row
	end
	picker:SetHeight(#choices * 22 + 12)
	self.classPicker = picker
	return picker
end

function UI:RefreshClassButton()
	local dialog = self.dialog
	if not dialog or not dialog.classButton then
		return
	end
	local classFile = dialog.classFile
	self:SetClassIcon(dialog.classIcon, classFile)
	if classFile then
		local r, g, b = NS:ClassColor(classFile)
		dialog.classText:SetText(classLabel(classFile))
		dialog.classText:SetTextColor(r, g, b)
	else
		dialog.classText:SetText("Unknown")
		dialog.classText:SetTextColor(0.65, 0.65, 0.65)
	end
end

function UI:RefreshEntryInfo()
	local dialog = self.dialog
	if not dialog or dialog.kind == "guild" then
		return
	end
	local parts = {}
	if dialog.level then
		parts[#parts + 1] = "Level " .. dialog.level
	end
	if dialog.classFile then
		parts[#parts + 1] = classLabel(dialog.classFile)
	end
	local where = dialog.entry and NS:LocationName(dialog.entry)
	if where then
		parts[#parts + 1] = where
	end
	dialog.info:SetText(#parts > 0 and table.concat(parts, " · ") or "Class / level unknown")
end

function UI:SetDialogClass(classFile)
	local dialog = self.dialog
	if not dialog then
		return
	end
	dialog.classFile = classFile
	self:RefreshClassButton()
	self:RefreshEntryInfo()
end

function UI:ToggleClassPicker()
	local dialog = self.dialog
	if not dialog then
		return
	end
	local picker = self:BuildClassPicker()
	if picker:IsShown() then
		picker:Hide()
		return
	end
	picker:ClearAllPoints()
	picker:SetPoint("TOPLEFT", dialog.classButton, "BOTTOMLEFT", 0, -4)
	for _, row in ipairs(picker.rows) do
		row.check:SetShown(row.classFile == dialog.classFile)
	end
	picker:Show()
	picker:Raise()
end

-- Main frame ------------------------------------------------------------------

function UI:Initialize()
	if self.frame then
		return
	end

	self.reasonKey = self.reasonKey or "ganker"

	local frame = CreateFrame("Frame", "WarsongWatchFrame", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
	frame:SetSize(860, 600)
	frame:SetFrameStrata("DIALOG")
	frame:SetClampedToScreen(true)
	frame:SetMovable(true)
	frame:EnableMouse(true)
	frame:RegisterForDrag("LeftButton")
	frame:SetScript("OnDragStart", frame.StartMoving)
	frame:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		UI:SavePosition()
	end)
	makeBackdrop(frame)
	frame:Hide()
	self.frame = frame

	if NS.db.options.window then
		local point = NS.db.options.window
		frame:SetPoint(point.point or "CENTER", UIParent, point.point or "CENTER", point.x or 0, point.y or 0)
	else
		frame:SetPoint("CENTER", UIParent, "CENTER", 0, 40)
	end

	-- Title -------------------------------------------------------------------
	local title = label(frame, "Warsong Watch", "GameFontNormalHuge", C_TEXT)
	title:SetPoint("TOPLEFT", 22, -16)
	frame.title = title

	local subtitle = label(frame, ("WARSONG LEGACY  ·  KILL ON SIGHT  ·  v%s"):format(tostring(NS.VERSION or "?")), "GameFontNormalSmall", C_RED)
	subtitle:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 1, -2)

	local close = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
	close:SetPoint("TOPRIGHT", -6, -6)

	local divider = frame:CreateTexture(nil, "ARTWORK")
	divider:SetColorTexture(unpack(C_RED))
	divider:SetPoint("TOPLEFT", 18, -58)
	divider:SetPoint("TOPRIGHT", -18, -58)
	divider:SetHeight(1)

	-- Tabs --------------------------------------------------------------------
	self.tabButtons = {}
	self.pages = {}
	local tabX = 20
	for index, tab in ipairs(TABS) do
		local tabButton = CreateFrame("Button", nil, frame)
		tabButton:SetSize(150, 28)
		tabButton:SetPoint("TOPLEFT", tabX, -64)
		tabButton:SetScript("OnClick", function()
			UI:SetTab(tab.key)
		end)
		local text = label(tabButton, tab.label, "GameFontNormal", C_GREY)
		text:SetAllPoints()
		text:SetJustifyH("CENTER")
		local underline = tabButton:CreateTexture(nil, "ARTWORK")
		underline:SetColorTexture(unpack(C_RED))
		underline:SetPoint("BOTTOMLEFT", 8, 0)
		underline:SetPoint("BOTTOMRIGHT", -8, 0)
		underline:SetHeight(2)
		underline:Hide()
		tabButton.text = text
		tabButton.underline = underline
		self.tabButtons[tab.key] = tabButton
		tabX = tabX + 155
	end

	local pageTop = -98
	for _, tab in ipairs(TABS) do
		local page = CreateFrame("Frame", nil, frame)
		page:SetPoint("TOPLEFT", 18, pageTop)
		page:SetPoint("BOTTOMRIGHT", -18, 18)
		page:Hide()
		self.pages[tab.key] = page
	end

	self:BuildKOSPage(self.pages.kos)
	self:BuildGuildPage(self.pages.guilds)
	self:BuildEncountersPage(self.pages.encounters)
	self:BuildSyncPage(self.pages.sync)
	if NS.Options and NS.Options.BuildSettingsPage then
		NS.Options:BuildSettingsPage(self.pages.settings)
	end
	self:BuildEntryDialog()
	self:BuildAlert()

	self:SetTab("kos")
	self:Refresh()

	if not self.syncTicker then
		self.syncTicker = C_Timer.NewTicker(1, function()
			if UI.frame and UI.frame:IsShown() and UI.activeTab == "sync" then
				UI:RefreshSync()
			end
		end)
	end
end

function UI:SavePosition()
	local frame = self.frame
	if not frame then
		return
	end
	local point, _, _, x, y = frame:GetPoint(1)
	NS.db.options.window = { point = point, x = x, y = y }
end

function UI:SetTab(key)
	self.activeTab = key
	for tabKey, tabButton in pairs(self.tabButtons) do
		local active = tabKey == key
		tabButton.underline:SetShown(active)
		tabButton.text:SetTextColor(active and C_TEXT[1] or C_GREY[1], active and C_TEXT[2] or C_GREY[2], active and C_TEXT[3] or C_GREY[3])
	end
	for tabKey, page in pairs(self.pages) do
		page:SetShown(tabKey == key)
	end
	self:Refresh()
end

function UI:Show()
	if not self.frame then
		return
	end
	self.frame:Show()
	self:Refresh()
end

function UI:ShowSettings()
	if not self.frame then
		return
	end
	self.frame:Show()
	self:SetTab("settings")
	if NS.Options and NS.Options.SyncControls then
		NS.Options:SyncControls()
	end
end

function UI:Toggle()
	if not self.frame then
		return
	end
	if self.frame:IsShown() then
		self.frame:Hide()
	else
		self:Show()
	end
end

function UI:Status(text, isError)
	local page = self.pages and self.pages[self.activeTab]
	if page and page.status then
		page.status:SetText(text or "")
		page.status:SetTextColor(isError and 1 or C_GREY[1], isError and 0.35 or C_GREY[2], isError and 0.3 or C_GREY[3])
		page.statusShownAt = GetTime()
		C_Timer.After(6, function()
			if page.status and page.statusShownAt and GetTime() - page.statusShownAt >= 5.9 then
				page.status:SetText("")
			end
		end)
	end
end

-- KOS page --------------------------------------------------------------------

local function createSeenRow(parent)
	local row = CreateFrame("Button", nil, parent)
	row:SetHeight(28)
	row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	row.bg = row:CreateTexture(nil, "BACKGROUND")
	row.bg:SetAllPoints()
	row.bg:SetColorTexture(1, 1, 1, 0.03)

	row.level = label(row, "", "GameFontHighlightSmall", C_GREY)
	row.level:SetPoint("LEFT", 8, 0)
	row.level:SetWidth(26)
	row.level:SetJustifyH("RIGHT")

	row.name = label(row, "", "GameFontNormal", C_TEXT)
	row.name:SetPoint("LEFT", 40, 0)
	row.name:SetWidth(150)
	row.name:SetJustifyH("LEFT")

	row.guild = label(row, "", "GameFontHighlightSmall", C_GREY)
	row.guild:SetPoint("LEFT", 196, 0)
	row.guild:SetWidth(130)
	row.guild:SetJustifyH("LEFT")

	row.last = label(row, "", "GameFontHighlightSmall", C_GREY)
	row.last:SetPoint("LEFT", 332, 0)
	row.last:SetWidth(84)
	row.last:SetJustifyH("LEFT")

	row.count = label(row, "", "GameFontHighlightSmall", C_GREY)
	row.count:SetPoint("LEFT", 420, 0)
	row.count:SetWidth(44)
	row.count:SetJustifyH("LEFT")

	row.wl = label(row, "", "GameFontHighlightSmall", C_GREY)
	row.wl:SetPoint("LEFT", 468, 0)
	row.wl:SetWidth(54)
	row.wl:SetJustifyH("LEFT")

	row.zone = label(row, "", "GameFontHighlightSmall", C_GREY)
	row.zone:SetPoint("LEFT", 526, 0)
	row.zone:SetWidth(160)
	row.zone:SetJustifyH("LEFT")

	row.add = CreateFrame("Button", nil, row)
	row.add:SetSize(20, 20)
	row.add:SetPoint("RIGHT", -48, 0)
	local addText = row.add:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	addText:SetAllPoints()
	addText:SetText("+")
	addText:SetTextColor(0.5, 0.9, 0.5)

	row.remove = CreateFrame("Button", nil, row)
	row.remove:SetSize(20, 20)
	row.remove:SetPoint("RIGHT", -6, 0)
	local removeText = row.remove:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	removeText:SetAllPoints()
	removeText:SetText("×")
	removeText:SetTextColor(0.9, 0.35, 0.3)

	row:SetScript("OnEnter", function(self)
		self.bg:SetColorTexture(1, 1, 1, 0.08)
		if not self.tooltipLines then
			return
		end
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		for _, tooltipLine in ipairs(self.tooltipLines) do
			if tooltipLine.color then
				GameTooltip:AddLine(tooltipLine.text, tooltipLine.color[1], tooltipLine.color[2], tooltipLine.color[3], true)
			else
				GameTooltip:AddLine(tooltipLine.text, 1, 1, 1, true)
			end
		end
		GameTooltip:Show()
	end)
	row:SetScript("OnLeave", function(self)
		self.bg:SetColorTexture(1, 1, 1, 0.03)
		GameTooltip:Hide()
	end)
	return row
end

local function createRow(parent)
	local row = CreateFrame("Button", nil, parent)
	row:SetHeight(30)
	row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	row.bg = row:CreateTexture(nil, "BACKGROUND")
	row.bg:SetAllPoints()
	row.bg:SetColorTexture(1, 1, 1, 0.03)

	row.level = label(row, "", "GameFontHighlightSmall", C_GREY)
	row.level:SetPoint("LEFT", 8, 0)
	row.level:SetWidth(26)
	row.level:SetJustifyH("RIGHT")

	row.name = label(row, "", "GameFontNormal", C_TEXT)
	row.name:SetPoint("LEFT", 40, 0)
	row.name:SetWidth(170)
	row.name:SetJustifyH("LEFT")
	if row.name.SetWordWrap then
		row.name:SetWordWrap(false)
	end

	row.guild = label(row, "", "GameFontHighlightSmall", C_GREY)
	row.guild:SetPoint("LEFT", 216, 0)
	row.guild:SetWidth(128)
	row.guild:SetJustifyH("LEFT")
	if row.guild.SetWordWrap then
		row.guild:SetWordWrap(false)
	end

	row.reasons = label(row, "", "GameFontHighlightSmall", C_GREY)
	row.reasons:SetPoint("LEFT", 350, 0)
	row.reasons:SetWidth(165)
	row.reasons:SetJustifyH("LEFT")
	if row.reasons.SetWordWrap then
		row.reasons:SetWordWrap(false)
	end

	row.seenTime = label(row, "", "GameFontHighlightSmall", C_GREY)
	row.seenTime:SetPoint("LEFT", 520, 0)
	row.seenTime:SetWidth(80)
	row.seenTime:SetJustifyH("LEFT")

	row.seenWhere = label(row, "", "GameFontHighlightSmall", C_GREY)
	row.seenWhere:SetPoint("LEFT", 606, 0)
	row.seenWhere:SetWidth(190)
	row.seenWhere:SetJustifyH("LEFT")
	if row.seenWhere.SetWordWrap then
		row.seenWhere:SetWordWrap(false)
	end

	row.meta = label(row, "", "GameFontDisableSmall", C_GREY)
	row.meta:SetPoint("RIGHT", -30, 0)
	row.meta:SetWidth(120)
	row.meta:SetJustifyH("RIGHT")

	local remove = CreateFrame("Button", nil, row)
	remove:SetSize(20, 20)
	remove:SetPoint("RIGHT", -6, 0)
	local removeText = remove:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	removeText:SetAllPoints()
	removeText:SetText("×")
	removeText:SetTextColor(0.9, 0.35, 0.3)
	row.remove = remove

	row:SetScript("OnEnter", function(self)
		self.bg:SetColorTexture(1, 1, 1, 0.08)
		if not self.tooltipLines then
			return
		end
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		for index, tooltipLine in ipairs(self.tooltipLines) do
			if tooltipLine.color then
				GameTooltip:AddLine(tooltipLine.text, tooltipLine.color[1], tooltipLine.color[2], tooltipLine.color[3], true)
			else
				GameTooltip:AddLine(tooltipLine.text, 1, 1, 1, true)
			end
		end
		GameTooltip:Show()
	end)
	row:SetScript("OnLeave", function(self)
		self.bg:SetColorTexture(1, 1, 1, 0.03)
		GameTooltip:Hide()
	end)
	return row
end

function UI:BuildKOSPage(page)
	page.search = editBox(page, 220, "Search")
	page.search:SetPoint("TOPLEFT", 0, 0)
	page.search:SetScript("OnTextChanged", function(self)
		if self.hint then
			self.hint:SetShown(self:GetText() == "")
		end
		UI:RefreshKOS()
	end)

	page.count = label(page, "", "GameFontHighlightSmall", C_GREY)
	page.count:SetPoint("TOPRIGHT", 0, -4)

	page.nameBox = editBox(page, 240, "Character name")
	page.nameBox:SetPoint("TOPLEFT", 0, -32)

	page.addButton = button(page, "Add", 54, 24, function()
		UI:StartAdd()
	end)
	page.addButton:SetPoint("LEFT", page.nameBox, "RIGHT", 8, 0)

	page.targetButton = button(page, "Use target", 92, 24, function()
		UI:UseTargetForBox()
	end)
	page.targetButton:SetPoint("LEFT", page.addButton, "RIGHT", 6, 0)

	page.addTargetButton = button(page, "Add target", 94, 24, function()
		UI:AddTarget()
	end)
	page.addTargetButton:SetPoint("LEFT", page.targetButton, "RIGHT", 6, 0)

	page.nameBox:SetScript("OnEnterPressed", function()
		UI:StartAdd()
	end)

	local headings = {
		{ "Level", 8, 26, "RIGHT" },
		{ "Name", 40 },
		{ "Guild", 216 },
		{ "Reasons", 350 },
		{ "Last seen", 520, 80 },
		{ "Where", 606 },
	}
	for _, heading in ipairs(headings) do
		local text = label(page, heading[1], "GameFontHighlightSmall", C_GREY)
		text:SetPoint("TOPLEFT", heading[2], -64)
		if heading[3] then
			text:SetWidth(heading[3])
		end
		if heading[4] then
			text:SetJustifyH(heading[4])
		end
	end

	local scroll = CreateFrame("ScrollFrame", nil, page, "UIPanelScrollFrameTemplate")
	scroll:SetPoint("TOPLEFT", 0, -84)
	scroll:SetPoint("BOTTOMRIGHT", -28, 24)
	page.scroll = scroll

	local content = CreateFrame("Frame", nil, scroll)
	content:SetSize(1, 1)
	scroll:SetScrollChild(content)
	page.content = content
	page.rows = {}

	page.empty = label(page, "No one on the kill-on-sight list yet.\n\nType a name, or target a player and press “Add target”.", "GameFontDisable", C_GREY)
	page.empty:SetPoint("CENTER", page, "CENTER", 0, 40)
	page.empty:SetJustifyH("CENTER")

	page.status = label(page, "", "GameFontHighlightSmall", C_GREY)
	page.status:SetPoint("BOTTOMLEFT", 2, 4)
end

function UI:RefreshKOS()
	local page = self.pages and self.pages.kos
	if not page then
		return
	end
	local entries = NS:KOSList(page.search:GetText())
	local content = page.content
	local width = math.max(400, page.scroll:GetWidth() - 4)
	content:SetWidth(width)
	content:SetHeight(math.max(1, #entries * 30))
	page.empty:SetShown(#entries == 0)
	page.count:SetText(("%d on the list"):format(#entries))

	for index, item in ipairs(entries) do
		local row = page.rows[index]
		if not row then
			row = createRow(content)
			row.meta:Hide()
			page.rows[index] = row
		end
		row:SetWidth(width)
		row:SetPoint("TOPLEFT", 0, -(index - 1) * 30)
		row:Show()
		row.bg:SetColorTexture(1, 1, 1, index % 2 == 0 and 0.05 or 0.02)

		local entry = item.entry
		row.level:SetText(entry.level and tostring(entry.level) or "")
		fitText(row.name, item.name, 170)
		local r, g, b = NS:ClassColor(entry.class)
		row.name:SetTextColor(r, g, b)
		fitText(row.guild, entry.guild or "", 128)
		local labels = NS.ReasonLabels(entry.reasons or {})
		local shown = labels[1] and labels[1] or ""
		if #labels > 1 then
			shown = shown .. (shown ~= "" and ", " or "") .. labels[2]
		end
		if #labels > 2 then
			shown = shown .. (" +%d"):format(#labels - 2)
		end
		fitText(row.reasons, shown, 165)
		local addedWhere = NS:LocationName(entry)
		local seenWhere = NS:SeenLocationName(entry)
		local seenText = entry.lastSeen and NS:TimeAgo(entry.lastSeen) or ""
		row.seenTime:SetText(seenText)
		local seenWidth = math.max(80, width - 606 - 32)
		row.seenWhere:SetWidth(seenWidth)
		fitText(row.seenWhere, seenWhere or "", seenWidth)

		row.tooltipLines = {
			{ text = item.name, color = { r, g, b } },
		}
		if entry.guild then
			row.tooltipLines[#row.tooltipLines + 1] = { text = entry.guild, color = { 0.7, 0.7, 0.7 } }
		end
		if entry.level or entry.class then
			local className = entry.class
				and (LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[entry.class] or entry.class)
			local parts = {}
			if entry.level then
				parts[#parts + 1] = "Level " .. entry.level
			end
			if className then
				parts[#parts + 1] = className
			end
			row.tooltipLines[#row.tooltipLines + 1] = {
				text = table.concat(parts, " · "),
				color = { 0.8, 0.8, 0.8 },
			}
		end
		if #labels > 0 then
			row.tooltipLines[#row.tooltipLines + 1] = { text = table.concat(labels, ", ") }
		end
		if entry.note then
			row.tooltipLines[#row.tooltipLines + 1] = { text = entry.note, color = { 0.85, 0.8, 0.6 } }
		end
		row.tooltipLines[#row.tooltipLines + 1] = { text = ("Added by %s, %s"):format(entry.addedBy or "?", NS:TimeAgo(entry.addedAt or entry.changed)) }
		if entry.lastSeen then
			row.tooltipLines[#row.tooltipLines + 1] = {
				text = ("Last seen %s by %s%s"):format(
					NS:TimeAgo(entry.lastSeen),
					entry.seenBy or "?",
					seenWhere and (" at " .. seenWhere) or ""),
				color = { 0.7, 0.7, 0.7 },
			}
		end
		if addedWhere then
			row.tooltipLines[#row.tooltipLines + 1] = { text = "Added at " .. addedWhere, color = { 0.7, 0.7, 0.7 } }
		end
		local canRemove = NS:CanRemove(entry)
		row.remove:SetShown(canRemove)
		row.tooltipLines[#row.tooltipLines + 1] = {
			text = canRemove and "Click to edit  ·  Right-click to remove"
				or ("Click to edit  ·  only %s can remove"):format(entry.addedBy or "its adder"),
			color = { 0.6, 0.6, 0.6 },
		}

		local name = item.name
		row.remove:SetScript("OnClick", function()
			UI:RemoveKOS(name)
		end)
		row:SetScript("OnClick", function(_, mouseButton)
			if mouseButton == "RightButton" then
				UI:RemoveKOS(name)
			else
				UI:OpenEntryDialog("kos", name, false)
			end
		end)
	end

	for index = #entries + 1, #page.rows do
		page.rows[index]:Hide()
	end
end

function UI:UseTargetForBox()
	local name = NS:UnitFullName("target")
	if not name then
		self:Status("Target a player first.", true)
		return
	end
	local page = self.pages.kos
	page.nameBox:SetText(name)
	page.nameBox:SetFocus()
	page.nameBox:HighlightText()
	self.pendingClass = NS:ClassFile("target")
end

function UI:StartAdd()
	local name = NS:NormalizeName(self.pages.kos.nameBox:GetText())
	if not name then
		self:Status("Enter a character name.", true)
		return
	end
	local classFile, level
	local targetName = NS:UnitFullName("target")
	if targetName and targetName == name then
		classFile = NS:ClassFile("target")
		level = NS:UnitLevelSafe("target")
	end
	self:OpenEntryDialog("kos", name, true, classFile, level)
end

function UI:AddTarget()
	local name = NS:UnitFullName("target")
	if not name then
		self:Status("No player target.", true)
		return
	end
	self:OpenEntryDialog("kos", name, true, NS:ClassFile("target"), NS:UnitLevelSafe("target"))
end

-- Guild page ------------------------------------------------------------------

function UI:BuildGuildPage(page)
	page.search = editBox(page, 220, "Search guilds")
	page.search:SetPoint("TOPLEFT", 0, 0)
	page.search:SetScript("OnTextChanged", function(self)
		if self.hint then
			self.hint:SetShown(self:GetText() == "")
		end
		UI:RefreshGuilds()
	end)

	page.count = label(page, "", "GameFontHighlightSmall", C_GREY)
	page.count:SetPoint("TOPRIGHT", 0, -4)

	page.nameBox = editBox(page, 240, "Guild name")
	page.nameBox:SetPoint("TOPLEFT", 0, -32)

	page.addButton = button(page, "Add guild", 90, 24, function()
		UI:StartAddGuild()
	end)
	page.addButton:SetPoint("LEFT", page.nameBox, "RIGHT", 8, 0)

	page.targetButton = button(page, "Use target's guild", 150, 24, function()
		UI:UseTargetGuild()
	end)
	page.targetButton:SetPoint("LEFT", page.addButton, "RIGHT", 6, 0)

	page.nameBox:SetScript("OnEnterPressed", function()
		UI:StartAddGuild()
	end)

	local nameHeading = label(page, "Name", "GameFontHighlightSmall", C_GREY)
	nameHeading:SetPoint("TOPLEFT", 8, -64)
	local reasonsHeading = label(page, "Reasons", "GameFontHighlightSmall", C_GREY)
	reasonsHeading:SetPoint("TOPLEFT", 320, -64)
	local addedHeading = label(page, "Added", "GameFontHighlightSmall", C_GREY)
	addedHeading:SetPoint("TOPRIGHT", -30, -64)
	addedHeading:SetWidth(170)
	addedHeading:SetJustifyH("RIGHT")

	local scroll = CreateFrame("ScrollFrame", nil, page, "UIPanelScrollFrameTemplate")
	scroll:SetPoint("TOPLEFT", 0, -84)
	scroll:SetPoint("BOTTOMRIGHT", -28, 24)
	page.scroll = scroll
	local content = CreateFrame("Frame", nil, scroll)
	content:SetSize(1, 1)
	scroll:SetScrollChild(content)
	page.content = content
	page.rows = {}

	page.empty = label(page, "No guilds watched yet.\n\nAdd a guild name, or target a member and press “Use target's guild”.", "GameFontDisable", C_GREY)
	page.empty:SetPoint("CENTER", page, "CENTER", 0, 40)
	page.empty:SetJustifyH("CENTER")

	page.status = label(page, "", "GameFontHighlightSmall", C_GREY)
	page.status:SetPoint("BOTTOMLEFT", 2, 4)
end

function UI:RefreshGuilds()
	local page = self.pages and self.pages.guilds
	if not page then
		return
	end
	local entries = NS:GuildList(page.search:GetText())
	local content = page.content
	local width = math.max(400, page.scroll:GetWidth() - 4)
	content:SetWidth(width)
	content:SetHeight(math.max(1, #entries * 30))
	page.empty:SetShown(#entries == 0)
	page.count:SetText(("%d guild(s)"):format(#entries))

	for index, item in ipairs(entries) do
		local row = page.rows[index]
		if not row then
			row = createRow(content)
			row.guild:Hide()
			row.level:Hide()
			row.seenTime:Hide()
			row.seenWhere:Hide()
			row.name:ClearAllPoints()
			row.name:SetPoint("LEFT", 8, 0)
			row.name:SetWidth(300)
			row.reasons:ClearAllPoints()
			row.reasons:SetPoint("LEFT", 320, 0)
			row.reasons:SetWidth(300)
			row.meta:SetWidth(170)
			page.rows[index] = row
		end
		row:SetWidth(width)
		row:SetPoint("TOPLEFT", 0, -(index - 1) * 30)
		row:Show()
		row.bg:SetColorTexture(1, 1, 1, index % 2 == 0 and 0.05 or 0.02)

		local entry = item.entry
		fitText(row.name, entry.name or item.key, 300)
		row.name:SetTextColor(1, 0.82, 0)
		local labels = NS.ReasonLabels(entry.reasons or {})
		fitText(row.reasons, #labels > 0 and table.concat(labels, ", ") or "", 300)
		fitText(row.meta, ("by %s · %s"):format(
			entry.addedBy or "?", NS:TimeAgo(entry.addedAt or entry.changed)), 170)

		row.tooltipLines = {
			{ text = entry.name or item.key, color = { 1, 0.82, 0 } },
			{ text = ("Added by %s, %s"):format(entry.addedBy or "?", NS:TimeAgo(entry.addedAt or entry.changed)) },
		}
		if #labels > 0 then
			row.tooltipLines[#row.tooltipLines + 1] = { text = table.concat(labels, ", ") }
		end
		if entry.lastSeen then
			local where = NS:SeenLocationName(entry)
			row.tooltipLines[#row.tooltipLines + 1] = {
				text = ("Last member %s · %s%s"):format(
					entry.lastMember or "?",
					NS:TimeAgo(entry.lastSeen),
					where and (" · " .. where) or ""),
				color = { 0.7, 0.7, 0.7 },
			}
		end

		local guildName = entry.name or item.key
		local canRemove = NS:CanRemove(entry)
		row.remove:SetShown(canRemove)
		row.tooltipLines[#row.tooltipLines + 1] = {
			text = canRemove and "Click to edit  ·  Right-click to remove"
				or ("Click to edit  ·  only %s can remove"):format(entry.addedBy or "its adder"),
			color = { 0.6, 0.6, 0.6 },
		}
		row.remove:SetScript("OnClick", function()
			UI:RemoveGuild(guildName)
		end)
		row:SetScript("OnClick", function(_, mouseButton)
			if mouseButton == "RightButton" then
				UI:RemoveGuild(guildName)
			else
				UI:OpenEntryDialog("guild", guildName, false)
			end
		end)
	end

	for index = #entries + 1, #page.rows do
		page.rows[index]:Hide()
	end
end

function UI:UseTargetGuild()
	local guild = GetGuildInfo("target")
	if not guild or guild == "" then
		self:Status("Your target is not in a guild.", true)
		return
	end
	local page = self.pages.guilds
	page.nameBox:SetText(guild)
	page.nameBox:SetFocus()
end

function UI:StartAddGuild()
	local name = NS:NormalizeGuild(self.pages.guilds.nameBox:GetText())
	if not name then
		self:Status("Enter a guild name.", true)
		return
	end
	self:OpenEntryDialog("guild", name, true, nil)
end

-- Entry dialog ---------------------------------------------------------------
-- Add or edit a player or guild. Reasons are checkboxes, so the selected state
-- is visible and clicking a ticked reason removes it.

-- Alert popup ---------------------------------------------------------------
-- Floating text over the world, not a box: kind-colored icon and title, the
-- name large (class-colored when known), guild and place underneath. There is
-- deliberately no panel or border; heavy text shadows keep it readable over
-- bright terrain without a black card.

local ALERT_STYLE = {
	kos = {
		color = { 0.86, 0.24, 0.18 },
		icon = "Interface\\Icons\\INV_Misc_Bone_Skull_01",
	},
	guild = {
		color = { 0.95, 0.62, 0.20 },
		icon = "Interface\\Icons\\INV_Shield_04",
	},
	enemy = {
		color = { 0.78, 0.34, 0.30 },
		icon = "Interface\\Icons\\INV_Sword_04",
	},
	stealth = {
		color = { 0.62, 0.45, 0.92 },
		icon = "Interface\\Icons\\Ability_Stealth",
	},
	targeting = {
		color = { 0.95, 0.80, 0.22 },
		icon = "Interface\\Icons\\Ability_Hunter_MarkedForDeath",
	},
}
local ALERT_DEFAULT = {
	color = { 0.80, 0.80, 0.80 },
	icon = "Interface\\Icons\\INV_Misc_QuestionMark",
}

local function heavyShadow(fontString, offset)
	if fontString.SetShadowColor then
		fontString:SetShadowColor(0, 0, 0, 1)
		fontString:SetShadowOffset(offset or 2, -(offset or 2))
	end
end

function UI:BuildAlert()
	if self.alert then
		return
	end
	local alert = CreateFrame("Frame", "WarsongWatchAlert", UIParent)
	alert:SetSize(420, 118)
	alert:SetPoint("TOP", UIParent, "TOP", 0, -176)
	alert:SetFrameStrata("FULLSCREEN_DIALOG")
	alert:Hide()

	alert.icon = alert:CreateTexture(nil, "ARTWORK")
	alert.icon:SetSize(44, 44)
	alert.icon:SetPoint("TOPLEFT", 8, -10)
	alert.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)

	alert.title = label(alert, "", "GameFontNormalSmall", C_RED)
	alert.title:SetPoint("TOPLEFT", alert.icon, "TOPRIGHT", 12, -2)

	alert.name = label(alert, "", "GameFontNormalLarge", C_TEXT)
	alert.name:SetPoint("TOPLEFT", alert.title, "BOTTOMLEFT", 0, -2)
	alert.name:SetWidth(340)
	alert.name:SetJustifyH("LEFT")

	alert.detail = label(alert, "", "GameFontHighlightSmall", C_GREY)
	alert.detail:SetPoint("TOPLEFT", alert.name, "BOTTOMLEFT", 0, -3)
	alert.detail:SetWidth(340)
	alert.detail:SetJustifyH("LEFT")

	heavyShadow(alert.title, 1)
	heavyShadow(alert.name, 2)
	heavyShadow(alert.detail, 1)

	self.alert = alert
	self.alertToken = 0
end

function UI:ShowAlert(opts, text, kind)
	if not self.alert then
		return
	end
	if type(opts) ~= "table" then
		opts = { title = opts, name = text, kind = kind }
	end
	local alert = self.alert
	local style = ALERT_STYLE[opts.kind] or ALERT_DEFAULT
	local r, g, b = style.color[1], style.color[2], style.color[3]

	alert.icon:SetTexture(style.icon)
	alert.title:SetText(tostring(opts.title or "Alert"))
	alert.title:SetTextColor(r, g, b)

	local name = NS:NormalizeName(opts.name) or ""
	fitText(alert.name, name, 340)
	if opts.class then
		alert.name:SetTextColor(NS:ClassColor(opts.class))
	else
		alert.name:SetTextColor(unpack(C_TEXT))
	end

	local detail = {}
	if opts.guild and opts.guild ~= "" then
		detail[#detail + 1] = "<" .. opts.guild .. ">"
	end
	if opts.where and opts.where ~= "" then
		detail[#detail + 1] = opts.where
	end
	local detailText = table.concat(detail, " · ")
	fitText(alert.detail, detailText, 340)
	if detailText == "" then
		alert.detail:Hide()
	else
		alert.detail:Show()
	end

	alert:SetAlpha(0)
	alert:Show()
	self.alertToken = (self.alertToken or 0) + 1
	local token = self.alertToken
	if UIFrameFadeIn then
		UIFrameFadeIn(alert, 0.18, 0, 1)
	else
		alert:SetAlpha(1)
	end
	C_Timer.After(5, function()
		if UI.alertToken ~= token then
			return
		end
		if UIFrameFadeOut then
			UIFrameFadeOut(alert, 1, 1, 0)
			C_Timer.After(1.1, function()
				if UI.alertToken == token then
					alert:Hide()
				end
			end)
		else
			alert:Hide()
		end
	end)
end

function UI:BuildEntryDialog()
	if self.dialog then
		return
	end

	local dialog = CreateFrame("Frame", "WarsongWatchEntryDialog", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
	dialog:SetSize(480, 590)
	dialog:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
	dialog:SetFrameStrata("FULLSCREEN_DIALOG")
	dialog:SetClampedToScreen(true)
	dialog:SetMovable(true)
	dialog:EnableMouse(true)
	dialog:RegisterForDrag("LeftButton")
	dialog:SetScript("OnDragStart", dialog.StartMoving)
	dialog:SetScript("OnDragStop", dialog.StopMovingOrSizing)
	makeBackdrop(dialog)
	dialog:Hide()
	self.dialog = dialog
	-- Deliberately NOT in UISpecialFrames: CloseSpecialWindows() reads the named
	-- global from inside securecall (taint.log: UIParentPanelManager:1109), and a
	-- frame we created taints that read. ESC closes the dialog from its edit
	-- boxes instead (see the end of this function).

	local close = CreateFrame("Button", nil, dialog, "UIPanelCloseButton")
	close:SetPoint("TOPRIGHT", -6, -6)

	dialog.title = label(dialog, "Kill on sight", "GameFontNormalLarge", C_TEXT)
	dialog.title:SetPoint("TOPLEFT", 20, -16)

	dialog.nameLabel = label(dialog, "Name", "GameFontNormal", C_GREY)
	dialog.nameLabel:SetPoint("TOPLEFT", 20, -54)

	dialog.info = label(dialog, "", "GameFontHighlightSmall", C_GREY)
	dialog.info:SetPoint("LEFT", dialog.nameLabel, "RIGHT", 10, 0)

	dialog.nameBox = editBox(dialog, 320, "Character name")
	dialog.nameBox:SetPoint("TOPLEFT", 20, -72)

	dialog.nameText = label(dialog, "", "GameFontHighlightLarge", C_TEXT)
	dialog.nameText:SetPoint("TOPLEFT", 20, -76)
	dialog.nameText:SetWidth(420)
	dialog.nameText:SetJustifyH("LEFT")

	dialog.guildLabel = label(dialog, "Guild", "GameFontNormal", C_GREY)
	dialog.guildLabel:SetPoint("TOPLEFT", 20, -104)

	dialog.guildBox = editBox(dialog, 320, "Guild (optional)")
	dialog.guildBox:SetPoint("TOPLEFT", 20, -122)

	dialog.classLabel = label(dialog, "Class", "GameFontNormal", C_GREY)
	dialog.classLabel:SetPoint("TOPLEFT", 20, -156)

	dialog.classButton = CreateFrame("Button", nil, dialog, "UIPanelButtonTemplate")
	dialog.classButton:SetSize(200, 24)
	dialog.classButton:SetPoint("TOPLEFT", 20, -176)
	dialog.classIcon = dialog.classButton:CreateTexture(nil, "ARTWORK")
	dialog.classIcon:SetSize(18, 18)
	dialog.classIcon:SetPoint("LEFT", 10, 0)
	dialog.classText = dialog.classButton:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	dialog.classText:SetPoint("LEFT", dialog.classIcon, "RIGHT", 8, 0)
	dialog.classText:SetPoint("RIGHT", -22, 0)
	dialog.classText:SetJustifyH("LEFT")
	local classArrow = dialog.classButton:CreateTexture(nil, "OVERLAY")
	classArrow:SetTexture("Interface\\ChatFrame\\ChatFrameExpandArrow")
	classArrow:SetSize(16, 16)
	classArrow:SetPoint("RIGHT", -6, 0)
	dialog.classButton:SetScript("OnClick", function()
		UI:ToggleClassPicker()
	end)

	dialog.reasonsLabel = label(dialog, "Reasons", "GameFontNormal", C_GREY)
	dialog.reasonsLabel:SetPoint("TOPLEFT", 20, -212)

	local anchor = CreateFrame("Frame", nil, dialog)
	anchor:SetPoint("TOPLEFT", 20, -234)
	anchor:SetSize(1, 1)
	dialog.grid = createReasonGrid(anchor, 2, 205)

	dialog.clearButton = button(dialog, "Clear reasons", 120, 22, function()
		dialog.grid:Clear()
	end)
	dialog.clearButton:SetPoint("TOPLEFT", 20, -448)

	dialog.noteLabel = label(dialog, "Private note", "GameFontNormal", C_GREY)
	dialog.noteLabel:SetPoint("TOPLEFT", 20, -478)

	dialog.noteBox = editBox(dialog, 420, "Only you see this")
	dialog.noteBox:SetPoint("TOPLEFT", 20, -496)

	dialog.save = button(dialog, "Save", 100, 24, function()
		UI:SaveEntryDialog()
	end)
	dialog.save:SetPoint("BOTTOMRIGHT", -20, 18)

	dialog.cancel = button(dialog, "Cancel", 100, 24, function()
		dialog:Hide()
	end)
	dialog.cancel:SetPoint("RIGHT", dialog.save, "LEFT", -8, 0)

	dialog.remove = button(dialog, "Remove", 100, 24, function()
		UI:RemoveFromDialog()
	end)
	dialog.remove:SetPoint("BOTTOMLEFT", 20, 18)

	-- ESC closes the dialog while any of its boxes has focus.
	for _, box in ipairs({ dialog.nameBox, dialog.guildBox, dialog.noteBox }) do
		box:SetScript("OnEscapePressed", function(self)
			self:ClearFocus()
			dialog:Hide()
		end)
	end
end

function UI:OpenEntryDialog(kind, name, isNew, classFile, level, guild)
	local dialog = self.dialog
	if not dialog then
		return
	end
	local isGuild = kind == "guild"
	local entry
	if not isNew then
		entry = isGuild and NS:GuildEntry(name) or NS:KOSEntry(name)
		if not entry or entry.deleted then
			return
		end
	end

	if not isGuild then
		local targetName = NS:UnitFullName("target")
		if targetName and targetName == name then
			classFile = NS:ClassFile("target")
			level = NS:UnitLevelSafe("target")
			guild = NS:UnitGuild("target")
		elseif entry then
			classFile = classFile or entry.class
			level = level or entry.level
			guild = guild or entry.guild
		elseif isNew then
			local seen = NS.db.seen[name]
			if seen then
				classFile = classFile or seen.class
				level = level or seen.level
				guild = guild or seen.guild
			end
		end
	end

	dialog.kind = kind
	dialog.editingName = (not isNew) and name or nil
	dialog.classFile = classFile
	dialog.level = level
	dialog.isNew = isNew
	dialog.entry = entry
	if self.classPicker then
		self.classPicker:Hide()
	end

	if isGuild then
		dialog.title:SetText(isNew and "Watch a guild" or "Edit guild")
	else
		dialog.title:SetText(isNew and "Add to kill on sight" or "Edit kill on sight")
	end

	dialog.nameLabel:SetText(isGuild and "Guild" or "Name")
	if isNew then
		dialog.nameBox:Show()
		dialog.nameBox:SetText(name or "")
		dialog.nameBox:SetFocus()
		dialog.nameText:Hide()
	else
		dialog.nameBox:Hide()
		dialog.nameText:SetText(name or "")
		dialog.nameText:Show()
	end

	dialog.guildLabel:SetShown(not isGuild)
	dialog.guildBox:SetShown(not isGuild)
	dialog.noteLabel:SetShown(not isGuild)
	dialog.noteBox:SetShown(not isGuild)
	dialog.classLabel:SetShown(not isGuild)
	dialog.classButton:SetShown(not isGuild)

	if isGuild then
		dialog.guildBox:SetText("")
		dialog.noteBox:SetText("")
		dialog.info:SetText("")
	else
		dialog.guildBox:SetText(entry and entry.guild or (isNew and guild) or "")
		dialog.noteBox:SetText(entry and entry.note or "")
		self:RefreshClassButton()
		self:RefreshEntryInfo()
	end

	dialog.grid:Set(entry and entry.reasons or {})
	dialog.remove:SetShown(not isNew and NS:CanRemove(entry))
	dialog:Show()
	dialog:Raise()
end

function UI:SaveEntryDialog()
	local dialog = self.dialog
	if not dialog then
		return
	end
	local name = dialog.editingName or dialog.nameBox:GetText()
	local reasons = dialog.grid:Get()
	local entry, err

	if dialog.kind == "guild" then
		entry, err = NS:SaveGuild(name, reasons)
		if not entry then
			self:Status(err or "Could not save that guild.", true)
			return
		end
		if dialog.isNew then
			self.pages.guilds.nameBox:SetText("")
		end
		self:Status(("Saved guild %s."):format(entry.name))
	else
		entry, err = NS:SaveKOS(name, dialog.guildBox:GetText(), reasons, dialog.noteBox:GetText(), dialog.classFile, dialog.level)
		if not entry then
			self:Status(err or "Could not save that name.", true)
			return
		end
		-- Picking "Unknown" in the class menu clears a class we had before.
		if not dialog.classFile and entry.class then
			entry.class = nil
			NS:LocalChange("P", name)
		end
		if dialog.isNew then
			self.pages.kos.nameBox:SetText("")
		end
		self:Status(("Saved %s."):format(name))
	end
	dialog:Hide()
	self:Refresh()
end

function UI:RemoveKOS(name)
	local ok, err = NS:RemoveKOS(name)
	if not ok and err then
		self:Status(err, true)
	end
end

function UI:RemoveGuild(name)
	local ok, err = NS:RemoveGuild(name)
	if not ok and err then
		self:Status(err, true)
	end
end

function UI:RemoveFromDialog()
	local dialog = self.dialog
	if not dialog then
		return
	end
	local name = dialog.editingName or dialog.nameBox:GetText()
	local ok, err
	if dialog.kind == "guild" then
		ok, err = NS:RemoveGuild(name)
	else
		ok, err = NS:RemoveKOS(name)
	end
	if not ok then
		if err then
			self:Status(err, true)
		end
		return
	end
	dialog:Hide()
	self:Refresh()
end

-- Encounters page -------------------------------------------------------------

function UI:BuildEncountersPage(page)
	page.seenPeriod = "all"

	local title = label(page, "Recent encounters", "GameFontNormalLarge", C_TEXT)
	title:SetPoint("TOPLEFT", 0, -4)

	page.count = label(page, "", "GameFontHighlightSmall", C_GREY)
	page.count:SetPoint("TOPRIGHT", 0, -8)

	page.filterButtons = {}
	local filters = {
		{ key = "today", label = "Today" },
		{ key = "week", label = "7 days" },
		{ key = "all", label = "All" },
	}
	local x = 0
	for _, filter in ipairs(filters) do
		local filterButton = button(page, filter.label, 80, 22, function()
			page.seenPeriod = filter.key
			UI:RefreshEncounters()
		end)
		filterButton:SetPoint("TOPLEFT", x, -34)
		page.filterButtons[filter.key] = filterButton
		x = x + 84
	end

	page.search = editBox(page, 220, "Search")
	page.search:SetPoint("TOPLEFT", x + 8, -34)
	page.search:SetScript("OnTextChanged", function(self)
		if self.hint then
			self.hint:SetShown(self:GetText() == "")
		end
		UI:RefreshEncounters()
	end)

	local scroll = CreateFrame("ScrollFrame", nil, page, "UIPanelScrollFrameTemplate")
	scroll:SetPoint("TOPLEFT", 0, -68)
	scroll:SetPoint("BOTTOMRIGHT", -28, 24)
	page.scroll = scroll
	local content = CreateFrame("Frame", nil, scroll)
	content:SetSize(1, 1)
	scroll:SetScrollChild(content)
	page.content = content
	page.rows = {}

	page.empty = label(page,
		"No encounters yet.\n\nEnemies appear here as their nameplates, target, focus or mouseover are seen.",
		"GameFontDisable", C_GREY)
	page.empty:SetPoint("CENTER", page, "CENTER", 0, 20)
	page.empty:SetJustifyH("CENTER")

	page.status = label(page, "", "GameFontHighlightSmall", C_GREY)
	page.status:SetPoint("BOTTOMLEFT", 2, 4)
end

function UI:RefreshEncounters()
	local page = self.pages and self.pages.encounters
	if not page then
		return
	end
	local period = page.seenPeriod or "all"
	local now = time()
	local cutoff
	if period == "today" then
		cutoff = now - 86400
	elseif period == "week" then
		cutoff = now - 7 * 86400
	end
	local search = (page.search:GetText() or ""):lower()

	local list = {}
	for name, seen in pairs(NS.db.seen) do
		if (not cutoff or (seen.lastSeen or 0) >= cutoff)
			and (search == ""
				or name:lower():find(search, 1, true)
				or (seen.guild or ""):lower():find(search, 1, true)) then
			list[#list + 1] = { name = name, seen = seen }
		end
	end
	table.sort(list, function(left, right)
		return (left.seen.lastSeen or 0) > (right.seen.lastSeen or 0)
	end)

	for key, filterButton in pairs(page.filterButtons) do
		local active = key == period
		local fontString = filterButton:GetFontString()
		if fontString then
			if active then
				fontString:SetTextColor(1, 0.82, 0)
			else
				fontString:SetTextColor(0.65, 0.65, 0.65)
			end
		end
	end

	local content = page.content
	local width = math.max(400, page.scroll:GetWidth() - 4)
	content:SetWidth(width)
	content:SetHeight(math.max(1, #list * 28))
	page.empty:SetShown(#list == 0)
	page.count:SetText(("%d seen"):format(#list))

	for index, item in ipairs(list) do
		local row = page.rows[index]
		if not row then
			row = createSeenRow(content)
			page.rows[index] = row
		end
		row:SetWidth(width)
		row:SetPoint("TOPLEFT", 0, -(index - 1) * 28)
		row:Show()
		row.bg:SetColorTexture(1, 1, 1, index % 2 == 0 and 0.05 or 0.02)

		local seen = item.seen
		local r, g, b = NS:ClassColor(seen.class)
		row.level:SetText(seen.level and tostring(seen.level) or "")
		row.name:SetText(item.name)
		row.name:SetTextColor(r, g, b)
		row.guild:SetText(seen.guild or "")
		row.last:SetText(seen.lastSeen and NS:TimeAgo(seen.lastSeen) or "")
		row.count:SetText(seen.count and (seen.count .. "x") or "")
		row.wl:SetText(("%dW %dL"):format(seen.wins or 0, seen.losses or 0))
		row.zone:SetText(NS:LocationName(seen) or "")

		local className = seen.class
			and (LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[seen.class] or seen.class)
		row.tooltipLines = {
			{ text = item.name, color = { r, g, b } },
		}
		if seen.guild then
			row.tooltipLines[#row.tooltipLines + 1] = { text = seen.guild, color = { 0.7, 0.7, 0.7 } }
		end
		if seen.level or className then
			local parts = {}
			if seen.level then
				parts[#parts + 1] = "Level " .. seen.level
			end
			if className then
				parts[#parts + 1] = className
			end
			row.tooltipLines[#row.tooltipLines + 1] = { text = table.concat(parts, " · "), color = { 0.8, 0.8, 0.8 } }
		end
		row.tooltipLines[#row.tooltipLines + 1] = {
			text = ("First seen %s · last seen %s"):format(
				seen.firstSeen and NS:TimeAgo(seen.firstSeen) or "?",
				seen.lastSeen and NS:TimeAgo(seen.lastSeen) or "?"),
		}
		row.tooltipLines[#row.tooltipLines + 1] = {
			text = ("Seen %d time(s) · %dW %dL"):format(seen.count or 0, seen.wins or 0, seen.losses or 0),
		}
		local where = NS:LocationName(seen)
		if where then
			row.tooltipLines[#row.tooltipLines + 1] = { text = "At " .. where, color = { 0.7, 0.7, 0.7 } }
		end
		if seen.seenBy then
			row.tooltipLines[#row.tooltipLines + 1] = { text = "Seen by " .. seen.seenBy, color = { 0.7, 0.7, 0.7 } }
		end
		row.tooltipLines[#row.tooltipLines + 1] = {
			text = "Click to add to Kill on Sight  ·  Right-click for the menu",
			color = { 0.6, 0.6, 0.6 },
		}

		local name = item.name
		row.add:SetScript("OnClick", function()
			UI:AddSeenToKOS(name)
		end)
		row.remove:SetScript("OnClick", function()
			NS.db.seen[name] = nil
			UI:RefreshEncounters()
		end)
		row:SetScript("OnClick", function(_, mouseButton)
			if mouseButton == "RightButton" then
				UI:ShowEnemyMenu(row, name, {
					seen = true,
					class = seen.class,
					level = seen.level,
					guild = seen.guild,
				})
			else
				UI:AddSeenToKOS(name)
			end
		end)
	end

	for index = #list + 1, #page.rows do
		page.rows[index]:Hide()
	end
end

function UI:AddSeenToKOS(name)
	local seen = NS.db.seen[name]
	if not seen then
		return
	end
	self:OpenEntryDialog("kos", name, true, seen.class, seen.level, seen.guild)
end

-- Shared right-click menu for the floating enemies list and the Encounters tab.
function UI:ShowEnemyMenu(owner, name, data)
	data = data or {}
	local entry = NS:KOSEntry(name)
	local onKOS = entry ~= nil and not entry.deleted
	local guild = data.guild
	local guildEntry = guild and guild ~= "" and NS:GuildEntry(guild) or nil
	local onGuild = guildEntry ~= nil and not guildEntry.deleted

	local function editKOS()
		if onKOS then
			UI:OpenEntryDialog("kos", name, false)
		else
			UI:OpenEntryDialog("kos", name, true, data.class, data.level, data.guild)
		end
	end

	local function editGuild()
		if not guild or guild == "" then
			return
		end
		if onGuild then
			UI:OpenEntryDialog("guild", guild, false)
		else
			UI:OpenEntryDialog("guild", guild, true)
		end
	end

	local function removeSeen()
		NS.db.seen[name] = nil
		UI:Refresh()
	end

	local function removeKOS()
		UI:RemoveKOS(name)
	end

	if MenuUtil and MenuUtil.CreateContextMenu then
		MenuUtil.CreateContextMenu(owner or UIParent, function(_, root)
			root:CreateButton(onKOS and "Edit Kill on Sight" or "Add to Kill on Sight", editKOS)
			if guild and guild ~= "" then
				root:CreateButton(onGuild and "Edit guild watch" or ("Watch guild: " .. guild), editGuild)
			end
			if data.seen then
				root:CreateButton("Remove from encounters", removeSeen)
			end
			if onKOS and NS:CanRemove(entry) then
				root:CreateButton("Remove from Kill on Sight", removeKOS)
			end
		end)
		return
	end

	-- Older clients without MenuUtil still get the important action.
	editKOS()
end

-- Sync page -------------------------------------------------------------------

function UI:BuildSyncPage(page)
	local title = label(page, "Live sync", "GameFontNormalLarge", C_TEXT)
	title:SetPoint("TOPLEFT", 0, -4)

	local body = label(page,
		"Guild: one broadcast to every Warsong Legacy member running Warsong Watch.\n" ..
		"Party / raid: one broadcast to the group. Named peers: whispers to the names below.\n" ..
		"No channel, no default name. Guild sync only runs while you are in the guild above.",
		"GameFontHighlight", C_GREY)
	body:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -10)
	body:SetWidth(780)
	body:SetJustifyH("LEFT")
	body:SetSpacing(3)

	page.enableButton = button(page, "Live sync: On", 150, 24, function()
		if NS.Sync then
			NS.Sync:SetEnabled(not NS.Sync:Enabled())
			UI:RefreshSync()
		end
	end)
	page.enableButton:SetPoint("TOPLEFT", 0, -112)

	local guildLabel = label(page, "Sync guild", "GameFontNormal", C_TEXT)
	guildLabel:SetPoint("TOPLEFT", 0, -152)

	page.guildBox = editBox(page, 260, "Warsong Legacy")
	page.guildBox:SetPoint("LEFT", guildLabel, "RIGHT", 12, 0)
	page.guildBox:SetScript("OnEnterPressed", function(self)
		NS.db.sync.guild = (self:GetText():gsub("^%s+", ""):gsub("%s+$", ""))
		self:ClearFocus()
		if NS.Sync then
			NS.Sync:SendHello(true)
		end
		UI:RefreshSync()
	end)
	page.guildBox:SetScript("OnEditFocusLost", function(self)
		NS.db.sync.guild = (self:GetText():gsub("^%s+", ""):gsub("%s+$", ""))
		if NS.Sync then
			NS.Sync:SendHello(true)
		end
		UI:RefreshSync()
	end)

	local modeLabel = label(page, "Sync with", "GameFontNormal", C_TEXT)
	modeLabel:SetPoint("TOPLEFT", 0, -190)

	page.modeButton = button(page, "Guild", 170, 24, function()
		local modes = { "guild", "group", "peers" }
		if MenuUtil and MenuUtil.CreateContextMenu then
			MenuUtil.CreateContextMenu(page.modeButton, function(_, root)
				root:CreateButton("Guild", function()
					if NS.Sync then NS.Sync:SetMode("guild") end
					UI:RefreshSync()
				end)
				root:CreateButton("Party / raid", function()
					if NS.Sync then NS.Sync:SetMode("group") end
					UI:RefreshSync()
				end)
				root:CreateButton("Named peers", function()
					if NS.Sync then NS.Sync:SetMode("peers") end
					UI:RefreshSync()
				end)
			end)
			return
		end
		for index, mode in ipairs(modes) do
			if mode == NS.db.sync.mode then
				NS.db.sync.mode = modes[(index % #modes) + 1]
				break
			end
		end
		UI:RefreshSync()
	end)
	page.modeButton:SetPoint("LEFT", modeLabel, "RIGHT", 12, 0)

	local peersLabel = label(page, "Peers", "GameFontNormal", C_TEXT)
	peersLabel:SetPoint("TOPLEFT", 0, -228)

	page.peersBox = editBox(page, 540, "Full names, comma separated")
	page.peersBox:SetPoint("LEFT", peersLabel, "RIGHT", 12, 0)
	page.peersBox:SetScript("OnEnterPressed", function(self)
		if NS.Sync then
			NS.Sync:SetPeers(self:GetText())
			NS.Sync:SendHello(true)
		end
		self:ClearFocus()
		UI:RefreshSync()
	end)
	page.peersBox:SetScript("OnEditFocusLost", function(self)
		if NS.Sync then
			NS.Sync:SetPeers(self:GetText())
		end
		UI:RefreshSync()
	end)

	page.syncButton = button(page, "Sync now", 110, 24, function()
		if NS.Sync then
			NS.Sync:SendHello(true)
			UI:Status("Sync requested.")
		end
	end)
	page.syncButton:SetPoint("TOPLEFT", 0, -264)

	page.statusLabel = label(page, "", "GameFontHighlight", C_GREY)
	page.statusLabel:SetPoint("TOPLEFT", 0, -304)
	page.statusLabel:SetWidth(780)
	page.statusLabel:SetJustifyH("LEFT")

	page.status = label(page, "", "GameFontHighlightSmall", C_GREY)
	page.status:SetPoint("BOTTOMLEFT", 2, 4)
end

function UI:RefreshSync()
	local page = self.pages and self.pages.sync
	if not page then
		return
	end
	if not (NS.Sync and NS.db.sync) then
		page.statusLabel:SetText("Sync engine not loaded.")
		return
	end
	local status = NS.Sync:Status()
	local names = { guild = "Guild", group = "Party / raid", peers = "Named peers" }
	page.enableButton:SetText(status.enabled and "Live sync: On" or "Live sync: Off")
	page.modeButton:SetText(names[status.mode] or "Guild")
	if not page.guildBox:HasFocus() then
		page.guildBox:SetText(NS.db.sync.guild or "")
	end
	if not page.peersBox:HasFocus() then
		page.peersBox:SetText(NS.Sync:PeersText())
	end
	page.statusLabel:SetText(status.text or "")
	if status.paused then
		page.statusLabel:SetTextColor(1, 0.45, 0.35)
	else
		page.statusLabel:SetTextColor(0.7, 0.7, 0.7)
	end
end

-- Global refresh --------------------------------------------------------------

function UI:Refresh()
	if not self.frame then
		return
	end
	local kos, guilds = NS:Counts()
	self:RefreshKOS()
	self:RefreshGuilds()
	self:RefreshEncounters()
	self:RefreshSync()
	if NS.Enemies and NS.Enemies.Refresh then
		NS.Enemies:Refresh()
	end
	local title = self.frame.title
	if title then
		title:SetText(("Warsong Watch  ·  %d KOS  ·  %d guilds"):format(kos, guilds))
	end
end
