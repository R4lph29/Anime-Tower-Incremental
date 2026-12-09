--!strict
local QuaisSim = require("../tools/sim_quais/simulate")
local QuaisTuning = require("../src/shared/Config/QuaisTuning")
local BigNum = require("../src/shared/Core/BigNum")
local Pricing = require("../src/shared/Core/Pricing")
local QuaisSession = require("../src/shared/Core/QuaisSession")

local POLICY = "achat le plus rentable"

-- The reference run is shared by several tests: the simulator is
-- deterministic, so running it once is enough (the determinism test runs it a
-- second time on purpose).
local cached: any = nil
local function reference(): any
	if cached == nil then
		cached = QuaisSim.run(POLICY)
	end
	return cached
end

local ROOM_ORDER = { "registre", "den", "caisses", "arbre", "titres", "boss" }

local function sameMap(a: { [string]: number }, b: { [string]: number }): boolean
	for k, v in a do
		if b[k] ~= v then
			return false
		end
	end
	for k, v in b do
		if a[k] ~= v then
			return false
		end
	end
	return true
end

-- Multi-seed checks: seeds 0..9, runs cached per frozen button ("" = none).
local SEEDS = 10
local NO_WIN = math.huge
local seedRuns: { [string]: { any } } = {}
local function runsWithout(button: string): { any }
	if seedRuns[button] == nil then
		local runs = {}
		for seed = 0, SEEDS - 1 do
			local options = if button == ""
				then { seed = seed }
				else { seed = seed, disable = { button } }
			table.insert(runs, QuaisSim.run(POLICY, options))
		end
		seedRuns[button] = runs
	end
	return seedRuns[button]
end

local function median(values: { number }): number
	local sorted = table.clone(values)
	table.sort(sorted)
	local n = #sorted
	return if n % 2 == 1 then sorted[(n + 1) / 2] else (sorted[n / 2] + sorted[n / 2 + 1]) / 2
end

-- Median minutes over the seeds; a run without a win counts as infinitely long.
local function medianMinutes(button: string): number
	local minutes = {}
	for _, r in runsWithout(button) do
		table.insert(minutes, if r.bossWon then r.minutes else NO_WIN)
	end
	return median(minutes)
end

local function usefulOverSeeds(button: string)
	local base = medianMinutes("")
	local frozen = medianMinutes(button)
	assert(
		frozen > base,
		`{button} frozen at 0: median {frozen} min vs {base} min with it (over {SEEDS} seeds)`
	)
end

local function slowerWithout(button: string)
	local base = reference()
	local r = QuaisSim.run(POLICY, { disable = { button } })
	assert(
		not r.bossWon or r.minutes > base.minutes,
		`{button} frozen at 0 should slow the run: {r.minutes} vs {base.minutes}`
	)
end

