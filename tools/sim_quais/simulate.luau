--!strict
-- Simulator of Les Quais: plays the zone second by second with the pure Core
-- rules and the numbers of QuaisTuning / ArbreLayout, from the first step to the
-- boss beaten. Headless (Lune), fully deterministic (seeded LCG streams).
--
--   simulate.run("achat le plus rentable", { disable = { "rendement" } }?)
--
-- MODEL (1 s steps)
-- - Rooms in order registre, den, caisses, arbre, titres, boss; a room opens
--   when its stair is bought (Stairs.roomSteps: the steps of the tower a
--   player must own to enter it, Stairs.total steps in all) AND its door is
--   bought (QuaisTuning.Doors, money, once; a free door too, as the game's
--   QuaisSession.buyDoor). The door is bought, from anywhere, as soon as its
--   stair is owned and its price affordable, before the next flight. Stair
--   prices are Pricing.stairCost (whole numbers, the price the game charges).
-- - ASSUMPTION, stairs by whole flights: the steps between two landings (room
--   thresholds) are worth nothing on their own, so a sensible player saves for
--   the whole flight up to the next landing and buys all of it at once, from
--   anywhere, in no time, as soon as the whole flight is affordable; never a
--   part of a flight. (Buying every step as soon as affordable kept the wallet
--   under one step's price, so upgrades starved and the tuning needed
--   fractional prices; see the record at the end of QuaisTuning.)
-- - The player starts outside every room, at the bottom of the tower (step 0),
--   earning the Registre income only, and goes to the registre once it opens.
--   Then the player is in exactly one room, or on the way. Going to a room
--   already reached is a teleport (the game's free Téléportation window, to
--   the room's landing) then a walk in through its door: TELEPORT_SECONDS +
--   WALK_IN_SECONDS / Registre.speedMultiplier(vitesse). The first arrival in
--   a room is a climb: the same, with (steps from the highest landing reached
--   to the room) x Stairs.walkSecondsPerStep added to the walk (no teleport
--   when the player starts outside every room). The way ends inside a second,
--   and the rest of that second counts in the new room.
-- - The Registre pays everywhere (Income.perSecond(state, nil)); Jetons only
--   in "caisses"; title rolls only in "titres" (one per Titres.rollInterval,
--   each paying Titres.rollCost). In "den" the player stands in the strike
--   square and strikes the chest every Income.strikeInterval seconds, as
--   QuaisSession.tick does: each strike pays Income.moneyPerStrike, then
--   Income.rollsPerHit times Chests.rollStrike (luck = Income.strikeLuck: the
--   tree x the rebirths x Chest Luck, rules 83 and 87) and Chests.rollShiny
--   find an item (Chests.applyFind). The finds raise the multipliers Income
--   reads (money, jetons) and the luck of the title roll (Titres.rollLuck:
--   the Chance button, capped at x4, times the chests' luck). Every rule is
--   the real module's; the simulator copies none.
-- - A button is bought only while standing in its room.
--
-- POLICY "achat le plus rentable" (greedy payback)
-- - Every purchase gets a payback in seconds:
--       payback = (cost / rate of its currency) / relative gain
--   i.e. the seconds of earning needed to pay it, divided by the relative
--   income gain it brings. Money is earned at M = Income.perSecond in the
--   best money room (den once open), Jetons at J = jetons/s in "caisses".
--   The relative gain is always a gain of MONEY income:
--   * money buttons (rendement, frequence, boost, money tree nodes, more
--     chests) re-evaluate M with the level + 1;
--   * the chest room's upgrades (rule 87: denLoot, denSpeed, denLuck), bought
--     in the den, are valued like the tree's strike plates: the extra money
--     of faster hits plus the money bonus of the items found faster within
--     PAYBACK_HORIZON at the den's time share (chestGainRate counts every
--     roll of a hit);
--   * jetons have no value of their own, only what they buy. A jetons
--     producer (valeur, apparition) is worth the money its extra jetons buy:
--     extra jetons/s x PAYBACK_HORIZON x share of time spent in the caisses,
--     each jeton worth the money gain per jeton of the best jetons sink (the
--     boost or a jetons tree node: relative money gain / jetons cost). With no
--     sink left, a producer is worth nothing;
--   * a roulette button (titres chance, titres vitesse) is worth the extra
--     expected title gain of the rolling done within PAYBACK_HORIZON at the
--     observed share of time spent in the titres; the strike-luck node
--     likewise with the money bonus of the items it finds and the time share
--     of the den (the jetons and luck bonuses of the items are not valued);
--   * walking speed = share of time spent walking x walking time saved;
--   * one title roll = expected gain of one roll, and its seconds add the roll
--     interval (a roll costs time as well as money, or the cheap rolls would
--     keep the player in the room forever).
--   A time share is measured since the room opened, floored at SHARE_FLOOR.
--   Titles are ranked by moneyMult; a jetonsMult title counts for half.
--   Tree nodes whose effect Income does not read (maxAliveBonus, pickupRange,
--   goldenShare) have no gain and are never bought.
-- - Only purchases with payback <= PAYBACK_HORIZON are worth it. Each second
--   the next flight is bought first whenever all of it is affordable (from
--   anywhere); then, in the current room, the affordable worthwhile purchase
--   with the smallest payback is bought, again and again. So an upgrade is
--   only bought while the next flight is not affordable: in practice the
--   upgrades cheaper than the next flight get bought while saving for it (a
--   flight plays the part one stair played on the 25-step staircase).
-- - Room choice, when the player may leave (at once from a shop room,
--   registre or arbre; after MIN_STAY seconds from an earning room, den,
--   caisses or titres): boss door open -> boss. Else take the best
--   worthwhile purchase of every open room: the best affordable one -> go to
--   its room; none affordable and the best paid in jetons -> go to caisses to
--   earn them; otherwise (or nothing worth buying) -> earn money in the den
--   (the registre before the den opens).
-- - Boss: maxHp = BossReference.maxHp() (shared with the game session), the
--   reference being the most a player can reach (Boss.reference: every button
--   and node at max, the one reference title worn, the reference Smugglers' Den
--   counts, Registre income only, room nil). The player holds the sword's
--   button: one hit per Boss.hitInterval, damage exactly
--   BossFight.damage(Income.perSecond(state, "boss")) (no floor, rule 76),
--   touched with probability Boss.touchChance; after a lost fight he is put
--   out of the arena and presses Fight again RETRY_SECONDS later (no restart
--   countdown in the game, rule 76). The run ends when the boss is beaten, or
--   after MAX_SECONDS (bossWon = false).

-- selene: allow(incorrect_standard_library_use)
local BigNum = require("../../src/shared/Core/BigNum")

type BigNum = BigNum.BigNum

-- selene: allow(incorrect_standard_library_use)
local Registre = require("../../src/shared/Core/Registre")

-- selene: allow(incorrect_standard_library_use)
local Caisses = require("../../src/shared/Core/Caisses")

-- selene: allow(incorrect_standard_library_use)
local Chests = require("../../src/shared/Core/Chests")

-- selene: allow(incorrect_standard_library_use)
local Arbre = require("../../src/shared/Core/Arbre")

-- selene: allow(incorrect_standard_library_use)
local Titres = require("../../src/shared/Core/Titres")

-- selene: allow(incorrect_standard_library_use)
local BossFight = require("../../src/shared/Core/BossFight")

-- selene: allow(incorrect_standard_library_use)
local Income = require("../../src/shared/Core/Income")

-- selene: allow(incorrect_standard_library_use)
local DenUpgrades = require("../../src/shared/Core/DenUpgrades")

-- selene: allow(incorrect_standard_library_use)
local Pricing = require("../../src/shared/Core/Pricing")

-- selene: allow(incorrect_standard_library_use)
local BossReference = require("../../src/shared/Core/BossReference")

-- selene: allow(incorrect_standard_library_use)
local QuaisTuning = require("../../src/shared/Config/QuaisTuning")

-- selene: allow(incorrect_standard_library_use)
local ArbreLayout = require("../../src/shared/Config/ArbreLayout")

type State = Income.PlayerQuaisState
type Room = Income.Room

export type Result = {
	minutes: number,
	bossWon: boolean,
	-- minute of the first arrival in each room; "boss" is the first fight start
	timeline: { [string]: number },
	purchases: { [string]: number },
	bossAttempts: number,
	-- minute at which each button reached its max level (absent: never)
	maxedAt: { [string]: number },
	-- minutes of every purchase of each category, in order (tuning aid: are
	-- the jetons purchases spread across the run?)
	buyMinutes: { [string]: { number } },
	-- longest stretch (minutes) without an upgrade bought, before the boss
	longestGap: number,
	-- share of the boss hp taken by one hit at the first fight
	bossHitShare: number,
	-- hits dealt over every fight
	bossHits: number,
	-- share of the boss hp one hit would take with the income at each stair
	-- bought (index = stair): shows how late upgrades shorten the fight
	stairHitShares: { number },
	-- minute at which each stair was bought (index = stair)
	stairMinutes: { number },
	-- minute at which each room's door was bought
	doorMinutes: { [string]: number },
	-- minute of the first upgrade bought (a button, a node or a title roll;
	-- not a stair or a door)
	firstUpgrade: number?,
	-- entries into each room
	visits: { [string]: number },
	-- entries into each room after the next room up had opened: the player
	-- came back down to it (teleport) to keep playing it
	returns: { [string]: number },
	-- minute of the last purchase made in each room (buttons, nodes, rolls)
	lastBuy: { [string]: number },
	-- seconds spent in each room, before the boss
	roomSeconds: { [string]: number },
	-- money per second when the first fight starts: anywhere (the Registre)
	-- and in the den (the Registre plus the strikes)
	bossIncome: number,
	bossIncomeDen: number,
	-- money held when the run ends (the boss beaten): what a rebirth starts
	-- from (QuaisTuning.Rebirth.price)
	moneyAtEnd: number,
	-- what a rebirth at the end of this run keeps (Options.carry of the next)
	carry: Carry,
	-- strikes done in the den, in all
	strikes: number,
	-- items at MAX when the first fight starts, and the ids of those at MAX
	chestsMaxed: number,
	chestsMaxedIds: { string },
	-- minute at which each item first reached MAX (absent: never)
	itemMaxedAt: { [string]: number },
	-- seconds spent in the den before the first arrival in the next room
	denFirstPassSeconds: number,
	-- the player's state when the first fight starts
	bossState: State?,
	-- Registre buttons bought before the first fight, in order, and the
	-- minute of each of those purchases
	registreOrder: { string },
	registreMinutes: { number },
}

export type Options = {
	disable: { string }?, -- purchase categories never bought (sensitivity runs)
	trace: boolean?, -- print one line per stair bought (tuning aid)
	seed: number?, -- shifts every random stream (robustness checks); default 0
	rebirths: number?, -- rebirths done before this run (Income.rebirthMultiplier)
	-- what a rebirth keeps from the life before (QuaisSession.rebirth): the
	-- titles owned and equipped; nil for a first life
	carry: Carry?,
}

--- What a life leaves to the next one after a rebirth (Result.carry): the
--- titles. The chest room's finds and upgrades start again (rule 85); the
--- titles room's Chance and Roll speed are bought again (owner, 2026-12-08).
export type Carry = {
	owned: { string },
	equipped: { string },
}

local POLICIES = { ["achat le plus rentable"] = true }

local MIN_STAY = 20 -- seconds in an earning room before leaving it
local TELEPORT_SECONDS = 2 -- open the window, click, land on the landing
local WALK_IN_SECONDS = 4 -- from the landing to where the room is played, at speed x1
local RETRY_SECONDS = 5 -- a lost fight: walk back into the arena and press Fight
local PAYBACK_HORIZON = 600 -- a purchase that pays back slower is not worth it
local SHARE_FLOOR = 0.1 -- smallest time share assumed for a room (or for walking)
local JETONS_TITLE_WEIGHT = 0.5 -- a jetonsMult title counts for half a moneyMult one
local MAX_SECONDS = 4 * 3600
local SEED_DEN, SEED_TITRES, SEED_BOSS = 1234, 5678, 9012

local ROOMS: { Room } = { "registre", "den", "caisses", "arbre", "titres", "boss" }
local SHOP_ROOMS = { registre = true, arbre = true }

local Stairs = QuaisTuning.Stairs
local TitresTuning = QuaisTuning.Titres
local IncomeTuning = QuaisTuning.Income
local BossTuning = QuaisTuning.Boss
local SmugglersDen = QuaisTuning.SmugglersDen

-- the chest room's buttons (QuaisRequests) and their DenUpgrades id (rule 87)
local DEN_KEYS: { [string]: DenUpgrades.Upgrade } = {
	denLoot = "loot",
	denSpeed = "speed",
	denLuck = "luck",
}

-- Lune has no global Random: a seeded LCG (Numerical Recipes constants) with
-- the NextNumber() contract of a Roblox Random, uniform in [0, 1).
local function newRng(seed: number)
	local state = seed % 4294967296
	return {
		NextNumber = function(_self: any): number
			state = (state * 1664525 + 1013904223) % 4294967296
			return state / 4294967296
		end,
	}
end

local function itemOf(id: string): Chests.ChestItem?
	for _, item in SmugglersDen.items do
		if item.id == id then
			return item
		end
	end
	return nil
end

local function cloneState(q: State): State
	return {
		registre = table.clone(q.registre),
		caisses = table.clone(q.caisses),
		smugglersDen = {
			counts = table.clone(q.smugglersDen.counts),
			shiny = table.clone(q.smugglersDen.shiny),
		},
		denUpgrades = table.clone(q.denUpgrades :: DenUpgrades.Levels),
		arbre = table.clone(q.arbre),
		titres = {
			equipped = table.clone(q.titres.equipped),
			chanceLevel = q.titres.chanceLevel,
			vitesseLevel = q.titres.vitesseLevel,
		},
		rebirths = q.rebirths,
	}
end

-- Titles ------------------------------------------------------------------

local function titleScore(id: string): number
	local score = 1
	for _, line in Titres.lines(id) do
		if line.key == "moneyMult" then
			score *= line.value
		elseif line.key == "jetonsMult" then
			score *= 1 + (line.value - 1) * JETONS_TITLE_WEIGHT
		end
	end
	return score
end

-- The best owned titles the player can wear (rule 84: one, maxEquipped),
-- best first; ties keep the list order.
local function bestWorn(owned: { string }): { string }
	local sorted = table.clone(owned)
	table.sort(sorted, function(a, b)
		return titleScore(a) > titleScore(b)
	end)
	return Titres.worn(sorted)
end

local function wornScore(owned: { string }): number
	local product = 1
	for _, id in bestWorn(owned) do
		product *= titleScore(id)
	end
	return product
end

-- Probability of each entry of a rarest-first roll (the rules of Chests and
-- Titres), as a list aligned on `entries`.
local function rollOdds(entries: { any }, luck: number): { number }
	local odds = table.create(#entries, 0)
	local remaining = 1
	for i = #entries, 1, -1 do
		local oneIn = entries[i].oneIn
		local hit = if oneIn > 1 then math.min(1, luck / oneIn) else 1
		odds[i] = remaining * hit
		remaining *= 1 - hit
	end
	return odds
end

-- Expected relative income gain of one title roll.
local function rollGain(owned: { string }, luck: number): number
	local base = wornScore(owned)
	local odds = rollOdds(TitresTuning.list, math.max(1, luck))
	local gain = 0
	for i, entry in TitresTuning.list do
		if odds[i] > 0 and table.find(owned, entry.id) == nil then
			local with = table.clone(owned)
			table.insert(with, entry.id)
			gain += odds[i] * (wornScore(with) / base - 1)
		end
	end
	return gain
end

-- Chests ---------------------------------------------------------------------

-- Luck of the strikes: the tree's strikeLuck x the rebirths' luck (rule 83; the
-- Chance button feeds the title roll only).
local function strikeLuck(q: State): number
	return Income.strikeLuck(q)
end

-- Luck of a title roll, as the session computes it.
local function titresLuck(q: State, ownedCount: number?): number
	return Titres.rollLuck(
		q.titres.chanceLevel,
		Chests.multipliers(SmugglersDen, q.smugglersDen).luck,
		ownedCount
	)
end

-- Expected relative gain of the money multiplier per second spent striking
-- (the money bonus of the items only, never their jetons or luck bonus).
local function chestGainRate(q: State): number
	local open: { Chests.ChestItem } = {}
	for _, item in SmugglersDen.items do
		if Chests.countOf(SmugglersDen, q.smugglersDen, item.id) < item.cap then
			table.insert(open, item)
		end
	end
	local odds = rollOdds(open, math.max(1, strikeLuck(q)))
	local base = Chests.multipliers(SmugglersDen, q.smugglersDen).money
	local gain = 0
	for i, item in open do
		local after = Chests.applyFind(SmugglersDen, q.smugglersDen, item.id, false)
		gain += odds[i] * (Chests.multipliers(SmugglersDen, after).money / base - 1)
	end
	return gain * Income.rollsPerHit(q) / Income.strikeInterval(q)
end

-- Relative income gain per second spent rolling titles.
local function rollGainRate(q: State, owned: { string }): number
	return rollGain(owned, titresLuck(q, #owned)) / Titres.rollInterval(q.titres.vitesseLevel)
end

-- Purchases ------------------------------------------------------------------

type Currency = "argent" | "jetons"

type Candidate = {
	key: string, -- purchase category
	node: string?, -- tree node id
	room: Room,
	currency: Currency,
	cost: number, -- jetons
	costMoney: BigNum, -- money
	payback: number,
}

-- Prices come from Pricing, the formulas of the game session (jetons prices
-- are whole numbers).
local function moneyCost(cfg: any, level: number): BigNum
	return Pricing.upgradeCost(cfg.baseCost, cfg.costGrowth, level)
end

local function upgradeCost(cfg: any, level: number): number
	return Pricing.jetonsCost(cfg.baseCost, cfg.costGrowth, level)
end

local function run(policy: string, options: Options?): Result
	if not POLICIES[policy] then
		error(`unknown policy: {policy}`)
	end
	local disabled: { [string]: boolean } = {}
	if options and options.disable then
		for _, key in options.disable do
			disabled[key] = true
		end
	end

	local totalStairs = Stairs.total
	local carry = if options then options.carry else nil

	local q: State = {
		registre = { rendement = 0, frequence = 0, vitesse = 0 },
		caisses = { valeur = 0, apparition = 0, boost = 0 },
		smugglersDen = { counts = {}, shiny = {} },
		denUpgrades = DenUpgrades.new(),
		arbre = {},
		titres = { equipped = {}, chanceLevel = 0, vitesseLevel = 0 },
		rebirths = if options and options.rebirths then options.rebirths else 0,
	}
	local owned: { string } = {}
	if carry then
		q.titres.equipped = table.clone(carry.equipped)
		owned = table.clone(carry.owned)
	end
	-- the boss's hp is the zone's, the same after a rebirth (x10 money beats it
	-- faster, on purpose)
	local maxHp = BossReference.maxHp()
	local money = BigNum.new(0)
	local jetons = 0
	local stairs = 0
	-- room -> its door is bought (QuaisTuning.Doors)
	local doors: { [string]: boolean } = {}
	local doorMinutes: { [string]: number } = {}
	local t = 0
	-- nil: outside every room (only at the start, before the registre opens)
	local room: Room? = nil
	local walking = false
	local target: Room = "registre"
	local walkLeft = 0
	-- seconds of walking (the part of the trips Registre vitesse shortens)
	local walked = 0
	-- seconds spent in each earning room, and when it opened (time shares)
	local timeIn: { [string]: number } = { den = 0, caisses = 0, titres = 0 }
	local openedAt: { [string]: number } = {}
	local enteredAt = 0
	local strikeClock, rollClock, hitClock = 0, 0, 0
	local strikes = 0
	local chestsMaxed, chestsMaxedIds = 0, {}
	local itemMaxedAt: { [string]: number } = {}
	local denFirstPass = 0
	local bossState: State? = nil
	local fight: BossFight.State? = nil
	local restartAt = 0
	local bossAttempts = 0
	local bossWon = false
	local lastUpgrade = 0
	local longestGap = 0
	local bossStarted = false
	local bossHitShare = 0
	local bossIncome, bossIncomeDen = 0, 0
	local bossHits = 0
	local stairHitShares: { number } = {}
	local stairMinutes: { number } = {}
	local firstUpgrade: number? = nil
	local visits: { [string]: number } = {}
	local returns: { [string]: number } = {}
	local lastBuy: { [string]: number } = {}
	local roomSeconds: { [string]: number } = {}
	-- step of the highest landing the player has stood on (0: the bottom)
	local reached = 0

	local shift = if options and options.seed then options.seed else 0
	local rngDen = newRng(SEED_DEN + shift)
	local rngTitres = newRng(SEED_TITRES + shift)
	local rngBoss = newRng(SEED_BOSS + shift)

	local purchases: { [string]: number } = {
		rendement = 0,
		frequence = 0,
		vitesse = 0,
		valeur = 0,
		apparition = 0,
		boost = 0,
		arbre = 0,
		titresChance = 0,
		titresVitesse = 0,
		denLoot = 0,
		denSpeed = 0,
		denLuck = 0,
		titleRolls = 0,
		stairs = 0,
		doors = 0,
	}
	local timeline: { [string]: number } = {}
	local maxedAt: { [string]: number } = {}
	local buyMinutes: { [string]: { number } } = {}
	local registreOrder: { string } = {}
	local registreMinutes: { number } = {}

	-- cached incomes, recomputed when the state changes
	local dirty = true
	local incNil: BigNum = BigNum.ZERO
	local incDen: BigNum = BigNum.ZERO
	local jetonsRate = 0
	local candidates: { Candidate } = {}
	local candidatesAt = -math.huge

	local function isOpen(r: Room): boolean
		return stairs >= (Stairs.roomSteps :: any)[r] and doors[r] == true
	end

	-- Step of the tower where a room's door is; the start is step 0.
	local function stepOf(r: Room?): number
		return if r == nil then 0 else (Stairs.roomSteps :: any)[r]
	end

	-- Share of the time spent in `r` since it opened, floored at SHARE_FLOOR.
	local function shareOf(r: string): number
		local since = openedAt[r]
		if since == nil then
			return SHARE_FLOOR
		end
		return math.max(SHARE_FLOOR, timeIn[r] / math.max(1, t - since))
	end

	-- nil while the registre is not open yet: stay where you are
	local function moneyRoom(): Room?
		return if isOpen("den") then "den" elseif isOpen("registre") then "registre" else nil
	end

	local function refIncome(s: State): BigNum
		return Income.perSecond(s, if isOpen("den") then "den" else nil, true)
	end

	local function refresh()
		if not dirty then
			return
		end
		dirty = false
		incNil = Income.perSecond(q, nil)
		incDen = Income.perSecond(q, "den", true)
		jetonsRate = BigNum.toNumber(Income.jetonsPerSecond(q, "caisses"))
		candidatesAt = -math.huge
	end

	-- payback = seconds of earning needed / relative gain
	local function payback(seconds: number, gain: number): number
		if gain <= 0 or gain ~= gain then
			return math.huge
		end
		return seconds / gain
	end

	local function buildCandidates(): { Candidate }
		local list: { Candidate } = {}
		local m = refIncome(q)
		local function moneyGain(s: State): number
			return BigNum.ratio(refIncome(s), m) - 1
		end
		local function add(c: Candidate)
			if c.payback <= PAYBACK_HORIZON then
				table.insert(list, c)
			end
		end
		local function addMoney(key: string, r: Room, cost: BigNum, gain: number, node: string?)
			add({
				key = key,
				node = node,
				room = r,
				currency = "argent",
				cost = 0,
				costMoney = cost,
				payback = payback(BigNum.ratio(cost, m), gain),
			})
		end
		local function addJetons(key: string, cost: number, gain: number, node: string?)
			add({
				key = key,
				node = node,
				room = if node then "arbre" else "caisses",
				currency = "jetons",
				cost = cost,
				costMoney = BigNum.ZERO,
				payback = payback(cost / math.max(jetonsRate, 1e-9), gain),
			})
		end

		-- Registre
		for _, key in { "rendement", "frequence" } do
			local level = (q.registre :: any)[key]
			if
				isOpen("registre")
				and not disabled[key]
				and level < Registre.maxLevel(key :: any)
			then
				local s = cloneState(q);
				(s.registre :: any)[key] = level + 1
				addMoney(key, "registre", moneyCost(QuaisTuning.Registre[key], level), moneyGain(s))
			end
		end
		do
			local level = q.registre.vitesse
			if
				isOpen("registre")
				and not disabled.vitesse
				and level < Registre.maxLevel("vitesse")
			then
				local share = math.max(SHARE_FLOOR, walked / math.max(1, t))
				local gain = share
					* (1 - Registre.speedMultiplier(level) / Registre.speedMultiplier(level + 1))
				addMoney(
					"vitesse",
					"registre",
					moneyCost(QuaisTuning.Registre.vitesse, level),
					gain
				)
			end
		end

		-- The chest room's upgrades (rule 87), valued like the tree's strike plates
		if isOpen("den") then
			for key, id in DEN_KEYS do
				local level = DenUpgrades.levelOf(q.denUpgrades, id)
				if not disabled[key] and level < DenUpgrades.maxLevel(id) then
					local s = cloneState(q);
					((s.denUpgrades :: any) :: any)[id] = level + 1
					local gain = (chestGainRate(s) - chestGainRate(q))
						* PAYBACK_HORIZON
						* shareOf("den")
					if id == "speed" then
						gain += moneyGain(s)
					end
					addMoney(
						key,
						"den",
						moneyCost((QuaisTuning.DenUpgrades :: any)[id], level),
						gain
					)
				end
			end
		end

		-- Jetons sinks first (boost, jetons tree nodes): their money gain per
		-- jeton prices the jetons producers below.
		local bestPerJeton = 0
		local function addSink(key: string, cost: number, gain: number, node: string?)
			addJetons(key, cost, gain, node)
			if gain > 0 and cost > 0 then
				bestPerJeton = math.max(bestPerJeton, gain / cost)
			end
		end

		-- Caisses: the boost
		if isOpen("caisses") then
			local level = q.caisses.boost
			if not disabled.boost and level < Caisses.maxLevel("boost") then
				local s = cloneState(q)
				s.caisses.boost = level + 1
				addSink("boost", upgradeCost(QuaisTuning.Caisses.boost, level), moneyGain(s))
			end
		end

		-- Arbre
		if isOpen("arbre") and not disabled.arbre then
			for _, node in ArbreLayout do
				if Arbre.canBuy(q.arbre, node.id) then
					local s = cloneState(q)
					s.arbre[node.id] = true
					local gain = 0
					local key = node.effect.key
					if key == "moneyMult" then
						gain = moneyGain(s)
					elseif key == "strikeSpeed" then
						-- more money per second, and the items come faster
						gain = moneyGain(s)
							+ (chestGainRate(s) - chestGainRate(q))
								* PAYBACK_HORIZON
								* shareOf("den")
					elseif key == "strikeLuck" then
						gain = (chestGainRate(s) - chestGainRate(q))
							* PAYBACK_HORIZON
							* shareOf("den")
					end
					if node.currency == "jetons" then
						addSink("arbre", node.cost, gain, node.id)
					else
						addMoney("arbre", "arbre", BigNum.new(node.cost), gain, node.id)
					end
				end
			end
		end

		-- Caisses: the jetons producers, worth the money their extra jetons buy
		if isOpen("caisses") then
			local caissesSeconds = PAYBACK_HORIZON * shareOf("caisses")
			for _, key in { "valeur", "apparition" } do
				local level = (q.caisses :: any)[key]
				if not disabled[key] and level < Caisses.maxLevel(key :: any) then
					local s = cloneState(q);
					(s.caisses :: any)[key] = level + 1
					local after = BigNum.toNumber(Income.jetonsPerSecond(s, "caisses"))
					local extraJetons = (after - jetonsRate) * caissesSeconds
					addJetons(
						key,
						upgradeCost(QuaisTuning.Caisses[key], level),
						extraJetons * bestPerJeton
					)
				end
			end
		end

		-- Titres: the roulette buttons, worth the extra expected title gain of
		-- the rolling done within the horizon
		if isOpen("titres") then
			local rollingSeconds = PAYBACK_HORIZON * shareOf("titres")
			local level = q.titres.chanceLevel
			if not disabled.titresChance and level < Titres.maxLevel("chance") then
				local s = cloneState(q)
				s.titres.chanceLevel = level + 1
				local gain = (rollGainRate(s, owned) - rollGainRate(q, owned)) * rollingSeconds
				addMoney("titresChance", "titres", moneyCost(TitresTuning.chance, level), gain)
			end
			level = q.titres.vitesseLevel
			if not disabled.titresVitesse and level < Titres.maxLevel("vitesse") then
				local s = cloneState(q)
				s.titres.vitesseLevel = level + 1
				local gain = (rollGainRate(s, owned) - rollGainRate(q, owned)) * rollingSeconds
				addMoney("titresVitesse", "titres", moneyCost(TitresTuning.vitesse, level), gain)
			end
			if not disabled.titleRolls then
				-- a roll also costs its time: one roll per interval in the room
				local cost = BigNum.new(TitresTuning.rollCost)
				local gain = rollGain(owned, titresLuck(q, #owned))
				local seconds = BigNum.ratio(cost, m) + Titres.rollInterval(q.titres.vitesseLevel)
				add({
					key = "titleRolls",
					room = "titres",
					currency = "argent",
					cost = 0,
					costMoney = cost,
					payback = payback(seconds, gain),
				})
			end
		end

		table.sort(list, function(a, b)
			return a.payback < b.payback
		end)
		return list
	end

	local function getCandidates(): { Candidate }
		refresh()
		-- the walking share drifts slowly: refresh every 10 s even if unchanged
		if t - candidatesAt >= 10 then
			candidates = buildCandidates()
			candidatesAt = t
		end
		return candidates
	end

	local function affordable(c: Candidate): boolean
		if c.currency == "jetons" then
			return jetons >= c.cost
		end
		return BigNum.gte(money, c.costMoney)
	end

	local function markMax(key: string, level: number, maxLevel: number)
		if level >= maxLevel and maxedAt[key] == nil then
			maxedAt[key] = t / 60
		end
	end

	local function apply(c: Candidate)
		if c.currency == "jetons" then
			jetons -= c.cost
		else
			money = BigNum.sub(money, c.costMoney)
		end
		local key = c.key
		purchases[key] += 1
		buyMinutes[key] = buyMinutes[key] or {}
		table.insert(buyMinutes[key], t / 60)
		if firstUpgrade == nil then
			firstUpgrade = t / 60
		end
		lastBuy[c.room] = t / 60
		if key == "rendement" or key == "frequence" or key == "vitesse" then
			if timeline.boss == nil then
				table.insert(registreOrder, key)
				table.insert(registreMinutes, t / 60)
			end
			local r = q.registre :: any
			r[key] += 1
			markMax(key, r[key], Registre.maxLevel(key :: any))
		elseif key == "valeur" or key == "apparition" or key == "boost" then
			local c2 = q.caisses :: any
			c2[key] += 1
			markMax(key, c2[key], Caisses.maxLevel(key :: any))
		elseif DEN_KEYS[key] then
			local id = DEN_KEYS[key]
			local levels = q.denUpgrades :: any
			levels[id] += 1
			markMax(key, levels[id], DenUpgrades.maxLevel(id))
		elseif key == "arbre" then
			q.arbre[c.node :: string] = true
		elseif key == "titresChance" then
			q.titres.chanceLevel += 1
			markMax(key, q.titres.chanceLevel, Titres.maxLevel("chance"))
		elseif key == "titresVitesse" then
			q.titres.vitesseLevel += 1
			markMax(key, q.titres.vitesseLevel, Titres.maxLevel("vitesse"))
		end
		if key ~= "titleRolls" then
			longestGap = math.max(longestGap, (t - lastUpgrade) / 60)
			lastUpgrade = t
		end
		dirty = true
	end

	-- Buys one step (the caller checked the money).
	local function buyStep()
		local cost = Pricing.stairCost(stairs + 1, Stairs.flights)
		money = BigNum.sub(money, cost)
		stairs += 1
		purchases.stairs += 1
		stairMinutes[stairs] = t / 60
		for _, r in ROOMS do
			if openedAt[r] == nil and isOpen(r) then
				openedAt[r] = t
			end
		end
		stairHitShares[stairs] = BigNum.ratio(BossFight.damage(Income.perSecond(q, "boss")), maxHp)
		if options and options.trace then
			print(
				string.format(
					"%6.1f min  stair %3d  income %s/s  jetons %.0f  levels R%d F%d V%d | v%d a%d b%d | c%d v%d | titles %s",
					t / 60,
					stairs,
					BigNum.format(incNil),
					jetons,
					q.registre.rendement,
					q.registre.frequence,
					q.registre.vitesse,
					q.caisses.valeur,
					q.caisses.apparition,
					q.caisses.boost,
					q.titres.chanceLevel,
					q.titres.vitesseLevel,
					table.concat(q.titres.equipped, "+")
				)
			)
			local best = ""
			for i, c in candidates do
				if i > 4 then
					break
				end
				best ..= string.format(" %s=%.0fs", c.key, c.payback)
			end
			print(`           in {if walking then "walking" else tostring(room)}, best:{best}`)
		end
		candidatesAt = -math.huge
	end

	-- The next landing: the lowest room threshold above the stairs owned.
	local function nextLanding(): number
		local landing = totalStairs
		for _, r in ROOMS do
			local need = (Stairs.roomSteps :: any)[r]
			if need > stairs and need < landing then
				landing = need
			end
		end
		return landing
	end

	-- Buys the door of every room whose steps are owned, as soon as its price
	-- is affordable (a free door at once). False while a reached door is still
	-- unaffordable: the player saves for it before the next flight.
	local function buyDoors(): boolean
		for _, r in ROOMS do
			if not doors[r] and stairs >= (Stairs.roomSteps :: any)[r] then
				local price = BigNum.new((QuaisTuning.Doors :: any)[r])
				if not BigNum.gte(money, price) then
					return false
				end
				money = BigNum.sub(money, price)
				doors[r] = true
				doorMinutes[r] = t / 60
				purchases.doors += 1
				if openedAt[r] == nil then
					openedAt[r] = t
				end
				candidatesAt = -math.huge
			end
		end
		return true
	end

	-- Buys whole flights (every step up to the next landing) while the whole
	-- flight is affordable; never a part of one. The door at a landing comes
	-- before the next flight.
	local flightFrom, flightCost = -1, BigNum.ZERO
	local function buyStairs()
		while buyDoors() and stairs < totalStairs do
			local landing = nextLanding()
			if flightFrom ~= stairs then
				flightFrom, flightCost = stairs, BigNum.ZERO
				for index = stairs + 1, landing do
					flightCost = BigNum.add(flightCost, Pricing.stairCost(index, Stairs.flights))
				end
			end
			if not BigNum.gte(money, flightCost) then
				return
			end
			while stairs < landing do
				buyStep()
			end
		end
	end

	-- Buys, in the current room, the best affordable worthwhile purchase,
	-- again and again (title rolls are bought by the roulette clock).
	local function shop()
		while true do
			buyStairs()
			local bought = false
			for _, c in getCandidates() do
				if c.room == room and c.key ~= "titleRolls" and affordable(c) then
					apply(c)
					bought = true
					break
				end
			end
			if not bought then
				return
			end
		end
	end

	local function rollWorthwhile(): boolean
		for _, c in getCandidates() do
			if c.key == "titleRolls" then
				return true
			end
		end
		return false
	end

	local function chooseRoom(): Room?
		if isOpen("boss") then
			return "boss"
		end
		local list = getCandidates()
		local best = list[1]
		if best == nil then
			return moneyRoom()
		end
		-- an affordable worthwhile purchase is never left waiting for a better
		-- one that is not affordable yet: go to the best of the affordable ones
		for _, c in list do
			if affordable(c) then
				return c.room
			end
		end
		if best.currency == "jetons" then
			return "caisses"
		end
		return moneyRoom()
	end

	local function startFight()
		fight = BossFight.newFight(maxHp)
		hitClock = 0
		bossAttempts += 1
		if not bossStarted then
			bossStarted = true
			timeline.boss = t / 60
			bossHitShare = BigNum.ratio(BossFight.damage(Income.perSecond(q, "boss")), maxHp)
			bossIncome = BigNum.toNumber(Income.perSecond(q, nil))
			bossIncomeDen = BigNum.toNumber(Income.perSecond(q, "den", true))
			bossState = cloneState(q)
			chestsMaxed = Chests.maxed(SmugglersDen, q.smugglersDen)
			for _, item in SmugglersDen.items do
				if Chests.countOf(SmugglersDen, q.smugglersDen, item.id) >= item.cap then
					table.insert(chestsMaxedIds, item.id)
				end
			end
			longestGap = math.max(longestGap, (t - lastUpgrade) / 60)
		end
	end

	while t < MAX_SECONDS and not bossWon do
		t += 1
		refresh()

		-- walking, and the part of this second spent in the room
		local inRoom = 1
		if walking then
			walkLeft -= 1
			if walkLeft <= 0 then
				walking = false
				room = target
				inRoom = -walkLeft
				enteredAt = t
				reached = math.max(reached, stepOf(target))
				visits[target] = (visits[target] or 0) + 1
				-- back down: a room above this one is already open
				local index = table.find(ROOMS, target) :: number
				local above = ROOMS[index + 1]
				if above ~= nil and timeline[above] ~= nil then
					returns[target] = (returns[target] or 0) + 1
				end
				if timeline[target] == nil and target ~= "boss" then
					timeline[target] = t / 60
				end
			else
				inRoom = 0
			end
		end

		-- income: the Registre everywhere; the strikes are paid one by one below
		money = BigNum.add(money, incNil)
		if inRoom > 0 and room == "caisses" then
			jetons += jetonsRate * inRoom
		end

		if inRoom > 0 and room ~= nil and timeIn[room] ~= nil then
			timeIn[room] += inRoom
		end
		if inRoom > 0 and room ~= nil then
			roomSeconds[room] = (roomSeconds[room] or 0) + inRoom
		end

		-- room loops
		if inRoom > 0 and room == "den" then
			if timeline.caisses == nil then
				denFirstPass += inRoom
			end
			strikeClock += inRoom
			while strikeClock >= Income.strikeInterval(q) do
				strikeClock -= Income.strikeInterval(q)
				strikes += 1
				money = BigNum.add(money, Income.moneyPerStrike(q))
				for _ = 1, Income.rollsPerHit(q) do
					local id =
						Chests.rollStrike(SmugglersDen, rngDen, strikeLuck(q), q.smugglersDen)
					if id then
						q.smugglersDen = Chests.applyFind(SmugglersDen, q.smugglersDen, id, false)
						local item = itemOf(id) :: Chests.ChestItem
						if
							itemMaxedAt[id] == nil
							and Chests.countOf(SmugglersDen, q.smugglersDen, id) >= item.cap
						then
							itemMaxedAt[id] = t / 60
						end
					end
				end
				for _, shinyId in Chests.rollShiny(SmugglersDen, rngDen, q.smugglersDen) do
					q.smugglersDen = Chests.applyFind(SmugglersDen, q.smugglersDen, shinyId, true)
				end
				dirty = true
			end
		elseif inRoom > 0 and room == "titres" then
			rollClock += inRoom
			local interval = Titres.rollInterval(q.titres.vitesseLevel)
			while rollClock >= interval do
				rollClock -= interval
				local cost = BigNum.new(TitresTuning.rollCost)
				if rollWorthwhile() and BigNum.gte(money, cost) then
					money = BigNum.sub(money, cost)
					purchases.titleRolls += 1
					lastBuy.titres = t / 60
					if firstUpgrade == nil then
						firstUpgrade = t / 60
					end
					-- the titles owned add to the luck (rule 25), as in the session
					local luck = Titres.luckMultiplier(q.titres.chanceLevel)
						* Titres.ownedLuck(#owned)
					local id = Titres.roll(rngTitres, luck)
					if table.find(owned, id) == nil then
						table.insert(owned, id)
						q.titres.equipped = bestWorn(owned)
						dirty = true
					end
				end
			end
		elseif inRoom > 0 and room == "boss" then
			if fight == nil and t >= restartAt then
				startFight()
			end
			if fight then
				hitClock += inRoom
				while fight and hitClock >= BossTuning.hitInterval do
					hitClock -= BossTuning.hitInterval
					local touched = rngBoss:NextNumber() < BossTuning.touchChance
					local dmg = BossFight.damage(Income.perSecond(q, "boss"))
					local result = BossFight.hit(fight, dmg, touched)
					bossHits += 1
					if result.outcome == "won" then
						bossWon = true
						fight = nil
					elseif result.outcome == "lost" then
						fight = nil
						restartAt = t + RETRY_SECONDS
					else
						fight = { lives = result.lives, hp = result.hp }
					end
				end
			end
		end

		-- purchases and room choice
		if walking then
			buyStairs()
		elseif room ~= "boss" then
			shop()
			local free = room == nil or SHOP_ROOMS[room] or t - enteredAt >= MIN_STAY
			if free then
				local nextRoom = chooseRoom()
				if nextRoom ~= nil and nextRoom ~= room then
					walking = true
					target = nextRoom
					-- a room already reached: teleport; a new one: climb to it
					-- from the highest landing reached (a teleport there first)
					local steps = if timeline[nextRoom] ~= nil
						then 0
						else math.max(0, stepOf(nextRoom) - reached)
					local walk = (WALK_IN_SECONDS + steps * Stairs.walkSecondsPerStep)
						/ Registre.speedMultiplier(q.registre.vitesse)
					walked += walk
					walkLeft = (if room == nil then 0 else TELEPORT_SECONDS) + walk
				end
			end
		end
	end

	return {
		minutes = t / 60,
		bossWon = bossWon,
		timeline = timeline,
		purchases = purchases,
		bossAttempts = bossAttempts,
		maxedAt = maxedAt,
		buyMinutes = buyMinutes,
		longestGap = longestGap,
		bossHitShare = bossHitShare,
		bossHits = bossHits,
		stairHitShares = stairHitShares,
		stairMinutes = stairMinutes,
		doorMinutes = doorMinutes,
		firstUpgrade = firstUpgrade,
		visits = visits,
		returns = returns,
		lastBuy = lastBuy,
		roomSeconds = roomSeconds,
		bossIncome = bossIncome,
		bossIncomeDen = bossIncomeDen,
		moneyAtEnd = BigNum.toNumber(money),
		carry = {
			owned = table.clone(owned),
			equipped = table.clone(q.titres.equipped),
		},
		strikes = strikes,
		chestsMaxed = chestsMaxed,
		chestsMaxedIds = chestsMaxedIds,
		itemMaxedAt = itemMaxedAt,
		denFirstPassSeconds = denFirstPass,
		bossState = bossState,
		registreOrder = registreOrder,
		registreMinutes = registreMinutes,
	}
end

return {
	run = run,
}
