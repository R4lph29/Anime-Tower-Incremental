--!strict
-- Les marches de l'escalier de la zone 1 s'achètent une par une, dans l'ordre.
-- Le prix d'une marche est celui que les règles des Quais font payer
-- (Pricing.stairCost avec QuaisTuning.Stairs) : le prix affiché par le script
-- Studio est exactement le prix débité. Tout se règle dans QuaisTuning.Stairs.
-- selene: allow(incorrect_standard_library_use)
local BigNum = require("../Core/BigNum")

-- selene: allow(incorrect_standard_library_use)
local Pricing = require("../Core/Pricing")

-- selene: allow(incorrect_standard_library_use)
local QuaisTuning = require("./QuaisTuning")

local Stairs = QuaisTuning.Stairs

local StepConfig = {}

--- Prix de la marche numéro n (1 = la première).
function StepConfig.price(n: number): number
	return BigNum.toNumber(Pricing.stairCost(n, Stairs.base, Stairs.growth))
end

local NAMES = { "K", "M", "B", "T", "Qa", "Qi", "Sx", "Sp", "Oc", "No", "Dc" }

--- 1500 -> "$1.5K"
function StepConfig.format(n: number): string
	n = math.floor(n)
	if n < 1000 then
		return "$" .. tostring(n)
	end
	local k = math.min(math.floor(math.log10(n) / 3), #NAMES)
	local v = n / 10 ^ (3 * k)
	local txt = if v >= 100
		then string.format("%d", v)
		else (string.format("%.1f", v):gsub("%.0$", ""))
	return "$" .. txt .. NAMES[k]
end

return StepConfig
