--!strict
-- Stage 1 of Les Quais, the Registre: rules of its three buttons (rendement,
-- frequence, vitesse). Pure rules, no Roblox service; numbers in QuaisTuning.
-- selene: allow(incorrect_standard_library_use)
local BigNum = require("./BigNum")

type BigNum = BigNum.BigNum

-- selene: allow(incorrect_standard_library_use)
local QuaisTuning = require("../Config/QuaisTuning")

export type Button = "rendement" | "frequence" | "vitesse"

local Tuning = QuaisTuning.Registre

local Registre = {}

-- Negative -> 0, fractions floored; NaN -> 0.
local function clampLevel(level: number): number
	if level ~= level or level < 0 then
		return 0
	end
	return math.floor(level)
end

--- Highest level of a button, read from the tuning.
function Registre.maxLevel(button: Button): number
	return Tuning[button].maxLevel
end

--- Money per tick at `level`: base x growth^level.
function Registre.payoutPerTick(level: number, base: BigNum): BigNum
	local t = Tuning.rendement
	return BigNum.pow(base, t.growth, math.min(clampLevel(level), t.maxLevel))
end

--- Seconds between two payouts: 1 s at level 0, minus `step` per level, with
--- a floor (QuaisTuning.Registre.frequence).
function Registre.interval(level: number): number
	local t = Tuning.frequence
	local raw = math.max(t.minInterval, t.startInterval - t.step * clampLevel(level))
	-- round to 2 decimals: steps of 0.02 s, without the float noise
	return math.floor(raw * 100 + 0.5) / 100
end

--- Walking speed multiplier: 1 + level / 10, capped at 2.
function Registre.speedMultiplier(level: number): number
	local t = Tuning.vitesse
	local raw = math.min(t.cap, 1 + clampLevel(level) * t.stepPerLevel)
	return math.floor(raw * 10 + 0.5) / 10
end

return Registre
