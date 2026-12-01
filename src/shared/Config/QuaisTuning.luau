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
	-- Stage 3, les Caisses: crates to click, three buttons paid in Jetons de
	-- quai. baseCost/costGrowth are not used yet.
	Caisses = {
		valeur = {
			maxLevel = 30,
			baseJetons = 1, -- jetons per crate = baseJetons x growth^level
			growth = 1.15,
			baseCost = 10,
			costGrowth = 1.4,
		},
		apparition = {
			maxLevel = 12,
			startInterval = 1.5, -- seconds at level 0
			step = 0.1, -- seconds removed per level
			minInterval = 0.3, -- floor
			baseCost = 25,
			costGrowth = 1.8,
		},
		boost = {
			maxLevel = 30,
			maxMultiplier = 7, -- money multiplier = 1 + (max - 1) x level / maxLevel
			baseCost = 40,
			costGrowth = 1.5,
		},
		baseMaxAlive = 5, -- crates alive at once, before the tree bonus
	},
	-- Stage 5, les Titres: a roulette of titles, two buttons paid in money.
	-- `list` is ordered from the most common to the rarest; `oneIn` is the base
	-- odds per roll. Effect values are placeholders. baseCost/costGrowth are not
	-- used yet.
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
			baseCost = 100,
			costGrowth = 1.5,
		},
		vitesse = {
			maxLevel = 8,
			startInterval = 2.4, -- seconds between rolls at level 0
			step = 0.2, -- seconds removed per level
			minInterval = 0.8, -- floor
			baseCost = 150,
			costGrowth = 1.8,
		},
	},

	-- Stage 6, Capitaine Ronce (placeholders, tuned in Task 9).
	Boss = {
		incomeSeconds = 30, -- max hp = this many seconds of the maximum income
		damageFloorFraction = 0.02, -- smallest hit, as a fraction of max hp
		fullHitFraction = 0.15, -- hit at full income, as a fraction of max hp
		lives = 3,
	},

	-- Income of the zone (placeholders, tuned in Task 9).
	Income = {
		baseTickMoney = 1, -- money per Registre tick at rendement level 0
		caleChestInterval = 1.0, -- seconds between two chest openings in the Cale
		caleChestMoneyFraction = 0.5, -- money of one chest, as a fraction of one Registre payout
		-- Each find adds this to the contraband money multiplier (additive).
		contrabandBonusPerFind = { commune = 0.01, rare = 0.05, epique = 0.2, legendaire = 0.5 },
	},
}

return QuaisTuning
