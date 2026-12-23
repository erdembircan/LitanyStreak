-- Is Litany of Light taken in the active talent setup?
--
-- Forever uses the modern talent tree. Both ranks of the talent are one node
-- with one spell ID. Only saved points count, not points being tried out in
-- the talent window.
local _, ns = ...

local LITANY = 1317006

local litanyNode -- found once, the same in every setup

local function findNode(config)
	local info = C_Traits.GetConfigInfo(config)
	for _, tree in ipairs(info and info.treeIDs or {}) do
		for _, node in ipairs(C_Traits.GetTreeNodes(tree) or {}) do
			local nodeInfo = C_Traits.GetNodeInfo(config, node)
			for _, entry in ipairs(nodeInfo and nodeInfo.entryIDs or {}) do
				local entryInfo = C_Traits.GetEntryInfo(config, entry)
				local definition = entryInfo and entryInfo.definitionID and C_Traits.GetDefinitionInfo(entryInfo.definitionID)
				if definition and definition.spellID == LITANY then
					return node
				end
			end
		end
	end
end

-- true or false, or nil while the game cannot say yet (just after logging in)
function ns.HasTalent()
	local config = C_SpecializationInfo.GetCombatConfigIDForSpecGroup(C_SpecializationInfo.GetActiveSpecGroup())
	if config then
		litanyNode = litanyNode or findNode(config)
		local info = litanyNode and C_Traits.GetNodeInfo(config, litanyNode)
		if info and info.entryIDsWithCommittedRanks then
			return #info.entryIDsWithCommittedRanks > 0
		end
	end
	if C_SpellBook.IsSpellKnown(LITANY) then
		return true
	end
	return nil
end
