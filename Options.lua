-- Warsong Watch: the Blizzard AddOns page is a title and one button. The real
-- controls live in the main window's Settings tab.

local ADDON, NS = ...
local Options = {}
NS.Options = Options

local ALERT_KINDS = {
	{ key = "kos", label = "Kill on Sight" },
	{ key = "guild", label = "Watched guild" },
	{ key = "enemy", label = "Any enemy" },
	{ key = "stealth", label = "Stealth" },
	{ key = "targeting", label = "Targeting you" },
}

local ANNOUNCE_MODES = { "kos", "all", "off" }
local ANNOUNCE_LABELS = {
	kos = "KOS only",
	all = "All enemies",
	off = "Off",
}

local function trim(text)
	return (tostring(text or ""):gsub("^%s+", ""):gsub("%s+$", ""))
end

local function modeLabel()
	return ANNOUNCE_LABELS[NS.db.options.announce.mode] or ANNOUNCE_LABELS.kos
end

local function soundKey(kind)
	local options = NS.db.options
	return (options.soundFiles and options.soundFiles[kind])
		or (NS.Sounds and NS.Sounds:DefaultKey(kind))
end

local function soundLabel(kind)
	if NS.db.options.soundKinds[kind] == false then
		return "Off"
	end
	local entry = NS.Sounds and NS.Sounds:Entry(soundKey(kind))
	return entry and entry.label or "Default"
end

