--!strict
-- Tuning of the zone "Les Quais": one sub-table per stage. Every number here
-- is a placeholder, tuned in the simulator (Task 9). Pure data.

local QuaisTuning = {
	-- Stage 1, the Registre: three buttons paid in money.
	Registre = {
		rendement = {
			maxLevel = 30,
			growth = 1.25, -- payout per tick = base x growth^level
			baseCost = 50,
			costGrowth = 1.35,
		},
		frequence = {
			maxLevel = 8,
			startInterval = 1, -- seconds at level 0
			step = 0.1, -- seconds removed per level
			minInterval = 0.2, -- floor, avoids one payout per frame
			baseCost = 200,
			costGrowth = 1.9,
		},
		vitesse = {
			maxLevel = 10,
			stepPerLevel = 0.1, -- multiplier = 1 + level x step
			cap = 2,
			baseCost = 150,
			costGrowth = 1.6,
		},
	},
	-- Stage 2, la Cale: chests that may hold one contraband each. Entries are
	-- ordered from the most common to the rarest; `oneIn` is the base odds
	-- (1/oneIn per opening) and `cap` the most a player can ever hold.
	Cale = {
		contraband = {
			{ id = "commune", oneIn = 1, cap = 50 },
			{ id = "rare", oneIn = 400, cap = 30 },
			{ id = "epique", oneIn = 6000, cap = 10 },
			{ id = "legendaire", oneIn = 100000, cap = 3 },
		},
	},
}

return QuaisTuning
