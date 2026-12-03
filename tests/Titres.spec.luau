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

local ALL =
	{ "docker", "arrimeur", "calfat", "maitre_de_quai", "capitaine_de_port", "amiral_des_marees" }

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

	["equip keeps at most two"] = function()
		local out = Titres.equip({ "docker", "arrimeur" }, "calfat", ALL)
		assert(#out == 2)
		assert(sameList(out, { "docker", "arrimeur" }))
	end,

	["equip appends an owned title"] = function()
		local out = Titres.equip({ "docker" }, "arrimeur", ALL)
		assert(sameList(out, { "docker", "arrimeur" }))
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
			assert(Titres.roll(rng, luck) == "amiral_des_marees")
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

	["effectsOf multiplies equipped effects and ignores unknown"] = function()
		local one = Titres.effectsOf({ "docker" })
		local two = Titres.effectsOf({ "docker", "amiral_des_marees", "nope" })
		local product = 1
		for _, id in { "docker", "amiral_des_marees" } do
			local fx = Titres.effectsOf({ id })
			product *= fx.moneyMult * fx.jetonsMult * fx.pickupSpeedMult
		end
		assert(one.moneyMult * one.jetonsMult * one.pickupSpeedMult > 1)
		local total = two.moneyMult * two.jetonsMult * two.pickupSpeedMult
		assert(math.abs(total - product) < 1e-9)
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
