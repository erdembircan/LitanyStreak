-- Rules, combat, record, Edit Mode and screen tests. From the project folder:
--   luajit tests/run.lua
local C = dofile("tests/client.lua")
local passes, failures = 0, 0
local function check(ok, label) if ok then passes = passes + 1 else failures = failures + 1; print("FAIL: " .. label) end end

local FLASH, FLASH9, GREATER, RENEW, SMITE, BINDING = 2061, 10917, 2060, 139, 585, 1328569
C.known = { [FLASH] = "Flash Heal", [FLASH9] = "Flash Heal", [GREATER] = "Greater Heal", [RENEW] = "Renew", [SMITE] = "Smite", [BINDING] = "Holy Binding" }
local function climb(n) for i = 0, n do C.cast(({ FLASH, GREATER, RENEW })[i % 3 + 1]) end return ({ FLASH, GREATER, RENEW })[n % 3 + 1] end
local function sprite(prefix) for _, p in ipairs(C.pictures()) do if (p.o.sprite or ""):find("^" .. prefix) then return true end end return false end
local function fresh(saved) C.combat = false; return C.start(saved) end

-- Out of combat nothing happens
local ns = fresh()
climb(5)
check(ns.Streak.count == 0 and not ns.counter.frame:IsShown(), "heals out of combat are ignored")

