--!strict
-- The chest room's 3 upgrades (rule 87): More Loot, Faster Hits, Chest Luck.
local DenUpgrades = require("../src/shared/Core/DenUpgrades")
local Income = require("../src/shared/Core/Income")
local Pricing = require("../src/shared/Core/Pricing")
local BigNum = require("../src/shared/Core/BigNum")
local QuaisTuning = require("../src/shared/Config/QuaisTuning")

local T = QuaisTuning.DenUpgrades

local function state(levels: any, extra: { [string]: any }?): any
	local q: any = {
		registre = { rendement = 0, frequence = 0, vitesse = 0 },
		caisses = { valeur = 0, apparition = 0, boost = 0 },
		smugglersDen = { counts = {}, shiny = {} },
		arbre = {},
		titres = { equipped = {}, chanceLevel = 0, vitesseLevel = 0 },
		denUpgrades = levels,
	}
	for k, v in extra or {} do
		q[k] = v
	end
	return q
end

return {
	["More Loot: one roll a hit at level 0, one more each level, +2 at most"] = function()
		assert(DenUpgrades.rollsPerHit(0) == 1)
		assert(DenUpgrades.rollsPerHit(1) == 2)
		local max = DenUpgrades.maxLevel("loot")
		assert(DenUpgrades.rollsPerHit(max) == 1 + max)
		-- nothing abusive (rule 101): the upgrade tree is the big lever
		assert(DenUpgrades.rollsPerHit(max) == 3, "3 rolls a hit at max")
		assert(DenUpgrades.rollsPerHit(max + 10) == 1 + max, "capped")
	end,

	["Faster Hits: 1 s -> 0.7 s at max, each level faster, never under the floor"] = function()
		local max = DenUpgrades.maxLevel("speed")
		assert(DenUpgrades.speedFactor(0) == 1)
		assert(math.abs(DenUpgrades.interval(1, DenUpgrades.speedFactor(max)) - 0.7) < 1e-9)
		for level = 1, max do
			assert(DenUpgrades.speedFactor(level) > DenUpgrades.speedFactor(level - 1), `{level}`)
		end
		-- stacked with anything faster: still the floor
		assert(DenUpgrades.interval(1, 50) == T.minStrikeInterval)
		assert(T.minStrikeInterval >= 0.5, "the strike tick stays safe")
		for _, bad in { 0, -1, 0 / 0, math.huge } do
			assert(DenUpgrades.interval(1, bad) == 1, tostring(bad))
		end
	end,

	["Chest Luck: x1 at level 0, x1.5 at max"] = function()
		assert(DenUpgrades.luckFactor(0) == 1)
		local max = DenUpgrades.maxLevel("luck")
		assert(math.abs(DenUpgrades.luckFactor(max) - 1.5) < 1e-9)
	end,

	["an old save without the table, or a broken one, reads as level 0"] = function()
		for _, levels in { nil, 3, "x", {}, { loot = 0 / 0, speed = -2, luck = "a" } } do
			for _, id in DenUpgrades.IDS do
				assert(DenUpgrades.levelOf(levels, id) == 0, `{id} of {levels}`)
			end
		end
		assert(DenUpgrades.levelOf({ loot = 2.7 }, "loot") == 2)
		assert(DenUpgrades.levelOf({ luck = 999 }, "luck") == DenUpgrades.maxLevel("luck"))
		-- Income reads an old save as the plain chest room
		local old = state(nil)
		assert(Income.rollsPerHit(old) == 1)
		assert(Income.strikeInterval(old) == QuaisTuning.SmugglersDen.strikeInterval)
		assert(Income.strikeLuck(old) == 1)
	end,

	["they stack with the tree's plates and the rebirths' luck"] = function()
		local maxed = {
			loot = DenUpgrades.maxLevel("loot"),
			speed = DenUpgrades.maxLevel("speed"),
			luck = DenUpgrades.maxLevel("luck"),
		}
		local tree = { chance_contrebande_1 = true, coffres_argent_1 = true }
		local q = state(maxed, { arbre = tree, rebirths = 2 })
		local plain = state(nil, { arbre = tree, rebirths = 2 })
		assert(math.abs(Income.strikeLuck(q) / Income.strikeLuck(plain) - 1.5) < 1e-9)
		assert(Income.strikeLuck(plain) == 1.5 * Income.rebirthLuck(2))
		-- the tree's speed x the upgrade's x1/0.7, never under the floor
		local both = 1 / (1.1 * (1 + 6 / 14))
		assert(math.abs(Income.strikeInterval(q) - math.max(T.minStrikeInterval, both)) < 1e-9)
		local half = state({ speed = 3 }, { arbre = tree })
		assert(math.abs(Income.strikeInterval(half) - 1 / (1.1 * (1 + 3 / 14))) < 1e-9)
		assert(Income.rollsPerHit(q) == 1 + maxed.loot)
		-- the money of a hit stays fixed (rule 83)
		assert(BigNum.toNumber(Income.moneyPerStrike(q)) == QuaisTuning.SmugglersDen.moneyPerStrike)
	end,

	["prices: exponential, each level dearer, the three alike to start and to max"] = function()
		local function price(id: string, level: number): number
			local c = (T :: any)[id]
			return BigNum.toNumber(Pricing.upgradeCost(c.baseCost, c.costGrowth, level))
		end
		for _, id in DenUpgrades.IDS do
			local max = DenUpgrades.maxLevel(id)
			for level = 1, max - 1 do
				assert(price(id, level) > price(id, level - 1) * 1.3, `{id} {level}`)
			end
		end
		-- the first levels, and the whole way to the max, within x3 of each other
		local firstLow, firstHigh, allLow, allHigh = math.huge, 0, math.huge, 0
		for _, id in DenUpgrades.IDS do
			local first = price(id, 0)
			local all = 0
			for level = 0, DenUpgrades.maxLevel(id) - 1 do
				all += price(id, level)
			end
			firstLow, firstHigh = math.min(firstLow, first), math.max(firstHigh, first)
			allLow, allHigh = math.min(allLow, all), math.max(allHigh, all)
		end
		assert(firstHigh <= 3 * firstLow, `first levels {firstLow} to {firstHigh}`)
		assert(allHigh <= 3 * allLow, `to the max {allLow} to {allHigh}`)
	end,
}
