--!strict
-- Les marches de l'escalier de la zone 1 s'achètent une par une, dans l'ordre.
-- Tout se règle ici.
--   Première volée (jusqu'au premier étage) : prix fixe EasyPrice par marche. Avec un revenu
--   de 10/s, 10 marches * 6 = 60 d'argent = 6 secondes d'attente : le joueur arrive au
--   premier étage en une dizaine de secondes, marche comprise.
--   Ensuite : le prix part de EasyPrice * EasyCount et grimpe de Growth à chaque marche.
local StepConfig = {}

StepConfig.EasyCount = 10 -- marches de la première volée
StepConfig.EasyPrice = 5 -- prix de chaque marche de la première volée
StepConfig.Growth = 1.10

--- Prix de la marche numéro n (1 = la première).
function StepConfig.price(n: number): number
	if n <= StepConfig.EasyCount then
		-- chaque marche de la premiere volee coute 1 de plus que la precedente : 5, 6, 7 ... 14
		return StepConfig.EasyPrice + n - 1
	end
	local base = StepConfig.EasyPrice + StepConfig.EasyCount
	return math.floor(base * StepConfig.Growth ^ (n - StepConfig.EasyCount) + 0.5)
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
	local txt = if v >= 100 then string.format("%d", v) else (string.format("%.1f", v):gsub("%.0$", ""))
	return "$" .. txt .. NAMES[k]
end

return StepConfig
