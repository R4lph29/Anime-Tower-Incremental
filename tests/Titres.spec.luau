--!strict
local Titres = require("../src/shared/Core/Titres")
local QuaisTuning = require("../src/shared/Config/QuaisTuning")

-- Lune has no global Random: a seeded LCG with the same NextNumber() contract.
local function newRng(seed: number)
	local state = seed % 4294967296
	return {
		NextNumber = function(_self: any): number
			state = (state * 1664525 + 1013904223) % 4294967296
			return state / 4294967296
		end,
	}
end

local function tally(seed: number, luck: number, rolls: number): { [string]: number }
	local rng = newRng(seed)
	local counts: { [string]: number } = {}
	for _ = 1, rolls do
		local id = Titres.roll(rng, luck)
		counts[id] = (counts[id] or 0) + 1
	end
	return counts
end

local ALL: { string } = {}
for _, entry in QuaisTuning.Titres.list do
	table.insert(ALL, entry.id)
end

local function sameList(a: { string }, b: { string }): boolean
	if #a ~= #b then
		return false
	end
	for i = 1, #a do
		if a[i] ~= b[i] then
			return false
		end
	end
	return true
end

return {
	["equip refuses a title not owned"] = function()
		local out = Titres.equip({}, "docker", {})
		assert(#out == 0)
	end,

	["one title is worn at a time (rule 84)"] = function()
		assert(QuaisTuning.Titres.maxEquipped == 1)
	end,

	["equip replaces the worn title, no full refusal (rule 84)"] = function()
		assert(sameList(Titres.equip({}, "docker", ALL), { "docker" }))
		assert(sameList(Titres.equip({ "docker" }, "arrimeur", ALL), { "arrimeur" }))
		assert(sameList(Titres.equip({ "arrimeur" }, "calfat", ALL), { "calfat" }))
	end,

	["an older list of two keeps only its first (rule 84)"] = function()
		assert(sameList(Titres.worn({ "docker", "arrimeur" }), { "docker" }))
		-- unknown ids and repeats are not worn
		assert(sameList(Titres.worn({ "nope", "docker", "docker" }), { "docker" }))
		assert(#Titres.worn({}) == 0)
		-- equipping over an old pair leaves the new title alone
		assert(sameList(Titres.equip({ "docker", "arrimeur" }, "calfat", ALL), { "calfat" }))
		-- refusing over an old pair still trims it to its first
		assert(sameList(Titres.equip({ "docker", "arrimeur" }, "nope", ALL), { "docker" }))
		-- only the first of an old pair counts in the effects
		local first = Titres.effectsOf({ "docker" })
		local pair = Titres.effectsOf({ "docker", "amiral_des_marees" })
		assert(pair.moneyMult == first.moneyMult and pair.jetonsMult == first.jetonsMult)
	end,

	["fill wears a new title only when nothing is worn"] = function()
		assert(sameList(Titres.fill({}, "docker", ALL), { "docker" }))
		assert(sameList(Titres.fill({ "docker" }, "arrimeur", ALL), { "docker" }))
		assert(#Titres.fill({}, "docker", {}) == 0, "not owned")
	end,

	["equip refuses already equipped and unknown ids"] = function()
		assert(sameList(Titres.equip({ "docker" }, "docker", ALL), { "docker" }))
		assert(#Titres.equip({}, "nope", { "nope" }) == 0)
	end,

	["equip does not mutate inputs"] = function()
		local equipped = { "docker" }
		local owned = { "docker", "arrimeur" }
		local out = Titres.equip(equipped, "arrimeur", owned)
		assert(#equipped == 1 and equipped[1] == "docker")
		assert(#owned == 2)
		assert(out ~= equipped)
		local same = Titres.equip(equipped, "nope", owned)
		assert(same ~= equipped)
	end,

	["roll never returns an unknown id"] = function()
		local known: { [string]: boolean } = {}
		for _, id in ALL do
			known[id] = true
		end
		local rng = newRng(7)
		for _ = 1, 2000 do
			local id = Titres.roll(rng, 1)
			assert(id ~= nil and known[id] == true)
		end
	end,

	["eighteen titles for zone 1, odds rising with the Common to Cosmic rarity (rule 65)"] = function()
		local TitleRarities = require("../src/shared/Config/TitleRarities")
		local list = QuaisTuning.Titres.list
		assert(#list >= 18, `{#list} titles`)
		assert(#TitleRarities.ladder == 8 and TitleRarities.ladder[1].name == "Common")
		assert(TitleRarities.ladder[8].name == "Cosmic")
		local ids: { [string]: boolean } = {}
		local lastOrder, lastOdds = 0, 0
		for _, entry in list do
			assert(not ids[entry.id], `{entry.id} twice`)
			ids[entry.id] = true
			local rarity = assert(TitleRarities.byName[entry.rarity], `{entry.id}: unknown rarity`)
			-- never a rarer tier before a more common one, and the odds only fall
			assert(rarity.order >= lastOrder, `{entry.id}: the ladder goes back`)
			assert(entry.oneIn > lastOdds or entry.oneIn == 1, `{entry.id}: odds do not fall`)
			lastOrder, lastOdds = rarity.order, entry.oneIn
		end
		assert(list[1].rarity == "Common" and list[#list].rarity == "Cosmic")
	end,

	["rare titles are rarer than common ones"] = function()
		local counts = tally(11, 1, 200000)
		local docker = counts.docker or 0
		local arrimeur = counts.arrimeur or 0
		local calfat = counts.calfat or 0
		assert(docker > arrimeur * 10)
		assert(arrimeur > calfat)
		assert(calfat >= (counts.amiral_des_marees or 0))
	end,

	["luck raises rare hits"] = function()
		local low = tally(5, 1, 100000)
		local high = tally(5, 4, 100000)
		assert((high.arrimeur or 0) > (low.arrimeur or 0) * 2)
	end,

	["NaN and negative luck equal luck 1"] = function()
		local base = tally(3, 1, 5000)
		local nan = tally(3, 0 / 0, 5000)
		local neg = tally(3, -5, 5000)
		for _, id in ALL do
			assert((nan[id] or 0) == (base[id] or 0))
			assert((neg[id] or 0) == (base[id] or 0))
		end
	end,

	["the roll itself has no luck cap: the cap of 4 is on the Chance button"] = function()
		local capped = tally(9, 4, 100000)
		local beyond = tally(9, 8, 100000)
		assert((beyond.maitre_de_quai or 0) > (capped.maitre_de_quai or 0))
		-- a huge luck still draws a known title: the rarest
		local rng = newRng(2)
		for _, luck in { math.huge, 1e300 } do
			assert(Titres.roll(rng, luck) == ALL[#ALL], "the rarest title")
		end
	end,

	["rollLuck: min(4, Chance button) x the chests luck, on top of the cap"] = function()
		assert(Titres.rollLuck(0, 1) == 1)
		assert(Titres.rollLuck(20, 1) == 4)
		assert(Titres.rollLuck(999, 1) == 4, "the button alone stops at 4")
		assert(Titres.rollLuck(20, 1.5) == 6, "the chests luck goes over the cap")
		assert(Titres.rollLuck(10, 2) == Titres.luckMultiplier(10) * 2)
		for _, bad in { 0 / 0, 0, -3, 0.5, math.huge, "2", {} } :: { any } do
			assert(Titres.rollLuck(20, bad) == 4, tostring(bad))
		end
	end,

	["effectsOf is neutral with nothing equipped"] = function()
		local fx = Titres.effectsOf({})
		assert(fx.moneyMult == 1 and fx.jetonsMult == 1 and fx.pickupSpeedMult == 1)
	end,

	["effectsOf gives the worn title's lines and ignores unknown"] = function()
		-- the product of a title's own lines, read from the table
		local function product(id: string, key: string): number
			local value = 1
			for _, line in Titres.lines(id) do
				if line.key == key then
					value *= line.value
				end
			end
			return value
		end
		local one = Titres.effectsOf({ "docker" })
		assert(one.moneyMult == product("docker", "moneyMult") and one.moneyMult > 1)
		assert(one.jetonsMult == product("docker", "jetonsMult") and one.pickupSpeedMult == 1)
		-- an unknown id is skipped: the first known one is worn
		local skip = Titres.effectsOf({ "nope", "arrimeur" })
		assert(skip.moneyMult == product("arrimeur", "moneyMult"))
		assert(skip.jetonsMult == product("arrimeur", "jetonsMult"))
		-- the money line comes first on every title that has lines
		for _, title in QuaisTuning.Titres.list do
			local lines = Titres.lines(title.id)
			assert(#lines >= 1 and lines[1].key == "moneyMult", title.id)
		end
	end,

	["lines: money first, then the small jetons line; effectsOf multiplies every line"] = function()
		local entry: any = nil
		for _, title in QuaisTuning.Titres.list do
			if title.id == "docker" then
				entry = title
			end
		end
		local saved = entry.lines
		entry.lines = {
			{ key = "moneyMult", value = 2 },
			{ key = "jetonsMult", value = 1.5 },
		}
		local ok, err = pcall(function()
			local lines = Titres.lines("docker")
			assert(#lines == 2 and lines[1].key == "moneyMult" and lines[2].key == "jetonsMult")
			assert(lines[1].value == 2 and lines[2].value == 1.5)
			local fx = Titres.effectsOf({ "docker" })
			assert(fx.moneyMult == 2 and fx.jetonsMult == 1.5 and fx.pickupSpeedMult == 1)
		end)
		entry.lines = saved
		assert(ok, err)
	end,

	["lines: an entry with only an effect reads as one line; unknown or broken give none"] = function()
		local one = Titres.lines("docker")
		assert(#one == 1 and one[1].key == "moneyMult")
		assert(#Titres.lines("nope") == 0)
		local entry: any = nil
		for _, title in QuaisTuning.Titres.list do
			if title.id == "docker" then
				entry = title
			end
		end
		local saved = entry.lines
		entry.lines = {
			{ key = "moneyMult", value = 2 },
			{ key = "bogus", value = 3 },
			{ key = "jetonsMult", value = 0 / 0 },
			{ key = "jetonsMult", value = -1 },
		}
		local ok, err = pcall(function()
			local lines = Titres.lines("docker")
			assert(#lines == 1 and lines[1].value == 2)
		end)
		entry.lines = saved
		assert(ok, err)
	end,

	["lines returns a fresh list: changing it never changes the table"] = function()
		local a = Titres.lines("docker")
		a[1].value = 999
		assert(Titres.lines("docker")[1].value ~= 999)
	end,

	["rollInterval exact values"] = function()
		assert(Titres.rollInterval(0) == 2.4)
		assert(Titres.rollInterval(8) == 0.8)
		assert(Titres.rollInterval(4) == 1.6)
		assert(Titres.rollInterval(99) == 0.8)
		assert(Titres.rollInterval(-3) == 2.4)
	end,

	["luckMultiplier caps at 4"] = function()
		assert(Titres.luckMultiplier(0) == 1)
		assert(Titres.luckMultiplier(20) == 4)
		assert(Titres.luckMultiplier(999) == 4)
		assert(Titres.luckMultiplier(-1) == 1)
	end,

	["maxLevel values"] = function()
		assert(Titres.maxLevel("chance") == 20)
		assert(Titres.maxLevel("vitesse") == 8)
	end,

	["ownedLuck: every title owned adds ownedLuckStep to the luck (rule 25)"] = function()
		local step = QuaisTuning.Titres.ownedLuckStep
		assert(step > 0)
		assert(Titres.ownedLuck(0) == 1 and Titres.ownedLuck(nil) == 1)
		assert(math.abs(Titres.ownedLuck(6) - (1 + 6 * step)) < 1e-12)
		assert(math.abs(Titres.ownedLuck(2.7) - (1 + 2 * step)) < 1e-12, "whole titles")
		for _, bad in { -1, 0 / 0, math.huge, "3" } :: { any } do
			assert(Titres.ownedLuck(bad) == 1, tostring(bad))
		end
		-- on top of the button and the chests' luck
		assert(math.abs(Titres.rollLuck(20, 1.5, 3) - 4 * 1.5 * (1 + 3 * step)) < 1e-12)
		assert(Titres.rollLuck(20, 1) == 4, "no title owned: no bonus")
	end,
}
