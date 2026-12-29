-- Ties the streak to the game: events, position, Edit Mode, chat and commands.
local ADDON_NAME, ns = ...

local PREFIX = "|cffffe838Litany Streak|r: "
local IDLE = 5 -- seconds without a heal before the counter fades
local HOME_X, HOME_Y = 546, -446 -- default place, in design units from the screen's centre

local anchor, counter, editBox, icon
local isPriest = false
local enabled = false -- true while Litany of Light is taken; nothing shows otherwise
local editModeOpen = false
local editing, testing = false, false
--@do-not-package@
-- The packager leaves blocks like this one out of the release, because CurseForge allows no debug commands
local debugging = false -- /litany debug: lists casts and counts out of combat too
--@end-do-not-package@

local function Print(msg)
	DEFAULT_CHAT_FRAME:AddMessage(PREFIX .. msg)
end

-- The design was drawn on a screen 1440 units tall. Scaling by height keeps the
-- counter the same share of the screen at any resolution or UI scale.
function ns.ScreenScale()
	return UIParent:GetHeight() / 1440
end

-- ---------------------------------------------------------------------------
-- Position and size
-- ---------------------------------------------------------------------------

-- The place is the counter's centre in design units, whatever its size
local function place()
	local size = ns.db.size / 100
	anchor:SetScale(ns.ScreenScale() * size)
	anchor:ClearAllPoints()
	anchor:SetPoint("CENTER", UIParent, "CENTER", ns.db.x / size, ns.db.y / size)
end

local function savePosition()
	local scale, size = ns.ScreenScale(), ns.db.size / 100
	local x, y = anchor:GetCenter()
	local px, py = UIParent:GetCenter()
	ns.db.x, ns.db.y = x * size - px / scale, y * size - py / scale
	place()
end

local function getSize()
	return ns.db.size
end

local function setSize(percent)
	ns.db.size = percent
	place()
end

local function reset()
	ns.db.x, ns.db.y, ns.db.size = HOME_X, HOME_Y, 100
	place()
	if editBox then
		editBox.Refresh()
	end
end

-- ---------------------------------------------------------------------------
-- Streak events
-- ---------------------------------------------------------------------------

local function busy()
	return editing or testing
end

local function display(count, lost)
	counter:Show(count, lost)
	counter:FadeAt(GetTime() + IDLE)
end

function ns.OnStreak(count)
	if not busy() then
		display(count)
	end
end

function ns.OnBreak(lost)
	if not busy() then
		display(lost, true)
	end
end

function ns.OnCombatEnd()
	if not busy() then
		counter:FadeAt(GetTime())
	end
end

function ns.OnNewRecord(count, previous)
	local heals = count == 1 and " heal" or " heals"
	Print(("New highest streak: |cffffffff%d%s|r!%s"):format(count, heals, previous > 0 and (" Your old one was %d."):format(previous) or ""))
	ns.RefreshRecord()
end

-- ---------------------------------------------------------------------------
-- Sample run, used by Edit Mode and /litany test
-- ---------------------------------------------------------------------------

local run = 0 -- raising this stops the run in progress

local function sampleRun(onDone)
	run = run + 1
	local mine, count = run, 0
	local function step()
		if mine ~= run then
			return
		end
		if count <= 17 then
			counter:Show(count)
			count = count + 1
			C_Timer.After(0.8, step)
		else
			counter:Show(17, true)
			C_Timer.After(3, function()
				if mine == run then
					onDone()
				end
			end)
		end
	end
	step()
end

local function stopRun()
	run = run + 1
	testing = false
	counter:Hide()
end

local function test()
	if editing then
		return
	end
	if testing then
		stopRun()
		return
	end
	if InCombatLockdown() then
		Print("The test run only works out of combat.")
		return
	end
	testing = true
	sampleRun(function()
		testing = false
		counter:FadeAt(GetTime())
	end)
end

-- ---------------------------------------------------------------------------
-- Unlocking: the counter can be moved and resized only in the game's Edit Mode,
-- or after a right-click on the minimap icon
-- ---------------------------------------------------------------------------

local function inEditMode()
	return editModeOpen
end

