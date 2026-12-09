--!strict
-- Tuning of zone 2 (docs/economy-loops.md, sections 4 to 6): pure data, tuned
-- with the zone 2 simulator tools/sim_zone2/simulate.luau (run it with
-- `lune run tools/sim_zone2/report 10`). DRAFT for the owner: the theme
-- (Helion Sands, decided 2026-12-09) is fixed. Six rooms, as zone 2 of the
-- reference (owner, 2026-12-09): landings 121 and 143 have no room. Core/Incubators reads Zone2Tuning.Incubators (Gameloop,
-- 2026-12-09); nothing else in the game reads this file yet.
--
-- Money numbers are plain numbers (they stay under 1e20 in zone 2); the game
-- turns them into BigNum where money flows.

--- One item of a zone 2 chest room: like QuaisTuning.ChestItem, its bonus at
--- MAX per currency, with `relics` (the incubators' currency) in place of the
--- zone 1 jetons.
export type ChestItem = {
	id: string,
	oneIn: number,
	cap: number,
	bonus: { money: number?, relics: number?, luck: number? },
}

export type ChestRoom = {
	id: string,
	strikeInterval: number, -- seconds between two hits
	moneyPerStrike: number, -- fixed for good (rule 83)
	items: { ChestItem },
	shiny: { oneIn: number, factor: number },
}

--- One plate of the second tree (rule 7): one currency each, alternating
--- along a branch; `needs` is the plate before it on its branch (nil: next to
--- the start plate).
export type TreePlate = {
	id: string,
	needs: string?,
	cost: number,
	currency: "argent" | "reliques",
	effect: {
		key: "moneyMult" | "relicsMult" | "strikeLuck" | "strikeSpeed" | "spinSpeed",
		value: number,
	},
}

--- One merchant item (rule 9): `levels` levels, the first costs `baseCost`
--- money, each next one x`costGrowth`; each level adds `perLevel` to the
--- multiplier of each key (+0.2 = +20 %).
export type MerchantItem = {
	id: string,
	rarity: "Common" | "Uncommon" | "Epic" | "Legendary" | "Mythic" | "Divine",
	levels: number,
	baseCost: number,
	costGrowth: number,
	perLevel: { [string]: number },
}

local Zone2Tuning = {
	-- What the player brings from zone 1: one rebirth (money x10, rule 15) on
	-- top of zone 1 played to its reference (BossReference.income).
	start = {
		rebirths = 1,
	},

	-- Stairs 89 to 176 (88 steps, as zone 1), one flight per room, each ending
	-- on its room's landing. Stair n of a flight costs start x growth^(n - its
	-- first), rounded as zone 1 (Pricing.flightStairCost). The first stair is
	-- zone 1's last x NextZone.priceMultiplier (10).
	Stairs = {
		first = 89,
		flights = {
			{ to = 99, start = 3.66e9, growth = 1.299 },
			{ to = 110, start = 5.26e10, growth = 1.042 },
			{ to = 132, start = 8.4e10, growth = 1.129 },
			{ to = 154, start = 1.13e12, growth = 1.087 },
			{ to = 165, start = 7.98e12, growth = 1.347 },
			{ to = 176, start = 4.08e14, growth = 1.1 },
		},
		roomSteps = {
			sables = 99,
			incubateurs = 110,
			marchand = 132,
			profonds = 154,
			speciales = 165,
			boss = 176,
		},
		walkSecondsPerStep = 0.5,
	},

	Doors = {
		sables = 2.3e10,
		incubateurs = 8e10,
		marchand = 9.8e11,
		profonds = 7.6e12,
		speciales = 6.5e13,
		boss = 8.4e14,
	},

	-- The two chest rooms: a fixed price per hit (rule 83, about 10 % of the
	-- income when the room opens), items from common to very rare.
	Sables = {
		id = "sables",
		strikeInterval = 1,
		moneyPerStrike = 8e7,
		items = {
			{ id = "sable", oneIn = 1, cap = 50, bonus = { money = 1 } },
			{ id = "tesson", oneIn = 5, cap = 40, bonus = { relics = 0.5 } },
			{ id = "scarabee", oneIn = 15, cap = 30, bonus = { money = 2 } },
			{ id = "dent", oneIn = 50, cap = 25, bonus = { luck = 0.3 } },
			{ id = "amulette", oneIn = 200, cap = 20, bonus = { money = 3, relics = 1 } },
			{ id = "masque", oneIn = 1000, cap = 15, bonus = { money = 5 } },
			{ id = "sceptre", oneIn = 5000, cap = 10, bonus = { relics = 3, luck = 0.5 } },
			{ id = "urne", oneIn = 25000, cap = 6, bonus = { money = 8, relics = 2 } },
			{ id = "carte", oneIn = 100000, cap = 4, bonus = { money = 12, relics = 4, luck = 1 } },
			{ id = "oeil", oneIn = 500000, cap = 3, bonus = { money = 20, relics = 6, luck = 2 } },
		},
		shiny = { oneIn = 1500, factor = 2 },
	} :: ChestRoom,

	Profonds = {
		id = "profonds",
		strikeInterval = 1,
		moneyPerStrike = 2.5e10,
		items = {
			{ id = "os", oneIn = 1, cap = 50, bonus = { money = 2 } },
			{ id = "jarre", oneIn = 8, cap = 40, bonus = { relics = 2 } },
			{ id = "lame", oneIn = 40, cap = 30, bonus = { money = 4 } },
			{ id = "talisman", oneIn = 200, cap = 25, bonus = { luck = 0.5, relics = 2 } },
			{ id = "couronne", oneIn = 1000, cap = 20, bonus = { money = 8 } },
			{ id = "idole", oneIn = 5000, cap = 15, bonus = { money = 10, relics = 5 } },
			{ id = "sarcophage", oneIn = 30000, cap = 10, bonus = { money = 15, luck = 1 } },
			{ id = "joyau", oneIn = 200000, cap = 6, bonus = { money = 20, relics = 10 } },
			{
				id = "astrolabe",
				oneIn = 1500000,
				cap = 4,
				bonus = { money = 30, relics = 15, luck = 2 },
			},
			{
				id = "coeur",
				oneIn = 10000000,
				cap = 3,
				bonus = { money = 50, relics = 25, luck = 3 },
			},
		},
		shiny = { oneIn = 1500, factor = 2 },
	} :: ChestRoom,

	-- The incubators (owner's rules, docs/reference/rules-inbox/gameloop.md):
	-- six machines, a sand tornado, then 1, 2 or 5 relics; the player walks on
	-- the machine's plate to collect and start it again. Every upgrade
	-- MULTIPLIES per level, as in the reference (x1.25 and x1.3 a level).
	Incubators = {
		count = 6,
		spinTime = 15, -- seconds of tornado at speed level 0
		firstReady = true, -- the first machine is ready when the room opens
		collectSeconds = 2, -- walking from one plate to the next
		items = {
			{ relics = 1, weight = 70 },
			{ relics = 2, weight = 25 },
			{ relics = 5, weight = 5 },
		},
		buyCost = { 6, 60, 1200, 20000, 350000 }, -- incubators 2 to 6, relics
		value = { maxLevel = 30, growth = 1.25, baseCost = 3, costGrowth = 1.7 },
		speed = { maxLevel = 10, step = 0.15, baseCost = 15, costGrowth = 3.5 },
		money = { maxLevel = 30, growth = 1.26, baseCost = 8, costGrowth = 1.8 },
	},

	-- The zone 2 tree (owner, 2026-12-08): at the back of zone 1's tree room,
	-- its desert part, open from the rebirth on (so from the start of zone 2,
	-- by teleport). Three branches from a money
	-- start plate, money and relics alternating.
	Arbre = {
		{
			id = "depart",
			cost = 5e11,
			currency = "argent",
			effect = { key = "moneyMult", value = 1.5 },
		},
		{
			id = "r1",
			needs = "depart",
			cost = 300,
			currency = "reliques",
			effect = { key = "relicsMult", value = 1.5 },
		},
		{
			id = "r2",
			needs = "r1",
			cost = 3e12,
			currency = "argent",
			effect = { key = "spinSpeed", value = 1.2 },
		},
		{
			id = "r3",
			needs = "r2",
			cost = 8000,
			currency = "reliques",
			effect = { key = "relicsMult", value = 2 },
		},
		{
			id = "m1",
			needs = "depart",
			cost = 800,
			currency = "reliques",
			effect = { key = "moneyMult", value = 1.5 },
		},
		{
			id = "m2",
			needs = "m1",
			cost = 8e12,
			currency = "argent",
			effect = { key = "moneyMult", value = 2 },
		},
		{
			id = "m3",
			needs = "m2",
			cost = 20000,
			currency = "reliques",
			effect = { key = "moneyMult", value = 2 },
		},
		{
			id = "c1",
			needs = "depart",
			cost = 200,
			currency = "reliques",
			effect = { key = "strikeLuck", value = 1.5 },
		},
		{
			id = "c2",
			needs = "c1",
			cost = 2e12,
			currency = "argent",
			effect = { key = "strikeSpeed", value = 1.25 },
		},
		{
			id = "c3",
			needs = "c2",
			cost = 5000,
			currency = "reliques",
			effect = { key = "strikeLuck", value = 2 },
		},
		{
			id = "c4",
			needs = "c3",
			cost = 3e13,
			currency = "argent",
			effect = { key = "strikeSpeed", value = 1.25 },
		},
	} :: { TreePlate },

	-- The merchant (rule 9, references 35 to 37): every `restockSeconds` each
	-- item not at MAX comes back in stock with its rarity's chance, one level
	-- at a time; prices in money.
	Merchant = {
		restockSeconds = 300,
		stockChance = {
			Common = 0.9,
			Uncommon = 0.6,
			Epic = 0.35,
			Legendary = 0.2,
			Mythic = 0.1,
			Divine = 0.05,
		},
		items = {
			{
				id = "fortune",
				rarity = "Common",
				levels = 5,
				baseCost = 3e12,
				costGrowth = 3,
				perLevel = { moneyMult = 0.2 },
			},
			{
				id = "poussiere",
				rarity = "Common",
				levels = 5,
				baseCost = 3e12,
				costGrowth = 3,
				perLevel = { relicsMult = 0.2 },
			},
			{
				id = "flair",
				rarity = "Uncommon",
				levels = 5,
				baseCost = 1e13,
				costGrowth = 3,
				perLevel = { strikeLuck = 0.1 },
			},
			{
				id = "vent",
				rarity = "Epic",
				levels = 4,
				baseCost = 3e13,
				costGrowth = 4,
				perLevel = { spinSpeed = 0.1 },
			},
			{
				id = "mirage",
				rarity = "Legendary",
				levels = 3,
				baseCost = 1.5e14,
				costGrowth = 5,
				perLevel = { moneyMult = 0.5, relicsMult = 0.5 },
			},
			{
				id = "oasis",
				rarity = "Mythic",
				levels = 3,
				baseCost = 6e14,
				costGrowth = 5,
				perLevel = { strikeLuck = 0.5, moneyMult = 0.5 },
			},
		} :: { MerchantItem },
	},

	-- The special upgrades room (landing 165, owner 2026-12-09): it acts on
	-- zone 1 only (rule 8). No crates rebirth. Every rebirth resets every
	-- zone, so `garderZone1` keeps all of zone 1 from the next rebirth on (the
	-- player starts again at zone 1's boss room and climbs zone 2 again).
	-- `ramassage` picks the crates up wherever the player is, at a share of
	-- the crates room's rate (the room itself stays at 100 %, so it keeps a
	-- use). `grandBoost`, paid in money like the whole room: the crates' money boost goes on
	-- past its zone 1 MAX (x7), x`growth` a level, so zone 1 still multiplies
	-- the money of zone 2. Not simulated (they pay off after rebirth 2): the
	-- model is in docs/economy-loops.md, section 7.
	Speciales = {
		garderZone1 = { cost = 1e15 }, -- money, once: about the rebirth 2 price
		ramassage = {
			shares = { 0.25, 0.5 }, -- share of the crates room's rate, per level
			costs = { 2e14, 2e15 }, -- money
		},
		grandBoost = { maxLevel = 20, growth = 1.19, baseCost = 1e14, costGrowth = 1.35 }, -- money (owner 2026-12-09: this room is paid in money only), MAX (x32) in the pass after rebirth 2
	},

	-- Boss 2: hp = incomeSeconds of the reference income (the most a player
	-- reaches in zone 2, as zone 1's Boss.reference); one sword hit a second
	-- dealing the money per second (rule 76).
	Boss = {
		-- fixed hp (rule 18b): incomeSeconds x the reference income below
		-- (1.92e13/s, simulator run of 2026-12-09); never grows with rebirths
		hp = 5.77e14,
		incomeSeconds = 30,
		lives = 3,
		hitInterval = 1,
		touchChance = 0.02,
		-- The reference, what the median simulated player holds when the boss
		-- door opens (run of 2026-12-09 below), a little under it so the fight
		-- takes about 15 hits: every incubator, these upgrade levels, these
		-- tree plates, the merchant at these levels, this
		-- share of each chest item's cap (no shiny).
		reference = {
			incubators = { value = 18, speed = 6, money = 18 },
			tree = { "depart", "r1", "r2", "r3", "m1", "m2", "m3", "c1", "c2", "c3", "c4" },
			merchant = { fortune = 2 },
			sablesShare = 0.8,
			profondsShare = 0,
		},
	},

	-- Rebirth 2: the price of the next step (owner, 2026-12-08), money x10:
	-- stair 177, the last flight's growth once more (tests/Zone2Sim.spec).
	-- Rebirth 2, at the zone 2 portal (stair 176), behind the boss 2 key
	-- (rule 67). Same gains as every zone rebirth (rule 15): money x10 again
	-- (QuaisTuning.Rebirth, per rebirth), zone 1 crates x3 again, and relics
	-- (this zone's loop resource) x relicsMultiplier per rebirth after the
	-- first. Resets zones 1 and 2 (stairs, doors, room upgrades, chest finds,
	-- both trees, incubators, relics, merchant levels, money); keeps the owned
	-- titles, the rebirth count and the special upgrades (rule 8), and all of
	-- zone 1 if garderZone1 is owned.
	Rebirth = {
		price = 1.16e15, -- stair 177 (rule 129)
		relicsMultiplier = 3,
	},
}

-- RECORD
-- Run of 2026-12-09 (10 seeds, policy "achat le plus rentable", arriving
-- after rebirth 1 at 6.36e8/s). Six rooms as zone 2 of the reference (owner,
-- 2026-12-09: the Sun Stele dropped, landings 121 and 143 empty); the zone 2
-- tree sits in zone 1's tree room, open from the start of the zone. Flight
-- starts follow the zone 1 rule (above the last stair and the door before),
-- growths and doors were fitted to the planned arrivals (the boss flight
-- kept flat, 1.1, so stair 177, the rebirth 2 price, stays near the boss
-- income); the boss reference is a little under the median player at the
-- boss door.
--   room          arrival (median)  income there
--   sables          6.0 min          7.2e8/s
--   incubateurs    14.0 min          4.4e9/s
--   marchand       28.0 min          2.2e10/s
--   profonds       43.5 min          2.2e11/s
--   speciales      54.5 min          1.7e12/s
--   boss           67.2 min          2.8e13/s
-- Boss beaten at 68.1 min median (54.6 to 72.2), first fight on every seed,
-- 19 hits median (25 at most); rebirth 2 (1.16e15) paid at once (7 s at
-- most). At the boss: chest items x31, incubators' money x64 (level 18),
-- tree x9, merchant x2.5; relics x5 100, 5 incubators of 6, value 22/30,
-- speed 8/10. The player spends 65 % of the zone in the incubators room.

return Zone2Tuning
