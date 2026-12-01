--!strict
-- The one price formula of the upgrade buttons of Les Quais: level n of a
-- button costs baseCost x costGrowth^n, in whatever currency the button uses.
-- Pure rules, no Roblox service. Used by the game session and the simulator.
-- selene: allow(incorrect_standard_library_use)
local BigNum = require("./BigNum")

type BigNum = BigNum.BigNum

local Pricing = {}

-- Whole level >= 0; NaN, infinities, negatives and non-numbers count as 0.
local function cleanLevel(level: number): number
	if type(level) ~= "number" or level ~= level or level == math.huge or level < 0 then
		return 0
	end
	return math.floor(level)
end

--- Price of the next level of a button whose current level is `level`
--- (counted from 0): baseCost x costGrowth^level. Never negative: a base of
--- zero, a negative one or NaN gives zero.
function Pricing.upgradeCost(baseCost: number, costGrowth: number, level: number): BigNum
	if type(baseCost) ~= "number" or type(costGrowth) ~= "number" or costGrowth ~= costGrowth then
		return BigNum.new(0)
	end
	return BigNum.pow(BigNum.new(baseCost), costGrowth, cleanLevel(level))
end

return Pricing
