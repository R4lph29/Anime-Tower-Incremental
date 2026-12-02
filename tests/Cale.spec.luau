--!strict
-- The rules of a Cale (Core/Cale): the dig roll, the shiny roll, the counts
-- and their caps, the multipliers. Checked on the Cale of zone 1
-- (QuaisTuning.Cale) and on a small made-up definition, since every rule
-- reads the definition it is given.
local Cale = require("../src/shared/Core/Cale")
local QuaisTuning = require("../src/shared/Config/QuaisTuning")

type Finds = Cale.Finds

local DEF = QuaisTuning.Cale
local ITEMS = DEF.items

-- Lune has no global Random: a seeded LCG (Numerical Recipes constants) with
-- the same NextNumber() contract, uniform in [0, 1).
local function newRng(seed: number)
	local state = seed % 4294967296
	return {
		NextNumber = function(_self: any): number
			state = (state * 1664525 + 1013904223) % 4294967296
			return state / 4294967296
		end,
	}
end

-- Always returns the same number (0 makes every roll hit the rarest item).
local function constRng(value: number)
	return {
		NextNumber = function(_self: any): number
			return value
		end,
	}
end

local function empty(): Finds
	return { counts = {}, shiny = {} }
end

local function itemOf(id: string): QuaisTuning.CaleItem
	for _, item in ITEMS do
		if item.id == id then
			return item
		end
	end
	error("no item " .. id)
end

-- Every item at its cap; `shinyToo` puts every shiny at its cap as well.
local function allMaxed(shinyToo: boolean): Finds
	local finds = empty()
	for _, item in ITEMS do
		finds.counts[item.id] = item.cap
		if shinyToo then
			finds.shiny[item.id] = item.cap
		end
	end
	return finds
end

-- Items drawn over `digs` digs from `finds`, the finds never applied (so no
-- item ever reaches its cap).
local function tally(seed: number, luck: number, digs: number, finds: Finds?): { [string]: number }
	local rng = newRng(seed)
	local counts: { [string]: number } = {}
	for _ = 1, digs do
		local id = Cale.rollDig(DEF, rng, luck, finds or empty())
		if id then
			counts[id] = (counts[id] or 0) + 1
		end
	end
	return counts
end

local function close(a: number, b: number): boolean
	return math.abs(a - b) <= 1e-9 * math.max(1, math.abs(b))
end

-- a made-up Cale of two items: the rules know nothing but the definition
local TINY: QuaisTuning.CaleDef = {
	id = "tiny",
	digInterval = 2,
	moneyFraction = 1,
	items = {
		{ id = "sable", oneIn = 1, cap = 2, bonus = { money = 1 } },
		{ id = "ancre", oneIn = 10, cap = 1, bonus = { jetons = 4, luck = 2 } },
	},
	shiny = { oneIn = 4, factor = 3 },
}

