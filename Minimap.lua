-- Warsong Watch: minimap button. Left-click opens the window, right-click
-- opens the options panel. Draggable around the minimap.

local ADDON, NS = ...
local MinimapButton = {}
NS.Minimap = MinimapButton

local RADIUS = 80

local function atan2(y, x)
	if math.atan2 then
		return math.atan2(y, x)
	end
	return math.atan(y, x)
end

function MinimapButton:Place(angle)
	if not self.button then
		return
	end
	local x = math.cos(angle) * RADIUS
	local y = math.sin(angle) * RADIUS
	self.button:ClearAllPoints()
	self.button:SetPoint("CENTER", Minimap, "CENTER", x, y)
end

function MinimapButton:UpdateVisibility()
	if not self.button then
		return
	end
	self.button:SetShown(NS.db.options.minimap ~= false)
end

function MinimapButton:Initialize()
	if self.button then
		return
	end

	local button = CreateFrame("Button", "WarsongWatchMinimapButton", Minimap)
	button:SetSize(32, 32)
	button:SetFrameStrata("MEDIUM")
	button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	button:RegisterForDrag("LeftButton")
	button:SetMovable(true)
	self.button = button

	local icon = button:CreateTexture(nil, "BACKGROUND")
	icon:SetTexture("Interface\\Icons\\INV_Misc_Horn_02")
	icon:SetSize(20, 20)
	icon:SetPoint("CENTER")
	icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	button.icon = icon

	local border = button:CreateTexture(nil, "OVERLAY")
	border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
	border:SetSize(54, 54)
	border:SetPoint("TOPLEFT")

	local highlight = button:CreateTexture(nil, "HIGHLIGHT")
	highlight:SetTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
	highlight:SetBlendMode("ADD")
	highlight:SetAllPoints(icon)

	button:SetScript("OnClick", function(_, mouseButton)
		if mouseButton == "RightButton" then
			NS:OpenOptions()
		else
			NS:Toggle()
		end
	end)

	button:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_LEFT")
		GameTooltip:AddLine("Warsong Watch", 1, 0.82, 0)
		local kos, guilds = NS:Counts()
		GameTooltip:AddLine(("%d kill-on-sight  ·  %d guild(s)"):format(kos, guilds), 0.9, 0.9, 0.9)
		GameTooltip:AddLine("Left-click: open", 0.6, 0.6, 0.6)
		GameTooltip:AddLine("Right-click: options", 0.6, 0.6, 0.6)
		GameTooltip:AddLine("/ww enemies: enemies list", 0.6, 0.6, 0.6)
		GameTooltip:Show()
	end)
	button:SetScript("OnLeave", function()
		GameTooltip:Hide()
	end)

	button:SetScript("OnDragStart", function(self)
		self.dragging = true
		self:SetScript("OnUpdate", function()
			local mx, my = Minimap:GetCenter()
			if not mx then
				return
			end
			local scale = Minimap:GetEffectiveScale()
			local cx, cy = GetCursorPosition()
			cx, cy = cx / scale, cy / scale
			local angle = atan2(cy - my, cx - mx)
			MinimapButton:Place(angle)
			MinimapButton.angle = angle
		end)
	end)

	button:SetScript("OnDragStop", function(self)
		self:SetScript("OnUpdate", nil)
		self.dragging = nil
		local angle = MinimapButton.angle or math.rad(NS.db.options.minimapAngle or 200)
		NS.db.options.minimapAngle = math.deg(angle)
		MinimapButton:Place(angle)
	end)

	local angle = math.rad(NS.db.options.minimapAngle or 200)
	self:Place(angle)
	self:UpdateVisibility()
end
