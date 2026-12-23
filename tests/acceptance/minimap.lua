-- Acceptance tests for the minimap icon (issue #3). From the project folder:
--   luajit tests/acceptance/minimap.lua
local C = dofile("tests/client.lua")
local FLASH, GREATER = 2061, 2060
C.known = { [FLASH] = "Flash Heal", [GREATER] = "Greater Heal" }

local ns -- the addon, started anew for each test

-- ---------------------------------------------------------------------------
-- What the player does
-- ---------------------------------------------------------------------------

local function login(saved)
	LitanyStreakMinimapButton = nil
	C.combat = false
	ns = C.start(saved)
end

local function icon()
	return assert(LitanyStreakMinimapButton, "there is no minimap icon")
end

local function click(button)
	local heard = button == "LeftButton" -- the only click a button hears unless it asks for more
	for _, name in ipairs(icon().clicks or {}) do
		heard = heard or name == button .. "Up" or name == "AnyUp"
	end
	assert(heard, "the icon does not listen for " .. button)
	icon().scripts.OnClick(icon(), button)
end

local function dragIconTo(x, y) -- from the minimap's centre
	assert((icon().drags or {})[1] == "LeftButton", "the icon cannot be dragged")
	local mx, my = Minimap:GetCenter()
	icon().scripts.OnDragStart(icon(), "LeftButton")
	C.cursor = { mx + x, my + y }
	C.tick(0.1)
	icon().scripts.OnDragStop(icon())
end

local function dragCounterTo(x, y) -- from the screen's centre
	local box = ns.editBox.box
	box.scripts.OnDragStart(box)
	ns.counter.frame.parent.points = { { "CENTER", UIParent, "CENTER", x, y } }
	box.scripts.OnDragStop(box)
end

local function resizeCounterTo(percent)
	ns.editBox.box.scripts.OnMouseDown(ns.editBox.box)
	ns.editBox.slider:SetValue(percent)
end

local function setTalent(taken)
	C.points = { taken and 1 or 0, 0 }
	C.fire("TRAIT_CONFIG_UPDATED", 101)
end

-- ---------------------------------------------------------------------------
-- What the player sees
-- ---------------------------------------------------------------------------

local function iconShown()
	return LitanyStreakMinimapButton ~= nil and C.visible(LitanyStreakMinimapButton)
end

local function recordShown()
	return ns.recordFrame ~= nil and C.visible(ns.recordFrame)
end

local function unlocked() -- the box to drag and click is on screen, and so is the counter
	return ns.editBox ~= nil and C.visible(ns.editBox.box) and C.visible(ns.counter.frame)
end

local function iconIsAt(x, y) -- on the minimap's edge, in the direction of x, y
	local mx, my = Minimap:GetCenter()
	local left, bottom, w, h = C.rect(icon())
	local dx, dy = left + w / 2 - mx, bottom + h / 2 - my
	local distance, wanted = math.sqrt(dx * dx + dy * dy), math.sqrt(x * x + y * y)
	local edge = Minimap.w / 2
	return distance > edge * 0.8 and distance < edge * 1.5 and (dx * x + dy * y) / (distance * wanted) > 0.999
end

-- ---------------------------------------------------------------------------
-- The tests
-- ---------------------------------------------------------------------------

local passes, failures = 0, 0
local function test(name, run)
	C.class, C.points = "PRIEST", { 1, 0 }
	local ok, problem = pcall(run)
	passes, failures = passes + (ok and 1 or 0), failures + (ok and 0 or 1)
	print((ok and "PASS: " or "FAIL: ") .. name .. (ok and "" or "\n      " .. tostring(problem)))
end

test("left-click opens the highest streak, and closes it again", function()
	login()
	click("LeftButton")
	assert(recordShown(), "the first click should open it")
	click("LeftButton")
	assert(not recordShown(), "the second click should close it")
end)

test("right-click unlocks the counter to move and resize it, and locks it again", function()
	login()
	assert(not unlocked(), "it should start locked")
	click("RightButton")
	assert(unlocked(), "the first click should unlock it")
	dragCounterTo(-300, 200)
	resizeCounterTo(75)
	click("RightButton")
	assert(not unlocked(), "the second click should lock it")
	assert(not C.visible(ns.counter.frame), "the sample should be gone")
	assert(not C.visible(ns.editBox.window), "the size window should be gone")
	assert(math.abs(ns.db.x + 300) < 0.01 and math.abs(ns.db.y - 200) < 0.01, "the new place should be kept")
	assert(ns.db.size == 75, "the new size should be kept")
end)

test("dragging moves the icon around the minimap, and it stays there after a reload", function()
	login()
	dragIconTo(-200, 0)
	assert(iconIsAt(-1, 0), "it should be on the left edge")
	dragIconTo(30, 30)
	assert(iconIsAt(1, 1), "it should be on the upper right edge")
	login(LitanyStreakDB)
	assert(iconIsAt(1, 1), "it should still be there after a reload")
end)

test("the counter locks itself when a fight starts, and counts that fight", function()
	login()
	click("RightButton")
	assert(unlocked(), "it should be unlocked before the fight")
	C.fight(true)
	assert(not unlocked(), "the fight should lock it")
	C.cast(FLASH)
	C.cast(GREATER)
	assert(C.visible(ns.counter.frame) and ns.counter.count == 1, "the counter should show the real streak")
	C.fight(false)
	assert(not unlocked(), "it should stay locked after the fight")
end)

test("there is an icon only for a Priest with Litany of Light", function()
	login()
	assert(iconShown(), "a Priest with the talent should have it")
	setTalent(false)
	assert(not iconShown(), "dropping the talent should hide it")
	setTalent(true)
	assert(iconShown(), "taking the talent should bring it back")
	C.points = { 0, 0 }
	login()
	assert(not iconShown(), "a Priest without the talent should not have it")
	C.class, C.points = "MAGE", { 1, 0 }
	login()
	assert(not iconShown(), "a Mage should not have it")
end)

test("Edit Mode still unlocks the counter, and a fight does not lock it there", function()
	login()
	C.callbacks["EditMode.Enter"]()
	assert(unlocked(), "opening Edit Mode should unlock it")
	C.fight(true)
	assert(unlocked(), "a fight should not lock it")
	C.fight(false)
	C.callbacks["EditMode.Exit"]()
	assert(not unlocked(), "closing Edit Mode should lock it")
end)

test("hovering over the icon tells the player what it can do", function()
	login()
	icon().scripts.OnEnter(icon())
	assert(GameTooltip.shown, "the tooltip should be open")
	local text = table.concat(GameTooltip.lines, "\n")
	for _, action in ipairs({ "Left-click", "Right-click", "Drag" }) do
		assert(text:find(action, 1, true), "it should mention: " .. action)
	end
	icon().scripts.OnLeave(icon())
	assert(not GameTooltip.shown, "moving away should close it")
end)

print(passes .. " passed, " .. failures .. " failed")
os.exit(failures == 0 and 0 or 1)
