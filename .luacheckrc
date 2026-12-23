std = "lua51"
max_line_length = false
codes = true
exclude_files = { ".release" }

-- What the addon itself defines
globals = {
	"LitanyStreakDB",
	"LitanyStreak_OnCompartmentClick",
	"SLASH_LITANYSTREAK1",
	"SlashCmdList",
}

-- What the game provides. Only names in use, so a typo is reported.
read_globals = {
	"C_AddOns",
	"C_SpecializationInfo",
	"C_Spell",
	"C_SpellBook",
	"C_Timer",
	"C_Traits",
	"CreateFrame",
	"DEFAULT_CHAT_FRAME",
	"EditModeManagerFrame",
	"EventRegistry",
	"GameTooltip",
	"GetCursorPosition",
	"GetTime",
	"InCombatLockdown",
	"MinimalSliderWithSteppersMixin",
	"Minimap",
	"RESET_TO_DEFAULT",
	"UIParent",
	"UISpecialFrames",
	"UnitCanAttack",
	"UnitClass",
	"UnitName",
	"date",
	"hooksecurefunc",
	"issecretvalue",
	"strtrim",
	"tinsert",
}

-- The tests build a stand-in for the game, so they define its globals
files["tests"] = { ignore = { "11.", "12.", "212/self", "431", "421" } }