return {
	-- rollDig ----------------------------------------------------------------
	["10 000 digs never push a count or a shiny past its cap"] = function()
		for _, luck in { 1, 1.5, 1e6 } do
			local rng = newRng(17)
			local finds = empty()
			for _ = 1, 10000 do
				local id = Cale.rollDig(DEF, rng, luck, finds)
				if id then
					finds = Cale.applyFind(DEF, finds, id, false)
				end
				for _, shiny in Cale.rollShiny(DEF, rng, finds) do
					finds = Cale.applyFind(DEF, finds, shiny, true)
				end
				for _, item in ITEMS do
					assert((finds.counts[item.id] or 0) <= item.cap, `{item.id} past its cap`)
					assert((finds.shiny[item.id] or 0) <= item.cap, `{item.id} shiny past its cap`)
				end
			end
			assert(finds.counts.clou == itemOf("clou").cap, "the common item reaches MAX")
		end
	end,

	["an item at MAX is never drawn: the next more common one takes its place"] = function()
		local finds = empty()
		-- an rng at 0 hits the rarest item that is not at MAX
		assert(Cale.rollDig(DEF, constRng(0), 1, finds) == "perle")
		finds.counts.perle = itemOf("perle").cap
		assert(Cale.rollDig(DEF, constRng(0), 1, finds) == "carte")
		finds.counts.carte = itemOf("carte").cap
		assert(Cale.rollDig(DEF, constRng(0), 1, finds) == "boussole_or")
		-- over many digs, an item at MAX never comes out
		finds = empty()
		finds.counts.piece = itemOf("piece").cap
		finds.counts.dent = itemOf("dent").cap
		local counts = tally(3, 1, 20000, finds)
		assert(counts.piece == nil and counts.dent == nil, "an item at MAX was drawn")
		assert((counts.clou or 0) > 0 and (counts.bouteille or 0) > 0)
	end,

	["the common item comes out at every dig while it is not at MAX"] = function()
		for _, value in { 0.5, 0.99, 0.999999 } do
			assert(Cale.rollDig(DEF, constRng(value), 1, empty()) == "clou", tostring(value))
		end
	end,

	["everything at MAX: the dig finds nothing, the shinies go on"] = function()
		local finds = allMaxed(false)
		for _, value in { 0, 0.3, 0.999999 } do
			assert(Cale.rollDig(DEF, constRng(value), 1, finds) == nil, tostring(value))
			assert(Cale.rollDig(DEF, constRng(value), math.huge, finds) == nil)
		end
		local shinies = Cale.rollShiny(DEF, constRng(0), finds)
		assert(#shinies == #ITEMS, "every found item may still turn shiny")
		local all = allMaxed(true)
		assert(#Cale.rollShiny(DEF, constRng(0), all) == 0, "every shiny at MAX")
		assert(Cale.maxed(DEF, all) == #ITEMS)
	end,

	["luck 0, -5 and NaN dig as luck 1"] = function()
		local base = tally(5, 1, 20000)
		for _, luck in { 0, -5, 0 / 0, -math.huge, 0.5 } do
			local other = tally(5, luck, 20000)
			for _, item in ITEMS do
				assert((other[item.id] or 0) == (base[item.id] or 0), `{luck}: {item.id}`)
			end
		end
	end,

	["more luck finds more rare items"] = function()
		local base = tally(7, 1, 20000)
		local lucky = tally(7, 10, 20000)
		for _, id in { "bouteille", "dent", "boussole" } do
			assert((lucky[id] or 0) > (base[id] or 0), id)
		end
		assert((base.clou or 0) > (base.piece or 0), "the common beats the next one")
		assert((base.piece or 0) > (base.bouteille or 0))
	end,

	["a huge luck still draws a valid item, never one at MAX"] = function()
		for _, luck in { math.huge, 1e300 } do
			assert(Cale.rollDig(DEF, constRng(0.999), luck, empty()) == "perle")
			local finds = empty()
			finds.counts.perle = 3
			assert(Cale.rollDig(DEF, constRng(0.999), luck, finds) == "carte")
		end
	end,

	["hostile finds never raise: garbage counts read as 0, too many as MAX"] = function()
		for _, finds in
			{ {}, { counts = "x", shiny = 5 }, { counts = { clou = 0 / 0 } } } :: { any }
		do
			assert(Cale.rollDig(DEF, constRng(0.5), 1, finds) == "clou")
			assert(#Cale.rollShiny(DEF, constRng(0), finds) == 0)
			assert(Cale.maxed(DEF, finds) == 0)
		end
		local over: any = { counts = { clou = 1e9, piece = -3 }, shiny = {} }
		assert(Cale.rollDig(DEF, constRng(0.5), 1, over) == nil, "clou over its cap is at MAX")
		assert(Cale.maxed(DEF, over) == 1)
	end,

	-- rollShiny --------------------------------------------------------------
	["a shiny is never rolled for an item never found"] = function()
		assert(#Cale.rollShiny(DEF, constRng(0), empty()) == 0)
		local finds = empty()
		finds.counts.dent = 1
		local shinies = Cale.rollShiny(DEF, constRng(0), finds)
		assert(#shinies == 1 and shinies[1] == "dent", "only the found item")
		finds.shiny.dent = itemOf("dent").cap
		assert(#Cale.rollShiny(DEF, constRng(0), finds) == 0, "its shiny at MAX")
	end,

	["a shiny comes out 1 in shiny.oneIn"] = function()
		local finds = empty()
		finds.counts.clou = 1
		local chance = 1 / DEF.shiny.oneIn
		assert(#Cale.rollShiny(DEF, constRng(chance * 0.99), finds) == 1)
		assert(#Cale.rollShiny(DEF, constRng(chance * 1.01), finds) == 0)
		local rng = newRng(9)
		local hits = 0
		for _ = 1, 100000 do
			hits += #Cale.rollShiny(DEF, rng, finds)
		end
		local expected = 100000 * chance
		assert(math.abs(hits - expected) < expected * 0.15, `{hits} vs {expected}`)
	end,

	-- applyFind --------------------------------------------------------------
	["applyFind adds one, never mutates its input"] = function()
		local input: Finds = { counts = { clou = 2 }, shiny = { clou = 1 } }
		local out = Cale.applyFind(DEF, input, "clou", false)
		assert(input.counts.clou == 2 and input.shiny.clou == 1, "input changed")
		assert(out ~= input and out.counts ~= input.counts and out.shiny ~= input.shiny)
		assert(out.counts.clou == 3 and out.shiny.clou == 1)
		local shiny = Cale.applyFind(DEF, out, "clou", true)
		assert(shiny.counts.clou == 3 and shiny.shiny.clou == 2)
		assert(out.shiny.clou == 1, "input changed")
	end,

	["applyFind stops at the cap, ignores unknown ids and a shiny never found"] = function()
		local finds = empty()
		for _ = 1, 500 do
			finds = Cale.applyFind(DEF, finds, "perle", false)
			finds = Cale.applyFind(DEF, finds, "perle", true)
		end
		assert(finds.counts.perle == 3 and finds.shiny.perle == 3)
		for _, id in { "nope", "commune", 3, {}, nil } :: { any } do
			local out = Cale.applyFind(DEF, finds, id, false)
			assert(out.counts.nope == nil and out.counts.perle == 3, tostring(id))
		end
		local out = Cale.applyFind(DEF, empty(), "carte", true)
		assert(out.shiny.carte == nil, "a shiny of an item never found")
		local over = Cale.applyFind(DEF, { counts = { clou = 1e9 }, shiny = {} }, "clou", false)
		assert(over.counts.clou == itemOf("clou").cap, "a hostile count comes back to the cap")
	end,

	-- multipliers -------------------------------------------------------------
	["multipliers: nothing found gives 1 everywhere"] = function()
		local m = Cale.multipliers(DEF, empty())
		assert(m.money == 1 and m.jetons == 1 and m.luck == 1)
	end,

	["multipliers: an item at MAX adds its bonus, half its count half its bonus"] = function()
		for _, item in ITEMS do
			local finds = empty()
			finds.counts[item.id] = item.cap
			local m = Cale.multipliers(DEF, finds)
			assert(close(m.money, 1 + (item.bonus.money or 0)), item.id .. " money")
			assert(close(m.jetons, 1 + (item.bonus.jetons or 0)), item.id .. " jetons")
			assert(close(m.luck, 1 + (item.bonus.luck or 0)), item.id .. " luck")
		end
		local clou = itemOf("clou")
		local half = empty()
		half.counts.clou = clou.cap / 2
		assert(close(Cale.multipliers(DEF, half).money, 1 + (clou.bonus.money :: number) / 2))
	end,

	["multipliers: the bonuses add up per currency"] = function()
		local finds = allMaxed(false)
		local money, jetons, luck = 1, 1, 1
		for _, item in ITEMS do
			money += item.bonus.money or 0
			jetons += item.bonus.jetons or 0
			luck += item.bonus.luck or 0
		end
		local m = Cale.multipliers(DEF, finds)
		assert(close(m.money, money) and close(m.jetons, jetons) and close(m.luck, luck))
	end,

	["multipliers: a shiny at MAX is worth shiny.factor times the item"] = function()
		local carte = itemOf("carte")
		local finds = empty()
		finds.counts.carte = carte.cap
		finds.shiny.carte = carte.cap
		local m = Cale.multipliers(DEF, finds)
		local factor = DEF.shiny.factor
		assert(close(m.money, 1 + (carte.bonus.money :: number) * (1 + factor)))
		assert(close(m.luck, 1 + (carte.bonus.luck :: number) * (1 + factor)))
	end,

	["multipliers: hostile counts are bounded, never below 1"] = function()
		local nan = 0 / 0
		local cases: { any } = {
			{ counts = { clou = -50, piece = nan, dent = "x" }, shiny = { clou = -1 } },
			{ counts = { fantome = 99 }, shiny = { fantome = 99 } },
			{ counts = "x", shiny = {} },
			{},
			"x",
		}
		for i, finds in cases do
			local m = Cale.multipliers(DEF, finds)
			assert(m.money == 1 and m.jetons == 1 and m.luck == 1, `case {i}`)
		end
		local huge = empty()
		huge.counts.perle = math.huge
		huge.shiny.perle = 1e300
		local m = Cale.multipliers(DEF, huge)
		local perle = itemOf("perle")
		local factor = DEF.shiny.factor
		assert(close(m.money, 1 + (perle.bonus.money :: number) * (1 + factor)), "capped")
		for _, value in { m.money, m.jetons, m.luck } do
			assert(value == value and value < math.huge)
		end
	end,

	["maxed counts the items at MAX"] = function()
		local finds = empty()
		assert(Cale.maxed(DEF, finds) == 0)
		finds.counts.clou = itemOf("clou").cap
		finds.counts.piece = itemOf("piece").cap - 1
		finds.shiny.dent = itemOf("dent").cap
		assert(Cale.maxed(DEF, finds) == 1)
	end,

	["digInterval: the definition's interval divided by the dig speed"] = function()
		assert(Cale.digInterval(DEF, 1) == DEF.digInterval)
		assert(close(Cale.digInterval(DEF, 1.25), DEF.digInterval / 1.25))
		assert(Cale.digInterval(TINY, 2) == 1)
		for _, bad in { 0, -2, 0 / 0, math.huge, "x" } :: { any } do
			assert(Cale.digInterval(DEF, bad) == DEF.digInterval, tostring(bad))
		end
	end,

	-- one model for every Cale --------------------------------------------------
	["the rules read the definition they are given"] = function()
		local finds = empty()
		assert(Cale.rollDig(TINY, constRng(0), 1, finds) == "ancre")
		assert(Cale.rollDig(TINY, constRng(0.5), 1, finds) == "sable")
		finds = Cale.applyFind(TINY, finds, "ancre", false)
		finds = Cale.applyFind(TINY, finds, "ancre", false)
		assert(finds.counts.ancre == 1, "cap 1")
		assert(Cale.applyFind(TINY, finds, "clou", false).counts.clou == nil, "not a tiny item")
		finds = Cale.applyFind(TINY, finds, "ancre", true)
		local m = Cale.multipliers(TINY, finds)
		assert(m.money == 1 and close(m.jetons, 1 + 4 * 4) and close(m.luck, 1 + 2 * 4))
		assert(Cale.maxed(TINY, finds) == 1)
		assert(#Cale.rollShiny(TINY, constRng(0.2), { counts = { sable = 1 }, shiny = {} }) == 1)
		assert(#Cale.rollShiny(TINY, constRng(0.3), { counts = { sable = 1 }, shiny = {} }) == 0)
	end,
}
