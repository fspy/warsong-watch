-- Offline smoke test for Warsong Watch: stubs the WoW widget API, loads the
-- addon, fires ADDON_LOADED and exercises the list/guild UI paths.

local now = 1000
local timers = {}

local function widget(kind)
	local w = {
		kind = kind,
		shown = true,
		width = 200,
		height = 100,
		textValue = "",
		checked = false,
		scripts = {},
	}
	function w:SetSize(a, b) self.width, self.height = a, b end
	function w:SetWidth(a) self.width = a end
	function w:SetHeight(a) self.height = a end
	function w:GetWidth() return self.width end
	function w:GetHeight() return self.height end
	function w:SetPoint() end
	function w:ClearAllPoints() end
	function w:SetAllPoints() end
	function w:SetScript(name, fn) self.scripts[name] = fn end
	function w:GetScript(name) return self.scripts[name] end
	function w:HookScript(name, fn) self.scripts[name] = fn end
	function w:RegisterEvent(event)
		self.events = self.events or {}
		self.events[event] = true
	end
	function w:RegisterForClicks() end
	function w:RegisterForDrag() end
	function w:SetMovable() end
	function w:EnableMouse() end
	function w:SetFrameStrata() end
	function w:Raise() end
	function w:SetToplevel() end
	function w:SetClampedToScreen() end
	function w:StartMoving() end
	function w:StopMovingOrSizing() end
	function w:GetEffectiveScale() return 1 end
	function w:GetCenter() return 500, 500 end
	function w:SetText(text) self.textValue = text or "" end
	function w:GetText() return self.textValue end
	function w:SetChecked(value) self.checked = value and true or false end
	function w:GetChecked() return self.checked end
	function w:SetAutoFocus() end
	function w:SetMaxLetters() end
	function w:SetTextInsets() end
	function w:SetFocus() end
	function w:ClearFocus() end
	function w:HighlightText() end
	function w:Show() self.shown = true end
	function w:Hide() self.shown = false end
	function w:SetShown(value) self.shown = value and true or false end
	function w:IsShown() return self.shown end
	function w:GetPoint() return "CENTER", nil, nil, 0, 0 end
	function w:CreateTexture() return widget("Texture") end
	function w:CreateFontString() return widget("FontString") end
	function w:SetTexture() end
	function w:SetTexCoord() end
	function w:SetBlendMode() end
	function w:SetColorTexture() end
	function w:SetHighlightTexture() end
	function w:SetJustifyH() end
	function w:SetTextColor() end
	function w:SetSpacing() end
	function w:SetScrollChild(child) self.scrollChild = child end
	return w
end

UIParent = widget("Frame")
UISpecialFrames = {}
tinsert = table.insert
Minimap = widget("Frame")