-- The controls, built once into the main window's Settings page.
function Options:BuildContent(parent)
	self.soundButtons = {}

	local function textCheck(text, x, y, get, set)
		local check = CreateFrame("CheckButton", nil, parent, "InterfaceOptionsCheckButtonTemplate")
		check:SetPoint("TOPLEFT", x, y)
		if not check.Text then
			check.Text = check:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
			check.Text:SetPoint("LEFT", check, "RIGHT", 4, 0)
		end
		check.Text:SetText(text)
		check:SetChecked(get() and true or false)
		check:SetScript("OnClick", function(self)
			set(self:GetChecked() and true or false)
		end)
		return check
	end

	local function cellCheck(x, y, get, set)
		local check = CreateFrame("CheckButton", nil, parent, "InterfaceOptionsCheckButtonTemplate")
		check:SetSize(24, 24)
		check:SetPoint("TOPLEFT", x, y)
		if check.Text then
			check.Text:SetText("")
		end
		check:SetChecked(get() and true or false)
		check:SetScript("OnClick", function(self)
			set(self:GetChecked() and true or false)
		end)
		return check
	end

	local function section(text, y)
		local heading = parent:CreateFontString(nil, "ARTWORK", "GameFontNormal")
		heading:SetPoint("TOPLEFT", 16, y)
		heading:SetText(text)
		heading:SetTextColor(0.92, 0.89, 0.82)
		return heading
	end

	local function smallLabel(text, x, y, width)
		local widget = parent:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
		widget:SetPoint("TOPLEFT", x, y)
		widget:SetText(text)
		widget:SetTextColor(0.62, 0.62, 0.62)
		if width then
			widget:SetWidth(width)
		end
		return widget
	end

	local function valueSlider(x, y, minValue, maxValue, step, get, set, formatValue)
		local slider = CreateFrame("Slider", nil, parent, "OptionsSliderTemplate")
		slider:SetPoint("TOPLEFT", x, y)
		slider:SetWidth(180)
		slider:SetMinMaxValues(minValue, maxValue)
		slider:SetValueStep(step)
		if slider.SetObeyStepOnDrag then
			slider:SetObeyStepOnDrag(true)
		end
		if slider.Low then
			slider.Low:SetText(tostring(minValue))
		end
		if slider.High then
			slider.High:SetText(tostring(maxValue))
		end
		local function paint(value)
			if slider.Text then
				slider.Text:SetText(formatValue(value))
			end
		end
		slider.paint = paint
		slider:SetScript("OnValueChanged", function(self, value)
			if self.syncing then
				return
			end
			value = math.floor(value / step + 0.5) * step
			set(value)
			paint(value)
		end)
		local initial = get()
		slider.syncing = true
		slider:SetValue(initial)
		slider.syncing = false
		paint(initial)
		return slider
	end

	self.minimapCheck = textCheck("Show minimap button", 16, -56,
		function() return NS.db.options.minimap ~= false end,
		function(value)
			NS.db.options.minimap = value
			if NS.Minimap then
				NS.Minimap:UpdateVisibility()
			end
		end)

	self.enemiesCheck = textCheck("Show enemies window", 16, -84,
		function() return NS.db.options.enemies.shown ~= false end,
		function(value)
			if NS.Enemies then
				NS.Enemies:SetShown(value)
			else
				NS.db.options.enemies.shown = value
			end
		end)

	section("Alerts", -114)

	textCheck("Chat", 16, -136,
		function() return NS.db.options.alertChat ~= false end,
		function(value) NS.db.options.alertChat = value end)
	textCheck("Sound", 110, -136,
		function() return NS.db.options.sound ~= false end,
		function(value) NS.db.options.sound = value end)
	textCheck("Popup", 210, -136,
		function() return NS.db.options.popup ~= false end,
		function(value) NS.db.options.popup = value end)

	smallLabel("Event", 16, -166)
	smallLabel("Alert", 220, -166, 50)
	local soundHeader = smallLabel("Sound", 290, -166, 50)
	soundHeader:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:AddLine("Alert sounds")
		GameTooltip:AddLine("Click a row to choose its sound. Custom files: put kos.ogg, guild.ogg, enemy.ogg, stealth.ogg or targeting.ogg (or .mp3) in Interface\\AddOns\\WarsongWatchSounds.", 1, 1, 1, true)
		GameTooltip:Show()
	end)
	soundHeader:SetScript("OnLeave", function()
		GameTooltip:Hide()
	end)
	smallLabel("Popup", 450, -166, 50)

	for index, kind in ipairs(ALERT_KINDS) do
		local y = -186 - (index - 1) * 24
		smallLabel(kind.label, 16, y, 190)
		cellCheck(220, y,
			function() return NS.db.options.alertKinds[kind.key] == true end,
			function(value) NS.db.options.alertKinds[kind.key] = value end)
		local soundButton = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
		soundButton:SetSize(140, 22)
		soundButton:SetPoint("TOPLEFT", 290, y)
		soundButton:SetText(soundLabel(kind.key))
		soundButton:SetScript("OnClick", function(self)
			Options:OpenSoundMenu(self, kind.key)
		end)
		self.soundButtons[kind.key] = soundButton
		cellCheck(450, y,
			function() return NS.db.options.popupKinds[kind.key] == true end,
			function(value) NS.db.options.popupKinds[kind.key] = value end)
	end

	textCheck("Pause alerts while on a flight path / taxi", 16, -308,
		function() return NS.db.options.pauseOnTaxi ~= false end,
		function(value) NS.db.options.pauseOnTaxi = value end)

	section("Announcements", -338)

	local modeButton = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
	modeButton:SetSize(220, 24)
	modeButton:SetPoint("TOPLEFT", 16, -360)
	modeButton:SetText("Enemy sightings: " .. modeLabel())
	modeButton:SetScript("OnClick", function(self)
		local current = NS.db.options.announce.mode
		local index = 1
		for position, mode in ipairs(ANNOUNCE_MODES) do
			if mode == current then
				index = position
				break
			end
		end
		NS.db.options.announce.mode = ANNOUNCE_MODES[(index % #ANNOUNCE_MODES) + 1]
		self:SetText("Enemy sightings: " .. modeLabel())
	end)
	self.modeButton = modeButton

	textCheck("Party / raid", 16, -388,
		function() return NS.db.options.announce.group == true end,
		function(value) NS.db.options.announce.group = value end)
	textCheck("Guild", 150, -388,
		function() return NS.db.options.announce.guild == true end,
		function(value) NS.db.options.announce.guild = value end)
	textCheck("Channel", 250, -388,
		function() return NS.db.options.announce.channel == true end,
		function(value) NS.db.options.announce.channel = value end)

	local channelBox = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
	channelBox:SetSize(180, 22)
	channelBox:SetPoint("TOPLEFT", 340, -388)
	channelBox:SetAutoFocus(false)
	channelBox:SetMaxLetters(64)
	channelBox:SetTextInsets(7, 7, 0, 0)
	channelBox:SetText(NS.db.options.announce.channelName or "")
	local function saveChannel(self)
		NS.db.options.announce.channelName = trim(self:GetText())
	end
	channelBox:SetScript("OnEnterPressed", function(self)
		saveChannel(self)
		self:ClearFocus()
	end)
	channelBox:SetScript("OnEditFocusLost", function(self)
		saveChannel(self)
	end)
	channelBox:SetScript("OnEscapePressed", function(self)
		self:ClearFocus()
	end)

	smallLabel("Forever blocks addon guild and channel posts; both send with your next key press. Party/raid are automatic.",
		16, -424, 560)

	local test = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
	test:SetSize(120, 24)
	test:SetPoint("TOPLEFT", 16, -452)
	test:SetText("Test alert")
	test:SetScript("OnClick", function()
		NS:TestAlert()
	end)

	local note = parent:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	note:SetPoint("TOPLEFT", 16, -484)
	note:SetText("/ww toggles the window, /ww enemies toggles the enemies list, /ww settings opens this tab. /ww debug shows client diagnostics.")
	note:SetTextColor(0.6, 0.6, 0.6)
	note:SetWidth(560)

	section("Enemies window", -520)

	textCheck("Class icons", 16, -544,
		function() return NS.db.options.enemies.classIcons == true end,
		function(value)
			NS.db.options.enemies.classIcons = value
			if NS.Enemies then
				NS.Enemies:Refresh()
			end
		end)
	textCheck("Row markers", 150, -544,
		function() return NS.db.options.enemies.markers ~= false end,
		function(value)
			NS.db.options.enemies.markers = value
			if NS.Enemies then
				NS.Enemies:Refresh()
			end
		end)
	textCheck("Level colors", 300, -544,
		function() return NS.db.options.enemies.levelColors == true end,
		function(value)
			NS.db.options.enemies.levelColors = value
			if NS.Enemies then
				NS.Enemies:Refresh()
			end
		end)
	textCheck("Outline text", 16, -568,
		function() return NS.db.options.enemies.outline == true end,
		function(value)
			NS.db.options.enemies.outline = value
			if NS.Enemies then
				NS.Enemies:ApplyFonts()
			end
		end)
	textCheck("Reopen on sightings", 150, -568,
		function() return NS.db.options.enemies.autoShow ~= false end,
		function(value)
			NS.db.options.enemies.autoShow = value
		end)
	textCheck("Class-colored rows", 330, -568,
		function() return NS.db.options.enemies.classBackground == true end,
		function(value)
			NS.db.options.enemies.classBackground = value
			if NS.Enemies then
				NS.Enemies:Refresh()
			end
		end)
	textCheck("Guild column", 490, -568,
		function() return NS.db.options.enemies.showGuild == true end,
		function(value)
			NS.db.options.enemies.showGuild = value
			if NS.Enemies then
				NS.Enemies:Refresh()
			end
		end)

	self.scaleSlider = valueSlider(16, -626, 80, 150, 5,
		function()
			return math.floor((NS.db.options.enemies.scale or 1) * 100 + 0.5)
		end,
		function(value)
			NS.db.options.enemies.scale = value / 100
			if NS.Enemies then
				NS.Enemies:ApplyLook()
			end
		end,
		function(value)
			return ("Scale: %d%%"):format(value)
		end)
	self.widthSlider = valueSlider(300, -626, 280, 700, 10,
		function()
			return NS.db.options.enemies.width or 300
		end,
		function(value)
			NS.db.options.enemies.width = value
			if NS.Enemies then
				NS.Enemies:ApplyLook()
			end
		end,
		function(value)
			return ("Width: %d"):format(value)
		end)

	smallLabel("Drag the title bar to move the window; drag the bottom-right corner to resize. Size and scale changes apply out of combat.",
		16, -668, 560)
end

function Options:SetSound(kind, key)
	if key then
		NS.db.options.soundKinds[kind] = true
		NS.db.options.soundFiles[kind] = key
	else
		NS.db.options.soundKinds[kind] = false
	end
	self:SyncControls()
	if key and NS.Sounds then
		NS.Sounds:PlayFor(kind)
	end
end

function Options:OpenSoundMenu(button, kind)
	if not NS.Sounds then
		return
	end
	if not (MenuUtil and MenuUtil.CreateContextMenu) then
		-- Older clients: cycle through Off and the library.
		local choices = { "off" }
		for _, entry in ipairs(NS.Sounds:Library()) do
			choices[#choices + 1] = entry.key
		end
		local current = NS.db.options.soundKinds[kind] == false and "off" or soundKey(kind)
		local index = 1
		for position, key in ipairs(choices) do
			if key == current then
				index = position
				break
			end
		end
		local nextKey = choices[(index % #choices) + 1]
		Options:SetSound(kind, nextKey == "off" and nil or nextKey)
		return
	end
	local options = NS.db.options
	MenuUtil.CreateContextMenu(button, function(_, root)
		root:CreateTitle("Alert sound")
		root:CreateRadio("Off", function()
			return options.soundKinds[kind] == false
		end, function()
			Options:SetSound(kind, nil)
		end)
		root:CreateDivider()
		for _, entry in ipairs(NS.Sounds:Library()) do
			root:CreateRadio(entry.label, function()
				return options.soundKinds[kind] ~= false and soundKey(kind) == entry.key
			end, function()
				Options:SetSound(kind, entry.key)
			end)
		end
	end)
end

function Options:SyncEnemies()
	local width = self.widthSlider
	if width then
		width.syncing = true
		width:SetValue(NS.db.options.enemies.width or 300)
		width.syncing = false
		width.paint(width:GetValue())
	end
	local scale = self.scaleSlider
	if scale then
		scale.syncing = true
		scale:SetValue(math.floor((NS.db.options.enemies.scale or 1) * 100 + 0.5))
		scale.syncing = false
		scale.paint(scale:GetValue())
	end
end

function Options:SyncControls()
	if self.minimapCheck then
		self.minimapCheck:SetChecked(NS.db.options.minimap ~= false)
	end
	if self.enemiesCheck then
		self.enemiesCheck:SetChecked(NS.db.options.enemies.shown ~= false)
	end
	if self.modeButton then
		self.modeButton:SetText("Enemy sightings: " .. modeLabel())
	end
	if self.soundButtons then
		for kind, button in pairs(self.soundButtons) do
			button:SetText(soundLabel(kind))
		end
	end
	self:SyncEnemies()
end

-- The inner scroll frame of the main window's Settings tab.
function Options:BuildSettingsPage(page)
	if page.settingsContent then
		return
	end
	local scroll = CreateFrame("ScrollFrame", nil, page, "UIPanelScrollFrameTemplate")
	scroll:SetPoint("TOPLEFT", 0, 0)
	scroll:SetPoint("BOTTOMRIGHT", -28, 0)
	local content = CreateFrame("Frame", nil, scroll)
	content:SetSize(760, 800)
	scroll:SetScrollChild(content)
	page.settingsScroll = scroll
	page.settingsContent = content

	local title = content:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
	title:SetPoint("TOPLEFT", 16, -12)
	title:SetText("Settings")
	local subtitle = content:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	subtitle:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -4)
	subtitle:SetText("Alerts, announcements and the enemies window.")
	subtitle:SetTextColor(0.62, 0.62, 0.62)

	self:BuildContent(content)
	page:SetScript("OnShow", function()
		Options:SyncControls()
	end)
end

-- The Blizzard AddOns page: just the title, a description and one button.
function Options:Initialize()
	if self.panel then
		return
	end
	local panel = CreateFrame("Frame")
	panel.name = "Warsong Watch"
	self.panel = panel

	local title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
	title:SetPoint("TOPLEFT", 16, -16)
	title:SetText("Warsong Watch")

	local subtitle = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	subtitle:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -4)
	subtitle:SetText("Kill-on-sight list, encounters, alerts and live sync for Warsong Legacy.")
	subtitle:SetTextColor(0.7, 0.7, 0.7)

	local version = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
	version:SetPoint("TOPRIGHT", -16, -18)
	version:SetText("v" .. tostring(NS.VERSION or "?"))
	version:SetTextColor(0.6, 0.6, 0.6)

	local note = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	note:SetPoint("TOPLEFT", 16, -58)
	note:SetWidth(560)
	note:SetText("Alerts, announcements, the enemies window, minimap and sync are configured inside the main window.")
	note:SetTextColor(0.62, 0.62, 0.62)

	local button = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
	button:SetSize(240, 26)
	button:SetPoint("TOPLEFT", 16, -92)
	button:SetText("Open Warsong Watch settings")
	button:SetScript("OnClick", function()
		Options:Open()
	end)

	if Settings and Settings.RegisterCanvasLayoutCategory then
		local category = Settings.RegisterCanvasLayoutCategory(panel, "Warsong Watch")
		Settings.RegisterAddOnCategory(category)
		self.category = category
	elseif InterfaceOptions_AddCategory then
		InterfaceOptions_AddCategory(panel)
	end
end

function Options:Open()
	if SettingsPanel and SettingsPanel:IsShown() and HideUIPanel then
		HideUIPanel(SettingsPanel)
	end
	if NS.UI and NS.UI.ShowSettings then
		C_Timer.After(0, function()
			if NS.UI then
				NS.UI:ShowSettings()
			end
		end)
		return
	end
	if Settings and Settings.OpenToCategory and self.category then
		Settings.OpenToCategory(self.category:GetID())
		return
	end
	if InterfaceOptionsFrame_OpenToCategory and self.panel then
		InterfaceOptionsFrame_OpenToCategory(self.panel)
		InterfaceOptionsFrame_OpenToCategory(self.panel)
		return
	end
	NS:Toggle()
end