local function startEditing()
	stopRun()
	editing = true
	local function again()
		sampleRun(again)
	end
	again()
	-- Last, and only when needed: the box depends on the game's own Edit Mode
	-- parts, and trouble there must not stop the counter from working
	if not editBox then
		editBox = ns.NewEditBox({ anchor = anchor, GetSize = getSize, SetSize = setSize, OnMoved = savePosition, InEditMode = inEditMode })
		ns.editBox = editBox
	end
	editBox.Open()
end

local function stopEditing()
	if not editing then
		return
	end
	editing = false
	stopRun()
	if editBox then
		editBox.Close()
	end
end

local function enterEditMode()
	stopEditing() -- unlocked from the minimap: Edit Mode takes over
	editModeOpen = true
	if enabled then
		startEditing()
	end
end

local function exitEditMode()
	editModeOpen = false
	stopEditing()
end

-- Edit Mode is its own lock, so the icon leaves the counter alone there
local function toggleLock()
	if editModeOpen then
		return
	end
	if editing then
		stopEditing()
	elseif InCombatLockdown() then
		Print("The counter stays locked during a fight.")
	else
		startEditing()
	end
end

-- ---------------------------------------------------------------------------
-- On with the talent, off without it
-- ---------------------------------------------------------------------------

-- Load the pictures ahead, so the first hit of a tier is not late
local function preload()
	if ns.preload then
		return
	end
	ns.preload = {}
	for i, sheet in ipairs(ns.sheets) do
		local tex = anchor:CreateTexture()
		tex:SetTexture("Interface\\AddOns\\LitanyStreak\\Art\\" .. sheet .. ".tga")
		tex:SetPoint("CENTER")
		tex:SetSize(1, 1)
		tex:SetAlpha(0)
		ns.preload[i] = tex
	end
end

local function checkTalent()
	local has = ns.HasTalent()
	if has == nil or has == enabled then
		return -- no answer yet, or no change
	end
	enabled = has
	if enabled then
		preload()
		if InCombatLockdown() then
			ns.Streak:EnterCombat() -- for example after reloading in a fight
--@do-not-package@
		elseif debugging then
			ns.Streak:EnterCombat(true)
--@end-do-not-package@
		end
		if editModeOpen then
			startEditing()
		end
		icon = icon or ns.NewMinimapIcon({ OnLeftClick = ns.ToggleRecord, OnRightClick = toggleLock })
		icon:Show()
	else
		if icon then
			icon:Hide()
		end
		ns.Streak:LeaveCombat()
		stopEditing()
		stopRun()
		ns.HideRecord()
	end
end

-- ---------------------------------------------------------------------------
-- Start-up and events
-- ---------------------------------------------------------------------------

local events = CreateFrame("Frame")
local handlers = {}

function handlers.ADDON_LOADED(name)
	if name ~= ADDON_NAME then
		return
	end
	events:UnregisterEvent("ADDON_LOADED")
	LitanyStreakDB = type(LitanyStreakDB) == "table" and LitanyStreakDB or {}
	local db = LitanyStreakDB
	db.best = tonumber(db.best) or 0
	db.x, db.y = tonumber(db.x) or HOME_X, tonumber(db.y) or HOME_Y
	db.iconAngle = tonumber(db.iconAngle) or ns.ICON_ANGLE
	db.size = math.min(math.max(tonumber(db.size) or 100, ns.MIN_SIZE), ns.MAX_SIZE)
	ns.db = db
end