return {
	["a free player beats the zone in about 70 minutes"] = function()
		local r = reference()
		assert(r.bossWon)
		assert(r.minutes > 60 and r.minutes < 80, "got " .. tostring(r.minutes))
	end,

	["two runs are identical"] = function()
		local a = reference()
		local b = QuaisSim.run(POLICY)
		assert(a.minutes == b.minutes, "minutes differ")
		assert(a.bossWon == b.bossWon and a.bossAttempts == b.bossAttempts)
		assert(sameMap(a.timeline, b.timeline), "timeline differs")
		assert(sameMap(a.purchases, b.purchases), "purchases differ")
	end,

	["an unknown policy errors"] = function()
		local ok = pcall(QuaisSim.run, "acheter au hasard")
		assert(not ok)
	end,

	["every button is bought and every stair is climbed"] = function()
		local p = reference().purchases
		for _, button in { "rendement", "frequence", "vitesse", "valeur", "apparition", "boost" } do
			assert((p[button] or 0) >= 1, button .. " never bought")
		end
		assert((p.arbre or 0) >= 3, "arbre: " .. tostring(p.arbre))
		assert((p.titleRolls or 0) >= 1, "no title roll")
		assert(p.stairs == QuaisTuning.Stairs.total, "stairs: " .. tostring(p.stairs))
		assert(p.stairs == QuaisTuning.Stairs.roomSteps.boss, "the boss's landing is the last step")
	end,

	-- Simulator assumption: steps between two landings are worth nothing on
	-- their own, so the player saves for a whole flight and buys it at once.
	["stairs are bought one whole flight at a time"] = function()
		local r = reference()
		local stops = { 0 }
		for _, room in ROOM_ORDER do
			table.insert(stops, QuaisTuning.Stairs.roomSteps[room])
		end
		for k = 2, #stops do
			local first, last = stops[k - 1] + 1, stops[k]
			for index = first, last do
				assert(
					r.stairMinutes[index] == r.stairMinutes[last],
					`stair {index} bought apart from its flight {first}..{last}`
				)
			end
		end
	end,

	-- the first flight (10 steps) and the registre door are bought as soon as
	-- the starting income pays them, then the walk: 0.58 min on every seed with
	-- the 100 door at the 10 per second start (15.5 s flight + 10 s door + 5 s
	-- climb + 4 s walk into the room, see the records in QuaisTuning)
	["over 10 seeds the registre is reached as soon as its flight and door are paid"] = function()
		local Stairs = QuaisTuning.Stairs
		local steps = Stairs.roomSteps.registre
		local cost = QuaisTuning.Doors.registre
		for index = 1, steps do
			cost += BigNum.toNumber(Pricing.stairCost(index, Stairs.flights))
		end
		local seconds = cost / QuaisTuning.Income.baseTickMoney + steps * Stairs.walkSecondsPerStep
		local bound = (seconds + 10) / 60
		assert(bound <= 2.25, `the registre opens late by design: {bound} min`)
		for i, r in runsWithout("") do
			local minute = r.timeline.registre
			assert(minute ~= nil and minute <= bound, `seed {i - 1}: registre at minute {minute}`)
		end
	end,

	-- a door is bought as soon as its stair is owned and its price affordable;
	-- the room is entered only after
	["every room's door is bought at its stair, before the room is entered"] = function()
		local r = reference()
		for _, room in ROOM_ORDER do
			local door = r.doorMinutes[room]
			assert(door ~= nil, room .. " door never bought")
			local stair = r.stairMinutes[QuaisTuning.Stairs.roomSteps[room]]
			assert(door >= stair, `{room} door at {door} before its stair at {stair}`)
			assert(r.timeline[room] >= door, `{room} entered at {r.timeline[room]} before its door`)
			if QuaisTuning.Doors[room] == 0 then
				assert(door == stair, `free {room} door bought late: {door} vs {stair}`)
			end
		end
		assert(r.purchases.doors == #ROOM_ORDER)
	end,

	["rooms are reached in order"] = function()
		local timeline = reference().timeline
		local previous = -1
		for _, room in ROOM_ORDER do
			local minute = timeline[room]
			assert(minute ~= nil, room .. " never reached")
			assert(minute > previous, room .. " reached out of order")
			previous = minute
		end
	end,

	["no button is maxed before three quarters of the run"] = function()
		local r = reference()
		for button, minute in r.maxedAt do
			assert(minute >= 0.75 * r.minutes, `{button} maxed at minute {minute}`)
		end
	end,

	["something stays worth buying all along the run"] = function()
		local r = reference()
		assert(r.longestGap <= 10, "longest gap without an upgrade: " .. tostring(r.longestGap))
	end,

	["rendement matters"] = function()
		slowerWithout("rendement")
	end,

	["boost matters"] = function()
		slowerWithout("boost")
	end,

	["frequence matters"] = function()
		slowerWithout("frequence")
	end,

	["the boss is beatable"] = function()
		local r = reference()
		assert(r.bossWon)
		assert(r.bossAttempts >= 1)
	end,

	-- shares per second of fight: one sword hit per Boss.hitInterval, the
	-- button held (rule 76; 0.03 per hit of 4 s before 2026-12-04)
	["the free player hits the boss hard enough to win in a few attempts"] = function()
		local r = reference()
		local perSecond = r.bossHitShare / QuaisTuning.Boss.hitInterval
		assert(perSecond > 0.0075, "hp share a second at boss start: " .. tostring(perSecond))
		assert(r.bossAttempts <= 3, "attempts: " .. tostring(r.bossAttempts))
	end,

	-- Over the last ~10 minutes before the boss (mostly spent saving for the
	-- last stairs) the upgrades bought must cut the hits clearly. The reference
	-- is the last stair bought at least 10 minutes before the first fight.
	["over 10 seeds late upgrades cut the hits the boss needs"] = function()
		for i, r in runsWithout("") do
			local stair = 1
			for index, minute in r.stairMinutes do
				if minute <= r.timeline.boss - 10 then
					stair = math.max(stair, index)
				end
			end
			-- in seconds of fight (5 hits of 4 s before the auto-attack of rule 66)
			local every = QuaisTuning.Boss.hitInterval
			local secondsThen = math.ceil(1 / r.stairHitShares[stair]) * every
			local secondsNow = math.ceil(1 / r.bossHitShare) * every
			assert(
				secondsThen >= secondsNow + 20,
				`seed {i - 1}: {secondsThen} s of hits at stair {stair} vs {secondsNow} s at boss start`
			)
		end
	end,

	["over 10 seeds every run wins in 62 to 78 minutes on the median"] = function()
		for i, r in runsWithout("") do
			assert(r.bossWon, `seed {i - 1} never beats the boss`)
		end
		local m = medianMinutes("")
		assert(m >= 62 and m <= 78, "median minutes: " .. tostring(m))
	end,

	-- Target of zone 1 (2026-12-02): when the player reaches the boss, the
	-- money per second (Registre income, anywhere) is at least 1 M, on every seed.
	["over 10 seeds the money per second at the boss is at least 1 M"] = function()
		for i, r in runsWithout("") do
			assert(r.bossIncome >= 1e6, `seed {i - 1}: {r.bossIncome}/s at the boss`)
		end
	end,

	-- rule 76: a hit is exactly the money per second, no floor any more. The
	-- simulator's player still reaches the boss with hits big enough: under
	-- 200 hits a fight on every seed (the old floor's worst case), under 100
	-- on the median. A player far under the reference income would need many
	-- more, on purpose.
	["over 10 seeds no boss fight needs more than 200 hits"] = function()
		local share = 1 / 200
		local shares = {}
		for i, r in runsWithout("") do
			assert(r.bossHitShare > share, `seed {i - 1}: hit share {r.bossHitShare}`)
			table.insert(shares, r.bossHitShare)
		end
		assert(median(shares) > 2 * share, "median hit share: " .. tostring(median(shares)))
	end,

	["over 10 seeds rendement is useful"] = function()
		usefulOverSeeds("rendement")
	end,

	["over 10 seeds frequence is useful"] = function()
		usefulOverSeeds("frequence")
	end,

	["over 10 seeds vitesse is useful"] = function()
		usefulOverSeeds("vitesse")
	end,

	["over 10 seeds valeur is useful"] = function()
		usefulOverSeeds("valeur")
	end,

	["over 10 seeds apparition is useful"] = function()
		usefulOverSeeds("apparition")
	end,

	["over 10 seeds boost is useful"] = function()
		usefulOverSeeds("boost")
	end,

	["over 10 seeds titres chance is useful"] = function()
		usefulOverSeeds("titresChance")
	end,

	["over 10 seeds titres vitesse is useful"] = function()
		usefulOverSeeds("titresVitesse")
	end,

	["the boss reference titles exist and are reachable"] = function()
		local reference = QuaisTuning.Boss.reference
		-- one title worn (rule 84): the reference wears one
		assert(#reference.titles == QuaisTuning.Titres.maxEquipped)
		for _, id in reference.titles do
			local found = nil
			for _, entry in QuaisTuning.Titres.list do
				if entry.id == id then
					found = entry
				end
			end
			assert(found ~= nil, id .. " is not a title")
			assert(found.oneIn <= 600, id .. " is too rare for the reference")
		end
	end,

	-- the rebirth (spec docs/superpowers/specs/2026-12-02-rebirth-design.md):
	-- it is not meant to cost much (owner, 2026-12-08: about the next step's
	-- price, no saving up): on every seed the money held when the boss falls
	-- plus less than 10 seconds of den income pays the first one
	["the first rebirth is paid at the boss, within 10 s of the den, on every seed"] = function()
		local price = BigNum.toNumber(QuaisSession.rebirthPrice(0))
		for seed, r in runsWithout("") do
			assert(r.bossWon, `seed {seed - 1}: no win`)
			local wait = math.max(0, (price - r.moneyAtEnd) / r.bossIncomeDen)
			assert(wait <= 10, `seed {seed - 1}: {wait} s of den income after the boss`)
		end
	end,

	-- the second life: after one rebirth (income x10, the boss's hp unchanged:
	-- it is the zone's), starting from what the rebirth keeps (the titles; the
	-- chest room's finds and upgrades start again, rule 85), every seed beats
	-- the boss much faster than in its first life. It reaches the boss with
	-- far fewer chest finds, so its hits may be a little smaller than the
	-- first life's, never under 80 % of them
	["the second life beats the same boss on every seed, much faster, hits about as big"] = function()
		local first = runsWithout("")
		for i, r in first do
			local again = QuaisSim.run(POLICY, { seed = i - 1, rebirths = 1, carry = r.carry })
			assert(again.bossWon, `seed {i - 1}: the second life never beats the boss`)
			assert(
				again.minutes < r.minutes / 2,
				`seed {i - 1}: the second life is not much faster`
			)
			assert(
				again.bossHitShare + 1e-9 >= 0.8 * r.bossHitShare,
				`seed {i - 1}: a hit takes {again.bossHitShare} of the boss (first life {r.bossHitShare})`
			)
		end
	end,
}
