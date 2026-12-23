-- Acceptance tests for the addon's own icon. From the project folder:
--   luajit tests/acceptance/icon.lua
-- The .toc file is the one place that says which icon we use.
local C = dofile("tests/client.lua")

local function login()
	LitanyStreakMinimapButton = nil
	C.start()
end

local function minimapShows(file)
	for _, picture in ipairs(C.pictures()) do
		if picture.o.parent == LitanyStreakMinimapButton and picture.o.file == file then
			return true
		end
	end
	return false
end

local function read(path)
	local file = assert(io.open(path, "rb"), "there is no file " .. path)
	local text = file:read("*a")
	file:close()
	return text
end

-- ---------------------------------------------------------------------------
-- The tests
-- ---------------------------------------------------------------------------

local passes, failures = 0, 0
local function test(name, run)
	C.toc = {}
	local ok, problem = pcall(run)
	passes, failures = passes + (ok and 1 or 0), failures + (ok and 0 or 1)
	print((ok and "PASS: " or "FAIL: ") .. name .. (ok and "" or "\n      " .. tostring(problem)))
end

test("the addon has its own icon, in a format the game can load", function()
	login()
	local icon = C_AddOns.GetAddOnMetadata("LitanyStreak", "IconTexture")
	local path = icon:match("^Interface\\AddOns\\(LitanyStreak\\.+%.tga)$")
	assert(path, "this is not a picture of ours: " .. icon)
	local head = { read((path:gsub("\\", "/"))):byte(1, 18) }
	local width, height = head[13] + head[14] * 256, head[15] + head[16] * 256
	assert(head[3] == 2 and head[17] == 32, "it should be an uncompressed 32-bit TGA")
	assert(width == 64 and height == 64, "it should be 64 x 64, not " .. width .. " x " .. height)
end)

test("changing the icon in the .toc changes it on the minimap too", function()
	for _, other in ipairs({ "Interface\\Icons\\First", "Interface\\Icons\\Second" }) do
		C.toc.IconTexture = other
		login()
		assert(minimapShows(other), "the minimap should show " .. other)
	end
end)

test("no Lua file knows which icon we use", function()
	login()
	local icon = C_AddOns.GetAddOnMetadata("LitanyStreak", "IconTexture")
	local name = icon:match("([^\\]+)$"):lower()
	for line in io.lines("LitanyStreak/LitanyStreak.toc") do
		local file = line:match("^(%S+%.lua)%s*$")
		if file then
			assert(not read("LitanyStreak/" .. file):lower():find(name, 1, true), file .. " names " .. name)
		end
	end
end)

print(passes .. " passed, " .. failures .. " failed")
os.exit(failures == 0 and 0 or 1)
