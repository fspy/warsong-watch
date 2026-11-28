-- Warsong Watch: options panel. Registered under Game Menu > Options > AddOns.

local ADDON, NS = ...
local Options = {}
NS.Options = Options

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
	subtitle:SetText("Kill-on-sight list and encounter tracking for Warsong Legacy.")
	subtitle:SetTextColor(0.7, 0.7, 0.7)

	local minimap = CreateFrame("CheckButton", nil, panel, "InterfaceOptionsCheckButtonTemplate")
	minimap:SetPoint("TOPLEFT", 16, -60)
	if not minimap.Text then
		minimap.Text = minimap:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
		minimap.Text:SetPoint("LEFT", minimap, "RIGHT", 4, 0)
	end
	minimap.Text:SetText("Show minimap button")
	minimap:SetChecked(NS.db.options.minimap ~= false)
	minimap:SetScript("OnClick", function(self)
		NS.db.options.minimap = self:GetChecked() and true or false
		if NS.Minimap then
			NS.Minimap:UpdateVisibility()
		end
	end)

	local open = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
	open:SetSize(180, 24)
	open:SetPoint("TOPLEFT", 16, -168)
	open:SetText("Open Warsong Watch")
	open:SetScript("OnClick", function()
		NS:Toggle()
	end)

	local function optionCheck(text, y, key)
		local check = CreateFrame("CheckButton", nil, panel, "InterfaceOptionsCheckButtonTemplate")
		check:SetPoint("TOPLEFT", 16, y)
		if not check.Text then
			check.Text = check:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
			check.Text:SetPoint("LEFT", check, "RIGHT", 4, 0)
		end
		check.Text:SetText(text)
		check:SetChecked(NS.db.options[key] ~= false)
		check:SetScript("OnClick", function(self)
			NS.db.options[key] = self:GetChecked() and true or false
		end)
		return check
	end

	optionCheck("Alert sound", -96, "sound")
	optionCheck("Alert popup", -128, "popup")

	local note = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	note:SetPoint("TOPLEFT", 16, -204)
	note:SetText("/ww toggles the window, like the Open Warsong Watch button. /ww settings opens this panel.")
	note:SetTextColor(0.6, 0.6, 0.6)

	local version = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
	version:SetPoint("TOPRIGHT", -16, -18)
	version:SetText("v" .. tostring(NS.VERSION or "?"))
	version:SetTextColor(0.6, 0.6, 0.6)

	if Settings and Settings.RegisterCanvasLayoutCategory then
		local category = Settings.RegisterCanvasLayoutCategory(panel, "Warsong Watch")
		Settings.RegisterAddOnCategory(category)
		self.category = category
	elseif InterfaceOptions_AddCategory then
		InterfaceOptions_AddCategory(panel)
	end
end

function Options:Open()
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
