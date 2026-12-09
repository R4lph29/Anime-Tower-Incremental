--!strict
-- Stage 3 of Les Quais, les Caisses: crates to click, paid in Jetons de quai.
-- Pure rules, no Roblox service; the numbers live in QuaisTuning.Caisses.
-- selene: allow(incorrect_standard_library_use)
local QuaisTuning = require("../Config/QuaisTuning")
-- selene: allow(incorrect_standard_library_use)
local QuaisWorldLayout = require("../Config/QuaisWorldLayout")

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

--- Jetons de quai earned per crate at a given valeur level: baseJetons x
--- growth^level, rounded to a whole number (rule 89: each level shows a
--- bigger number, 3, 4, 5, 7, 9, 11 ... thousands at the max).
function Caisses.jetonsPerCrate(valueLevel: number): number
	local config = Tuning.valeur
	return math.floor(
		config.baseJetons * config.growth ^ clampLevel(valueLevel, config.maxLevel) + 0.5
	)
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

-- Rebirth: more crates ---------------------------------------------------------------

--- Studs left between two crates side by side on the ground: 1, so the 80
--- slots fit on the caisses' pick-up pier (rule 35: a crate every 4 studs,
--- 10 x 8 of them on the deck in front of the entry, no running across the
--- room; QuaisWorldLayout.crateAreas).
Caisses.CRATE_GAP = 1

--- Crates multiplier of `rebirths` rebirths: Rebirth.cratesMultiplier per
--- whole rebirth; 1 for none (or a bad count: not a number, nan, negative,
--- infinite).
function Caisses.rebirthMultiplier(rebirths: number?): number
	local n = rebirths or 0
	if type(n) ~= "number" or n ~= n or n <= 0 or n == math.huge then
		return 1
	end
	return QuaisTuning.Rebirth.cratesMultiplier ^ math.floor(n)
end

--- How many crates the crate area of the caisses holds at once, none
--- overlapping: a grid whose neighbours' centres are at least a crate plus
--- CRATE_GAP apart, its centres spread over the whole area (QuaisWorld
--- .crateSlots draws the same grid).
function Caisses.groundGrid(): (number, number)
	local area = (QuaisWorldLayout.crateAreas :: any).caisses
	local pitch = QuaisWorldLayout.crate.size + Caisses.CRATE_GAP
	return math.floor(area.size.x / pitch) + 1, math.floor(area.size.z / pitch) + 1
end

function Caisses.groundCapacity(): number
	local columns, rows = Caisses.groundGrid()
	return columns * rows
end

--- What one crate is worth after `rebirths` rebirths, in times its jetons
--- (rule 88): the whole rebirth crate bonus goes on the value, never on the
--- number of crates. A rebirth brings the crates on the ground and their spawn
--- interval back to a fresh run's (maxAlive, spawnInterval: the tree and the
--- buttons, which a rebirth resets), each one worth rebirthMultiplier x.
function Caisses.crateWorth(rebirths: number?): number
	return Caisses.rebirthMultiplier(rebirths)
end

return Caisses
