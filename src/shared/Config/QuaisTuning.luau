--!strict
-- Tuning of the zone "Les Quais": one sub-table per stage. Pure data. Prices
-- (stairs, button costs, roll cost, tree costs in ArbreLayout) are tuned with
-- the simulator tools/sim_quais/simulate.luau (record at the end of the file);
-- effect values are still the first draft.

--- One item of a Chests floor: found at a strike with odds 1 in `oneIn` (before luck),
--- held up to `cap` (its shiny version has its own count, up to the same cap).
--- `bonus` is what it adds at MAX to each currency's multiplier: money (every
--- money income), jetons (the jetons of the Caisses), luck (the luck of the
--- Titres roulette). Below MAX it gives bonus x count / cap (Core/Chests).
export type ChestItem = {
	id: string,
	oneIn: number,
	cap: number,
	bonus: { money: number?, jetons: number?, luck: number? },
}

--- Everything proper to one Chests floor, the floor that comes back in every
--- zone under its own name (zone 1: the Smugglers' Den): one strike (a hammer hit on its floating chest) every
--- `strikeInterval` seconds while the player stands in its square, paying a fixed `moneyPerStrike` (nothing raises it: rule 83); its items from the
--- most common to the rarest; the shiny version of a found item, 1 in
--- `shiny.oneIn` per strike, worth `shiny.factor` times the item's bonus. The
--- rules (Core/Chests) read a definition and nothing else: a new Chests floor
--- is a new definition. Its display name and item names live in QuaisText.
export type ChestsDef = {
	id: string,
	strikeInterval: number,
	moneyPerStrike: number,
	items: { ChestItem },
	shiny: { oneIn: number, factor: number },
}

local QuaisTuning = {
	-- The stairs of the zone: the first 88 steps of the existing tower (the
	-- boss room's landing is the last; the rebirth room lies behind the boss
	-- room, so no step after it), bought one by one in money. The tower is cut in flights, one per room, each ending
	-- on its room's landing (`to` = roomSteps of that room): stair n of a
	-- flight costs start x growth^(n - first of the flight), whole, 3 digits
	-- (Pricing.stairCost). Each flight starts above the door of the room it
	-- leaves (so that climbing past a floor before opening it is not the
	-- cheap path) and above its own last stair.
	-- Every 11th step is a landing block in a corner of the tower (steps 11,
	-- 22, ... 88): bought like any step, at the next price of the sequence.
	-- `roomSteps` is the number of steps a player must own to enter each room:
	-- the landing in front of its door.
	-- Climbing a flight lasts (its steps) x walkSecondsPerStep at walking speed
	-- x1 (the Registre vitesse button divides it); a room already reached is
	-- gone back to by teleport (the simulator's model, see its header).
	Stairs = {
		flights = {
			{ to = 11, start = 10, growth = 1.0832 },
			{ to = 22, start = 125, growth = 1.016 },
			{ to = 44, start = 3000, growth = 1.25 },
			{ to = 55, start = 330000, growth = 1.02 },
			{ to = 77, start = 4000000, growth = 1.075 },
			{ to = 88, start = 300000000, growth = 1.02 },
		},
		total = 88,
		roomSteps = {
			registre = 11,
			den = 22, -- the room E02 of the tower (was 55, E05)
			caisses = 44, -- the room E04 of the tower (was a grey room at 121)
			arbre = 55, -- the room E05 of the tower (was a grey room at 132)
			titres = 77, -- the room E07 of the tower (was a grey room at 165)
			boss = 88, -- the room E06 of the tower (was a grey room at 187)
		},
		walkSecondsPerStep = 0.5,
		-- A player who falls off the stairs is put back on the step he fell
		-- from (Core/QuaisFall). Studs.
		fall = {
			drop = 7, -- below the safe spot by more than this: put back (3 steps)
			radius = 70, -- farther from the safe spot than this: not a fall
			margin = 1, -- extra footprint around a step that still counts as on it
			below = 1.5, -- how far under a step's top a root part still stands on it
			above = 7, -- how far over a step's top (a jump)
			stand = 3, -- root part height above the step's top when standing
		},
	},
	-- The door of each room, on its landing: money paid once, after the room's
	-- steps (Stairs.roomSteps) are owned. A room is entered only through its
	-- open door (QuaisSession.buyDoor). Every door has a price, shown on it.
	-- DoorConfig reads the registre's.
	Doors = {
		registre = 100,
		den = 2500,
		caisses = 90000,
		arbre = 3500000,
		titres = 50000000,
		boss = 150000000,
	},
	-- Rebirth (spec docs/superpowers/specs/2026-12-02-rebirth-design.md). Each
	-- rebirth multiplies every money income by moneyMultiplier
	-- (Income.moneyMultiplier), so that the zone redone to the max after one
	-- rebirth pays 10 times as much. Paid in money: rebirth n (counted from 0)
	-- costs price x priceGrowth^n, rounded like every price of the zone
	-- (Pricing.upgradeCost, QuaisSession.rebirthPrice). priceGrowth follows the
	-- money multiplier, so each rebirth asks for the same time of play.
	Rebirth = {
		moneyMultiplier = 10,
		-- crates (the zone's game-loop resource) x this per rebirth
		-- (docs/reference/RULES.md rule 15), all of it on each crate's value
		-- (rule 88, Caisses.crateWorth): never more crates on the ground
		cratesMultiplier = 3,
		-- chest room (rule 83): each rebirth raises the strike luck, linear and
		-- capped (Income.rebirthLuck): luck x min(1 + luckPerRebirth x rebirths,
		-- luckCap). The money of a hit and the strike speed are not touched.
		luckPerRebirth = 0.25,
		luckCap = 3,
		-- the first rebirth: paid at the boss (run of 2026-12-05 (3) below)
		price = 373000000, -- the next step's price (stair 89 = 300M x 1.02^11), 2026-12-08
		priceGrowth = 10,
	},
	-- The next zone (rule 67, 2026-12-04): its stairs start in the rebirth room,
	-- shut behind a sign until it is built. Its first step costs zone 1's last
	-- step (Pricing.stairCost(Stairs.total)) times priceMultiplier: each zone
	-- costs about x10 more, the jump a rebirth pays for (rules 15 to 18).
	NextZone = {
		name = "Zone 2",
		priceMultiplier = 10,
	},
	-- Stage 1, the Registre: three buttons paid in money. Level n of a button
	-- costs baseCost x costGrowth^n (money). The first level of each costs 25
	-- and every level clearly more than the last (rules 91 and 91b: no more
	-- 1, 1, 2, 2 ... spam; Yield has half the levels it had, each worth two
	-- of the old ones, x1.156), no cooldown. Each price grows faster than what
	-- the level adds (rendement: cost x1.386 for income x1.156), so
	-- the Registre alone hits a wall and each new room's income buys a new
	-- batch. The three are priced alike at the same share of their levels
	-- (within x3, pinned by tests/RegistreTuning.spec), so the choice is real;
	-- none is maxed when the boss is reached (run of 2026-12-04, the Registre).
	Registre = {
		rendement = {
			maxLevel = 55,
			growth = 1.155625, -- payout per tick = base x growth^level (1.075^2; x2850 at max)
			baseCost = 25,
			costGrowth = 1.386,
		},
		frequence = {
			maxLevel = 40,
			startInterval = 1, -- seconds at level 0
			step = 0.02, -- seconds removed per level
			minInterval = 0.2, -- floor, avoids one payout per frame
			baseCost = 25,
			costGrowth = 1.572,
		},
		vitesse = {
			maxLevel = 10,
			stepPerLevel = 0.1, -- multiplier = 1 + level x step
			cap = 2,
			baseCost = 25,
			costGrowth = 5.94,
		},
	},
	-- Stage 2, the Smugglers' Den, the Chests floor of zone 1 (a ChestsDef, see
	-- the type above): the player
	-- hits the floating chest on his own while he stands in the square. Odds and
	-- shiny are set by the simulator (run of 2026-12-03 below): the five most
	-- common items reach MAX in the first pass of the zone, the rarer ones are
	-- for the returns. moneyPerStrike is the design's fixed amount (rule 34); the
	-- money bonuses at MAX were raised to make up for it (run of 2026-12-05 (6)
	-- below). Caps and the other bonuses are the design's (the money ones grow
	-- with rarity, the Midnight Pearl is the strongest in every currency).
	SmugglersDen = {
		id = "quais",
		strikeInterval = 1, -- seconds between two strikes, before the tree's strikeSpeed
		-- money of one strike (Income.moneyPerStrike): fixed for good (rule 83), the
		-- tree, the rebirths, the items and the Registre's levels do not raise it
		moneyPerStrike = 100,
		items = {
			{ id = "nail", oneIn = 1, cap = 50, bonus = { money = 0.3 } },
			{ id = "rope", oneIn = 4, cap = 40, bonus = { money = 0.5 } },
			{ id = "salt", oneIn = 10, cap = 30, bonus = { luck = 0.25 } },
			{ id = "hook", oneIn = 25, cap = 25, bonus = { money = 0.7 } },
			{ id = "compass", oneIn = 45, cap = 20, bonus = { jetons = 0.25 } },
			{ id = "spyglass", oneIn = 250, cap = 15, bonus = { money = 1, jetons = 0.5 } },
			{ id = "spice", oneIn = 1000, cap = 10, bonus = { money = 1.5, luck = 0.5 } },
			{ id = "ring", oneIn = 5000, cap = 6, bonus = { money = 2.5, jetons = 1 } },
			{
				id = "map",
				oneIn = 25000,
				cap = 4,
				bonus = { money = 3.5, jetons = 1.5, luck = 1 },
			},
			{
				id = "pearl",
				oneIn = 150000,
				cap = 3,
				bonus = { money = 5, jetons = 3, luck = 2 },
			},
		},
		shiny = { oneIn = 1500, factor = 2 },
	} :: ChestsDef,
	-- The chest room's 3 upgrades (rule 87, reference 99: more, faster, luck),
	-- bought with money standing in the den like the Registre's buttons. Level
	-- n costs baseCost x costGrowth^n (Pricing.upgradeCost). The three are
	-- priced alike: their first levels within x3 of each other, and maxing each
	-- costs about the same (44 to 91 M), so the player chooses. They stack with
	-- the tree's strike plates and the rebirths' luck (Income.strikeInterval,
	-- Income.strikeLuck, Income.rollsPerHit); a rebirth resets them (rule 85).
	-- Small on purpose (rule 101, 2026-12-04: "nothing abusive, the upgrade
	-- tree is the big lever"): +2 rolls, 0.7 s, x1.5 at max (they were +5
	-- rolls, 0.5 s, x3). Pure rules in Core/DenUpgrades.
	DenUpgrades = {
		-- the strike interval never goes under this, whatever stacks (the
		-- server's strike loop stays at most 2 strikes a tick)
		minStrikeInterval = 0.5,
		-- More Loot: rolls of the chest per hit = 1 + rollsPerLevel x level;
		-- 3 at max (150K, then 75M: the strongest, so its last level is dear)
		loot = { maxLevel = 2, rollsPerLevel = 1, baseCost = 150000, costGrowth = 500 },
		-- Faster Hits: the hit speed x (1 + speedPerLevel x level); x(1 + 6/14)
		-- = x1/0.7 at max (1 s -> 0.7 s on its own: 0.93, 0.88, 0.82, 0.78,
		-- 0.74, 0.7 s), more with the tree's plates, down to the floor above
		speed = { maxLevel = 6, speedPerLevel = 1 / 14, baseCost = 60000, costGrowth = 3.5 },
		-- Chest Luck: the luck of the rolls x (1 + luckPerLevel x level); x1.5 at max
		luck = { maxLevel = 10, luckPerLevel = 0.05, baseCost = 60000, costGrowth = 2.1 },
	},
	-- Stage 3, les Caisses: crates to click, three buttons paid in Jetons de
	-- quai. Level n of a button costs baseCost x costGrowth^n (jetons). Rule
	-- 89: Crate Value shows a bigger whole number at each level (3, 4, 5, 7,
	-- 9, 11 ... 7860 at 30) and its prices climb harder (x1.55 a level for a
	-- value x1.3); the jetons prices of the three buttons and of the tree's
	-- jetons plates were scaled to the bigger income (run of 2026-12-04 (3)).
	Caisses = {
		valeur = {
			maxLevel = 30,
			baseJetons = 3, -- jetons per crate = baseJetons x growth^level
			growth = 1.3,
			baseCost = 15,
			costGrowth = 1.55,
		},
		apparition = {
			maxLevel = 12,
			startInterval = 1.5, -- seconds at level 0
			step = 0.1, -- seconds removed per level
			minInterval = 0.3, -- floor
			baseCost = 9,
			costGrowth = 2.75,
		},
		boost = {
			maxLevel = 30,
			maxMultiplier = 7, -- money multiplier = 1 + (max - 1) x level / maxLevel
			baseCost = 42,
			costGrowth = 1.365,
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
	-- common to the rarest; `oneIn` is the base odds per roll and `rarity` the
	-- tier of the Common to Cosmic ladder (Config/TitleRarities): the odds fall
	-- with the rarity. Eighteen titles for zone 1 (rule 65, 2026-12-04; the six
	-- first ones kept their ids, odds and effects). Effect values are
	-- placeholders.
	Titres = {
		list = {
			{
				id = "docker",
				rarity = "Common",
				oneIn = 1,
				effect = { key = "moneyMult", value = 1.7 },
			},
			{
				id = "cordier",
				rarity = "Common",
				oneIn = 4,
				lines = {
					{ key = "moneyMult", value = 2.2 },
					{ key = "jetonsMult", value = 1.3 },
				},
			},
			{
				id = "mousse",
				rarity = "Uncommon",
				oneIn = 7,
				lines = {
					{ key = "moneyMult", value = 2.4 },
					{ key = "jetonsMult", value = 1.4 },
				},
			},
			{
				id = "pecheur",
				rarity = "Uncommon",
				oneIn = 12,
				lines = {
					{ key = "moneyMult", value = 2.7 },
					{ key = "jetonsMult", value = 1.5 },
				},
			},
			{
				id = "arrimeur",
				rarity = "Uncommon",
				oneIn = 40,
				lines = {
					{ key = "moneyMult", value = 3.3 },
					{ key = "jetonsMult", value = 1.8 },
				},
			},
			{
				id = "sondeur",
				rarity = "Rare",
				oneIn = 80,
				lines = {
					{ key = "moneyMult", value = 3.7 },
					{ key = "jetonsMult", value = 2.0 },
				},
			},
			{
				id = "calfat",
				rarity = "Rare",
				oneIn = 150,
				lines = {
					{ key = "moneyMult", value = 4.2 },
					{ key = "jetonsMult", value = 2.2 },
				},
			},
			{
				id = "maitre_de_quai",
				rarity = "Rare",
				oneIn = 500,
				lines = {
					{ key = "moneyMult", value = 5.2 },
					{ key = "jetonsMult", value = 2.5 },
				},
			},
			{
				id = "pilote",
				rarity = "Epic",
				oneIn = 1000,
				lines = {
					{ key = "moneyMult", value = 5.9 },
					{ key = "jetonsMult", value = 2.8 },
				},
			},
			{
				id = "capitaine_de_port",
				rarity = "Epic",
				oneIn = 2000,
				lines = {
					{ key = "moneyMult", value = 6.7 },
					{ key = "jetonsMult", value = 3.1 },
				},
			},
			{
				id = "gardien_du_phare",
				rarity = "Epic",
				oneIn = 10000,
				lines = {
					{ key = "moneyMult", value = 8.9 },
					{ key = "jetonsMult", value = 3.8 },
				},
			},
			{
				id = "maitre_contrebandier",
				rarity = "Legendary",
				oneIn = 25000,
				lines = {
					{ key = "moneyMult", value = 10.5 },
					{ key = "jetonsMult", value = 4.3 },
				},
			},
			{
				id = "chasseur_de_kraken",
				rarity = "Legendary",
				oneIn = 50000,
				lines = {
					{ key = "moneyMult", value = 11.9 },
					{ key = "jetonsMult", value = 4.7 },
				},
			},
			{
				id = "amiral_des_marees",
				rarity = "Legendary",
				oneIn = 250000,
				lines = {
					{ key = "moneyMult", value = 15.9 },
					{ key = "jetonsMult", value = 5.9 },
				},
			},
			{
				id = "souverain_des_mers",
				rarity = "Mythic",
				oneIn = 500000,
				lines = {
					{ key = "moneyMult", value = 18 },
					{ key = "jetonsMult", value = 6.5 },
				},
			},
			{
				id = "capitaine_fantome",
				rarity = "Mythic",
				oneIn = 1000000,
				lines = {
					{ key = "moneyMult", value = 20.4 },
					{ key = "jetonsMult", value = 7.1 },
				},
			},
			{
				id = "oracle_de_la_perle",
				rarity = "Divine",
				oneIn = 3000000,
				lines = {
					{ key = "moneyMult", value = 24.9 },
					{ key = "jetonsMult", value = 8.2 },
				},
			},
			{
				id = "leviathan_etoile",
				rarity = "Cosmic",
				oneIn = 10000000,
				lines = {
					{ key = "moneyMult", value = 31 },
					{ key = "jetonsMult", value = 9.7 },
				},
			},
		},
		-- titles worn at once (rule 84): ONE. Equipping another owned title
		-- replaces it; an older list holding two keeps only its first
		-- (Titres.worn). The worn title shows over the player's head.
		maxEquipped = 1,
		-- the Player attribute the server sets to the worn title's id (absent:
		-- none); every client draws the head title from it
		wornAttribute = "WornTitle",
		chance = {
			maxLevel = 20,
			maxMultiplier = 4, -- luck multiplier = 1 + (max - 1) x level / maxLevel
			baseCost = 32000,
			costGrowth = 1.48,
		},
		vitesse = {
			maxLevel = 8,
			startInterval = 2.4, -- seconds between rolls at level 0
			step = 0.2, -- seconds removed per level
			minInterval = 0.8, -- floor
			baseCost = 4000,
			costGrowth = 2.37,
		},
		rollCost = 4000000, -- money paid for one roll of the roulette
		-- rule 25: every title owned adds this much to the roll's luck
		-- (luck x (1 + ownedLuckStep x titles owned)), so the titles of earlier
		-- zones help in the later ones. 0.005: zone 1 has 18 titles, so at
		-- most x1.09 (it was 0.02 with 6 titles; 0.02 with 18 broke the simulator's
		-- second-life check); 0.05 and 0.1 made the Chance button useless in the
		-- sim (the titles owned alone gave the luck it buys)
		ownedLuckStep = 0.005,
		titlesPerRoll = 1, -- titles one roll gives (rule 32: one by default)
	},

	-- The merchant's upgrades (rule 32, the "marchand"): bought once with
	-- money, kept for good (a rebirth keeps them). `tripleRoll`: a roll gives
	-- `titlesPerRoll` titles for the price of one.
	Merchant = {
		tripleRoll = { enabled = false, price = 250000000, titlesPerRoll = 3 },
	},

	-- Stage 6, Capitaine Ronce.
	Boss = {
		incomeSeconds = 30, -- max hp = this many seconds of the maximum income
		-- The player swings his sword (a click, or the button held: one swing
		-- per hitInterval) and each hit in reach deals exactly his money per
		-- second, no floor (BossFight.damage, rule 76; the floor of 0.005 of the
		-- hp went on 2026-12-04, run (2) below). The fight starts only when he
		-- presses Fight in the arena, and after a loss he can press it again at
		-- once (no restart delay any more).
		lives = 3,
		hitInterval = 1, -- seconds between two sword hits, at most
		touchChance = 0.02, -- chance the boss touches the player, per hit
		-- The most a player can REACH in the zone, which sets the boss hp: every
		-- button and tree node at its max but the Registre's (these levels: the
		-- last ones are left for the returns after a rebirth, see Registre
		-- above), this one title worn (rule 84: the best moneyMult among
		-- titles with oneIn <= 600) and these Smugglers' Den counts (the
		-- seven most common items at MAX and three rings, no shiny: the five most
		-- common are the strike target before the boss, the rest what a lucky
		-- player holds by then; the simulator's players reach more than the five
		-- alone), income of the Registre alone (only the Registre pays in the
		-- boss room).
		reference = {
			registre = { rendement = 52, frequence = 38, vitesse = 9 },
			titles = { "maitre_de_quai" },
			smugglersDen = {
				nail = 50,
				rope = 40,
				salt = 30,
				hook = 25,
				compass = 20,
				spyglass = 15,
				spice = 10,
				ring = 3,
			},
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
		-- Capitaine Ronce's fight (BossPattern): he walks at the player, then
		-- plays the next pattern of `cycle`, always in this order. Times in
		-- seconds from the model's clips (work/ronce/attacks.json, 24 fps); the
		-- clip names are the pattern names, plus "marche" and "arret".
		-- World-feel placeholders, NOT simulated.
		ronce = {
			cycle = { "marteau_abordage", "charge_scie", "saut_abyssal" },
			walkSpeed = 9, -- studs per second between two patterns
			engageRange = 7, -- studs: close enough to stop walking and attack
			gapMin = 1, -- seconds between two patterns at least
			gapMax = 3, -- and at most, even if the player stays away
			wallMargin = 4, -- studs kept between him and the arena walls
			-- The red zones are 30 % wider than the first cut (rule 76: radii 4.8
			-- and 6, lane 6.4); their timings and the spots they mark (the fists'
			-- reach, the dash, the landing) are the clips', unchanged.
			-- fists: a circle on the floor just in front of him
			marteau_abordage = { duration = 3, telegraph = 1.625, reach = 4.6, radius = 6.25 },
			-- saw: a lane from his feet toward the player, then the dash along it
			charge_scie = {
				duration = 3.17,
				telegraph = 1.33, -- the lane lands when the dash starts
				dashEnd = 1.875, -- seconds: the dash is over
				dash = 15, -- studs
				laneNear = 1, -- studs in front of him where the lane starts
				laneExtra = 2, -- studs of lane past the end of the dash
				laneWidth = 8.3,
			},
			-- The jump follows the player, then locks its landing so they can dodge.
			saut_abyssal = {
				duration = 3.75,
				leaveAt = 0.875,
				telegraph = 1.5,
				radius = 7.8,
				lockTime = 0.6,
			},
		},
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
		baseTickMoney = 10, -- money per Registre tick at rendement level 0
	},

	-- The friends bonus (rules 95 and 95b, Core/Friends): +`step` luck for each
	-- friend of the player in the same server (counted by the server), at most
	-- `max` friends. It multiplies EVERY luck: the title roll and the chest room.
	Friends = {
		step = 0.05, -- +5 % luck per friend
		max = 5, -- at most 5 friends count: +25 %
	},

	-- The server boost (rules 107 and 108, Core/ServerBoost): a Developer Product
	-- that gives EVERY player of the server x`multiplier` on every currency gain
	-- and on every luck. A purchase adds `addSeconds` to the time left (from now
	-- when no boost runs), never more than `maxRemaining` left; the multiplier
	-- never stacks above x`multiplier`.
	ServerBoost = {
		-- the Developer Product's id: 0 until the owner creates the product on
		-- Roblox; with 0 the button only says "Coming soon" and nothing is bound
		productId = 0,
		priceRobux = 99, -- the price shown on the button (Roblox charges the product's own)
		multiplier = 2, -- x2, never more
		addSeconds = 15 * 60, -- each purchase adds 15 minutes
		maxRemaining = 120 * 60, -- at most 2 hours left
		-- Workspace attribute holding the end (workspace:GetServerTimeNow() seconds)
		endsAttribute = "ServerBoostEnds",
		-- the durable record of the granted receipts (one key per PurchaseId)
		receiptStore = "ServerBoostReceipts_v1",
		-- "Top Boosters of the month" (rule 108): an OrderedDataStore per UTC month
		board = {
			storePrefix = "Boosters", -- "Boosters_2026_12"
			studioSuffix = "_Studio", -- Studio writes stay out of the live stores
			top = 10,
			refreshSeconds = 60,
			-- the board stands near the active spawn, in the spawn's own frame
			-- (x right, z backward: -z is the way the spawn faces), its face
			-- turned toward the spawn
			offset = { x = 16, y = 0, z = -12 },
			size = { x = 12, y = 9.5, z = 0.6 },
			dataAttribute = "TopBoosters", -- JSON rows on the board part
			monthAttribute = "Month", -- "2026-12" on the board part
		},
		-- gold VFX (rule 108), client side, light for phones
		vfx = {
			burst = 40, -- particles of the buyer's burst (one Emit)
			sparkleRate = 6, -- particles per second on every boosted character
		},
		-- pixels kept free above the bottom right corner for the boost button
		hudClearance = 112,
	},

	-- The daily reward (rule 95, Core/Daily): one claim per `cooldown` seconds of
	-- server time; a claim more than `resetAfter` seconds after the last one
	-- starts the streak again at day 1. Day d pays the money the Registre makes
	-- in `minutes[d]` minutes and the jetons the crates pier makes in the same
	-- time (at the player's current levels), at least `minMoney` / `minJetons`.
	-- Day 7 is the big one. Kept in the session only: no DataStore yet, so the
	-- streak does not survive a rejoin.
	Daily = {
		cooldown = 24 * 3600,
		resetAfter = 48 * 3600,
		minutes = { 2, 3, 4, 5, 6, 8, 20 },
		minMoney = 100,
		minJetons = 10,
	},
}

return QuaisTuning

--[[ Run of 2026-12-04 (3), THIRD PLAY REVIEW (docs/reference/RULES.md rules 85
to 91b).
- Rule 88: a rebirth no longer puts more crates on the ground (Caisses.crowd
  is gone): the count is baseMaxAlive + the tree's, each crate worth x3 per
  rebirth (Caisses.crateWorth).
- Rule 89: Caisses.valeur 1 x 1.15^n (cost 5 x 1.35^n) -> round(3 x 1.3^n)
  (cost 15 x 1.55^n); apparition cost 3 x 2.1^n -> 9 x 2.75^n; boost cost
  14 x 1.22^n -> 42 x 1.365^n; tree jetons plates 180/450/800/600/1200/2000
  -> 4000/12000/20000/15000/40000/60000.
- Rule 87: the chest room's 3 upgrades (DenUpgrades above), bought by the
  simulator in the den like the tree's strike plates.
- Rules 91/91b: Registre first levels 25 (were 1); Yield 109 levels x1.075
  -> 55 x1.156 (the boss reference 105 -> 52), costs x1.215 -> x1.386,
  Frequency x1.71 -> x1.572, Speed x8.5 -> x5.94 (late prices about the old).
- Rule 85: a rebirth resets the chest finds and upgrades (the simulator's
  carry is the titles only). Rebirth.price 1.5e9 -> 2.5e9 (the money at the
  boss is higher with the chest upgrades).

Simulator, seeds 0..9, median (range): before 67.7 min (54.4 to 76.3) ->
after 66.1 min (58.0 to 72.5); seed 0 71.8 -> 69.1. Seed 0: den opens 2.8
-> 5.3 min (the dearer first Registre levels), caisses 19.0 -> 29.6; jetons
buys from the caisses' opening to the boss (valeur 29.8 to 64.2, boost 30.1
to 67.4, jetons plates 42.0 to 61.5); chest upgrades from 14.9 to 67.1 min;
money per second at the first fight 10.9M -> 25.4M; second life 8.4 -> 11.3
min (it starts the chest room again). Without the chest upgrades the median
would be 72.2 min.
]]

--[[ Run of 2026-12-04 (2), THE SECOND PLAY REVIEW (docs/reference/RULES.md
rules 71 and 76).
- (Superseded by rule 83: Income.moneyPerStrike is now always 100; the rebirths
  raise the strike luck instead.) Smugglers' Den (rule 71): was 100 x the tree's
  money plates x the rebirths only; the items found no longer raise a hit (it was
  climbing as items were found). Their money bonus still pays: it stays in
  Income.moneyMultiplier, so it raises the Registre's money per second in
  every room (the den included).
- Boss (rule 76): a sword hit deals exactly the money per second, no floor
  (damageFloorFraction is gone: 300/s hits for 300); the fight starts only on
  the Fight button, and after a loss the player can press it again at once
  (restartDelay is gone). The simulator's player retries RETRY_SECONDS = 5 s
  after a loss (walk back in, press Fight). Ronce's red zones are 30 % wider
  (marteau radius 4.8 -> 6.25, saut 6 -> 7.8, saw lane 6.4 -> 8.3), timings
  unchanged.

Simulator, seeds 0..9 (lune run sim), before -> after:
  median 65.6 min (57.4 to 75.8) -> 65.6 min (54.2 to 76.0); seed 0 69.8 ->
  72.1 min; boss hit share median 2.3 % -> 2.3 % (lowest 1.30 %: no seed ever
  hit the old 0.5 % floor, so removing it changes no fight here);
  money per second at the boss median 20.2M (lowest 11.2M) -> 19.6M (11.1M);
  den first pass median 12.6 -> 12.9 min; first rebirth: money held at the
  boss median 1.05B -> 1.03B, den seconds still needed median 23 -> 23 (max
  48 -> 49); second life median 7.0 -> 6.9 min.
Fight length (boss_fight_report): first life median 42 s (27 to 76) -> 44 s
(25 to 77), second life 17 s (9 to 20) -> 17 s (9 to 22), one fight per win
on every seed. A player far under the reference income now needs many more
hits (a tenth of it: ten times the hits, 300 s of fight): intended.
]]

--[[ Run of 2026-12-04, A HIT DEALS THE MONEY PER SECOND (docs/reference/RULES.md
rules 66 and 67, the boss review). Before: one sword hit every 4 s for
fullHitFraction 0.15 of the hp at full income (less income, proportionally
less), never under 2 %, touch 0.08 per hit. After: one hit of the auto-attack
per Boss.hitInterval = 1 s dealing the money per second earned in the boss
room (BossFight.damage), never under damageFloorFraction = 0.005 of the hp,
touch 0.02 per hit; fullHitFraction is gone. The fight starts on its own once
the character stands in the round arena (QuaisWorldLayout.arena, radius 38,
startInset), the gates shut while it lasts. Boss.incomeSeconds stays 30, so
the hp is unchanged.

Fight length (lune run tools/sim_quais/boss_fight_report.luau, seeds 0..9,
the simulator's player at the boss):
  first life:  median 39 s (27 to 71) -> 42 s (27 to 76);
  second life: median 27 s (27 to 28) -> 17 s (9 to 20);
  fights per win: 1 on every seed, before and after.
The first life is about 8 % longer: the money per second at the boss sits
under the old capped share on the slow seeds, so more hits fall to the floor.
The touch risk per second is unchanged (0.02/s); the worst case stays 200 s of
floor hits. The second life is faster because the damage has no cap any more
(the x10 money of a rebirth goes straight into the hits, rule 18b).

Ronce's clips (RonceClips, baked from the owner's GLB by
tools/ronce/bake_ronce_clips.py) last as long as the patterns above: marteau
hit frame 40 = telegraph 1.625 s, charge dash frames 33 to 46 = 1.33 to
1.875 s, saut out of sight 0.875 to 2.125 s, landing frame 58 = 2.375 s.
Checked in Play: the slam lands 0 to 0.15 s before its circle clears, the
dash leaves within 0.1 s of its lane clearing, the jump comes down on the
centre of its circle within 0.1 s (one snapshot is 0.2 s).
]]

--[[ Run of 2026-12-05 (6), A HIT PAYS A FIXED AMOUNT SET BY THE ROOM
(docs/reference/RULES.md rule 34). SmugglersDen.moneyFraction = 3.5 (a strike
paid 3.5 Registre payouts x the whole money multiplier, so it climbed with
every Registre level, the Caisses boost and the titles) is replaced by
SmugglersDen.moneyPerStrike = 100: at that run Income.moneyPerStrike was 100 x
the tree's money plates x the items' money bonus x the rebirths (x10 each); rule
83 later made it exactly 100. A strike pays more at the start (100 against 35) and next to
nothing late: at the boss the den paid median 32.5M/s (Registre 15.8M + the
strikes); with the bonuses below a hit is worth 1.3K to 1.9K there (the tree's
plates and the five items at MAX), 1.7K to 2.6K/s of strikes beside the
Registre's 13M to 31M/s.

Strike alone, every other number unchanged (seeds 0..9): median 80.9 min (72.1
to 112.0), boss hit share median 10.2 %, money per second at the boss median
12.5M (lowest 6.92M), den first pass 19.3 min; the first rebirth (1.50B)
needed median 76 s of den income after the boss, max 136 s (target <= 60):
tests/QuaisSim.spec failed on the median (> 78) and on the rebirth.

Made up for by the items' money bonus at MAX (it raises every money income,
the Registre's too), still growing with rarity:
  nail 0.1 -> 0.3, rope 0.15 -> 0.5, hook 0.25 -> 0.7, spyglass 0.5 -> 1,
  spice 1 -> 1.5, ring 2 -> 2.5, map 3 -> 3.5, pearl 5 (unchanged).
The tree's values are unchanged. The boss reference counts spyglass 15,
spice 10, ring 3, so the boss's hp grows with them: the zone at its max (boss
reference, anywhere) 18.4M/s -> 28.9M/s.

Seeds 0..9 after: median 66.7 min (58.9 to 84.4; before rule 34 68.7, 58.6 to
80.8), boss hit share median 10.4 % (12.8 %), money per second at the boss
median 19.9M (lowest 13.1M; before 15.8M, lowest 9.11M), den first pass median
12.6 min (9.6), items at MAX at the boss 5 on every seed (nail, rope, salt,
hook, compass, as before). First rebirth: money held at the boss median 1.05B
(lowest 904M), den seconds still needed median 27, max 36 (26 / 47); 10 seeds
of 10 still save for it. Second life median 7.2 min (8.1), every seed faster
with a hit share of 15 %.

Tried (all items' money bonuses, seeds 0..9):
  0.25 0.4 0.6 0.75 1 2 3 5 (only the common ones): rebirth waits up to 73 s;
  0.25 0.4 0.6 1 1.5 2.5 3.5 5: all targets, median 70.6 min, but a rebirth
    wait of 57 s (seed 0), too close to 60;
  0.3 0.45 0.65 / 0.25 0.45 0.7 (rest as kept): a wait of 61 s;
  0.4 0.6 1 1.5 2 3 4 6: median 62.1 min, only 4 seeds save for the rebirth;
  0.5 0.8 1.2 1.5 2 3 4 6: median 58.7 min.

Prices that are formulas of income (rule 34: "any fixed price in a zone is
data in the room's config"): none left. The den strike was the only payout
that followed the player's income. The stairs (Stairs.flights), the doors
(Doors), the Registre, Caisses and Titres buttons (baseCost x costGrowth^n),
the title roll (Titres.rollCost), the merchant (Merchant.tripleRoll.price), the
tree nodes (ArbreLayout cost) and the rebirth (Rebirth.price x priceGrowth^n)
are all data. The boss's hp is 30 s of the income of a FIXED reference state
(Boss.reference, every tree node, the Caisses at max): config, not the
player's income, so left as it is; it moves when the tuning of the money
multipliers moves (this run: x1.57).
]]

--[[ Run of 2026-12-05 (5), A REBIRTH TRIPLES THE CRATES (docs/reference/RULES.md
rules 15 to 17: a rebirth gives money x10 AND crates x3; prices inside a zone
never grow with the rebirths, so the replay is a burst on purpose).
Rebirth.cratesMultiplier = 3. Caisses.crowd(maxAlive, rebirths) splits the
x3^rebirths: `count` x more crates alive at once and spawning count x as often,
as far as the crate area holds them (a 10 x 8 grid of slots 7.06 x 7.07 studs
apart since round 10, the room sized from its game; Caisses.groundCapacity 80;
syncCrates gives each new crate a free slot,
so none overlaps), the rest into each crate's value (count x value = 3^n). With
the tree's max of 8 alive: 1 rebirth 24 crates (x3), 2 rebirths 72 (x9), 3
rebirths 80 (count 10, each worth 2.7). Income.jetonsPerSecond is x3^n.

Seeds 0..9, first life unchanged: median 68.5 min (58.6 to 77.7). Second life
(1 rebirth: money x10, crates x3, the boss unchanged):
median 8.3 min (5.1 to 9.4), was 12.1 with money x10 alone; seed 0 boss beaten
at 9.4 min in 1 fight; median opens (min) registre 0.2, den 0.3, caisses 1.5,
arbre 2.5, titres 6.4, boss 7.9.
]]

--[[ Run of 2026-12-05 (4), THE SECOND LIFE. The simulator plays a second
life per seed: rebirths = 1, starting from what the rebirth keeps (the chest
finds, the titles owned and equipped, Result.carry); lune run sim prints it.

Ruling of 2026-12-03 (user): the boss's max hp belongs to its zone, set from
the money per second a player of the zone makes (BossReference), and does NOT
change with rebirths. After a rebirth the money is x10, so the same build hits
harder and beats the boss much faster: intended. (A first version of this run,
commit 11dd596, grew the boss x10 per rebirth; reverted.) tests/QuaisSession
.spec pins the same max hp after a rebirth and fewer hits for the same build;
tests/QuaisSim.spec that every seed's second life beats the boss faster than
its first, each hit taking no smaller share of it.

The rest of the second life is short: the prices do not grow with the
rebirths while the income is x10. Kept so on purpose (RULES.md rule 17): the
gate is the next zone's prices, not this zone's.

Seeds 0..9, first life median 68.5 min (58.6 to 77.7). Second life (1 rebirth,
the boss unchanged): median 12.1 min (8.5 to 15.3); seed 0 boss beaten at 15.3
min in 1 fight; median opens (min) registre 0.2, den 0.3, caisses 2.0, arbre
1.9, titres 8.9, boss 11.6.
]]

--[[ Run of 2026-12-05 (3), THE FIRST REBIRTH PRICE (plan
docs/superpowers/plans/2026-12-02-rebirth.md, Task 7: the first rebirth
possible at the boss). The simulator now gives the money held when the boss
falls (Result.moneyAtEnd); lune run sim prints it with the seconds of den
income (registre + strikes, the state of the fight) still needed to hold
Rebirth.price after the boss.

Money held when the boss falls, seeds 0..9: 592M, 1.76B, 658M, 669M, 686M,
580M, 620M, 669M, 600M, 658M (median 658M); den income at the boss 19.7M to
46.0M/s (median 32.5M).

Changed: Rebirth.price 1B (provisional) -> 1.5B; priceGrowth 10 (the money
multiplier: each rebirth asks for the same time of play), so rebirth 2 costs
15B, rebirth 3 150B. With 1.5B the first rebirth is paid 26 s of den income
after the boss (median; 47 s at most, seeds 0 and 5; seed 1 holds it already).
tests/QuaisSim.spec pins it: within 60 s on every seed, and at least 8 seeds
of 10 still saving for it. 1B was paid within 21 s but needed no saving at
all on more seeds; above about 1.76B the slowest seeds wait more than a minute.

Unchanged: everything else (the run itself does not rebirth). Seeds 0..9:
median 68.5 min (min 58.6, max 77.7), boss hit share 12.8 %; zone at its max
18.4M/s, 184M/s after one rebirth (target 10M/s).
]]

--[[ Run of 2026-12-05 (2), TITLES AT STEP 77, BOSS AT STEP 88, IN THE TOWER
(the user: the titles go to a new tower room E07 behind the door of step 77,
the boss to E06 moved from step 66 to step 88; the zone ends on the boss's
landing, the rebirth room lying behind the boss room, so no step after it).
Target: QuaisSim.spec and RegistreTuning.spec unchanged, the floors opening
about when they did.

Changed (old -> new):
- Stairs.total 187 -> 88; roomSteps titres 165 -> 77, boss 187 -> 88.
- Flight 5 (56..77, 22 steps, was 56..165, 110): start 3.6M -> 12M, growth
  1.008 -> 1.075 (12.0M .. 54.8M, 625M in all, was 631M): above the arbre
  door (3.5M) and flight 4's last stair (402K).
- Flight 6 (78..88, 11 steps, was 166..187, 22): start 55M -> 110M, growth
  1.01 -> 1.02 (110M .. 134M, 1.33B in all, was 1.35B): above the titres door
  (50M) and flight 5's last stair (54.8M).
- Unchanged: flights 1 to 4, every door, every button, the den, the Registre
  curve. Every stair still costs strictly more than the one before.

Seed 0: boss at 71.6 min, 1 fight, 14 hits (was 71.6). Opens (min): registre
0.6, den 2.8, caisses 16.2, arbre 33.5, titres 56.8, boss 70.7 (were 0.6, 2.8,
16.2, 33.5, 57.2, 70.7). Seeds 0..9: median 68.5 min (min 58.6, max 77.7; was
68.5, 57.5, 78.2), boss hit share median 12.8 %, money per second at the boss
median 15.8M (lowest 9.11M). Median stays: registre 2.2, den 13.1, caisses
17.1, arbre 23.6, titres 11.5 min. Registre buys before the boss: median 155,
longest run of one button 6.
]]

--[[ Run of 2026-12-05, CRATES AT STEP 44, SKILL TREE AT STEP 55, IN THE TOWER
(the user: a landing every 11 steps, the zone's rooms at 11, 22, 44, 55, 77,
88, no room at 33; the crates go to the tower room of step 44, the skill tree
to the one of step 55, both entered on foot). Titres and boss keep 165 and 187
for now (a later round). Target: QuaisSim.spec unchanged, the floors opening
about when they did.

Changed (old -> new):
- Stairs.roomSteps: caisses 121 -> 44, arbre 132 -> 55. The flights follow:
  flight 3 (23..44) is 22 steps (was 99), flight 4 (45..55) 11 (was 11),
  flight 5 (56..165) 110 (was 33).
- Flight 3 growth 1.029 -> 1.25 (3000 .. 325K, 1.61M in all, was 1.65M): the
  caisses open at 16.2 min (was 16.6).
- Flight 4 start 100K -> 330K (330K .. 402K, 4.01M, was 1.21M): it starts
  above flight 3's last stair (325K) and the caisses door (90K).
- Doors.arbre 6M -> 3.5M: the arbre costs about what it did (4.01M + 3.5M,
  was 1.21M + 6M), and flight 5 can start above it.
- Flight 5 start 12M -> 3.6M, growth 1.02 -> 1.008 (3.6M .. 8.58M, 631M in
  all, was 553M over 33 steps): 110 steps now, starting above the arbre door
  (3.5M) and flight 4's last stair (402K), ending under flight 6's start (55M).
- Unchanged: flights 1, 2 (125, 127, 129) and 6, every other door, every
  button, the den, the Registre curve. Every stair still costs strictly more
  than the one before.

Seed 0: boss at 71.6 min, 1 fight, 14 hits (was 71.6). Opens (min): registre
0.6, den 2.8, caisses 16.2, arbre 33.5, titres 57.2, boss 70.7 (were 0.6, 2.8,
16.6, 37.2, 57.2, 70.6). Seeds 0..9: median 68.5 min (min 57.5, max 78.2; was
67.1), boss hit share median 11.3 %, money per second at the boss median
13.9M (lowest 9.11M). Median stays: registre 2.2, den 13.1, caisses 17.1,
arbre 24.0, titres 10.7 min. Registre buys before the boss: median 154, longest
run of one button 6.
]]

--[[ Run of 2026-12-04, THE REGISTRE: SMALL LEVELS, PRICES ALIKE, WALLS (the
user: the money grew far too fast at the start, too few clicks, and the three
buttons were not a choice since their prices could not be compared: rendement
cost x1.82 a level for +25 %, frequence x11 for about +11 %. Then: the growth
must be exponential, a burst of clicks at the start, then prices that outrun
what the Registre alone earns, so the player must open the next rooms to earn
and come back to buy a new batch). Targets: QuaisSim.spec unchanged, at least
120 Registre purchases before the boss, never more than 6 of one button in a
row while another is not maxed, a batch of Registre levels in every stage, the
first the densest, no Registre button maxed when the boss is reached.

Changed (old -> new):
- Registre.rendement: 30 levels x1.25 -> 109 levels x1.075 (x2650 at max),
  baseCost 10 -> 1, costGrowth 1.82 -> 1.215.
- Registre.frequence: 8 levels of 0.1 s -> 40 levels of 0.02 s (1 s -> 0.2 s,
  same floor; Registre.interval rounds to 0.01 s), baseCost 40 -> 1, costGrowth
  11 -> 1.71.
- Registre.vitesse: 10 levels of +0.1 kept, baseCost 20 -> 1, costGrowth 4 ->
  8.5.
- Boss.reference.registre (new): the boss hp counts the Registre at rendement
  105, frequence 38, vitesse 9, not at its max (the last levels are left for
  the returns after a rebirth; at the max the boss took 3 fights on seed 0).
- Flight 5 (titres) start 6.5M -> 12M (12.0M .. 22.6M, 553M in all, was 299M),
  boss door 300M -> 150M: the titres open later (their buttons were maxed on
  arrival, before 3/4 of the run) and the boss stage is shorter. Every flight
  still starts above the door it leaves (12M > 6M, 55M > 50M) and above the
  previous flight's last stair (12M > 122K, 55M > 22.6M); flight 2 still 125,
  127, 129.

The shape: a level adds x1.075 (rendement), 1/0.98 .. 0.22/0.2 (frequence) or
+0.1 (vitesse) and its price grows x1.215, x1.71, x8.5: the price outruns the
effect at every level (tests/RegistreTuning.spec), so with the Registre alone
each next level waits about x1.13 longer than the one before. At the same share
of their levels the three prices are within x3 (same spec). The first levels
cost 1, 1.2, 1.5...: 59 levels in the first 2.2 minutes.

Measured on the tree of 2603e2a (walk-on plates, zone-only upgrades).
Seed 0: boss at 71.6 min, 1 fight, 14 hits (was 72.7). Opens (min): registre
0.6, den 2.8, caisses 16.6, arbre 37.2, titres 57.2, boss 70.6. Seeds 0..9:
median 67.1 min (min 58.3, max 75.2; was 67.1, 61.4 to 81.5), hit share median
10.6 %. Money per second at the boss: median 13.0M, lowest 8.22M. Zone at the
boss reference 18.4M/s (184M/s after one rebirth). First pass in the den:
median 9.7 min (9.5 to 10.4; was 12.3). Registre purchases before the boss:
seed 0 153, median 154, min 152 (was 47 / 48); longest run of one button while
another is not maxed: 6 (was 4, with 47 purchases). Registre levels bought per
stage, seed 0: registre 59 (26.6 a minute), den 37 (2.7), caisses 18 (0.9),
arbre 23 (1.1), titres 16 (1.2); fewest over the seeds 59, 35, 14, 23, 5.
Levels left at the first fight, fewest over the seeds: rendement 1, frequence
1, vitesse 1. Medians frozen at 0: frequence 80.3, vitesse 69.7 (base 67.1).
Tried: rendement 90 levels at 1.077 with frequence 16 levels of 0.05 s (the
first brief) can not reach 120 purchases with levels left; frequence 16 to 32
levels gave runs of 8 to 15 rendement in a row when the den opens (the strikes
dilute frequence, whose levels are then worth less); flight 3 growth 1.032 to
1.036 for a 12-minute first pass in the den made vitesse or titres chance
useless on the median.
]]

--[[ Run of 2026-12-04, THE SMUGGLERS' DEN MOVES TO STEP 22 (the user's ruling:
the den is played in the room E02 of the tower, at the landing of step 22, not
in E05 at step 55). Targets as in the runs below: the boss in 62 to 78 minutes
on the median of seeds 0..9, at least 1 M/s at the boss on every seed, about
12 minutes in the den on the first pass, the spec's rules.

Changed (old -> new):
- Stairs.roomSteps.den 55 -> 22; the flights follow: flight 2 (den) 12..55 ->
  12..22, start / growth 125 / 1.016 unchanged (the user's 125, 127, 129), its
  prices 125 .. 247 -> 125 .. 147 (11 stairs, 1.49K in all, was 7.89K);
  flight 3 (caisses) 56..121 -> 23..121 (99 stairs, was 66), start 3000 kept
  (above the den door, 2.5K), growth 1.053 -> 1.029: 3.00K .. 49.4K (was
  3.00K .. 86.1K), 1.65M in all as before.
- Unchanged: every door (registre 100, den 2.5K, caisses 90K, arbre 6M, titres
  50M, boss 300M), the other flights, total 187, every button, the den's odds.

Seed 0: boss at 72.7 min (was 74.2). Opens (min): registre 0.6, den 3.0 (was
5.2), caisses 17.5, arbre 37.3, titres 59.2, boss 71.4. Seeds 0..9: median 67.1
min (min 61.4, max 81.5; was 69.8, 55.8 to 83.1). Money per second at the boss:
median 4.28M, lowest 1.99M (target 1M). Zone at its max 7.46M/s, after one
rebirth 74.6M/s. First pass in the den: median 12.3 min (11.1 to 13.8). Median
stays: registre 2.4 min (was 4.6: the den is 11 stairs up instead of 44), den
14.7, caisses 17.8, arbre 18.2, titres 15.0. Items at MAX at the boss: nail,
rope, salt, hook, compass on all 10 seeds, spyglass on 2. The spec's rules hold
(lune run test: QuaisSim.spec unchanged).
Tried, flight 3's growth with the den at 22: 1.053 (unchanged) puts the
caisses landing at 473K, the first pass in the den at 28.2 min and the median
at 73.3 min (max 102.5); 1.028 and 1.0285 give 12.0 and 12.2 min but a seed at
55.6 min; 1.0295 and 1.03 a seed at 114 min; 1.031 and 1.032 13.0 and 13.6 min
in the den. 1.029 is the one with every seed between 61 and 82 minutes.
]]

--[[ Run of 2026-12-03, A START PRICE AND A GROWTH PER FLIGHT (decided after a
playtest: the stairs above the Registre landing, 12 at 24 and 15 at 31, were
cheaper than the Registre door (100), so a player climbed past a floor before
opening it). The tower is cut in six flights, one per room, each ending on its
room's landing (Stairs.roomSteps); Stairs.base and Stairs.growth are gone,
Stairs.flights = { to, start, growth } replaces them and Pricing.stairCost(index,
flights) is the one price (QuaisSession, StepConfig and the simulators). Rules
pinned by tests/Pricing.spec: the first stair of a flight costs more than the
last of the flight before and more than the door of the room the flight leaves.
Targets as in the run above.

Changed (old -> new), start / growth, first and last price of each flight:
- 1..11 (registre): 10 / 1.0832 -> 10 / 1.0832, 10 .. 22 (unchanged).
- 12..55 (den): old 24 .. 749 -> 125 / 1.016 (the user's 125, 127, 129), 125 .. 247.
- 56..121 (caisses): old 811 .. 146K -> 3K / 1.053, 3.00K .. 86.1K.
- 122..132 (arbre): old 158K .. 352K -> 100K / 1.02, 100K .. 122K.
- 133..165 (titres): old 382K .. 4.92M -> 6.5M / 1.02, 6.50M .. 12.2M.
- 166..187 (boss): old 5.33M .. 28.6M -> 55M / 1.01, 55.0M .. 67.8M.
- Doors: arbre 15M -> 6M, titres 300M -> 50M, boss 3B -> 300M (registre 100,
  den 2.5K, caisses 90K unchanged). Each start is just above the door of the
  room it leaves (3K > 2.5K, 100K > 90K, 6.5M > 6M, 55M > 50M). The doors of the
  run above lengthened the end of the zone while the stairs were cheap there; the
  flights now do it, so the doors came down (with 15M / 300M / 3B and starts
  above them the zone lasted 104 min on the median). The boss door is free of
  rule 3 and moves the boss time by less than a minute between 100M and 3B.
- Unchanged: everything else (roomSteps, total 187, every button, the den).

Seed 0: boss at 72.9 min. Opens (min): registre 0.6, den 5.2, caisses 19.0,
arbre 38.8, titres 60.6, boss 72.9. Seeds 0..9: median 69.8 min (min 55.8, max
83.1). Money per second at the boss: median 4.43M, lowest 1.99M (target 1M).
Zone at its max 7.46M/s, after one rebirth 74.6M/s (target 10M/s). First pass in
the den: median 12.0 min (10.7 to 13.5). Items at MAX at the boss: nail, rope,
salt, hook, compass on all 10 seeds; spyglass on 2, spice, ring, map, pearl on
none. The spec's rules hold: no button maxed before 3/4 of the run (the titres
open after it), every button useful, no gap above 10 minutes.
Tried: growths 1.04 to 1.05 on the caisses flight (the den first pass is 9.8 to
11.3 min; 1.053 gives 12.0); 1.05 on the flights after it (the zone took 104
min); titres door 30M to 100M with the last flight's start above it (the stay
at the titres decides whether the Registre vitesse is maxed before 3/4 of the
run: 50M and 55M).
]]

--[[ Run of 2026-12-03, THE STRIKES (Smugglers' Den plan, Task 7), after the
Caisses and Arbre moved to roomSteps 121 and 132 (caisses 99 -> 121, arbre 143
-> 132: the user's choice; the total of 187 and these two thresholds are not
tuned). Target of zone 1: at least 1 M/s of money at the boss on every seed and
10 M/s once the zone is maxed again after one rebirth; about 12 minutes spent in
the Smugglers' Den on the first pass; at least the five most common items at
MAX before the boss, the three rarest left for the returns; the boss beaten in
62 to 78 minutes on the median.

Simulator (tools/sim_quais/simulate.luau): the passive chests are gone; in the
den the player strikes every Income.strikeInterval, each strike paying
Income.moneyPerStrike and rolling Chests.rollStrike / rollShiny (the tree's
strikeLuck, later x the rebirths' luck, rule 83), the finds going through Chests.applyFind and raising the
multipliers Income and Titres.rollLuck read, exactly as QuaisSession.tick. The
tree nodes plus_coffres_1 (strikeSpeed) and chance_contrebande_1 (strikeLuck)
are valued with the strikes' money and the money bonus of the items they find.
New report fields: strikes, chestsMaxed, chestsMaxedIds, itemMaxedAt,
denFirstPassSeconds, bossState. Policy fix (not a tuning change): a room with an
affordable worthwhile purchase is now visited before the room of a better but
unaffordable purchase; the old rule sent the bot to the caisses for the jetons
of the best purchase while a money purchase waited in the arbre, so that the
Caisses buttons looked harmful once the den paid well.

Changed (old -> new):
- SmugglersDen: moneyFraction 0.5 -> 3.5 (a strike is 35 money at the start);
  oneIn rope 5 -> 4, salt 20 -> 10, hook 80 -> 25, compass 300 -> 45, spyglass
  1000 -> 250, spice 5000 -> 1000, ring 25000 -> 5000, map 100000 -> 25000,
  pearl 1000000 -> 150000 (nail stays 1); shiny.oneIn 200 -> 1500 (at 200 a
  single ring plus its shinies gave a x4 money multiplier on its own); caps,
  bonuses, strikeInterval and shiny.factor unchanged.
- Doors: arbre 3.2M -> 15M, titres 20M -> 300M, boss 120M -> 3B (den 2.5K and
  caisses 90K unchanged). With the den paying and the better policy, the
  stairs alone made the zone 20 minutes too short; the doors lengthen the end
  of the zone without touching the den's stay. They are now 3 to 10 times the
  flight they follow, instead of a third of it.
- Boss.reference.smugglersDen: the five most common items -> the seven most
  common at MAX and three rings (the simulator's players hold shinies and more
  items than the five, so the hit stayed at its cap).
- Caisses.apparition: baseCost 20 -> 3, costGrowth 1.77 -> 2.1 (cheap first
  levels so that it is useful, dear last levels so that it is not maxed early).
- Titres: rollCost 9500 -> 4M (a roll cost nothing against the income at the
  titres, so the Chance button was useless), vitesse baseCost 39000 -> 4000.
- Unchanged: stairs (growth 1.0832, 187 steps, roomSteps 11/55/121/132/165/187),
  tree prices and effects (strikeSpeed 1.25, strikeLuck 1.5), Registre, Caisses
  valeur and boost, Rebirth, Income.

Seed 0: boss beaten at 75.0 min, 1 attempt, 8 hits. Per floor: opens (min),
stay before the next floor opens (min), entries after the next floor opened:
  registre  0.6   4.7  30 returns
  den       5.3  14.5  21 returns  (2305 strikes in all)
  caisses  19.9  28.0   4 returns
  arbre    47.8  16.0   -
  titres   63.8  10.6   -
  boss     74.5
Seeds 0..9: median 75.4 min (min 67.2, max 99.3), boss hit share median 9.8 %.
Money per second at the boss: median 4.86M, lowest 2.48M (target 1M, every seed
above), 9.12M in the den. Zone at its max (boss reference): 7.46M/s; after one
rebirth 74.6M/s (target 10M/s). First pass in the den (strikes before the first
arrival in the caisses): median 12.6 min (11.1 to 14.4; target about 12). Items
at MAX at the boss: nail, rope, salt, hook and compass on all 10 seeds (median
5, one seed 6: the spyglass, which 3 seeds reach); spice, ring, map and pearl on
none.
Each button frozen at level 0, median minutes over the same seeds minus the base
(75.4): rendement no win in 4 h, frequence +14.0, vitesse +0.7, valeur +19.8,
apparition +2.3, boost +86.7, titres chance +4.1, titres vitesse +0.5.
Tried: moneyFraction 0.5 to 8 with the growth 1.08 to 1.1 (a fast den shortens
the zone, a higher growth lengthens the den too: the doors were the one knob that
lengthens only the end); apparition baseCost 2 to 12 with costGrowth 1.6 to 2.4
(cheaper is useful but maxed before three quarters of the run; 3 and 2.1 is the
pair that is both); the Registre vitesse and the Titres vitesse stay within a
minute of the base, as in the earlier runs.
Tests changed (not targets): tests/Income.spec (strike money no longer a literal
5 and 6.25), tests/QuaisSession.spec (strike luck roll derived from the salt's
odds, the roll and auto-roll wallets from rollCost), tests/QuaisView.spec (odds
strings, 35 money per hit, roll wallets from rollCost).
]]

--[[ Run of 2026-12-02, 187 STEPS, EVERY LANDING A STEP, EVERY DOOR PRICED
(decided after a playtest: the landing block in front of each door is bought
like a step, at the next price of the sequence; every floor has a closed door
with its price; a player must stay a while on each floor. Target of zone 1:
at least 1 M/s of money at the end of the zone, and 10 M/s once the zone is
maxed again after one rebirth).

Changed (old -> new):
- Stairs: 170 -> 187 steps (the 17 landings, every 11th step, are steps);
  roomSteps 10/50/90/130/150/170 -> 11/55/99/143/165/187 (the landing in
  front of each door); growth 1.094 -> 1.0832 (base 10). Flights: 1..11 170,
  12..55 9.46K, 56..99 318K, 100..143 10.7M, 144..165 53.0M, 166..187 307M.
  Landing steps: 11 costs 22, 55 749, 99 25.2K, 143 848K, 165 4.92M, 187
  28.6M.
- Doors: den 0 -> 2.5K, caisses 0 -> 90K, arbre 0 -> 3.2M, titres 0 -> 20M,
  boss 0 -> 120M (registre 100, the Studio copy in DoorConfig). Each is about
  a third of its flight.
- Rebirth.moneyMultiplier = 10, read by Income.moneyMultiplier through
  state.rebirths (absent in the game for now: no effect yet).
- Simulator: the bot goes to the boss once the boss door is open (it used to
  go as soon as every step was owned, with the door still shut). It reports
  the money per second when the boss is reached (bossIncome, Registre income
  anywhere; bossIncomeDen in the den) and the zone at its max with and
  without one rebirth. The session test bot (tests/QuaisSession.spec.luau)
  does the same.
- Unchanged: Registre, Caisses, Titres, tree, Income, Boss.

Seed 0: boss beaten at 74.0 min, 1 attempt, 13 hits. Per floor: opens (min),
stay before the next floor opens (min), entries after the next floor opened,
last purchase (min):
  registre  0.6   4.7  20 returns  last buy 69.5
  den       5.3  12.1  14 returns  (money room, no button)
  caisses  17.4  25.8   3 returns  last buy 69.4
  arbre    43.2  17.6   -          last buy 55.2
  titres   60.9  12.3   -          last buy 62.0
  boss     73.2
Vitesse maxed at 69.5 min; longest stretch without an upgrade 6.2 min.

Seeds 0..9: median 76.7 min (min 69.6, max 80.8), boss hit share median
8.1 %. Median stay per floor: registre 4.7, den 11.9, caisses 27.4, arbre
17.5, titres 14.3 min.
Money per second when the boss is reached: median 1.51M, lowest 1.33M (every
seed above the 1 M target), 1.97M in the den. Zone at its max (boss
reference): 2.79M/s; after one rebirth 27.9M/s (target 10M/s).
Tried: growth 1.083 put one seed under 1 M/s at the boss (967K); 1.0835 gave
a median of 77.6 min with the boss door fix; boss door 60M or 90M and titres
door 12M changed the median by less than a minute.
]]

--[[ Run of 2026-12-02, CHEAP START, STAIRS PRICED ON THE COMBINED INCOME
(decided after a playtest: the first upgrades cost too much; the stairs must
cost more, against the money all the floors bring together, so that a player
stays a while on each floor and teleports back down to keep upgrading the
floors below; every floor stays in use for the whole zone).

Simulator changes (tools/sim_quais/simulate.luau, same policy "achat le plus
rentable", seeds 0..9): going back to a room already reached is the game's
free teleport (2 s) plus a walk from the landing into the room (4 s at speed
x1); only the first arrival in a room climbs its flight. New report fields:
firstUpgrade, visits, returns (entries into a room after the next room up
opened), lastBuy (minute of the last purchase made in each room),
roomSeconds. `lune run sim` prints the report; `lune run sim path=value`
tries a value without editing this file.

Changed (old -> new):
- Registre: rendement 100 x 1.63^n -> 10 x 1.82^n, frequence 400 x 6.5^n ->
  40 x 11^n, vitesse 200 x 3.1^n -> 20 x 4^n. The first levels cost 10, 40 and
  20 (1 to 4 s of the starting 10 per second); the last levels cost about what
  they did (rendement 29: 340M against 143M, frequence 7: 780M against 196M,
  vitesse 9: 5.2M against 5.3M), so the Registre is bought until the boss.
- Stairs: growth 1.086 -> 1.094 (base 10). Steps 1..10 cost 155 in all (149
  before); stair 50 816 (570), 90 29.7K (15.4K), 130 1.08M (419K), 150
  6.51M (2.18M), 170 39.3M (11.4M). Flights: 11..50 9.23K, 51..90 335K,
  91..130 12.2M, 131..150 63.1M, 151..170 381M.
- Tree: plus_argent_2 2M -> 20M argent (bought late in the arbre's stay
  instead of at once); every jetons node x3 (plus_coffres_1 450,
  chance_contrebande_1 180, plus_caisses_1 600, portee_ramassage_1 1200,
  caisses_dorees_1 1800).
- Unchanged: doors (registre 100), Caisses buttons, Titres, Income, Boss.

Seed 0: boss beaten at 72.8 min, 1 attempt, 14 hits. First upgrade the second
the registre is entered (0.58 min). Per floor: opens (min), stay before the
next floor opens (min), entries after the next floor opened, last purchase
(min):
  registre  0.6   4.5  21 returns  last buy 68.6
  den       5.1  11.3  14 returns  (money room, no button)
  caisses  16.4  26.3   3 returns  last buy 68.5
  arbre    42.8  17.2   -          last buy 54.8 (only 4 nodes the simulator
                                   buys: the tree needs more nodes to stay in
                                   use until the boss)
  titres   59.9  11.9   -          last buy 61.0 (rolls)
  boss     71.9
Purchases: rendement 29/30, frequence 7/8, vitesse 10/10 (max at 68.6 min,
94 % of the run), valeur 18/30, apparition 7/12, boost 19/30, tree 4 nodes,
titres chance 12/20, vitesse 7/8, rolls 30. Longest stretch without an
upgrade: 6.7 min.

Seeds 0..9: median 74.0 min, min 67.2, max 78.0; every seed wins in 1
attempt; boss hit share median 7.9 %. Every test of tests/QuaisSim.spec.luau
passes (vitesse useful thanks to the walk into the rooms).
]]

--[[ Run of 2026-12-03, MONEY ECONOMY x10 (decided after a playtest: the game
must start at 10 money per second and stair prices must rise at every step
instead of staying at 1 then 2). Every MONEY quantity is multiplied by 10:
Stairs.base 1 -> 10, Doors.registre 10 -> 100, Registre baseCost 10/40/20 ->
100/400/200, Titres chance 3200 -> 32000, vitesse 3900 -> 39000, rollCost 950
-> 9500, Income.baseTickMoney 1 -> 10, and in ArbreLayout the two argent nodes
20000 -> 200000 and 200000 -> 2000000. Jetons prices, growth factors, levels
and every other value are unchanged. Same simulator and policy as the runs
below ("achat le plus rentable", seeds 0..9). Everything scales together, so
the times are the same as in the 2026-12-02 run below (no drift).

Seeds 0..9: median 69.9 min, min 63.8, max 77.2; every seed wins in 1 attempt
(16 to 21 hits). The registre is reached at 0.50 min on every seed.
Seed 0: boss beaten at 68.2 min. Timeline (minute of the first arrival):
registre 0.50, den 7.93, caisses 22.4, arbre 45.4, titres 57.7, boss 66.8.

Stair prices (whole numbers, 3 digits at most): steps 1..12 cost 10 11 12 13
14 15 16 18 19 21 23 25, so the price rises at every step from the first.
Steps 1..10 cost 149 in all (14.9 s at the starting 10 per second), stair 50
570, 90 15.4K, 130 419K, 150 2.18M, 170 11.4M. The registre door costs 100.
tests/StepConfig.spec.luau checks stair n + 1 > stair n for n = 1..169.
]]

--[[ Run of 2026-12-02 after commit ba0c765 (registre door 100 -> 10, the only
change; every other price and tuning value as in the Task 13 run below). Same
simulator and policy (tools/sim_quais/simulate.luau, "achat le plus
rentable"). These numbers replace the Task 13 run, kept below for history.

Seed 0: boss beaten at 68.2 min, 1 attempt, 21 hits (4.9 % of the hp per
hit). Timeline (minute of the first arrival): registre 0.50, den 7.9,
caisses 22.4, arbre 45.4, titres 57.7, boss 66.8. Doors bought at: registre
0.42 (25 money: flight 15 + door 10 at the starting 1/s), den 7.6,
caisses 22.1, arbre 44.8, titres 57.2, boss 66.3.
Purchases: stairs 170, doors 6, rendement 29/30, frequence 7/8, vitesse
10/10 (max at 61.7 min, 90 % of the run), valeur 14/30, apparition 5/12,
boost 14/30, tree 4 nodes, titres chance 13/20, titres vitesse 7/8, title
rolls 30. Longest stretch without an upgrade: 5.1 min.

Seeds 0..9: median 69.9 min (Task 13: 71.4), min 63.8, max 77.2; every seed
wins in 1 attempt; the registre is reached at 0.50 min on every seed (Task
13: 2.02); boss hit share min 4.9 %, median 5.3 %, max 6.6 % (16 to 21 hits).

Each button frozen at level 0, median minutes over the same seeds (base
69.9): rendement no win in 4 h, frequence 86.4, vitesse 72.9, valeur 89.5,
apparition 70.8, boost 171.2, titres chance 71.8, titres vitesse 70.7.

The registre test of tests/QuaisSim.spec.luau keeps its formula (flight +
door at the starting income + walk + 10 s); with the 10 door its bound is
0.67 min, well under its 2.25 min cap.
]]

--[[ Task 13, run of 2026-12-02: DOORS, NO PRICE CHANGED. Every room now has a
door (Doors above at the time: registre 100, since 10, see the run above; the
other five 0) that is bought once the
room's steps are owned; a room opens only through its open door. The
simulator buys a door as soon as its stair is owned and its price
affordable, before the next flight. Every price below is unchanged; the
numbers of this run replace the Task 12 run that follows (kept for history).

Seed 0: boss beaten at 69.7 min, 1 attempt, 21 hits (4.9 % of the hp per
hit). Timeline (minute of the first arrival): registre 2.02, den 9.4,
caisses 23.8, arbre 46.9, titres 59.1, boss 68.3. Doors bought at: registre
1.93 (115 money: flight 15 + door 100 at the starting 1/s), den 9.1,
caisses 23.6, arbre 46.3, titres 58.7, boss 67.8.
Purchases: stairs 170, doors 6, rendement 29/30, frequence 7/8, vitesse
10/10 (max at 63.2 min, 91 % of the run), valeur 14/30, apparition 5/12,
boost 14/30, tree 4 nodes, titres chance 13/20, titres vitesse 7/8, title
rolls 30. Longest stretch without an upgrade: 5.1 min.

Seeds 0..9: median 71.4 min (Task 12: 69.7), min 65.3, max 78.7; every seed
wins in 1 attempt; the registre is reached at 2.02 min (Task 12: 0.33); boss
hit share min 4.9 %, median 5.3 %, max 6.6 % (16 to 21 hits).

Each button frozen at level 0, median minutes over the same seeds (base
71.4): rendement no win in 4 h, frequence 87.9, vitesse 74.4, valeur 91.0,
apparition 72.3, boost 172.7, titres chance 73.2, titres vitesse 72.2.

Test changed, not a price: "the registre is reached within about a minute"
(<= 1.25 min) cannot hold with a 100 door at the starting income of 1/s and
no upgrade before the registre; it now bounds the arrival by the flight plus
the door at that income plus the walk (+10 s), and that bound by 2.25 min.
]]

--[[ Re-tuned in Task 12 (fix round 1), run of 2026-12-02: the stairs are the
170 steps of the real tower (rooms at steps 10, 50, 90, 130, 150, 170; walks
of 0.5 s per step between two rooms; the player starts outside every room).
Simulator: tools/sim_quais/simulate.luau, policy "achat le plus rentable"
(greedy payback).

SIMULATOR ASSUMPTION (new in Task 12): steps between two landings are worth
nothing on their own, so the player saves for the whole flight up to the next
landing and buys it at once, as soon as all of it is affordable; upgrades
cheaper than that flight are bought while saving (a flight plays the part one
stair played on the 25-step staircase). Buying every step as soon as
affordable kept the wallet under one step's price, starved the upgrades and
could only be tuned with every money button /25 (fractional prices) and a
growth band 0.004 wide; that first attempt is reverted.

Stair prices are whole numbers >= 1 with at most 3 significant digits
(Pricing.stairCost, half up), so StepConfig.format and the HUD show exactly
what is charged.

Changed in Task 12 (old -> new): only Stairs. base 18 -> 1, growth 1.78 ->
1.086; perRoom 5 -> roomSteps (10/50/90/130/150/170) and total 170;
walkSeconds 20 (per room) -> walkSecondsPerStep 0.5. Every other price is the
Task 9 value; no cheap first flight.

Final values:
- Stairs: base 1, growth 1.086. Steps 1..12 cost 1 1 1 1 1 2 2 2 2 2 2 2;
  stair 50 costs 57, 90 1.54K, 130 41.9K, 150 218K, 170 1.14M. Whole flights:
  1..10 15 (15 s at the starting 1/s), 11..50 691, 51..90 18.8K, 91..130
  509K, 131..150 2.23M, 151..170 11.6M.
- Registre: rendement 10 x 1.63^n, frequence 40 x 6.5^n, vitesse 20 x 3.1^n.
- Caisses (jetons): valeur 5 x 1.35^n, apparition 20 x 1.77^n, boost 14 x
  1.22^n.
- Titres: chance 3200 x 1.48^n, vitesse 3900 x 2.37^n, rollCost 950.
- Tree: depart_argent 20000 and plus_argent_2 200000 argent; plus_coffres_1
  150, chance_contrebande_1 60, plus_caisses_1 200, portee_ramassage_1 400,
  caisses_dorees_1 600 jetons.

Seed 0: boss beaten at 68.0 min, 1 attempt, 21 hits (4.9 % of the hp per hit).
Timeline (minute of the first arrival): registre 0.33, den 7.8, caisses 22.2,
arbre 45.3, titres 57.5, boss 66.7, won 68.0.
Purchases: stairs 170, rendement 29/30, frequence 7/8, vitesse 10/10 (max at
61.5 min, 90 % of the run), valeur 14/30, apparition 5/12, boost 14/30, tree
4 nodes, titres chance 13/20, titres vitesse 7/8, title rolls 30. Longest
stretch without an upgrade: 5.1 min.

Seeds 0..9: median 69.7 min, min 63.6, max 77.0; every seed wins in 1 attempt;
the registre is reached at 0.33 min; boss hit share min 4.9 %, median 5.3 %,
max 6.6 % (16 to 21 hits). Hits at the last stair bought 10 min or more before
the boss (stair 130 or 150) vs at boss start: 50 (damage floor) vs 16-21.

Each button frozen at level 0, median minutes over the same seeds (base 69.7):
rendement no win in 4 h, frequence 86.2, vitesse 72.7, valeur 89.4,
apparition 70.6, boost 171.0, titres chance 71.6, titres vitesse 70.6.

Band (base 1, everything else fixed) where every simulator test passes:
growth 1.082 to 1.090 (median 63.2 to 77.4 min). 1.080: boss hit share median
3.3 % (needs > 4 %); 1.092: median 81.0 min (needs <= 78). That is 0.74 % of
the growth, against 3.4 % in Task 9 (1.75 to 1.81), but a stair price is
growth^(n - 1) with n up to 170 instead of 25: across the band the last stair
changes x3.5 here against x2.2 in Task 9, so in prices the band is wider. What
bounds it is the 62-78 min window and the boss hit share. With base 2 the band
is 1.078 to 1.084.
]]
