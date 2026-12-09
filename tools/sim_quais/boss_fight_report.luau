--!strict
-- Boss fight length per seed: `lune run tools/sim_quais/boss_fight_report`
-- (from the project root). For each seed 0..9, first life then the second
-- (one rebirth): seconds from the first fight start to the win, fights
-- started, hits dealt, and the share of the hp one hit takes at the first
-- fight. Used to check that a change of the hit rate keeps the fight length.
local QuaisSim = require("./simulate")

local POLICY = "achat le plus rentable"

local function median(values: { number }): number
	local sorted = table.clone(values)
	table.sort(sorted)
	local n = #sorted
	if n % 2 == 1 then
		return sorted[(n + 1) // 2]
	end
	return (sorted[n // 2] + sorted[n // 2 + 1]) / 2
end

for life = 1, 2 do
	local fights, attempts, hits = {}, {}, {}
	for seed = 0, 9 do
		local r = QuaisSim.run(POLICY, { seed = seed })
		if life == 2 then
			r = QuaisSim.run(POLICY, { seed = seed, rebirths = 1, carry = r.carry })
		end
		local seconds = if r.bossWon and r.timeline.boss
			then (r.minutes - r.timeline.boss) * 60
			else math.huge
		table.insert(fights, seconds)
		table.insert(attempts, r.bossAttempts)
		table.insert(hits, r.bossHits)
		print(
			string.format(
				"life %d seed %d: fight %.0f s, %d fight(s), %d hits, hit share %.2f %%",
				life,
				seed,
				seconds,
				r.bossAttempts,
				r.bossHits,
				r.bossHitShare * 100
			)
		)
	end
	print(
		string.format(
			"life %d: fight median %.0f s (min %.0f, max %.0f); fights median %.1f (max %d)",
			life,
			median(fights),
			math.min(table.unpack(fights)),
			math.max(table.unpack(fights)),
			median(attempts),
			math.max(table.unpack(attempts))
		)
	)
end