local frames = {}
function CreateFrame(kind, name, parent, template)
	local frame = widget(kind)
	frame.parent = parent
	frame.template = template
	frames[#frames + 1] = frame
	if name then
		_G[name] = frame
	end
	return frame
end

DEFAULT_CHAT_FRAME = { AddMessage = function(_, text) print(text) end }
GameTooltip = {
	SetOwner = function() end,
	AddLine = function() end,
	Show = function() end,
	Hide = function() end,
}

function GetTime() return now end
function time() return 1700000000 end
function date(fmt) return "2026-11-27" end
function GetServerTime() return 1700000000 end

function UnitName(unit) return "Mage", "Spy" end
UnitNameUnmodified = function(unit) return "Mage", "Spy" end
function UnitClass(unit) return "Mage", "MAGE" end
function GetGuildInfo(unit) return "Warsong Legacy" end
function UnitGUID(unit) return "Player-1" end

RAID_CLASS_COLORS = {
	MAGE = { r = 0.25, g = 0.78, b = 0.92 },
}

UNKNOWNOBJECT = "Unknown"
issecretvalue = function() return false end

C_Timer = {}
function C_Timer.After(delay, fn)
	timers[#timers + 1] = { at = now + delay, fn = fn }
end

Settings = {
	RegisterCanvasLayoutCategory = function(panel, name)
		return { GetID = function() return 42 end }
	end,
	RegisterAddOnCategory = function() end,
	OpenToCategory = function() end,
}
InterfaceOptionsFrame_OpenToCategory = function() end

MenuUtil = {
	CreateContextMenu = function(owner, generator)
		generator(owner, {
			CreateButton = function() end,
		})
	end,
}

local addonTable = {}
local function loadAddon(path)
	local chunk = assert(loadfile(path))
	chunk("WarsongWatch", addonTable)
end

loadAddon("Core.lua")
loadAddon("UI.lua")
loadAddon("Minimap.lua")
loadAddon("Options.lua")

local NS = WarsongWatch
assert(NS, "namespace missing")

-- Fire ADDON_LOADED through the frame created in Core.
local frame
for _, value in ipairs(frames) do
	if value.events and value.events.ADDON_LOADED and value.scripts and value.scripts.OnEvent then
		frame = value
	end
end
assert(frame, "event frame missing")
frame.scripts.OnEvent(frame, "ADDON_LOADED", "WarsongWatch")

assert(NS.db, "db not initialised")
print("db version", NS.db.version)

NS:Toggle()
assert(NS.UI.frame, "main frame not built")
print("frame shown", NS.UI.frame:IsShown())

local entry, err = NS:AddKOS("Mage Spy", "ganker", nil, "MAGE", "Warsong Legacy")
assert(entry, err)
print("kos entry", entry.addedBy, entry.reasons.ganker, entry.guild)
print("isKOS", NS:IsKOS("Mage Spy"))
print("counts", NS:Counts())

NS:AddGuild("Warsong Legacy", "guildkos")
print("guild kos", NS:IsGuildKOS("Warsong Legacy"))

NS.UI:Refresh()
local kosPage = NS.UI.pages.kos
print("kos rows", #kosPage.rows, "empty shown", kosPage.empty:IsShown(), "count", kosPage.count:GetText())
local guildPage = NS.UI.pages.guilds
print("guild rows", #guildPage.rows, "count", guildPage.count:GetText())

NS.UI:SetTab("guilds")
NS.UI:SetTab("sync")
NS.UI:SetTab("encounters")
NS.UI:SetTab("kos")

NS:RemoveKOS("Mage Spy")
print("isKOS after remove", NS:IsKOS("Mage Spy"))
NS.UI:Refresh()
print("kos rows after remove", #kosPage.rows, "empty shown", kosPage.empty:IsShown())

NS:RemoveGuild("Warsong Legacy")
print("guild after remove", NS:IsGuildKOS("Warsong Legacy"))

print("OK")

print("=== DIALOG ===")
NS:AddKOS("Tester Two", "camper", nil, nil, nil)
NS.UI:OpenEntryDialog("kos", "Tester Two", false, nil)
local dialog = NS.UI.dialog
assert(dialog:IsShown(), "dialog not shown")
assert(dialog.grid.selected.camper, "existing reason not checked")
dialog.grid.selected.camper = nil
dialog.grid.selected.ganker = true
dialog.grid:Refresh()
NS.UI:SaveEntryDialog()
local entry2 = NS:KOSEntry("Tester Two")
print("reasons after edit", entry2.reasons.camper, entry2.reasons.ganker)
assert(entry2.reasons.ganker == true)
assert(entry2.reasons.camper == nil)

NS.UI:OpenEntryDialog("kos", "Tester Two", false, nil)
dialog.grid:Clear()
NS.UI:SaveEntryDialog()
print("reasons after clear", next(NS:KOSEntry("Tester Two").reasons))

NS.UI:OpenEntryDialog("guild", "Warsong Legacy", true, nil)
dialog.nameBox:SetText("Warsong Legacy")
dialog.grid.selected.guildkos = true
NS.UI:SaveEntryDialog()
print("guild reasons", NS:GuildEntry("Warsong Legacy").reasons.guildkos)

NS.UI:OpenEntryDialog("kos", "Tester Two", false, nil)
NS.UI:RemoveFromDialog()
print("removed via dialog", NS:IsKOS("Tester Two"))
print("OK2")