-- In combat
C.fight(true)
check(not ns.counter.frame:IsShown(), "entering combat alone shows nothing")
C.cast(FLASH); check(ns.Streak.count == 0 and sprite("word0"), "first heal shows Go! at 0")
C.cast(GREATER); check(ns.Streak.count == 1 and sprite("l0one"), "different heal adds one, label is singular")
C.cast(SMITE); check(ns.Streak.count == 1, "a spell that is not a heal is ignored")
C.cast(BINDING, 0.1); check(ns.Streak.count == 1, "the passive Holy Binding heal is ignored")
C.cast({}); check(ns.Streak.count == 1, "a hidden spell ID is ignored without error")
C.cast(999999); check(ns.Streak.count == 1, "an unknown spell is ignored")
C.cast(RENEW); check(ns.Streak.count == 2, "a non-heal in between does not break the streak")
C.cast(FLASH); C.cast(FLASH, 0.1); check(ns.Streak.count == 3, "one cast reporting twice does not break the streak")
C.cast(FLASH9)
check(ns.Streak.count == 0 and sprite("word5") and ns.counter.count == 3, "another rank of the same heal breaks it and shows the lost number")
check(ns.db.best == 3 and #C.chat == 1 and C.chat[1]:find("3 heals"), "broken streak becomes the record, one chat message")
check(not C.chat[1]:find("old one"), "first record mentions no earlier one")
C.cast(FLASH); check(#C.chat == 1 and ns.counter.count == 3, "repeating at 0 breaks nothing further")
C.cast(GREATER); check(ns.Streak.count == 1, "the repeated heal is the start of the next streak")
C.cast(GREATER); check(ns.db.best == 3 and #C.chat == 1, "a shorter streak changes nothing")
C.fight(false)

-- Equal is not new; longer is; combat end counts
C.fight(true); climb(3); C.fight(false)
check(#C.chat == 1, "an equal streak is not a new record")
C.fight(true); climb(12)
check(ns.db.best == 3 and #C.chat == 1, "record is not announced while the streak is alive")
C.fight(false)
check(ns.db.best == 12 and C.chat[2]:find("12 heals") and C.chat[2]:find("old one was 3"), "a streak alive at the end of combat is checked too")
C.tick(1.2); check(not ns.counter.frame:IsShown(), "counter fades out after combat")
C.fight(true); C.cast(RENEW); check(ns.Streak.count == 0, "each fight starts from 0"); C.fight(false)

-- Every listed heal, Penance both ways, and its ticks
local PENANCE, TICK, SHIELD = 1240720, 1240732, 17
C.known[PENANCE], C.known[TICK], C.known[SHIELD] = "Penance", "Penance", "Power Word: Shield"
C.fight(true); C.cast(FLASH); C.aim, C.target, C.hostile = "Tank", "Boss", true
C.cast(PENANCE); check(ns.Streak.count == 1, "Penance on an ally counts, even with an enemy targeted")
C.cast(TICK, 0.1); C.cast(TICK); C.cast(TICK); check(ns.Streak.count == 1, "Penance ticks neither add nor break")
C.cast(SHIELD); check(ns.Streak.count == 1, "Power Word: Shield is not a heal")
C.cast(RENEW); C.aim = "Boss"; C.cast(PENANCE); C.cast(RENEW, 20)
check(ns.Streak.count == 0, "Penance at an enemy is not a heal, so Renew twice still breaks"); C.aim, C.target, C.hostile = nil, nil, nil
C.fight(false); C.fight(true)
local heals = 0; for _, ids in pairs(ns.heals) do C.cast(ids[#ids]); heals = heals + 1 end
check(heals == 11 and ns.Streak.count == heals - 1, "all 11 heals count as different heals"); C.fight(false)

-- Tiers
C.fight(true)
local seen = {}
for i = 0, 16 do C.cast(({ FLASH, GREATER, RENEW })[i % 3 + 1]); seen[i] = ns.counter.tier end
for n, t in pairs({ [0] = 0, [2] = 0, [3] = 1, [5] = 1, [6] = 2, [9] = 2, [10] = 3, [14] = 3, [15] = 4, [16] = 4 }) do check(seen[n] == t, "tier at " .. n) end
C.fight(false); check(ns.db.best == 16, "record 16")

-- A heal within a tier plays the light hit; only a new tier plays the entrance
C.fight(true)
local entrances = {}
for i = 0, 11 do C.cast(({ FLASH, GREATER, RENEW })[i % 3 + 1]); if ns.counter.enteredAt == ns.counter.hitAt then entrances[#entrances + 1] = i end end
check(table.concat(entrances, ",") == "0,3,6,10", "entrances only at new tiers: " .. table.concat(entrances, ","))
C.fight(false); C.tick(2)

-- Fading while idle, and coming back
C.fight(true); C.cast(FLASH); C.tick(4.9); check(ns.counter.frame.alpha == 1, "still solid before 5 seconds")
C.tick(0.6); check(ns.counter.frame.alpha < 1 and ns.counter.frame:IsShown(), "fading after 5 seconds")
C.tick(1); check(not ns.counter.frame:IsShown(), "gone after the fade")
C.cast(GREATER); check(ns.Streak.count == 1 and ns.counter.frame:IsShown() and ns.counter.frame.alpha == 1, "next heal brings it back with the streak kept")
C.fight(false); C.tick(2)

-- Reload and logout in the middle of a fight
C.fight(true); climb(20); C.fire("PLAYER_LOGOUT"); check(LitanyStreakDB.best == 20, "logging out saves a living streak")
C.combat = true; local again = C.start(LitanyStreakDB)
check(again.Streak.active and again.db.best == 20, "reloading in combat resumes counting and keeps the record")
C.cast(FLASH); check(again.counter.frame:IsShown(), "and shows the counter")

-- Edit Mode is the lock
ns = fresh({ best = 7, bestDate = "01.12.2026" })
local function mouse() local n = 0; for _, o in ipairs({ ns.counter.frame, ns.counter.frame.parent }) do if o.mouse then n = n + 1 end end return n end
check(mouse() == 0, "locked counter never catches clicks")
C.callbacks["EditMode.Enter"](); check(ns.counter.frame:IsShown(), "Edit Mode shows a sample")
C.tick(14); check(ns.counter.tier == 4, "the sample climbs to Litany")
C.tick(2); check(ns.counter.tier == 5, "then breaks"); C.tick(3); check(ns.counter.tier == 0, "then starts over")
local anchor = ns.counter.frame.parent
C.fight(true); climb(4); check(ns.Streak.count == 4 and ns.counter.count ~= 4, "a fight during Edit Mode still counts, sample stays up"); C.fight(false)
ns.editBox.box.scripts.OnDragStart(); anchor.points = { { "CENTER", UIParent, "CENTER", -300, 200 } } -- still held when Edit Mode closes
C.callbacks["EditMode.Exit"](); check(math.abs(ns.db.x + 300) < 0.01 and math.abs(ns.db.y - 200) < 0.01, "closing Edit Mode saves the place")
check(not ns.counter.frame:IsShown(), "and hides the sample"); C.tick(5); check(not ns.counter.frame:IsShown(), "and the sample does not come back")
check(#C.chat == 0, "samples never set a record: " .. #C.chat)
local moved = C.start(LitanyStreakDB); local x = moved.counter.frame.parent.points[1][4]; check(math.abs(x + 300) < 0.01, "place is kept after a reload")
SlashCmdList.LITANYSTREAK("reset"); check(moved.db.x == 546, "/litany reset")

-- The size slider, on a counter in several places
local function near(a, b) return math.abs(a - b) < 0.01 end
local function middle(o) local l, b, w, h = C.rect(o); return l + w / 2, b + h / 2, w, h end
for _, spot in ipairs({ { 546, -446 }, { 0, 0 }, { -900, 500 }, { 900, -10 } }) do
	ns = fresh({ x = spot[1], y = spot[2] }); local frame = ns.counter.frame.parent; local at = "at " .. spot[1] .. "," .. spot[2] .. ": "
	check(ns.editBox == nil, at .. "nothing to click outside Edit Mode")
	C.callbacks["EditMode.Enter"](); local e = ns.editBox; check(e.box.look == "highlighted" and not e.window:IsShown(), at .. "Edit Mode highlights the box")
	local x, y, w, h = middle(frame); EditModeManagerFrame:SelectSystem("a game frame")
	e.box.scripts.OnMouseDown(); check(e.box.look == "selected" and e.window:IsShown() and EditModeManagerFrame.selected == nil, at .. "a click opens the window and lets go of the game's selection")
	check(e.slider.value == 100 and e.slider.right == "100%", at .. "slider starts at 100%")
	local _, wy, _, wh = middle(e.window)
	for _, percent in ipairs({ 50, 75, 105, 150 }) do
		e.slider:SetValue(percent); local x2, y2, w2, h2 = middle(frame)
		check(ns.db.size == percent and near(w2 / w, percent / 100) and near(h2 / h, percent / 100), at .. percent .. "% is that size")
		check(near(x, x2) and near(y, y2) and ns.db.x == spot[1] and ns.db.y == spot[2], at .. percent .. "% grows around its centre")
		check(math.abs(wy - y2) >= (wh + h2) / 2 and wy == select(2, middle(e.window)), at .. percent .. "% does not reach or move the window")
	end
	e.slider:SetValue(500); check(ns.db.size == 150, at .. "stops at 150%")
	check(wy - wh / 2 >= 0 and wy + wh / 2 <= UIParent:GetHeight(), at .. "the window fits on the screen's height")
	-- drag at a changed size
	e.slider:SetValue(60); e.box.scripts.OnDragStart(); check(frame.moving, at .. "dragging moves it")
	frame.points = { { "CENTER", UIParent, "CENTER", 100 / 0.6, -50 / 0.6 } }; e.box.scripts.OnDragStop()
	check(not frame.moving and near(ns.db.x, 100) and near(ns.db.y, -50) and ns.db.size == 60, at .. "the place is right at 60% too")
	local again = C.start(LitanyStreakDB); check(again.db.size == 60 and near((select(3, middle(again.counter.frame.parent))) / w, 0.6), at .. "size is kept after a reload")
end
ns = fresh(); C.callbacks["EditMode.Enter"](); local e = ns.editBox; e.box.scripts.OnMouseDown(); e.slider:SetValue(70); ns.db.x = 5
e.reset.scripts.OnClick(); check(ns.db.size == 100 and ns.db.x == 5 and e.slider.right == "100%", "the button resets the size, not the place")
e.slider:SetValue(120); SlashCmdList.LITANYSTREAK("reset"); check(ns.db.size == 100 and ns.db.x == 546 and e.slider.right == "100%" and e.window:IsShown(), "/litany reset updates the open window")
EditModeManagerFrame:SelectSystem("a game frame"); check(not e.window:IsShown() and e.box.look == "highlighted" and EditModeManagerFrame.selected == "a game frame", "selecting a game element closes ours")
e.box.scripts.OnMouseDown(); local function press(key) if e.window:IsShown() and e.window.keyboard then e.window.scripts.OnKeyDown(e.window, key); return e.window.propagate end return true end
check(press("W") and e.window:IsShown(), "other keys still reach the game")
check(not press("ESCAPE") and not e.window:IsShown() and e.box.look == "highlighted" and e.box:IsShown() and press("ESCAPE"), "Esc closes the window but keeps the box, the next Esc reaches the game")
e.box.scripts.OnMouseDown(); check(press("W") and press("1"), "keys reach the game again after an Esc"); C.fight(true); check(press("W"), "and when a fight starts"); C.fight(false)
e.window:Hide(); check(e.box.look == "highlighted", "the X lets go too")
EditModeManagerFrame:SelectSystem("a game frame"); C.fight(true); e.box.scripts.OnMouseDown(); check(e.window:IsShown() and EditModeManagerFrame.selected == "a game frame", "in combat the game's window is left alone"); check(press("W"), "opened in combat it catches no keys"); C.fight(false)
C.group = 2; C.fire("ACTIVE_TALENT_GROUP_CHANGED"); check(not e.window:IsShown() and not e.box:IsShown(), "losing the talent closes the window"); C.group = 1; C.fire("ACTIVE_TALENT_GROUP_CHANGED")
check(e.box:IsShown() and not e.window:IsShown(), "getting it back shows the box"); e.box.scripts.OnMouseDown()
C.callbacks["EditMode.Exit"](); check(not e.box:IsShown() and not e.window:IsShown(), "closing Edit Mode closes both"); EditModeManagerFrame:ClearSelectedSystem(); check(not e.box:IsShown(), "and nothing brings the box back")
for _, bad in ipairs({ "big", -20, 9000, false }) do ns = fresh({ size = bad }); check(ns.db.size >= 50 and ns.db.size <= 150, "bad saved size is repaired: " .. tostring(bad)) end

-- The minimap icon where the acceptance tests do not look
ns = fresh(); local icon = LitanyStreakMinimapButton
local function rightClick() icon.scripts.OnClick(icon, "RightButton") end
C.fight(true); C.cast(FLASH); C.cast(RENEW); rightClick(); check(not ns.editBox and ns.counter.count == 1 and #C.chat == 1 and C.chat[1]:find("locked"), "a right-click in a fight only says it stays locked"); C.fight(false)
EditModeManagerFrame.selected = "a game frame"; rightClick(); local box = ns.editBox; box.box.scripts.OnMouseDown()
check(box.window:IsShown() and EditModeManagerFrame.selected == "a game frame", "outside Edit Mode the game's selection is left alone")
box.box.scripts.OnDragStart(); ns.counter.frame.parent.points = { { "CENTER", UIParent, "CENTER", -300, 200 } }; C.fight(true)
check(not box.box:IsShown() and not box.window:IsShown() and math.abs(ns.db.x + 300) < 0.01, "a fight in the middle of a drag locks and saves the place"); C.fight(false)
rightClick(); C.callbacks["EditMode.Enter"](); check(box.box:IsShown() and box.box.look == "highlighted", "Edit Mode takes over an unlocked counter")
rightClick(); check(box.box:IsShown(), "a right-click in Edit Mode changes nothing"); C.callbacks["EditMode.Exit"](); check(not box.box:IsShown(), "and closing Edit Mode locks it")
rightClick(); C.points = { 0, 0 }; C.fire("TRAIT_CONFIG_UPDATED", 101); check(not box.box:IsShown() and not ns.counter.frame:IsShown(), "losing the talent locks an unlocked counter"); C.points = { 1, 0 }
ns = fresh({ iconAngle = "junk" }); check(ns.db.iconAngle == ns.ICON_ANGLE, "a bad saved icon place is repaired")
ns = fresh(); icon = LitanyStreakMinimapButton; local tip = GameTooltip; local hints = icon.scripts
hints.OnEnter(icon); local said = table.concat(tip.lines, "\n"); check(tip.shown and tip.owner == icon and said:find("Left%-click") and said:find("Right%-click") and said:find("Drag"), "hovering the icon says what it can do")
hints.OnLeave(icon); check(not tip.shown, "and leaving it hides that")
hints.OnEnter(icon); hints.OnDragStart(icon); check(not tip.shown, "dragging hides it"); hints.OnEnter(icon); check(not tip.shown, "and it stays away until the icon is dropped")
hints.OnDragStop(icon); hints.OnEnter(icon); check(tip.shown, "then hovering works again")
C.points = { 0, 0 }; C.fire("TRAIT_CONFIG_UPDATED", 101); check(not tip.shown, "losing the talent takes the tooltip with the icon"); C.points = { 1, 0 }; C.fire("TRAIT_CONFIG_UPDATED", 101)
tip:SetOwner(UIParent, "ANCHOR_LEFT"); tip:Show(); icon:Hide(); check(tip.shown, "a tooltip of something else is left alone")

-- Debug counts out of combat, but never as a record
ns = fresh({ best = 2, bestDate = "x" }); local function say(msg) SlashCmdList.LITANYSTREAK(msg) end
say("debug"); climb(5); check(ns.Streak.count == 5 and ns.counter.frame:IsShown(), "debug counts heals out of combat"); C.cast(FLASH); C.cast(RENEW); C.cast(RENEW)
check(ns.counter.tier == 5 and ns.counter.count == 7 and ns.db.best == 2, "a broken debug streak is not saved")
climb(6); C.fight(true); check(ns.Streak.count == 0 and ns.db.best == 2, "a real fight starts fresh"); climb(3); C.fight(false); check(ns.db.best == 3, "and is saved as usual")
climb(9); say("debug"); check(ns.db.best == 3 and not ns.Streak.active, "turning debug off saves nothing"); climb(9); check(ns.Streak.count == 0, "and stops counting")
C.fight(true); say("debug"); climb(4); say("debug"); check(ns.Streak.count == 4, "switching debug in a fight leaves the streak alone"); C.fight(false); check(ns.db.best == 4, "and its record")
C.points = { 0, 0 }; ns = fresh(); say("debug"); climb(4); check(ns.Streak.count == 0 and not ns.counter.frame:IsShown(), "debug counts nothing without the talent"); C.points = { 1, 0 }; C.fire("TRAIT_CONFIG_UPDATED", 101); climb(4); check(ns.Streak.count == 4, "until it is taken")

-- If the game's Edit Mode parts ever change, only the slider is lost
ns = fresh(); local part = C.templates.EditModeSystemSelectionTemplate; C.templates.EditModeSystemSelectionTemplate = nil
check(not pcall(C.callbacks["EditMode.Enter"]), "(a missing game part is an error)"); C.templates.EditModeSystemSelectionTemplate = part
C.callbacks["EditMode.Exit"](); C.fight(true); climb(4); check(ns.Streak.count == 4 and ns.counter.frame:IsShown() and ns.counter.count == 4, "but the counter still works in fights"); C.fight(false)

-- Test run
ns = fresh(); SlashCmdList.LITANYSTREAK("test"); C.tick(14); check(ns.counter.tier == 4, "/litany test climbs")
C.fight(true); check(not ns.counter.frame:IsShown(), "a real fight stops the test"); C.cast(FLASH); C.tick(1); check(ns.counter.count == 0, "and the fight has the counter"); C.fight(false)
SlashCmdList.LITANYSTREAK("test"); C.tick(20.5); check(not ns.counter.frame:IsShown() and ns.db.best == 0, "test run ends, fades, leaves no record")

-- Record screen
SlashCmdList.LITANYSTREAK(""); local r = ns.recordFrame
check(r:IsShown() and r.empty:IsShown() and not r.counter.frame:IsShown(), "empty record screen")
C.fight(true); climb(11); C.fight(false)
check(r.counter.count == 11 and r.counter.tier == 3 and not r.empty:IsShown() and r.date.text ~= "", "an open screen updates to the new record")
LitanyStreak_OnCompartmentClick(); check(not r:IsShown(), "addon menu closes it again")
LitanyStreak_OnCompartmentClick(); check(r:IsShown() and r.counter.count == 11, "and opens it")
check(UISpecialFrames[1] == "LitanyStreakRecordFrame" and LitanyStreakRecordFrame == r, "Esc closes it")

-- Debug listing, bad saved data, other classes
SlashCmdList.LITANYSTREAK("debug"); C.chat = {}; C.cast(FLASH9); C.cast(SMITE); C.cast({}); C.cast(999999)
check(#C.chat == 4 and C.chat[1]:find("counts") and C.chat[2]:find("ignored") and C.chat[3]:find("hid"), "/litany debug")
check(fresh("junk").db.best == 0 and fresh({ best = "x" }).db.best == 0, "damaged saved data starts clean")
C.class = "MAGE"; ns = fresh(); C.fight(true); C.cast(FLASH); C.fire("SPELLS_CHANGED"); C.tick(4)
check(not ns.counter and #C.pictures() == 0 and not C.callbacks["EditMode.Enter"], "other classes get no counter and no Edit Mode box")
C.chat = {}; for _, msg in ipairs({ "", "test", "reset", "debug", "help" }) do SlashCmdList.LITANYSTREAK(msg) end; LitanyStreak_OnCompartmentClick(); C.tick(2)
local why = 0; for _, line in ipairs(C.chat) do if line:find("not a Priest") then why = why + 1 end end
check(why == 6 and #C.chat == 6 and #C.pictures() == 0, "on other classes every command only says why it is off"); C.class = "PRIEST"; C.fight(false)

-- The talent switches everything on and off
local function quiet(label)
	C.fight(true); climb(4); check(ns.Streak.count == 0 and not ns.counter.frame:IsShown(), label .. ": no counting, no counter"); C.fight(false)
	C.callbacks["EditMode.Enter"](); C.tick(2); check(#C.pictures() == 0, label .. ": nothing in Edit Mode"); C.callbacks["EditMode.Exit"]()
	C.chat = {}; SlashCmdList.LITANYSTREAK("test"); C.tick(2); SlashCmdList.LITANYSTREAK(""); LitanyStreak_OnCompartmentClick()
	check(#C.pictures() == 0 and #C.chat == 3 and C.chat[1]:find("not taken"), label .. ": commands only answer in chat")
end
C.points = { 0, 0 }; ns = fresh(); quiet("without the talent"); check(ns.preload == nil, "without the talent no textures are loaded")
C.trying = 1; C.fire("SPELLS_CHANGED"); quiet("trying a point out"); C.trying = nil
C.points = { 1, 0 }; C.fire("TRAIT_CONFIG_UPDATED", 101); C.fight(true); climb(5)
check(ns.Streak.count == 5 and ns.counter.frame:IsShown() and ns.preload, "taking the talent switches it on without a reload")
C.fight(false); ns.ShowRecord(); C.group = 2; C.fire("ACTIVE_TALENT_GROUP_CHANGED")
check(ns.db.best == 5 and not ns.recordFrame:IsShown() and not ns.counter.frame:IsShown(), "changing to a setup without it hides everything, record kept"); quiet("second setup")
C.group = 1; C.callbacks["EditMode.Enter"](); C.fire("ACTIVE_TALENT_GROUP_CHANGED"); check(ns.counter.frame:IsShown(), "switched on while Edit Mode is open: sample appears")
C.group = 2; C.fire("ACTIVE_TALENT_GROUP_CHANGED"); check(#C.pictures() == 0, "and disappears when switched off"); C.callbacks["EditMode.Exit"]()
C.group = 1; C.treeReady = false; ns = fresh(); C.fight(true); C.cast(FLASH); check(ns.Streak.last == nil, "off while the game cannot say yet")
C.treeReady = true; C.tick(3.1); C.cast(FLASH); C.cast(RENEW); check(ns.Streak.count == 1, "a late talent tree switches it on, even mid-fight")
C.treeReady = false; C.fire("SPELLS_CHANGED"); C.cast(FLASH); check(ns.Streak.count == 2, "a moment without an answer does not end the streak")
C.fight(false); C.inBook = true; ns = fresh(); C.fight(true); C.cast(FLASH); check(ns.counter.frame:IsShown(), "falls back to the spellbook"); C.fight(false)
C.inBook, C.treeReady = false, true

-- Every count draws at every moment without error, three digits included
ns = fresh()
for _, n in ipairs({ 0, 1, 2, 9, 10, 15, 88, 99, 100, 1234 }) do for _, lost in ipairs({ false, true }) do ns.counter:Hide(); ns.counter:Show(n, lost); C.tick(1.3) end end
check(#ns.counter.pool < 90, "pictures are reused: " .. #ns.counter.pool)
print(passes .. " passed, " .. failures .. " failed")
os.exit(failures == 0 and 0 or 1)
