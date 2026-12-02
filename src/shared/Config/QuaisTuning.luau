--!strict
-- Tuning of the zone "Les Quais": one sub-table per stage. Pure data. Prices
-- (stairs, button costs, roll cost, tree costs in ArbreLayout) are tuned with
-- the simulator tools/sim_quais/simulate.luau (record at the end of the file);
-- effect values are still the first draft.

local QuaisTuning = {
	-- The stairs of the zone: the 170 steps of the existing tower, bought one
	-- by one in money; stair n costs base x growth^(n - 1) (Pricing.stairCost).
	-- `roomSteps` is the number of steps a player must own to enter each room.
	-- A walk between two rooms lasts (steps between them) x walkSecondsPerStep
	-- at walking speed x1 (the Registre vitesse button divides it).
	Stairs = {
		base = 1,
		growth = 1.098,
		total = 170,
		roomSteps = {
			registre = 10,
			cale = 50,
			caisses = 90,
			arbre = 130,
			titres = 150,
			boss = 170,
		},
		walkSecondsPerStep = 0.5,
	},
	-- Stage 1, the Registre: three buttons paid in money. Level n of a button
	-- costs baseCost x costGrowth^n (money).
	Registre = {
		rendement = {
			maxLevel = 30,
			growth = 1.25, -- payout per tick = base x growth^level
			baseCost = 0.4,
			costGrowth = 1.63,
		},
		frequence = {
			maxLevel = 8,
			startInterval = 1, -- seconds at level 0
			step = 0.1, -- seconds removed per level
			minInterval = 0.2, -- floor, avoids one payout per frame
			baseCost = 1.6,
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
			baseCost = 128,
			costGrowth = 1.48,
		},
		vitesse = {
			maxLevel = 8,
			startInterval = 2.4, -- seconds between rolls at level 0
			step = 0.2, -- seconds removed per level
			minInterval = 0.8, -- floor
			baseCost = 156,
			costGrowth = 2.37,
		},
		rollCost = 38, -- money paid for one roll of the roulette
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

--[[ Re-tuned in Task 12, run of 2026-12-02: the stairs are the 170 steps of
the real tower (rooms at steps 10, 50, 90, 130, 150, 170; walks of 0.5 s per
step between two rooms; the player starts outside every room).
Simulator: tools/sim_quais/simulate.luau, policy "achat le plus rentable"
(greedy payback, the next stair bought first whenever affordable).

Why more than Stairs changed: with Stairs.base / growth alone no value reaches
the target. One step is now a small share of the money between two rooms, and
the policy buys the next step whenever it can, so the wallet never holds more
than one step's price: an upgrade is bought only once it is cheaper than one
step. Growth 1.06 to 1.12 (base 0.2 to 6) gives 100 to 220 min; growth 1.0 to
1.03 reaches the boss sooner but on the damage floor (3 attempts), skipping
rooms. So every money-priced button (Registre rendement and frequence, Titres
chance and vitesse, rollCost, the argent tree nodes) is x0.04 (/25), which puts
the upgrades back under the step prices. Registre vitesse is NOT scaled: walks
are longer now, and at /25 it maxes too early. Jetons prices, effect values,
level caps, the Boss and the Income numbers are unchanged.

Changed in Task 12 (old -> new):
- Stairs: base 18 -> 1, growth 1.78 -> 1.098; perRoom 5 -> roomSteps
  (10/50/90/130/150/170) and total 170; walkSeconds 20 (per room) ->
  walkSecondsPerStep 0.5. No cheap first flight: steps 1..10 cost 15.8 in all
  (about 16 s of the starting income of 1/s).
- Registre: rendement baseCost 10 -> 0.4, frequence baseCost 40 -> 1.6
  (vitesse unchanged: 20).
- Titres: chance baseCost 3200 -> 128, vitesse baseCost 3900 -> 156, rollCost
  950 -> 38.
- Tree (ArbreLayout): depart_argent 20000 -> 800, plus_argent_2 200000 ->
  8000 argent.

Final values:
- Stairs: base 1, growth 1.098 (stair 1 costs 1, stair 50 about 98, stair 90
  about 4.1e3, stair 130 about 1.7e5, stair 150 about 1.1e6, stair 170 about
  7.3e6).
- Registre: rendement 0.4 x 1.63^n, frequence 1.6 x 6.5^n, vitesse 20 x 3.1^n.
- Caisses (jetons): valeur 5 x 1.35^n, apparition 20 x 1.77^n, boost 14 x
  1.22^n.
- Titres: chance 128 x 1.48^n, vitesse 156 x 2.37^n, rollCost 38.
- Tree: depart_argent 800 and plus_argent_2 8000 argent; plus_coffres_1 150,
  chance_contrebande_1 60, plus_caisses_1 200, portee_ramassage_1 400,
  caisses_dorees_1 600 jetons.

Seed 0: boss beaten at 66.1 min, 1 attempt, 14 hits (7.5 % of the hp per hit).
Timeline (minute of the first arrival): registre 0.35, cale 3.0, caisses 20.4,
arbre 43.1, titres 54.4, boss 65.2, won 66.1.
Purchases: stairs 170, rendement 30/30 (max at 55.4 min, 84 % of the run),
frequence 8/8 (53.5, 81 %), vitesse 10/10 (58.5, 88 %), valeur 8/30,
apparition 2/12, boost 11/30, tree 3 nodes, titres chance 20/20 (54.4, 82 %),
titres vitesse 8/8 (54.4, 82 %), title rolls 30. Longest stretch without an
upgrade: 4.7 min.

Seeds 0..9: median 68.8 min, min 62.6, max 71.4; every seed wins in 1 attempt;
the registre is reached at 0.35 min; boss hit share min 7.3 %, median 7.6 %,
max 10.6 % (10 to 14 hits). Hits at the last stair bought 10 min or more
before the boss (stairs 149 to 155) vs at boss start: 42-50 vs 10-14.

Each button frozen at level 0, median minutes over the same seeds (base 68.8):
rendement no win in 4 h, frequence 97.1, vitesse 76.5, valeur 77.1,
apparition 69.4, boost 97.0, titres chance 71.2, titres vitesse 72.8.

Band observed (everything else fixed), every simulator test passing: with the
buttons at x0.04, Stairs.growth 1.096 to 1.100 (1.094: only 2 tree nodes
bought; 1.102: late upgrades no longer cut 5 hits); with growth 1.098, the
button factor 0.035 to 0.055 (0.06: apparition no longer useful). The band is
much narrower than in Task 9 (growth 1.75 to 1.81), and apparition is only
just useful (69.4 vs 68.8).
]]
