--!strict
local TitleReel = require("../src/shared/Core/TitleReel")

local function newRng(seed: number)
	local state = seed % 4294967296
	return {
		NextNumber = function(_self: any): number
			state = (state * 1664525 + 1013904223) % 4294967296
			return state / 4294967296
		end,
	}
end

local POOL = {
	{ id = "docker", oneIn = 1 },
	{ id = "arrimeur", oneIn = 50 },
	{ id = "calfat", oneIn = 400 },
	{ id = "amiral_des_marees", oneIn = 100000 },
}

return {
	["the strip has a fixed length and stops on the server's result"] = function()
		for seed = 1, 40 do
			for _, entry in POOL do
				local plan = assert(TitleReel.plan(POOL, entry.id, newRng(seed)))
				assert(#plan.cards == TitleReel.CARDS)
				assert(plan.landing == TitleReel.LANDING)
				assert(plan.cards[plan.landing] == entry.id, "the landing card is the result")
				assert(plan.landing < #plan.cards, "cards follow the landing card")
			end
		end
	end,

	["every card is a title of the pool, and the strip is deterministic"] = function()
		local ids: { [string]: boolean } = {}
		for _, entry in POOL do
			ids[entry.id] = true
		end
		local a = assert(TitleReel.plan(POOL, "calfat", newRng(7)))
		local b = assert(TitleReel.plan(POOL, "calfat", newRng(7)))
		for i, card in a.cards do
			assert(ids[card], card)
			assert(b.cards[i] == card, "same seed, same strip")
		end
	end,

	["common titles fill more of the strip than rare ones"] = function()
		local counts: { [string]: number } = {}
		for seed = 1, 60 do
			local plan = assert(TitleReel.plan(POOL, "docker", newRng(seed)))
			for _, card in plan.cards do
				counts[card] = (counts[card] or 0) + 1
			end
		end
		assert(counts.docker > (counts.amiral_des_marees or 0))
	end,

	["a result outside the pool or an empty pool gives no plan"] = function()
		assert(TitleReel.plan(POOL, "nope", newRng(1)) == nil)
		assert(TitleReel.plan({}, "docker", newRng(1)) == nil)
	end,

	["the reel starts on the first card, stops exactly on the landing card in about 2.5 s"] = function()
		local plan = assert(TitleReel.plan(POOL, "docker", newRng(3)))
		assert(TitleReel.position(plan, 0) == 1)
		assert(TitleReel.position(plan, plan.duration) == plan.landing)
		assert(TitleReel.position(plan, plan.duration + 5) == plan.landing, "it stays")
		assert(TitleReel.position(plan, -1) == 1)
		assert(plan.duration >= 2 and plan.duration <= 3)
		assert(
			not TitleReel.done(plan, plan.duration - 0.01) and TitleReel.done(plan, plan.duration)
		)
	end,

	["the reel never goes back and slows down all along"] = function()
		local plan = assert(TitleReel.plan(POOL, "docker", newRng(3)))
		local step = 1 / 60
		local last = TitleReel.position(plan, 0)
		local lastSpeed = math.huge
		local t = step
		while t <= plan.duration + step do
			local here = TitleReel.position(plan, t)
			local speed = (here - last) / step
			assert(here >= last, "monotonic")
			assert(speed <= lastSpeed + 1e-9, `speeding up at t={t}`)
			last, lastSpeed = here, speed
			t += step
		end
	end,

	["ticks count the cards that cross the pointer, none while still"] = function()
		assert(TitleReel.ticks(1, 1) == 0)
		assert(TitleReel.ticks(1, 1.4) == 0)
		assert(TitleReel.ticks(1, 2) == 1)
		assert(TitleReel.ticks(1.4, 3.6) == 3)
		assert(TitleReel.ticks(5, 3) == 0)
		local plan = assert(TitleReel.plan(POOL, "docker", newRng(3)))
		local total, last = 0, 1
		for i = 1, 160 do
			local here = TitleReel.position(plan, i / 60)
			total += TitleReel.ticks(last, here)
			last = here
		end
		assert(total == plan.landing - 1, `{total} ticks`)
	end,

	["an auto roll's short reel lasts a second and still stops on the result"] = function()
		local plan = assert(TitleReel.plan(POOL, "arrimeur", newRng(5), TitleReel.AUTO_DURATION))
		assert(plan.duration == 1 and TitleReel.AUTO_DURATION < TitleReel.DURATION)
		assert(plan.cards[plan.landing] == "arrimeur")
		assert(
			TitleReel.position(plan, 1) == plan.landing
				and TitleReel.position(plan, 0.5) < plan.landing
		)
	end,

	["newTitles: what the owned list gained, nothing on the first snapshot"] = function()
		assert(#TitleReel.newTitles(nil, { "docker" }) == 0, "the first snapshot only learns")
		assert(#TitleReel.newTitles({ "docker" }, { "docker" }) == 0)
		local won = TitleReel.newTitles({ "docker" }, { "docker", "arrimeur", "calfat" })
		assert(#won == 2 and won[1] == "arrimeur" and won[2] == "calfat")
		assert(#TitleReel.newTitles({}, { "docker", "docker" }) == 1, "a repeat counts once")
		assert(#TitleReel.newTitles({ "docker" }, {}) == 0, "losing a title is not a win")
		for _, garbage in { 3, "x", true } :: { any } do
			assert(#TitleReel.newTitles({}, garbage) == 0)
		end
		assert(#TitleReel.newTitles({}, { 1, {}, "docker" }) == 1, "only strings count")
	end,

	-- rule 74: every automatic roll shows, a duplicate as well as a new title
	["autoRolled: a reel for each automatic roll, duplicates included"] = function()
		local ids, seen = TitleReel.autoRolled(nil, { autoRolls = 4, lastAuto = { "docker" } })
		assert(#ids == 0 and seen == 4, "the first snapshot only learns")
		ids, seen = TitleReel.autoRolled(4, { autoRolls = 4, lastAuto = { "docker" } })
		assert(#ids == 0 and seen == 4, "no new roll, no reel")
		-- the docker again, already owned: still a reel
		ids, seen = TitleReel.autoRolled(4, { autoRolls = 5, lastAuto = { "docker" } })
		assert(#ids == 1 and ids[1] == "docker" and seen == 5)
		-- a triple roll gives its three titles
		ids, seen =
			TitleReel.autoRolled(5, { autoRolls = 7, lastAuto = { "docker", "calfat", "docker" } })
		assert(#ids == 3 and ids[2] == "calfat" and seen == 7)
		-- a new session (the counter went down) only learns
		ids, seen = TitleReel.autoRolled(7, { autoRolls = 0, lastAuto = {} })
		assert(#ids == 0 and seen == 0)
		for _, garbage in
			{ nil, 3, "x", { autoRolls = 0 / 0 }, { autoRolls = -1 }, { autoRolls = "2" } } :: { any }
		do
			ids, seen = TitleReel.autoRolled(2, garbage)
			assert(#ids == 0 and seen == 2, "a malformed snapshot reads as no roll")
		end
		ids = TitleReel.autoRolled(2, { autoRolls = 3, lastAuto = { 1, "docker", {} } })
		assert(#ids == 1 and ids[1] == "docker", "only strings count")
	end,
}
