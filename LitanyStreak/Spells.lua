-- The heals that count towards a streak, with the spell ID of every rank.
--
-- Source: the priest spellbook in talentsforever.com/export/priest.json
-- (generated 2026-12-21 from the WoW Forever client's data files).
--
-- * All ranks of a heal count as the same heal. The talent only says "a
--   different spell", so this is the plain reading and not a confirmed rule.
-- * Exact IDs are used, not names: Penance's ticks and other follow-up spells
--   share the name of the cast that started them.
-- * Left out: Power Word: Shield (absorbs, does not heal), Contingency Plan (a
--   ward that may heal later) and Holy Binding (a passive talent).
local _, ns = ...

ns.heals = {
	["Lesser Heal"] = { 2050, 2052, 2053 },
	["Heal"] = { 2054, 2055, 6063, 6064 },
	["Greater Heal"] = { 2060, 10963, 10964, 10965, 25314 },
	["Flash Heal"] = { 2061, 9472, 9473, 9474, 10915, 10916, 10917 },
	["Renew"] = { 139, 6074, 6075, 6076, 6077, 6078, 10927, 10928, 10929, 25315 },
	["Prayer of Healing"] = { 596, 996, 10960, 10961, 25316 },
	["Holy Nova"] = { 15237, 15430, 15431, 27799, 27800, 27801 },
	["Penance"] = { 402174, 1240720, 1240721, 1316995 },
	["Prayer of Mending"] = { 401859, 1240826, 1240827 },
	["Desperate Prayer"] = { 13908, 19236, 19238, 19240, 19241, 19242, 19243 },
	["Divine Grace"] = { 1277370, 1277371, 1277372, 1277374, 1277376, 1277377, 1277378 },
}

local healByID = {}
for heal, ids in pairs(ns.heals) do
	for _, id in ipairs(ids) do
		healByID[id] = heal
	end
end

local function hidden(value)
	return issecretvalue and issecretvalue(value) or false
end
ns.IsHidden = hidden

-- Penance heals allies and hurts enemies. It is an attack when it was sent at
-- the player's hostile target. sentTo is the name the game gave for the cast.
local function atEnemy(sentTo)
	local hostile = UnitCanAttack("player", "target")
	if hidden(hostile) or not hostile then
		return false
	end
	local name = UnitName("target")
	if sentTo == nil or hidden(sentTo) or hidden(name) then
		return true
	end
	return sentTo == name
end

-- The heal's name if this cast is a heal that counts, otherwise nil.
function ns.HealName(spellID, sentTo)
	-- The client hides some spell IDs from addons. It does not do so for the
	-- player's own casts, but a hidden value must never be compared or indexed.
	if spellID == nil or hidden(spellID) then
		return nil
	end
	local heal = healByID[spellID]
	if heal == "Penance" and atEnemy(sentTo) then
		return nil
	end
	return heal
end
