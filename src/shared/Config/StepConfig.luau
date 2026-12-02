--!strict
-- Les marches de l'escalier de la zone 1 s'achètent une par une, dans l'ordre.
-- Le prix d'une marche est celui que les règles des Quais font payer
-- (Pricing.stairCost avec QuaisTuning.Stairs) : un entier, et le prix affiché
-- par le script Studio est exactement le prix débité. Tout se règle dans
-- QuaisTuning.Stairs.
-- selene: allow(incorrect_standard_library_use)
local BigNum = require("../Core/BigNum")

-- selene: allow(incorrect_standard_library_use)
local Pricing = require("../Core/Pricing")

-- selene: allow(incorrect_standard_library_use)
local QuaisTuning = require("./QuaisTuning")

local Stairs = QuaisTuning.Stairs

local StepConfig = {}

--- Prix de la marche numéro n (1 = la première) : un nombre entier >= 1, avec
--- au plus 3 chiffres significatifs (arrondi dans Pricing.stairCost).
function StepConfig.price(n: number): number
	-- m x 10^e d'un entier peut tomber un rien à côté (1.13 x 100) : on
	-- reprend l'entier
	return math.floor(BigNum.toNumber(Pricing.stairCost(n, Stairs.base, Stairs.growth)) + 0.5)
end

local NAMES = { "K", "M", "B", "T", "Qa", "Qi", "Sx", "Sp", "Oc", "No", "Dc" }

--- 1500 -> "$1.5K", 1520 -> "$1.52K", 152000 -> "$152K". Trois chiffres
--- significatifs au plus, sans zéro inutile : un prix de marche (entier, 3
--- chiffres significatifs au plus) s'affiche donc exactement.
function StepConfig.format(n: number): string
	n = math.floor(n)
	if n < 1000 then
		return "$" .. tostring(n)
	end
	local k = math.min(math.floor(math.log10(n) / 3), #NAMES)
	local v = n / 10 ^ (3 * k)
	local txt = if v >= 100
		then string.format("%d", v)
		elseif v >= 10 then (string.format("%.1f", v):gsub("%.?0+$", ""))
		else (string.format("%.2f", v):gsub("%.?0+$", ""))
	return "$" .. txt .. NAMES[k]
end

return StepConfig
