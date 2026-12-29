-- Acceptance tests for leaving /litany debug out of the release (issue #11). From the project folder:
--   luajit tests/acceptance/debug.lua
-- A development copy runs the files as they are. A released one runs them without the lines from
-- --@do-not-package@ to --@end-do-not-package@, which the packager removes from the zip.
local C = dofile("tests/client.lua")
local FLASH, GREATER, SMITE = 2061, 2060, 585
C.known = { [FLASH] = "Flash Heal", [GREATER] = "Greater Heal", [SMITE] = "Smite" }

local loadWhole = loadfile
local function loadReleased(path)
	local kept, leaving = {}, false
	for line in io.lines(path) do
		if leaving then
			leaving = not line:find("--@end-do-not-package@", 1, true)
		else
			leaving = line:find("--@do-not-package@", 1, true) ~= nil
			kept[#kept + 1] = not leaving and line or nil
		end
	end
	return loadstring(table.concat(kept, "\n"), "@released " .. path)
end

local function login(copy)
	LitanyStreakMinimapButton = nil
	C.combat = false
	loadfile = copy == "released" and loadReleased or loadWhole -- luacheck: ignore 121
	return C.start()
end

local function say(command) -- returns what the addon answers
	C.chat = {}
	SlashCmdList.LITANYSTREAK(command)
	return table.concat(C.chat, "\n")
end

-- ---------------------------------------------------------------------------
-- The tests
-- ---------------------------------------------------------------------------

local passes, failures = 0, 0
local function test(name, run)
	local ok, problem = pcall(run)
	passes, failures = passes + (ok and 1 or 0), failures + (ok and 0 or 1)
	print((ok and "PASS: " or "FAIL: ") .. name .. (ok and "" or "\n      " .. tostring(problem)))
end

test("a development copy still has /litany debug, and its help says so", function()
	local ns = login("development")
	assert(say("help"):find("/litany debug", 1, true), "the help should mention it")
	say("debug")
	C.chat = {}
	C.cast(FLASH)
	C.cast(SMITE)
	C.cast(GREATER)
	assert(#C.chat == 3, "it should list all 3 spells, not " .. #C.chat)
	assert(ns.Streak.count == 1, "it should count heals out of combat")
end)

test("in a released copy, /litany debug is like any unknown command", function()
	local ns = login("released")
	local unknown = say("nonsense")
	assert(say("debug") == unknown, "it should only show the help")
	C.chat = {}
	C.cast(FLASH)
	C.cast(GREATER)
	assert(#C.chat == 0, "it should not list spells")
	assert(ns.Streak.count == 0, "it should not count heals out of combat")
end)

test("the help in a released copy leaves out debug, and nothing else", function()
	login("released")
	local help = say("help")
	assert(not help:lower():find("debug"), "it should not mention debug")
	for _, words in ipairs({ "/litany shows", "/litany test", "/litany reset", "minimap icon" }) do
		assert(help:find(words, 1, true), "it should still say: " .. words)
	end
end)

test("a released copy still counts a fight and keeps the record", function()
	local ns = login("released")
	C.fight(true)
	C.cast(FLASH)
	C.cast(GREATER)
	C.cast(FLASH)
	assert(ns.Streak.count == 2, "it should count 2, not " .. ns.Streak.count)
	C.fight(false)
	assert(ns.db.best == 2, "the record should be kept")
end)

print(passes .. " passed, " .. failures .. " failed")
os.exit(failures == 0 and 0 or 1)
