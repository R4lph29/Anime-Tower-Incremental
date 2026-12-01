--!strict
-- Stage 3 of Les Quais, les Caisses: crates to click, paid in Jetons de quai.
-- Pure rules, no Roblox service; the numbers live in QuaisTuning.Caisses.
-- selene: allow(incorrect_standard_library_use)
local QuaisTuning = require("../Config/QuaisTuning")

local Tuning = QuaisTuning.Caisses

export type Button = "valeur" | "apparition" | "boost"

local Caisses = {}

--- Level cap of a button.
function Caisses.maxLevel(button: Button): number
	return Tuning[button].maxLevel
end

-- Whole level in [0, maxLevel]; NaN and negatives become 0, fractions floor.
local function clampLevel(level: number, maxLevel: number): number
	if level ~= level or level < 0 then
		return 0
	end
	return math.min(maxLevel, math.floor(level))
end

--- Jetons de quai earned per crate at a given valeur level.
function Caisses.jetonsPerCrate(valueLevel: number): number
	local config = Tuning.valeur
	return config.baseJetons * config.growth ^ clampLevel(valueLevel, config.maxLevel)
end

--- Seconds between two crate spawns; 1.5 s at level 0, 0.3 s floor. Rounded
--- to one decimal so the steps are exact.
function Caisses.spawnInterval(level: number): number
	local config = Tuning.apparition
	local raw = config.startInterval - config.step * clampLevel(level, config.maxLevel)
	return math.max(config.minInterval, math.floor(raw * 10 + 0.5) / 10)
end

--- Money multiplier from the boost button: 1 at level 0, capped at x7.
function Caisses.moneyBoost(level: number): number
	local config = Tuning.boost
	local lv = clampLevel(level, config.maxLevel)
	return math.min(config.maxMultiplier, 1 + (config.maxMultiplier - 1) * lv / config.maxLevel)
end

--- Crates alive at once: the base plus the whole part of the tree bonus.
--- Negative or NaN bonus counts as 0; never below 1.
function Caisses.maxAlive(treeBonus: number): number
	local bonus = 0
	if treeBonus == treeBonus and treeBonus > 0 then
		bonus = math.floor(treeBonus)
	end
	return math.max(1, Tuning.baseMaxAlive + bonus)
end

return Caisses
