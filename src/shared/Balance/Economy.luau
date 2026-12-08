--!strict
-- [ÉQUILIBRAGE] Chiffres et courbes de l'économie.
-- Le client peut lire ce fichier : ne rien y mettre de secret. Le serveur reste l'autorité.

local Economy = {}

Economy.STARTING_COINS = 0
Economy.TICK_SECONDS = 1 -- fréquence du revenu passif

Economy.BASE_INCOME_PER_SECOND = 1
Economy.INCOME_PER_LEVEL = 1

Economy.UPGRADE_BASE_COST = 10
Economy.UPGRADE_COST_GROWTH = 1.15

-- Revenu par seconde pour un niveau donné (niveau 0 = début de partie).
function Economy.incomePerSecond(level: number): number
	return Economy.BASE_INCOME_PER_SECOND + level * Economy.INCOME_PER_LEVEL
end

-- Prix pour passer du niveau `level` au niveau `level + 1`.
function Economy.upgradeCost(level: number): number
	return math.floor(Economy.UPGRADE_BASE_COST * Economy.UPGRADE_COST_GROWTH ^ level)
end

return Economy
