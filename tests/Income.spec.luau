--!strict
local BigNum = require("../src/shared/Core/BigNum")
local Income = require("../src/shared/Core/Income")
local QuaisTuning = require("../src/shared/Config/QuaisTuning")
local BossReference = require("../src/shared/Core/BossReference")
local Chests = require("../src/shared/Core/Chests")

local function newState(): Income.PlayerQuaisState
	return {
		registre = { rendement = 0, frequence = 0, vitesse = 0 },
		caisses = { valeur = 0, apparition = 0, boost = 0 },
		smugglersDen = { counts = {}, shiny = {} },
		arbre = {},
		titres = { equipped = {}, chanceLevel = 0, vitesseLevel = 0 },
	}
end

local DEN = QuaisTuning.SmugglersDen

local function capOf(id: string): number
	for _, item in DEN.items do
		if item.id == id then
			return item.cap
		end
	end
	error("no item " .. id)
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
		local before = num(Income.perSecond(state, "den"))
		state.rebirths = 1
		assert(close(num(Income.perSecond(state, "den")), before * x))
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
		for _, room in { "registre", "den", "caisses", "arbre", "titres", "boss" } do
			assert(num(Income.perSecond(state, room :: any)) > 0, room)
		end
		assert(num(Income.perSecond(state, nil)) > 0)
	end,
	["the Smugglers' Den adds the strike money only while striking in it"] = function()
		local state = newState()
		local base = num(Income.perSecond(state, nil))
		assert(close(num(Income.perSecond(state, "registre")), base))
		assert(
			close(num(Income.perSecond(state, "caisses", true)), base),
			"striking counts in the Smugglers' Den only"
		)
		assert(
			close(num(Income.perSecond(state, "den")), base),
			"in the Smugglers' Den, out of the square"
		)
		assert(close(num(Income.perSecond(state, "den", false)), base))
		-- 1 strike per strikeInterval x moneyPerStrike extra
		local strike = DEN.moneyPerStrike / DEN.strikeInterval
		assert(close(num(Income.perSecond(state, "den", true)), base + strike))
	end,
	-- rule 34 (docs/reference/RULES.md): a hit pays a fixed amount set by the
	-- room; only the tree's money plates, the items' money bonus and the
	-- rebirths raise it, never what the player earns
	["a strike pays the den's fixed moneyPerStrike, raised only by the tree, the items and the rebirths"] = function()
		local state = newState()
		assert(close(num(Income.moneyPerStrike(state)), DEN.moneyPerStrike))
		-- the Registre, the Caisses boost and the titles raise every other money
		-- income, not a strike
		local before = Income.moneyMultiplier(state)
		local payout = num(Income.perSecond(state, nil))
		state.registre.rendement = 40
		state.registre.frequence = 5
		state.caisses.boost = 30 -- x7
		state.titres.equipped = { "docker" } -- x1.1
		assert(num(Income.perSecond(state, nil)) > 100 * payout)
		assert(close(Income.moneyMultiplier(state), before * 7 * 1.1))
		assert(close(num(Income.moneyPerStrike(state)), DEN.moneyPerStrike))
		-- the tree's money plates
		state.arbre = { depart_argent = true, plus_argent_2 = true } -- 3
		assert(close(num(Income.moneyPerStrike(state)), DEN.moneyPerStrike * 3))
		-- the items' money bonus
		state.smugglersDen = { counts = { nail = capOf("nail") }, shiny = {} }
		local items = Chests.multipliers(DEN, state.smugglersDen).money
		assert(items > 1)
		assert(close(num(Income.moneyPerStrike(state)), DEN.moneyPerStrike * 3 * items))
		-- the rebirths
		state.rebirths = 2
		local rebirths = QuaisTuning.Rebirth.moneyMultiplier ^ 2
		assert(close(num(Income.moneyPerStrike(state)), DEN.moneyPerStrike * 3 * items * rebirths))
	end,
	["the tree's strike speed shortens the strike interval and raises the Smugglers' Den income"] = function()
		local state = newState()
		assert(Income.strikeInterval(state) == DEN.strikeInterval)
		state.arbre = { plus_coffres_1 = true }
		assert(close(Income.strikeInterval(state), DEN.strikeInterval / 1.25))
		-- 1.25 strikes per strikeInterval x moneyPerStrike extra
		local extra = 1.25 * DEN.moneyPerStrike / DEN.strikeInterval
		assert(close(num(Income.perSecond(state, "den", true)), 10 + extra))
	end,
	["caisses give jetons only in room caisses"] = function()
		local state = newState()
		assert(num(Income.jetonsPerSecond(state, "caisses")) > 0)
		-- level 0: one crate per 1.5 s, 1 jeton each
		assert(close(num(Income.jetonsPerSecond(state, "caisses")), 1 / 1.5))
		for _, room in { "registre", "den", "arbre", "titres", "boss" } do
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
	["the chests jetons multiplier scales the jetons, with the titles"] = function()
		local state = newState()
		local base = num(Income.jetonsPerSecond(state, "caisses"))
		assert(Income.jetonsMultiplier(state) == 1)
		state.smugglersDen.counts.compass = capOf("compass") -- jetons +0.25 at MAX
		local chests = Chests.multipliers(DEN, state.smugglersDen).jetons
		assert(chests > 1, "the compass raises the jetons")
		assert(close(Income.jetonsMultiplier(state), chests))
		assert(close(num(Income.jetonsPerSecond(state, "caisses")), base * chests))
		state.titres.equipped = { "arrimeur" }
		assert(close(Income.jetonsMultiplier(state), chests * 1.25))
		assert(close(num(Income.jetonsPerSecond(state, "caisses")), base * chests * 1.25))
		assert(BigNum.isZero(Income.jetonsPerSecond(state, "den")), "jetons only in the caisses")
	end,
	["moneyMultiplier multiplies boost, arbre, titres and the chests money"] = function()
		local state = newState()
		state.caisses.boost = 30 -- 7
		state.arbre = { depart_argent = true, plus_argent_2 = true } -- 3
		assert(close(Income.moneyMultiplier(state), 21))
		state.titres.equipped = { "docker" } -- 1.1
		assert(close(Income.moneyMultiplier(state), 21 * 1.1))
		state.smugglersDen.counts.nail = capOf("nail") -- money +0.3 at MAX
		local chests = Chests.multipliers(DEN, state.smugglersDen).money
		assert(close(chests, 1.3), tostring(chests))
		assert(close(Income.moneyMultiplier(state), 21 * 1.1 * chests))
	end,
	["chest counts above the cap are clamped"] = function()
		local state = newState()
		state.smugglersDen.counts.pearl = capOf("pearl")
		local atCap = Income.moneyMultiplier(state)
		state.smugglersDen.counts.pearl = 1000
		assert(Income.moneyMultiplier(state) == atCap)
		assert(close(atCap, Chests.multipliers(DEN, { counts = { pearl = 3 }, shiny = {} }).money))
		assert(atCap > 1)
	end,
	["unknown chest item ids are ignored"] = function()
		local state = newState()
		state.smugglersDen = { counts = { fantome = 99 }, shiny = { fantome = 99 } }
		assert(Income.moneyMultiplier(state) == 1 and Income.jetonsMultiplier(state) == 1)
	end,
	["hostile chest counts never lower the multipliers"] = function()
		local state = newState()
		for _, finds in
			{
				{ counts = { nail = -50, rope = 0 / 0 }, shiny = { hook = -1 } },
				{ commune = 10 }, -- the old shape: a bare count table
				{ counts = "x", shiny = 3 },
				{},
			} :: { any }
		do
			state.smugglersDen = finds
			assert(Income.moneyMultiplier(state) == 1)
			assert(Income.jetonsMultiplier(state) == 1)
		end
	end,
	["the boss reference holds Smugglers' Den counts a player can reach, within the caps"] = function()
		local reference = QuaisTuning.Boss.reference.smugglersDen
		local n = 0
		for id, count in reference do
			n += 1
			assert(count >= 0 and count <= capOf(id), id)
		end
		assert(n > 0, "the reference counts some chest items")
		local state = BossReference.state()
		for id, count in reference do
			assert(state.smugglersDen.counts[id] == count, id)
		end
		assert(next(state.smugglersDen.shiny) == nil, "no shiny in the reference")
		assert(
			close(
				Income.moneyMultiplier(state) / Chests.multipliers(DEN, state.smugglersDen).money,
				7 * (1.5 * 2 * 1.1 * 1.1) * 2 * 1.1
			),
			"the reference: boost x7, tree x3.63 (every plate), maitre_de_quai x2 and docker x1.1, then the chests"
		)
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
		state.smugglersDen = { counts = { nail = math.huge }, shiny = { nail = 0 / 0 } }
		state.arbre = { plus_coffres_1 = true }
		for _, room in { "den", "caisses" } do
			local income = Income.perSecond(state, room :: any, true)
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
		for _, item in DEN.items do
			state.smugglersDen.counts[item.id] = item.cap
			state.smugglersDen.shiny[item.id] = item.cap
		end
		local income = Income.perSecond(state, "den", true)
		assert(income.m == income.m and income.m > 0 and income.m < 10)
		assert(income.e == income.e and math.abs(income.e) < 1000)
		assert(num(income) > 1000)
	end,
	["does not mutate the state"] = function()
		local state = newState()
		state.arbre = { depart_argent = true }
		state.smugglersDen = { counts = { nail = 5 }, shiny = { nail = 1 } }
		state.titres.equipped = { "docker" }
		Income.perSecond(state, "den", true)
		Income.jetonsPerSecond(state, "caisses")
		Income.moneyMultiplier(state)
		Income.jetonsMultiplier(state)
		Income.moneyPerStrike(state)
		Income.strikeInterval(state)
		assert(state.registre.rendement == 0 and state.caisses.boost == 0)
		assert(
			state.smugglersDen.counts.nail == 5 and next(state.smugglersDen.counts, "nail") == nil
		)
		assert(state.smugglersDen.shiny.nail == 1 and next(state.smugglersDen.shiny, "nail") == nil)
		assert(state.arbre.depart_argent == true and #state.titres.equipped == 1)
	end,
}
