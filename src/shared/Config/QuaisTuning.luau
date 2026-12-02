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
		base = 18,
		growth = 1.78,
		perRoom = 5,
		walkSeconds = 20,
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
			baseCost = 20,
			costGrowth = 3.1,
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
			baseCost = 5,
			costGrowth = 1.35,
		},
		apparition = {
			maxLevel = 12,
			startInterval = 1.5, -- seconds at level 0
			step = 0.1, -- seconds removed per level
			minInterval = 0.3, -- floor
			baseCost = 20,
			costGrowth = 1.77,
		},
		boost = {
			maxLevel = 30,
			maxMultiplier = 7, -- money multiplier = 1 + (max - 1) x level / maxLevel
			baseCost = 14,
			costGrowth = 1.22,
		},
		baseMaxAlive = 5, -- crates alive at once, before the tree bonus
		-- studs from the character's root part to a crate it may pick up, before
		-- the tree's pickupRange bonus (world feel, not simulated)
		basePickupRange = 8,
		-- a golden crate (share set by the tree's goldenShare) is worth this
		-- many normal crates; the simulator never buys that node
		goldenMultiplier = 5,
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
			baseCost = 3200,
			costGrowth = 1.48,
		},
		vitesse = {
			maxLevel = 8,
			startInterval = 2.4, -- seconds between rolls at level 0
			step = 0.2, -- seconds removed per level
			minInterval = 0.8, -- floor
			baseCost = 3900,
			costGrowth = 2.37,
		},
		rollCost = 950, -- money paid for one roll of the roulette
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
		-- Ground attacks of the greybox (BossAttacks). World-feel placeholders,
		-- NOT simulated: the simulator only knows touchChance above.
		attackInterval = 2.5, -- seconds between two attacks
		telegraph = 1.2, -- seconds an attack is shown before it lands
		circleShare = 0.5, -- share of circles; the rest are rectangles
		circleRadius = 10, -- studs
		rectSize = { x = 40, z = 8 }, -- studs, long side along the local x
		aimJitter = 4, -- studs: the most an attack is aimed off the player
		hitRange = 12, -- studs from the root part to the boss centre for a sword hit
	},

	-- The server glue of the zone (QuaisServerLogic / QuaisService).
	Server = {
		snapshotInterval = 0.2, -- seconds between two snapshots (5 Hz)
		requestsPerSecond = 20, -- per player, all client methods together
		requestBurst = 30,
		baseWalkSpeed = 16, -- Humanoid.WalkSpeed at Registre vitesse level 0
		walkSpeedTolerance = 1e-3, -- WalkSpeed is a float32: closer than this is equal
		-- collision group of every character part: players pass through each
		-- other (spec, "les joueurs ... ne se gênent pas")
		collisionGroup = "QuaisPlayers",
		maxCatchUp = 5, -- seconds: a longer server frame counts as this long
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

--[[ Tuned in Task 9, run of 2026-12-02 (fix round 1: jetons valued by the
money they buy, roulette buttons valued over the horizon, all eight buttons
proven useful over 10 seeds)
Simulator: tools/sim_quais/simulate.luau, policy "achat le plus rentable"
(greedy payback). Changed in Task 9: Stairs (new), every baseCost/costGrowth
of Registre, Caisses and Titres, Titres.rollCost (new), Boss.hitInterval /
touchChance / restartDelay / reference (new), the tree costs in ArbreLayout.
Effect values and level caps are unchanged, except Stairs.walkSeconds (an
effect of the Registre vitesse button): 8 -> 20 s, because with 8 s walks the
speed button saved too little to be worth anything.

Final values:
- Stairs: base 18, growth 1.78, perRoom 5, walkSeconds 20.
- Registre: rendement 10 x 1.63^n, frequence 40 x 6.5^n, vitesse 20 x 3.1^n.
- Caisses (jetons): valeur 5 x 1.35^n, apparition 20 x 1.77^n, boost 14 x
  1.22^n.
- Titres: chance 3200 x 1.48^n, vitesse 3900 x 2.37^n, rollCost 950.
- Tree: depart_argent 20000 and plus_argent_2 200000 argent; plus_coffres_1
  150, chance_contrebande_1 60, plus_caisses_1 200, portee_ramassage_1 400,
  caisses_dorees_1 600 jetons.

Seed 0: boss beaten at 68.9 min, 1 attempt, 20 hits (5.1 % of the hp per hit).
Timeline (minute of the first arrival): registre 0, cale 4.8, caisses 15.6,
arbre 33.5, titres 51.0, boss 67.6, won 68.9.
Purchases: stairs 25, rendement 29/30, frequence 7/8, vitesse 10/10 (max at
58.8 min, 85 % of the run), valeur 13/30, apparition 4/12, boost 13/30, tree
4 nodes, titres chance 11/20, titres vitesse 6/8, title rolls 30. Longest
stretch without an upgrade: 4.1 min.

Seeds 0..9: median 70.3 min, min 63.2, max 74.8; every seed wins in 1 attempt;
boss hit share min 5.1 %, median 5.6 %, max 6.1 % (17 to 20 hits). Hits at
stair 23 vs at boss start: 26-34 vs 17-20.

Each button frozen at level 0, median minutes over the same seeds (base 70.3):
rendement no win in 4 h, frequence 90.5, vitesse 74.3, valeur 95.1,
apparition 77.9, boost 192.0, titres chance 76.3, titres vitesse 74.7.

Safe band observed for Stairs.growth (everything else fixed): 1.75 to 1.81
keeps every button useful (each frozen median above the base) and every seed
winning; 1.75 to 1.79 also keeps every button from maxing before 75 % of the
run. At 1.79 and above the player maxes the Registre before the boss, and the
hit share jumps from about 5-6 % to about 10-12 %.
]]
