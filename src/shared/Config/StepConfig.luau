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

-- selene: allow(incorrect_standard_library_use)
local HelionSands = require("../Core/HelionSands")

local Stairs = QuaisTuning.Stairs

local StepConfig = {}

--- Prix de la marche numéro n (1 = la première ; 89 et plus : la zone 2,
--- HelionSands.stairCost, le prix que le serveur fait payer) : un nombre entier >= 1, avec
--- au plus 3 chiffres significatifs (arrondi dans Pricing.stairCost).
function StepConfig.price(n: number): number
	-- m x 10^e d'un entier peut tomber un rien à côté (1.13 x 100) : on
	-- reprend l'entier
	-- zone 2's steps (89 and up) have their own flights (Zone2Tuning.Stairs)
	local cost = if HelionSands.isZoneStair(n)
		then HelionSands.stairCost(n)
		else Pricing.stairCost(n, Stairs.flights)
	return math.floor(BigNum.toNumber(cost) + 0.5)
end

--- 1500 -> "$1.5K", 1520 -> "$1.52K", 152000 -> "$152K". Trois chiffres
--- significatifs au plus, sans zéro inutile : un prix de marche (entier, 3
--- chiffres significatifs au plus) s'affiche donc exactement.
--- Les suffixes sont ceux de BigNum.format (K ... Notg, 1e120) ; au-delà,
--- la puissance de dix ("$1.23e123").
function StepConfig.format(n: number): string
	if n ~= n or n == math.huge then
		return "$inf"
	end
	n = math.floor(n)
	if n < 1000 then
		return "$" .. tostring(n)
	end
	local digits = math.floor(math.log10(n))
	-- log10 peut tomber un rien à côté juste sur une puissance de dix
	if 10 ^ digits > n then
		digits -= 1
	elseif 10 ^ (digits + 1) <= n then
		digits += 1
	end
	local k = digits // 3
	local suffix = BigNum.suffix(k)
	local function short(v: number): string
		return if v >= 100
			then string.format("%d", v)
			elseif v >= 10 then (string.format("%.1f", v):gsub("%.?0+$", ""))
			else (string.format("%.2f", v):gsub("%.?0+$", ""))
	end
	if suffix == nil then
		return "$" .. short(n / 10 ^ digits) .. "e" .. tostring(digits)
	end
	return "$" .. short(n / 10 ^ (3 * k)) .. suffix
end

return StepConfig
