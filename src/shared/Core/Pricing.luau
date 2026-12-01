--!strict
-- The one price formula of Les Quais, for the game session and the simulator:
-- level n of a button costs baseCost x costGrowth^n, stair n costs
-- StairPricing.cost(n). Pure rules, no Roblox service.
--
-- BigNum.pow works in log10, so a base of 5 comes back as 5.0000000000000009:
-- every price is rounded to PRICE_DIGITS significant digits, so the price the
-- player sees is exactly the price charged (an exact balance can pay it).
-- Jetons prices are whole numbers (rounded up), like the HUD shows them.
-- selene: allow(incorrect_standard_library_use)
local BigNum = require("./BigNum")

type BigNum = BigNum.BigNum

-- selene: allow(incorrect_standard_library_use)
local StairPricing = require("./StairPricing")

local PRICE_DIGITS = 12

local Pricing = {}

-- Whole level >= 0; NaN, infinities, negatives and non-numbers count as 0.
local function cleanLevel(level: number): number
	if type(level) ~= "number" or level ~= level or level == math.huge or level < 0 then
		return 0
	end
	return math.floor(level)
end

--- `price` with its mantissa rounded to 12 significant digits (zero stays
--- zero). Prices go through this so float noise never makes them unpayable.
function Pricing.round(price: BigNum): BigNum
	if price.m == 0 or price.m ~= price.m then
		return BigNum.new(0)
	end
	local scale = 10 ^ (PRICE_DIGITS - 1)
	return BigNum.fromParts(math.floor(price.m * scale + 0.5) / scale, price.e)
end

--- Price of the next level of a button whose current level is `level`
--- (counted from 0): baseCost x costGrowth^level, rounded. Never negative: a
--- base of zero, a negative one or NaN gives zero.
function Pricing.upgradeCost(baseCost: number, costGrowth: number, level: number): BigNum
	if type(baseCost) ~= "number" or type(costGrowth) ~= "number" or costGrowth ~= costGrowth then
		return BigNum.new(0)
	end
	return Pricing.round(BigNum.pow(BigNum.new(baseCost), costGrowth, cleanLevel(level)))
end

--- The same price for a button paid in jetons: a whole number of jetons,
--- rounded up (math.huge when it does not fit a number).
function Pricing.jetonsCost(baseCost: number, costGrowth: number, level: number): number
	local price = BigNum.toNumber(Pricing.upgradeCost(baseCost, costGrowth, level))
	if price == math.huge then
		return price
	end
	-- the rounded price of a whole number can still be a hair above it
	return math.ceil(price - 1e-9 * math.max(1, price))
end

--- Price of stair `index` (1-based): StairPricing.cost, rounded.
function Pricing.stairCost(index: number, base: number, growth: number): BigNum
	return Pricing.round(StairPricing.cost(index, BigNum.new(base), growth))
end

return Pricing
