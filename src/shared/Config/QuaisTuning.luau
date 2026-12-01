--!strict
-- Tuning of the zone "Les Quais": one sub-table per stage. Pure data. Prices
-- (stairs, button costs, roll cost, tree costs in ArbreLayout) are tuned with
-- the simulator tools/sim_quais/simulate.luau (record at the end of the file);
-- effect values are still the first draft.

local QuaisTuning = {
	-- The stairs of the zone, paid in money: stair n costs base x growth^(n - 1).
	-- `perRoom` stairs lead from one room to the next (registre at stair 0,
	-- boss at stair 5 x 5 = 25). `walkSeconds` is the walk between two rooms at
	-- walking speed x1 (the Registre vitesse button divides it).
	Stairs = {
		base = 15,
		growth = 1.78,
		perRoom = 5,
		walkSeconds = 8,
	},
	-- Stage 1, the Registre: three buttons paid in money. Level n of a button
	-- costs baseCost x costGrowth^n (money).
	Registre = {
		rendement = {
			maxLevel = 30,
			growth = 1.25, -- payout per tick = base x growth^level
			baseCost = 10,
			costGrowth = 1.63,
		},
		frequence = {
			maxLevel = 8,
			startInterval = 1, -- seconds at level 0
			step = 0.1, -- seconds removed per level
			minInterval = 0.2, -- floor, avoids one payout per frame
			baseCost = 40,
			costGrowth = 6.5,
		},
		vitesse = {
			maxLevel = 10,
			stepPerLevel = 0.1, -- multiplier = 1 + level x step
			cap = 2,
			baseCost = 40,
			costGrowth = 3,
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
	-- Stage 3, les Caisses: crates to click, three buttons paid in Jetons de
	-- quai. Level n of a button costs baseCost x costGrowth^n (jetons).
	Caisses = {
		valeur = {
			maxLevel = 30,
			baseJetons = 1, -- jetons per crate = baseJetons x growth^level
			growth = 1.15,
			baseCost = 8,
			costGrowth = 1.29,
		},
		apparition = {
			maxLevel = 12,
			startInterval = 1.5, -- seconds at level 0
			step = 0.1, -- seconds removed per level
			minInterval = 0.3, -- floor
			baseCost = 15,
			costGrowth = 1.75,
		},
		boost = {
			maxLevel = 30,
			maxMultiplier = 7, -- money multiplier = 1 + (max - 1) x level / maxLevel
			baseCost = 10,
			costGrowth = 1.21,
		},
		baseMaxAlive = 5, -- crates alive at once, before the tree bonus
	},
	-- Stage 5, les Titres: a roulette of titles, two buttons paid in money
	-- (level n costs baseCost x costGrowth^n). `list` is ordered from the most
	-- common to the rarest; `oneIn` is the base odds per roll. Effect values are
	-- placeholders.
	Titres = {
		list = {
			{ id = "docker", oneIn = 1, effect = { key = "moneyMult", value = 1.1 } },
			{ id = "arrimeur", oneIn = 50, effect = { key = "jetonsMult", value = 1.25 } },
			{ id = "calfat", oneIn = 400, effect = { key = "pickupSpeedMult", value = 1.5 } },
			{ id = "maitre_de_quai", oneIn = 600, effect = { key = "moneyMult", value = 2 } },
			{
				id = "capitaine_de_port",
				oneIn = 5000,
				effect = { key = "jetonsMult", value = 2.5 },
			},
			{ id = "amiral_des_marees", oneIn = 100000, effect = { key = "moneyMult", value = 3 } },
		},
		chance = {
			maxLevel = 20,
			maxMultiplier = 4, -- luck multiplier = 1 + (max - 1) x level / maxLevel
			baseCost = 3000,
			costGrowth = 1.6,
		},
		vitesse = {
			maxLevel = 8,
			startInterval = 2.4, -- seconds between rolls at level 0
			step = 0.2, -- seconds removed per level
			minInterval = 0.8, -- floor
			baseCost = 5000,
			costGrowth = 3,
		},
		rollCost = 500, -- money paid for one roll of the roulette
	},

	-- Stage 6, Capitaine Ronce.
	Boss = {
		incomeSeconds = 30, -- max hp = this many seconds of the maximum income
		damageFloorFraction = 0.02, -- smallest hit, as a fraction of max hp
		fullHitFraction = 0.15, -- hit at full income, as a fraction of max hp
		lives = 3,
		hitInterval = 4, -- seconds between two sword hits of the player
		touchChance = 0.08, -- chance the boss touches the player, per hit
		restartDelay = 20, -- seconds before a lost fight starts again
		-- The most a player can REACH in the zone, which sets the boss hp: every
		-- button and tree node at its max, these two titles equipped (the best
		-- moneyMult among titles with oneIn <= 600) and these contraband counts,
		-- income of the Registre alone (only the Registre pays in the boss room).
		reference = {
			titles = { "maitre_de_quai", "docker" },
			contraband = { commune = 50, rare = 0, epique = 0, legendaire = 0 },
		},
	},

	-- Income of the zone.
	Income = {
		baseTickMoney = 1, -- money per Registre tick at rendement level 0
		caleChestInterval = 1.0, -- seconds between two chest openings in the Cale
		caleChestMoneyFraction = 0.5, -- money of one chest, as a fraction of one Registre payout
		-- Each find adds this to the contraband money multiplier (additive).
		contrabandBonusPerFind = { commune = 0.01, rare = 0.05, epique = 0.2, legendaire = 0.5 },
	},
}

return QuaisTuning

--[[ Tuned in Task 9, run of 2026-12-01 (retuned after the fix: reachable boss
reference, contraband luck from the tree only)
Simulator: tools/sim_quais/simulate.luau, policy "achat le plus rentable"
(greedy payback), seed 0. Changed: Stairs (new), every baseCost/costGrowth of
Registre, Caisses and Titres, Titres.rollCost (new), Boss.hitInterval /
touchChance / restartDelay / reference (new), the tree costs in ArbreLayout.
Effect values and level caps are unchanged.

Boss reference income (Registre only, everything at max, maitre_de_quai +
docker, 50 communes): about 2.8e5 per second, so the boss hp is about 8.4e6.

Result: boss beaten at 68.7 min in 1 attempt and 11 hits (9.2 % of the hp per
hit; first fight at 67.9 min). At stair 24 (59.8 min) a hit was still on the
2 % floor: the last upgrades and the maitre_de_quai title shorten the fight.
Over 30 other seeds: median 71.2 min, p10 58.6, p90 74.1; attempts median 1,
max 2; hits median 16, p90 29; hit share p10 3.6 %, median 6.6 %, p90 9.0 %.
Timeline (minute of the first arrival): registre 0, cale 4.3, caisses 13.2,
arbre 28.6, titres 45.0, boss 67.9, won 68.7.
Purchases: stairs 25, rendement 29/30, frequence 7/8, vitesse 9/10, valeur
29/30, apparition 12/12 (max at 62.5), boost 30/30 (max at 63.8), arbre 4
nodes, titres chance 12/20, titres vitesse 6/8, title rolls 30. Longest
stretch without an upgrade: 5.9 min.
Sensitivity: rendement frozen at 0 -> no win in 4 h; boost frozen -> 127.4
min; frequence frozen -> 83.9 min.
]]
