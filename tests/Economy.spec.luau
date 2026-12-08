--!strict
-- Tests des formules d'économie (Shared/Balance/Economy).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Economy = require(ReplicatedStorage.Shared.Balance.Economy)

return {
	["le premier niveau coûte le prix de base"] = function()
		assert(Economy.upgradeCost(0) == Economy.UPGRADE_BASE_COST, "prix du niveau 0 incorrect")
	end,
	["le prix augmente à chaque niveau"] = function()
		for level = 0, 50 do
			assert(Economy.upgradeCost(level + 1) >= Economy.upgradeCost(level), `prix en baisse au niveau {level}`)
		end
	end,
	["le revenu augmente avec le niveau"] = function()
		assert(Economy.incomePerSecond(1) > Economy.incomePerSecond(0), "le niveau 1 doit rapporter plus")
	end,
}
