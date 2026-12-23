-- Acceptance tests for releasing on CurseForge. From the project folder:
--   luajit tests/acceptance/release.lua
-- They read the files a release is made from. Nothing is sent anywhere.

local function read(path)
	local file = assert(io.open(path, "rb"), "there is no file " .. path)
	local text = file:read("*a")
	file:close()
	return text
end

local function toc(field)
	return read("LitanyStreak/LitanyStreak.toc"):match("## " .. field:gsub("%-", "%%-") .. ": *([^\r\n]+)")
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

test("the addon says which CurseForge project it belongs to", function()
	local id = toc("X-Curse-Project-ID")
	assert(id, "the .toc has no X-Curse-Project-ID")
	assert(id:match("^[1-9]%d*$"), "the project ID should be a number, not " .. id)
end)

test("a release is given the key it needs to upload to CurseForge", function()
	local workflow = read(".github/workflows/release.yml")
	assert(workflow:find("\n%s+CF_API_TOKEN: %${{ secrets%.CF_API_TOKEN }}"), "release.yml does not pass on CF_API_TOKEN")
end)

test("the addon is summed up in one sentence", function()
	local notes = toc("Notes")
	local _, sentences = notes:gsub("[.!?]%f[%s%z]", "")
	assert(sentences == 1, "it should be 1 sentence, not " .. sentences .. ": " .. notes)
end)

test("players read a changelog written for them, not our commits", function()
	local settings = read(".pkgmeta"):match("\nmanual%-changelog:\n([^\n]+\n[^\n]+)")
	assert(settings, ".pkgmeta does not name a changelog of ours")
	assert(settings:find("filename: CHANGELOG.md", 1, true), "it should be CHANGELOG.md")
	assert(settings:find("markup-type: markdown", 1, true), "it should be shown as markdown")
	assert(read("CHANGELOG.md"):find("\n## 1%.0%.0"), "there is nothing about the first version, 1.0.0")
end)

test("the project page has a 400 x 400 logo, which players do not download", function()
	local logo = read("curseforge/logo.png")
	assert(logo:sub(1, 8) == "\137PNG\r\n\26\n", "it should be a PNG")
	local a, b, c, d, e, f, g, h = logo:byte(17, 24)
	local width, height = ((a * 256 + b) * 256 + c) * 256 + d, ((e * 256 + f) * 256 + g) * 256 + h
	assert(width == 400 and height == 400, "it should be 400 x 400, not " .. width .. " x " .. height)
	assert(read(".pkgmeta"):find("\n  %- curseforge\n"), ".pkgmeta does not leave the curseforge folder out of the zip")
end)

print(passes .. " passed, " .. failures .. " failed")
os.exit(failures == 0 and 0 or 1)
