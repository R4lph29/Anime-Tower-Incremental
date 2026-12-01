--!strict
local Cale = require("../src/shared/Core/Cale")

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

local function tally(seed: number, luck: number, rolls: number): { [string]: number }
	local rng = newRng(seed)
	local counts: { [string]: number } = {}
	for _ = 1, rolls do
		local id = Cale.rollContraband(rng, luck)
		if id then
			counts[id] = (counts[id] or 0) + 1
		end
	end
	return counts
end

return {
	["find count never exceeds the cap"] = function()
		local counts: { [string]: number } = {}
		for _ = 1, 500 do
			counts = Cale.applyFind(counts, "commune")
		end
		assert(counts.commune == Cale.contrabandCap("commune"))
		assert(counts.commune <= Cale.contrabandCap("commune"))
	end,

	["luck zero only returns known ids"] = function()
		local rng = newRng(1)
		for _ = 1, 200 do
			local id = Cale.rollContraband(rng, 0)
			assert(id == nil or Cale.contrabandCap(id) > 0)
		end
	end,

	["rare entries are rarer than common ones"] = function()
		local counts = tally(42, 1, 20000)
		local commune = counts.commune or 0
		local rare = counts.rare or 0
		local epique = counts.epique or 0
		assert(commune > rare, "commune must beat rare")
		assert(rare >= epique, "rare must not be rarer than epique")
		assert(commune > 19000)
	end,

	["luck raises rare hits"] = function()
		local base = tally(7, 1, 20000)
		local lucky = tally(7, 10, 20000)
		assert((lucky.rare or 0) > (base.rare or 0))
	end,

	["luck below 1 or NaN behaves as 1"] = function()
		local a = tally(5, 1, 5000)
		local b = tally(5, -3, 5000)
		local c = tally(5, 0 / 0, 5000)
		for id, n in a do
			assert(b[id] == n and c[id] == n)
		end
	end,

	["applyFind does not mutate its input"] = function()
		local input = { commune = 2 }
		local out = Cale.applyFind(input, "commune")
		assert(input.commune == 2)
		assert(out.commune == 3)
		assert(out ~= input)
	end,

	["applyFind ignores an unknown id"] = function()
		local input = { commune = 1 }
		local out = Cale.applyFind(input, "nope")
		assert(out.nope == nil)
		assert(out.commune == 1)
	end,

	["contrabandCap is 0 for an unknown id"] = function()
		assert(Cale.contrabandCap("nope") == 0)
		assert(Cale.contrabandCap("legendaire") == 3)
	end,
}