function handlers.PLAYER_LOGIN()
	isPriest = select(2, UnitClass("player")) == "PRIEST"
	if not isPriest then
		return -- other classes get no frames and no events
	end

	anchor = CreateFrame("Frame", nil, UIParent)
	anchor:SetSize(ns.COUNTER_WIDTH, ns.COUNTER_HEIGHT)
	anchor:SetFrameStrata("MEDIUM")
	anchor:SetMovable(true)
	anchor:SetClampedToScreen(true)
	counter = ns.NewCounter(anchor)
	counter.frame:SetAllPoints()
	ns.counter = counter
	place()
	events:RegisterEvent("UI_SCALE_CHANGED")
	events:RegisterEvent("DISPLAY_SIZE_CHANGED")
	EventRegistry:RegisterCallback("EditMode.Enter", enterEditMode, ns)
	EventRegistry:RegisterCallback("EditMode.Exit", exitEditMode, ns)

	events:RegisterEvent("PLAYER_REGEN_DISABLED")
	events:RegisterEvent("PLAYER_REGEN_ENABLED")
	events:RegisterEvent("PLAYER_LOGOUT")
	events:RegisterUnitEvent("UNIT_SPELLCAST_SENT", "player")
	events:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player")
	for _, event in ipairs({ "TRAIT_CONFIG_UPDATED", "ACTIVE_TALENT_GROUP_CHANGED", "SPELLS_CHANGED" }) do
		events:RegisterEvent(event)
		handlers[event] = checkTalent
	end
	checkTalent()
	C_Timer.After(3, checkTalent) -- the talent tree can be late after logging in
end

function handlers.UI_SCALE_CHANGED()
	place()
end
handlers.DISPLAY_SIZE_CHANGED = handlers.UI_SCALE_CHANGED

function handlers.PLAYER_REGEN_DISABLED()
	checkTalent()
	if not enabled then
		return
	end
	if editing and not editModeOpen then
		stopEditing()
	end
	if testing then
		stopRun()
	end
	ns.Streak:EnterCombat()
end

function handlers.PLAYER_REGEN_ENABLED()
	ns.Streak:LeaveCombat()
--@do-not-package@
	if enabled and debugging then
		ns.Streak:EnterCombat(true)
	end
--@end-do-not-package@
end

function handlers.PLAYER_LOGOUT()
	ns.Streak:LeaveCombat()
end

local sentTo -- name of whoever the latest cast was aimed at

function handlers.UNIT_SPELLCAST_SENT(_, target)
	sentTo = target
end

function handlers.UNIT_SPELLCAST_SUCCEEDED(_, _, spellID)
	local heal = ns.HealName(spellID, sentTo)
--@do-not-package@
	if debugging then
		if ns.IsHidden(spellID) then
			Print("The game hid this spell.")
		else
			Print(("%s (%s): %s"):format(tostring(C_Spell.GetSpellName(spellID)), tostring(spellID), heal and "counts as a heal" or "ignored"))
		end
	end
--@end-do-not-package@
	if heal then
		ns.Streak:Heal(heal)
	end
end

events:SetScript("OnEvent", function(_, event, ...)
	handlers[event](...)
end)
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_LOGIN")

-- ---------------------------------------------------------------------------
-- Commands
-- ---------------------------------------------------------------------------

local function ready()
	if not isPriest then
		Print("Off, because this character is not a Priest.")
	elseif not enabled then
		Print("Off, because the Litany of Light talent is not taken.")
	end
	return enabled
end

function LitanyStreak_OnCompartmentClick()
	if ready() then
		ns.ToggleRecord()
	end
end

SLASH_LITANYSTREAK1 = "/litany"
SlashCmdList.LITANYSTREAK = function(msg)
	msg = strtrim(msg or ""):lower()
	if not isPriest then
		ready() -- says why nothing happens
	elseif msg == "" then
		LitanyStreak_OnCompartmentClick()
	elseif msg == "test" then
		if ready() then
			test()
		end
	elseif msg == "reset" then
		reset()
		Print("The counter is back to its first place and size.")
--@do-not-package@
	elseif msg == "debug" then
		debugging = not debugging
		if enabled and not InCombatLockdown() then
			if debugging then
				ns.Streak:EnterCombat(true)
			else
				ns.Streak:LeaveCombat()
			end
		end
		Print(debugging and "Debug on. Every spell you cast is listed, and heals count out of combat without being saved. /litany debug turns it off." or "Debug off.")
--@end-do-not-package@
	else
		local help = "/litany shows your highest streak. /litany test plays a sample run. /litany reset puts the counter back to its first place and size."
--@do-not-package@
		help = help .. " /litany debug lists the spells you cast and counts heals out of combat."
--@end-do-not-package@
		Print(help .. " Right-click the minimap icon or open Edit Mode to move or resize the counter.")
	end
end
