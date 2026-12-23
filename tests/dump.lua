-- Prints what the addon has on screen as JSON, for drawing: luajit tests/dump.lua count lost(0/1) seconds [screen: record|empty|edit]
local C = dofile("tests/client.lua")
local n, lost, t, screen = tonumber(arg[1]), arg[2] == "1", tonumber(arg[3]), arg[4]
local ns = C.start({ best = screen == "record" and n or 0, bestDate = "23.12.2026" })
Minimap:Hide() -- its icon uses the game's own art, which cannot be drawn here
if screen == "record" or screen == "empty" then ns.ShowRecord(); C.now = C.now + t; if n > 0 and screen == "record" then ns.recordFrame.counter:Draw(C.now) end
elseif screen == "hit" then
	C.fight(true)
	for i = 0, n do C.cast(i % 2 == 0 and 2061 or 139) end
	C.now = C.now + t; ns.counter:Draw(C.now)
elseif screen == "edit" then C.callbacks["EditMode.Enter"](); ns.counter:Hide(); ns.counter:Show(n); C.now = C.now + t; ns.counter:Draw(C.now)
else ns.counter:Show(n, lost); C.now = C.now + t; ns.counter:Draw(C.now) end
local out = {}
for _, p in ipairs(C.pictures()) do
	local o, u, v = p.o, p.o.uv or { 0, 1, 0, 1 }, p.o.vertex or p.o.color or { 1, 1, 1 }
	if p.alpha > 0 and not (o.color == nil and o.w == 1) then
		out[#out + 1] = ('{"file":%q,"text":%q,"size":%f,"x":%f,"y":%f,"w":%f,"h":%f,"turn":%f,"alpha":%f,"uv":[%f,%f,%f,%f],"rgb":[%f,%f,%f],"solid":%s}'):format((o.file or ""):match("[^\\]*$"), o.text or "", (o.size or 18) * p.k, p.x, p.y, p.w, p.h, p.turn, p.alpha * (o.color and o.color[4] or 1), u[1], u[2], u[3], u[4], v[1], v[2], v[3], tostring(o.color ~= nil))
	end
end
print("[" .. table.concat(out, ",") .. "]")
