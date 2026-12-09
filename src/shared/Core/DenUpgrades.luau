--!strict
-- The chest room's 3 upgrades (rule 87): More Loot (rolls of the chest per
-- hit), Faster Hits (hit speed), Chest Luck (luck of the rolls). Bought with
-- money in the den, reset by a rebirth (rule 85). Pure rules, no Roblox
-- service; the numbers live in QuaisTuning.DenUpgrades.
--
-- The levels are kept in state.denUpgrades = { loot, speed, luck }; a state
-- without it (an old save) reads as level 0 everywhere.
-- selene: allow(incorrect_standard_library_use)
local QuaisTuning = require("../Config/QuaisTuning")

local Tuning = QuaisTuning.DenUpgrades

export type Upgrade = "loot" | "speed" | "luck"
export type Levels = { loot: number, speed: number, luck: number }

local DenUpgrades = {}

--- The three, in board order (More Loot, Faster Hits, Chest Luck).
DenUpgrades.IDS = table.freeze({ "loot", "speed", "luck" }) :: { Upgrade }

--- Level cap of an upgrade.
function DenUpgrades.maxLevel(id: Upgrade): number
	return Tuning[id].maxLevel
end

-- Whole level in [0, maxLevel]; NaN, negatives and non-numbers become 0,
-- fractions floor.
local function clampLevel(level: any, maxLevel: number): number
	if type(level) ~= "number" or level ~= level or level < 0 then
		return 0
	end
	return math.min(maxLevel, math.floor(level))
end

--- Fresh levels: all 0.
function DenUpgrades.new(): Levels
	return { loot = 0, speed = 0, luck = 0 }
end

--- The level of `id` in `levels` (state.denUpgrades), as the rules read it:
--- 0 when the table is absent (an old save) or the value broken, at most the cap.
function DenUpgrades.levelOf(levels: any, id: Upgrade): number
	local value = if type(levels) == "table" then levels[id] else nil
	return clampLevel(value, Tuning[id].maxLevel)
end

--- Rolls of the chest per hit at More Loot `level`: 1 + rollsPerLevel x level.
function DenUpgrades.rollsPerHit(level: number): number
	local config = Tuning.loot
	return 1 + config.rollsPerLevel * clampLevel(level, config.maxLevel)
end

--- Hit speed factor at Faster Hits `level`: 1 + speedPerLevel x level.
function DenUpgrades.speedFactor(level: number): number
	local config = Tuning.speed
	return 1 + config.speedPerLevel * clampLevel(level, config.maxLevel)
end

--- Luck factor at Chest Luck `level`: 1 + luckPerLevel x level.
function DenUpgrades.luckFactor(level: number): number
	local config = Tuning.luck
	return 1 + config.luckPerLevel * clampLevel(level, config.maxLevel)
end

--- Seconds between two hits: `base` seconds divided by `speed` (every speed
--- stacked: the tree's plates x Faster Hits), never under minStrikeInterval.
--- A speed that is not a finite number above 0 counts as 1.
function DenUpgrades.interval(base: number, speed: number): number
	local s = if type(speed) == "number"
			and speed == speed
			and speed > 0
			and speed < math.huge
		then speed
		else 1
	return math.max(Tuning.minStrikeInterval, base / s)
end

return DenUpgrades
