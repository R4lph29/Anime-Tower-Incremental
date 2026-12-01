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

--- How many consecutive stairs from fromIndex + 1 the money pays for in total:
--- the player pays each stair in turn, so prices add up in a running total and
--- it stops when the total exceeds the money. Capped at 10 000 so it always ends.
function StairPricing.affordableCount(
	money: BigNum,
	fromIndex: number,
	base: BigNum,
	growth: number
): number
	local total = BigNum.new(0)
	local n = 0
	while n < MAX_STEPS do
		total = BigNum.add(total, StairPricing.cost(fromIndex + n + 1, base, growth))
		if not BigNum.gte(money, total) then
			break
		end
		n += 1
	end
	return n
end

return StairPricing
