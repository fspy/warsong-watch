-- Warsong Watch: player/target right-click menu.
--
-- Forever has the retail menu system: Menu.ModifyMenu adds entries to the
-- game's unit menus (target, focus, player frames, chat names). The addon only
-- needs a KOS action, so this appends a small "Warsong Watch" section when a
-- real player unit is under the cursor.

local ADDON, NS = ...
local MenuIntegration = {}
NS.Menu = MenuIntegration

local MENUS = {
	"PLAYER", "TARGET", "FOCUS", "PARTY", "RAID_PLAYER", "RAID",
	"FRIEND", "ENEMY_PLAYER", "CHAT_ROSTER", "COMMUNITIES_GUILD_MEMBER",
	"COMMUNITIES_WOW_MEMBER", "GUILD",
}

local function readable(value)
	if value == nil then
		return nil
	end
	if issecretvalue and issecretvalue(value) then
		return nil
	end
	return value
end

-- Returns the player name and the details we can hand to the add dialog.
local function menuPlayer(contextData)
	if type(contextData) ~= "table" then
		return nil
	end
	local unit = readable(contextData.unit)
	if type(unit) ~= "string" then
		-- Chat/guild menus are name-only; the action is for unit targets.
		return nil
	end
	local same = readable(UnitIsUnit(unit, "player"))
	if same == true then
		return nil
	end
	local isPlayer = readable(UnitIsPlayer(unit))
	if isPlayer == false then
		return nil
	end
	local name = NS:UnitFullName(unit) or NS:NormalizeName(contextData.name)
	if not name then
		return nil
	end
	local enemy = readable(UnitIsEnemy("player", unit))
	if enemy == false then
		return nil
	end
	return name, NS:ClassFile(unit), NS:UnitLevelSafe(unit), NS:UnitGuild(unit)
end

local function addEntry(owner, description, contextData)
	local ok, err = pcall(function()
		local name, classFile, level, guild = menuPlayer(contextData)
		if not name or not (NS.db and NS.UI and NS.UI.OpenEntryDialog) then
			return
		end
		local entry = NS:KOSEntry(name)
		local onList = entry ~= nil and not entry.deleted

		description:CreateDivider()
		description:CreateTitle("Warsong Watch")
		if onList then
			description:CreateButton("Edit Kill on Sight", function()
				NS.UI:OpenEntryDialog("kos", name, false)
			end)
		else
			description:CreateButton("Add to Kill on Sight", function()
				NS.UI:OpenEntryDialog("kos", name, true, classFile, level, guild)
			end)
		end
	end)
	if not ok then
		NS.MenuError = tostring(err)
	end
end

if Menu and Menu.ModifyMenu then
	for _, which in ipairs(MENUS) do
		pcall(Menu.ModifyMenu, "MENU_UNIT_" .. which, addEntry)
	end
	NS.MenuRegistered = true
end
