--!strict
local BigNum = require("../src/shared/Core/BigNum")
local Income = require("../src/shared/Core/Income")
local QuaisTuning = require("../src/shared/Config/QuaisTuning")
local BossReference = require("../src/shared/Core/BossReference")

local function newState(): Income.PlayerQuaisState
	return {
		registre = { rendement = 0, frequence = 0, vitesse = 0 },
		caisses = { valeur = 0, apparition = 0, boost = 0 },
		cale = {},
		arbre = {},
		titres = { equipped = {}, chanceLevel = 0, vitesseLevel = 0 },
	}
end

local function num(a: BigNum.BigNum): number
	return BigNum.toNumber(a)
end

local function close(a: number, b: number): boolean
	return math.abs(a - b) <= 1e-9 * math.max(1, math.abs(b))
end

return {
	["multipliers multiply"] = function()
		assert(Income.multiplier({ 2, 3 }) == 6)
	end,
	["no multiplier gives one"] = function()
		assert(Income.multiplier({}) == 1)
	end,
	["multiplier ignores nan, zero, negative and infinite parts"] = function()
		assert(Income.multiplier({ 2, 0 / 0, 3 }) == 6)
		assert(Income.multiplier({ 2, 0, 3 }) == 6)
		assert(Income.multiplier({ 2, -5, 3 }) == 6)
		assert(Income.multiplier({ 2, math.huge, 3 }) == 6)
		assert(Income.multiplier({ 2, -math.huge, 3 }) == 6)
		assert(Income.multiplier({ 0, -1 }) == 1)
	end,
	["a rebirth multiplies the money by Rebirth.moneyMultiplier, once per rebirth"] = function()
		local x = QuaisTuning.Rebirth.moneyMultiplier
		assert(x == 10, tostring(x))
		assert(Income.rebirthMultiplier(nil) == 1)
		assert(Income.rebirthMultiplier(0) == 1)
		assert(Income.rebirthMultiplier(1) == x)
		assert(Income.rebirthMultiplier(2) == x * x)
		assert(Income.rebirthMultiplier(1.7) == x, "whole rebirths only")
		for _, bad in { -1, 0 / 0, math.huge, -math.huge, "2", {} } :: { any } do
			assert(Income.rebirthMultiplier(bad) == 1, tostring(bad))
		end
		local state = newState()
		local before = num(Income.perSecond(state, "cale"))
		state.rebirths = 1
		assert(close(num(Income.perSecond(state, "cale")), before * x))
		assert(Income.moneyMultiplier(state) == x)
	end,
	-- Target of zone 1 (2026-12-02): the zone at its max (the boss reference:
	-- every button and node at max, Registre income only) pays at least 1 M/s,
	-- and at least 10 M/s once maxed again after one rebirth.
	["the zone at its max pays 1 M/s, and 10 M/s after one rebirth"] = function()
		local maxed = BossReference.state()
		local income = num(Income.perSecond(maxed, nil))
		assert(income >= 1e6, `max income {income}/s`)
		local reborn = table.clone(maxed)
		reborn.rebirths = 1
		local after = num(Income.perSecond(reborn, nil))
		assert(after >= 1e7, `max income after one rebirth {after}/s`)
		assert(maxed.rebirths == nil, "the boss reference has no rebirth")
	end,
	["empty state gives the exact base income"] = function()
		local state = newState()
		assert(Income.moneyMultiplier(state) == 1)
		-- one payout per second at level 0: the game starts at 10 money per second
		assert(close(num(Income.perSecond(state, nil)), QuaisTuning.Income.baseTickMoney))
		assert(close(num(Income.perSecond(state, nil)), 10))
	end,
	["registre pays in every room including nil"] = function()
		local state = newState()
		for _, room in { "registre", "cale", "caisses", "arbre", "titres", "boss" } do
			assert(num(Income.perSecond(state, room :: any)) > 0, room)
		end
		assert(num(Income.perSecond(state, nil)) > 0)
	end,
	["cale adds income only in room cale"] = function()
		local state = newState()
		local base = num(Income.perSecond(state, nil))
		assert(close(num(Income.perSecond(state, "registre")), base))
		assert(close(num(Income.perSecond(state, "caisses")), base))
		-- 1 chest / 1 s x (10 x 0.5) = 5 extra
		local chest = QuaisTuning.Income.baseTickMoney * QuaisTuning.Income.caleChestMoneyFraction
		assert(close(num(Income.perSecond(state, "cale")), base + chest))
		assert(close(num(Income.perSecond(state, "cale")), base + 5))
	end,
	["tree chests increase the cale income"] = function()
		local state = newState()
		state.arbre = { plus_coffres_1 = true }
		-- 2 chests / 1 s x (10 x 0.5) = 10 extra
		assert(close(num(Income.perSecond(state, "cale")), 10 + 10))
	end,
	["caisses give jetons only in room caisses"] = function()
		local state = newState()
		assert(num(Income.jetonsPerSecond(state, "caisses")) > 0)
		-- level 0: one crate per 1.5 s, 1 jeton each
		assert(close(num(Income.jetonsPerSecond(state, "caisses")), 1 / 1.5))
		for _, room in { "registre", "cale", "arbre", "titres", "boss" } do
			assert(BigNum.isZero(Income.jetonsPerSecond(state, room :: any)), room)
		end
		assert(BigNum.isZero(Income.jetonsPerSecond(state, nil)))
	end,
	["titles scale the jetons"] = function()
		local state = newState()
		local base = num(Income.jetonsPerSecond(state, "caisses"))
		state.titres.equipped = { "arrimeur" }
		assert(close(num(Income.jetonsPerSecond(state, "caisses")), base * 1.25))
	end,
	["moneyMultiplier multiplies boost, arbre, titres and contraband"] = function()
		local state = newState()
		state.caisses.boost = 30 -- 7
		state.arbre = { depart_argent = true, plus_argent_2 = true } -- 3
		assert(close(Income.moneyMultiplier(state), 21))
		state.titres.equipped = { "docker" } -- 1.1
		assert(close(Income.moneyMultiplier(state), 21 * 1.1))
		state.cale = { commune = 10 } -- 1 + 0.1
		assert(close(Income.moneyMultiplier(state), 21 * 1.1 * 1.1))
	end,
	["contraband counts above the cap are clamped"] = function()
		local state = newState()
		state.cale = { legendaire = 3 }
		local atCap = Income.moneyMultiplier(state)
		state.cale = { legendaire = 1000 }
		assert(Income.moneyMultiplier(state) == atCap)
		assert(close(atCap, 1 + 3 * 0.5))
	end,
	["unknown contraband ids are ignored"] = function()
		local state = newState()
		state.cale = { fantome = 99 }
		assert(Income.moneyMultiplier(state) == 1)
	end,
	["hostile contraband counts never lower the multiplier"] = function()
		local state = newState()
		state.cale = { commune = -50, rare = 0 / 0 }
		assert(Income.moneyMultiplier(state) == 1)
	end,
	["higher levels increase income"] = function()
		local state = newState()
		local base = num(Income.perSecond(state, nil))
		state.registre.rendement = 5
		local better = num(Income.perSecond(state, nil))
		assert(better > base)
		state.registre.frequence = 3
		assert(num(Income.perSecond(state, nil)) > better)
	end,
	["perSecond is never negative or nan for hostile inputs"] = function()
		local state = newState()
		state.registre = { rendement = -5, frequence = -3, vitesse = 0 / 0 }
		state.caisses = { valeur = 0 / 0, apparition = -1, boost = 0 / 0 }
		state.cale = { commune = math.huge }
		for _, room in { "cale", "caisses" } do
			local income = Income.perSecond(state, room :: any)
			local jetons = Income.jetonsPerSecond(state, room :: any)
			for _, value in { num(income), num(jetons) } do
				assert(value == value and value >= 0, room)
			end
		end
		state.registre.rendement = 0 / 0
		local value = num(Income.perSecond(state, nil))
		assert(value == value and value >= 0)
	end,
	["a huge state stays a finite BigNum"] = function()
		local state = newState()
		state.registre = { rendement = 30, frequence = 8, vitesse = 10 }
		state.caisses = { valeur = 30, apparition = 12, boost = 30 }
		state.arbre = { depart_argent = true, plus_argent_2 = true }
		state.cale = { commune = 50, rare = 30, epique = 10, legendaire = 3 }
		local income = Income.perSecond(state, "cale")
		assert(income.m == income.m and income.m > 0 and income.m < 10)
		assert(income.e == income.e and math.abs(income.e) < 1000)
		assert(num(income) > 1000)
	end,
	["does not mutate the state"] = function()
		local state = newState()
		state.arbre = { depart_argent = true }
		state.cale = { commune = 5 }
		state.titres.equipped = { "docker" }
		Income.perSecond(state, "cale")
		Income.jetonsPerSecond(state, "caisses")
		Income.moneyMultiplier(state)
		assert(state.registre.rendement == 0 and state.caisses.boost == 0)
		assert(state.cale.commune == 5 and next(state.cale, "commune") == nil)
		assert(state.arbre.depart_argent == true and #state.titres.equipped == 1)
	end,
}
