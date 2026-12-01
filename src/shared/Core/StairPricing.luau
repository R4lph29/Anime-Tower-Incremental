--!strict
-- Stair prices for a zone: pure rules, no Roblox service.
-- selene: allow(incorrect_standard_library_use)
local BigNum = require("./BigNum")

type BigNum = BigNum.BigNum

local MAX_STEPS = 10000

local StairPricing = {}

--- Price of the stair at `index` (1-based): base x growth^(index - 1).
function StairPricing.cost(index: number, base: BigNum, growth: number): BigNum
	return BigNum.pow(base, growth, index - 1)
end

--- How many stairs past `fromIndex` the money still reaches, one step at a time
--- (each stair compared to the money on its own). 0 when stair fromIndex + 1 is
--- out of reach. Capped at 10 000 so it always ends.
function StairPricing.affordableCount(
	money: BigNum,
	fromIndex: number,
	base: BigNum,
	growth: number
): number
	local n = 0
	while n < MAX_STEPS and BigNum.gte(money, StairPricing.cost(fromIndex + n + 1, base, growth)) do
		n += 1
	end
	return n
end

return StairPricing
