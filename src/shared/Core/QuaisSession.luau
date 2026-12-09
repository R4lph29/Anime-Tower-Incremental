--!strict
-- One player's game of Les Quais, headless: every rule and every check of
-- the zone, so the server service only forwards calls and the client only
-- shows a snapshot. Pure rules, no Roblox service, no engine type; numbers in
-- QuaisTuning and ArbreLayout. A session is a plain table.
--
-- Every action mutates the session in place and returns (ok, reason?). A
-- refused action changes nothing at all. Time only moves through `tick`.
--
-- Where the loops run (spec, "Où tournent les boucles"): the Registre pays
-- everywhere, walking included (room nil); the Smugglers' Den strikes only in
-- "den", while the server says the player stands in its strike square
-- (setStriking); crates spawn only in "caisses"; the roulette turns only in
-- "titres". Zone 2 (Core/HelionSands): the sables chest room strikes only in
-- "sables", while the server says the player stands in its strike square; the
-- incubators spin everywhere once their room is open, and are collected only
-- on their plates, in "incubateurs".
-- selene: allow(incorrect_standard_library_use)
local BigNum = require("./BigNum")

type BigNum = BigNum.BigNum

-- selene: allow(incorrect_standard_library_use)
local Registre = require("./Registre")

-- selene: allow(incorrect_standard_library_use)
local Chests = require("./Chests")

-- selene: allow(incorrect_standard_library_use)
local Caisses = require("./Caisses")

-- selene: allow(incorrect_standard_library_use)
local Arbre = require("./Arbre")

-- selene: allow(incorrect_standard_library_use)
local Titres = require("./Titres")

-- selene: allow(incorrect_standard_library_use)
local BossFight = require("./BossFight")

-- selene: allow(incorrect_standard_library_use)
local Income = require("./Income")

-- selene: allow(incorrect_standard_library_use)
local DenUpgrades = require("./DenUpgrades")

-- selene: allow(incorrect_standard_library_use)
local Pricing = require("./Pricing")

-- selene: allow(incorrect_standard_library_use)
local BossReference = require("./BossReference")

-- selene: allow(incorrect_standard_library_use)
local QuaisRequests = require("./QuaisRequests")

-- selene: allow(incorrect_standard_library_use)
local Friends = require("./Friends")

-- selene: allow(incorrect_standard_library_use)
local ServerBoost = require("./ServerBoost")

-- selene: allow(incorrect_standard_library_use)
local Daily = require("./Daily")

-- selene: allow(incorrect_standard_library_use)
local HelionSands = require("./HelionSands")

-- selene: allow(incorrect_standard_library_use)
local Incubators = require("./Incubators")

-- selene: allow(incorrect_standard_library_use)
local QuaisTuning = require("../Config/QuaisTuning")

-- selene: allow(incorrect_standard_library_use)
local Zone2Tuning = require("../Config/Zone2Tuning")

-- selene: allow(incorrect_standard_library_use)
local Bazaar = require("./Bazaar")

-- selene: allow(incorrect_standard_library_use)
local ArbreLayout = require("../Config/ArbreLayout")

-- selene: allow(incorrect_standard_library_use)
local QuaisText = require("../Config/QuaisText")

export type Room = Income.Room
export type Rng = { NextNumber: (self: any) -> number }

--- Why an action was refused. Short, stable, ASCII: the client maps them to
--- messages.
export type Reason =
	"unknown" -- id, room, button or argument not recognised
	| "wrong_room" -- the player is not in the room this action belongs to
	| "locked" -- room steps not owned or door shut, or tree node not linked to an owned one
	| "max_level" -- button at its max level, or every stair bought
	| "stale_level" -- the level asked for is not the next one (repeat request)
	| "not_enough_money"
	| "not_enough_jetons"
	| "cooldown" -- roll or sword hit not ready yet
	| "already_owned" -- tree node
	| "not_owned" -- title
	| "already_equipped"
	| "not_equipped"
	| "no_crate" -- no alive crate has this id (picked already, or cleared)
	| "fighting" -- a fight is already on
	| "not_fighting"
	| "defeated" -- the boss of this run is beaten
	| "boss" -- rebirth: the boss of this run is not beaten yet
	| "owned" -- a merchant upgrade bought already
	| "rebirth" -- a stair of zone 2 before the zone 1 rebirth (rule 16)
	| "zone_done" -- the rebirth of a zone already done (rule 16: one per zone)
	| "out_of_stock" -- a merchant item of zone 2 not in stock now
	| Incubators.Reason

export type Crate = { id: number, golden: boolean }

--- The last item a strike found (a shiny version counts as a find of its own):
--- `seq` goes up by one at every find, so the client knows a new one came.
export type LastFind = { seq: number, id: string, shiny: boolean }

--- Everything of a boss fight lives here, and only here.
export type Fight = { lives: number, hp: BigNum, hitCooldown: number }

export type Session = {
	state: Income.PlayerQuaisState,
	money: BigNum,
	jetons: number,
	stairs: number,
	doors: { [string]: boolean }, -- room -> its door is open (bought once)
	room: Room?, -- nil: walking, on the stairs
	ownedTitles: { string },
	autoRoll: boolean,
	titleLuck: number?, -- the luck chosen on the roll HUD (SetTitleLuck); nil: all of it
	titleRolls: { [string]: number }, -- title id -> times rolled, every roll
	lastTitle: string?, -- the last title rolled (manual or automatic)
	autoRolls: number, -- automatic rolls made so far (the client plays a reel when it moves)
	lastAuto: { string }, -- the titles of the last automatic roll
	inRollCircle: boolean, -- standing in the titres' roll circle (the server sets it)
	merchant: { [string]: boolean }, -- merchant upgrade id -> bought (kept for good)
	crates: { Crate },
	nextCrateId: number,
	registreClock: number, -- seconds towards the next Registre payout
	strikeClock: number, -- seconds towards the next strike, while striking
	striking: boolean, -- standing in the strike square of the Smugglers' Den (setStriking)
	strikes: number, -- strikes done in the Smugglers' Den, in all
	lastFind: LastFind?, -- nil until a strike finds something
	sablesStrikes: number, -- strikes done in the sables chest room (zone 2)
	sablesFind: LastFind?, -- the last item a sables strike found
	profondsStrikes: number, -- strikes done in the deep chest room (zone 2)
	profondsFind: LastFind?, -- the last item a deep strike found
	ramassageClock: number, -- jetons owed by the special ramassage, below one
	spawnClock: number, -- seconds towards the next crate
	rollCooldown: number, -- seconds before the next roll
	fight: Fight?,
	bossDefeated: boolean, -- the boss of this run is beaten (a rebirth starts a new run)
	-- zone 2's boss, the Dune Sovereign (landing 176): his fight and whether
	-- he is beaten in this run
	fight2: Fight?,
	boss2Defeated: boolean,
	-- friends of the player in the same server, counted by the server
	-- (setFriends): +5 % on every luck each, at most 5 (Core/Friends)
	friends: number,
	-- the daily reward's calendar (Core/Daily); session only, lost on rejoin
	daily: Daily.State,
}

local Stairs = QuaisTuning.Stairs
local IncomeTuning = QuaisTuning.Income
local BossTuning = QuaisTuning.Boss
local Boss2Tuning = Zone2Tuning.Boss
local TitresTuning = QuaisTuning.Titres
local SmugglersDen = QuaisTuning.SmugglersDen

local ROOMS = QuaisRequests.ROOMS
local ZONE2_ROOMS = QuaisRequests.ZONE2_ROOMS
local TOTAL_STAIRS = Stairs.total
local LAST_STAIR = HelionSands.LAST_STAIR
local SABLES = HelionSands.SABLES :: any
local PROFONDS = HelionSands.PROFONDS :: any
local MAX_DT = 1
-- clocks add float steps: 0.1 x 7 is a hair under 0.7
local EPS = 1e-9
local MAXED_PRICE = table.freeze({ m = 0, e = 0, text = "MAX" })

local QuaisSession = {}

--- The stairs of zone 1.
QuaisSession.TOTAL_STAIRS = TOTAL_STAIRS

--- The last stair a player can buy: zone 2's, up to the incubators' landing.
QuaisSession.LAST_STAIR = LAST_STAIR

--- Max hp of Captain Bramble, the boss of the zone: set from the money per
--- second a player of the zone makes (BossReference), the same after any
--- number of rebirths (a rebirth's x10 money beats it faster, on purpose; the
--- simulator uses the same function).
QuaisSession.bossMaxHp = BossReference.maxHp

--- A brand new session: nothing owned, outside every room (the registre
--- opens at its step; its income falls from the start).
function QuaisSession.new(): Session
	return {
		state = {
			registre = { rendement = 0, frequence = 0, vitesse = 0 },
			caisses = { valeur = 0, apparition = 0, boost = 0 },
			smugglersDen = { counts = {}, shiny = {} },
			denUpgrades = DenUpgrades.new(),
			arbre = {},
			titres = { equipped = {}, chanceLevel = 0, vitesseLevel = 0 },
			-- zone 2 (Core/HelionSands): the sables finds and the incubators
			sables = { counts = {}, shiny = {} },
			incubators = Incubators.new(),
		} :: any,
		money = BigNum.new(0),
		jetons = 0,
		stairs = 0,
		doors = {},
		room = nil,
		ownedTitles = {},
		autoRoll = false,
		titleLuck = nil,
		titleRolls = {},
		lastTitle = nil,
		autoRolls = 0,
		lastAuto = {},
		inRollCircle = false,
		merchant = {},
		crates = {},
		nextCrateId = 1,
		registreClock = 0,
		strikeClock = 0,
		striking = false,
		strikes = 0,
		lastFind = nil,
		sablesStrikes = 0,
		sablesFind = nil,
		profondsStrikes = 0,
		profondsFind = nil,
		ramassageClock = 0,
		spawnClock = 0,
		rollCooldown = 0,
		fight = nil,
		bossDefeated = false,
		fight2 = nil,
		boss2Defeated = false,
		friends = 0,
		daily = Daily.new(),
	}
end

--- Stairs needed to enter a room (Stairs.roomSteps); nil for anything that is
--- not a room.
function QuaisSession.roomUnlockStairs(room: any): number?
	if not QuaisRequests.validateRoom(room) then
		return nil
	end
	return HelionSands.roomSteps(room) or (Stairs.roomSteps :: any)[room]
end

--- Money price of a room's door (QuaisTuning.Doors); nil for anything that is
--- not a room.
function QuaisSession.doorPrice(room: any): number?
	if not QuaisRequests.validateRoom(room) then
		return nil
	end
	return HelionSands.doorPrice(room) or (QuaisTuning.Doors :: any)[room]
end

-- A room can be entered once its steps are owned AND its door is open.
local function isUnlocked(s: Session, room: string): boolean
	local needed = QuaisSession.roomUnlockStairs(room)
	return needed ~= nil and s.stairs >= needed and s.doors[room] == true
end

--- Whether the player can be teleported to `room`: the same rule as entering
--- it (steps owned and door open). One rule for `snapshot.teleport` and the
--- server's Teleport method (spec, "Téléportation"). False for anything not a
--- room.
function QuaisSession.canTeleport(s: Session, room: any): boolean
	return QuaisRequests.validateRoom(room) and isUnlocked(s, room)
end

-- Zone 1's flights up to its last stair, zone 2's from there.
local function stairCost(index: number): BigNum
	if HelionSands.isZoneStair(index) then
		return HelionSands.stairCost(index)
	end
	return Pricing.stairCost(index, Stairs.flights)
end

-- The zone 2 parts of an old session (made before zone 2): created empty.
local function zone2(s: Session): (any, Incubators.State)
	local state = s.state :: any
	if type(state.sables) ~= "table" then
		state.sables = { counts = {}, shiny = {} }
	end
	if type(state.incubators) ~= "table" then
		state.incubators = Incubators.new()
	end
	if type(state.profonds) ~= "table" then
		state.profonds = { counts = {}, shiny = {} }
	end
	if type(state.bazaar) ~= "table" then
		state.bazaar = Bazaar.new()
	end
	if type(state.arbre2) ~= "table" then
		state.arbre2 = {}
	end
	return state.sables, state.incubators
end

local function registrePayout(s: Session): BigNum
	return Registre.payoutPerTick(
		s.state.registre.rendement,
		BigNum.new(IncomeTuning.baseTickMoney)
	)
end

-- the chest room's buttons and their DenUpgrades id (rule 87)
local DEN_BUTTONS: { [string]: DenUpgrades.Upgrade } = {
	denLoot = "loot",
	denSpeed = "speed",
	denLuck = "luck",
}

local function levelOf(s: Session, button: QuaisRequests.ButtonId): number
	local den = DEN_BUTTONS[button]
	if den then
		-- an old save without the table reads as 0
		return DenUpgrades.levelOf(s.state.denUpgrades, den)
	end
	if button == "titresChance" then
		return s.state.titres.chanceLevel
	elseif button == "titresVitesse" then
		return s.state.titres.vitesseLevel
	elseif button == "valeur" or button == "apparition" or button == "boost" then
		return (s.state.caisses :: any)[button]
	end
	return (s.state.registre :: any)[button]
end

local function setLevel(s: Session, button: QuaisRequests.ButtonId, level: number)
	local den = DEN_BUTTONS[button]
	if den then
		local levels = s.state.denUpgrades
		if type(levels) ~= "table" then
			levels = DenUpgrades.new()
			s.state.denUpgrades = levels
		end
		(levels :: any)[den] = level
		return
	end
	if button == "titresChance" then
		s.state.titres.chanceLevel = level
	elseif button == "titresVitesse" then
		s.state.titres.vitesseLevel = level
	elseif button == "valeur" or button == "apparition" or button == "boost" then
		(s.state.caisses :: any)[button] = level
	else
		(s.state.registre :: any)[button] = level
	end
end

local function rollPrice(): BigNum
	return BigNum.new(TitresTuning.rollCost)
end

-- Time --------------------------------------------------------------------------

-- Seconds of one tick: NaN, negatives and non-numbers give 0, capped at 1 s.
local function cleanDt(dt: any): number
	if type(dt) ~= "number" or dt ~= dt or dt <= 0 then
		return 0
	end
	return math.min(dt, MAX_DT)
end

local function nextFind(last: LastFind?, id: string, shiny: boolean): LastFind
	return { seq = if last then last.seq + 1 else 1, id = id, shiny = shiny }
end

local function recordFind(s: Session, id: string, shiny: boolean)
	s.lastFind = nextFind(s.lastFind, id, shiny)
end

-- One strike of the Smugglers' Den: its money (Income.moneyPerStrike: fixed, rule 83), then
-- Income.rollsPerHit rolls (More Loot, rule 87), each finding at most one item
-- (luck = Income.strikeLuck: the tree's strikeLuck x the rebirths' luck x
-- Chest Luck), then the shiny versions of the items found. Every rule is
-- Core/Chests's.
local function strike(s: Session, rng: Rng)
	s.money = BigNum.add(s.money, Income.moneyPerStrike(s.state))
	s.strikes += 1
	local luck = Income.strikeLuck(s.state, s.friends)
	for _ = 1, Income.rollsPerHit(s.state) do
		local id = Chests.rollStrike(SmugglersDen, rng, luck, s.state.smugglersDen)
		if id then
			s.state.smugglersDen = Chests.applyFind(SmugglersDen, s.state.smugglersDen, id, false)
			recordFind(s, id, false)
		end
	end
	for _, shinyId in Chests.rollShiny(SmugglersDen, rng, s.state.smugglersDen) do
		s.state.smugglersDen = Chests.applyFind(SmugglersDen, s.state.smugglersDen, shinyId, true)
		recordFind(s, shinyId, true)
	end
end

-- One strike of a zone 2 chest room (sables, landing 99; profonds, landing
-- 154): its fixed money per hit (rule 83), then one find at most (luck = the
-- room's finds' luck x the friends x the server boost), then the shiny
-- versions. Rules of Core/Chests.
local function strikeChest(s: Session, rng: Rng, room: "sables" | "profonds")
	zone2(s)
	local state = s.state :: any
	local def = if room == "sables" then SABLES else PROFONDS
	local finds = state[room]
	s.money = BigNum.add(s.money, BigNum.new(def.moneyPerStrike))
	local bonus = if room == "sables"
		then HelionSands.sablesBonus(finds)
		else HelionSands.profondsBonus(finds)
	local luck = bonus.luck
		* Bazaar.multipliers(state.bazaar).strikeLuck
		* HelionSands.treeMult(state.arbre2, "strikeLuck")
		* Friends.luck(s.friends)
		* Income.boostFactor(s.state)
	local last = if room == "sables" then s.sablesFind else s.profondsFind
	local id = Chests.rollStrike(def, rng, luck, finds)
	if id then
		finds = Chests.applyFind(def, finds, id, false)
		last = nextFind(last, id, false)
	end
	for _, shinyId in Chests.rollShiny(def, rng, finds) do
		finds = Chests.applyFind(def, finds, shinyId, true)
		last = nextFind(last, shinyId, true)
	end
	state[room] = finds
	if room == "sables" then
		s.sablesStrikes = (s.sablesStrikes or 0) + 1
		s.sablesFind = last
	else
		s.profondsStrikes = (s.profondsStrikes or 0) + 1
		s.profondsFind = last
	end
end

-- The special `ramassage` (landing 165): away from the crates room, the
-- crates are picked up at a share of the room's rate, a crate's worth per
-- spawn interval (golden ones at their share). Whole jetons only; the rest
-- waits in ramassageClock.
local function ramassage(s: Session, step: number)
	local share = HelionSands.ramassageShare(HelionSands.specials(s.state))
	if share <= 0 or s.room == "caisses" then
		return
	end
	local fx = Arbre.effectsOf(s.state.arbre)
	local golden = fx.goldenShare or 0
	local perCrate = Caisses.jetonsPerCrate(s.state.caisses.valeur)
		* Income.jetonsMultiplier(s.state)
		* Caisses.crateWorth(s.state.rebirths)
		* (1 + golden * (QuaisTuning.Caisses.goldenMultiplier - 1))
	local interval = Caisses.spawnInterval(s.state.caisses.apparition)
	s.ramassageClock = (s.ramassageClock or 0) + share * perCrate * step / interval
	local paid = math.floor(s.ramassageClock + EPS)
	if paid > 0 then
		s.jetons += paid
		s.ramassageClock = math.max(0, s.ramassageClock - paid)
	end
end

-- Luck of a title roll: the Chance button (at most x4) times the chests' luck
-- times the luck of the titles owned (rule 25) times the friends bonus (rule
-- 95b) times the server boost (rule 107, Income.boostFactor). The most the
-- player can use.
local function titresLuck(s: Session): number
	return Titres.rollLuck(
		s.state.titres.chanceLevel,
		Chests.multipliers(SmugglersDen, s.state.smugglersDen).luck,
		#s.ownedTitles
	) * Friends.luck(s.friends) * Income.boostFactor(s.state)
end

-- The luck a roll uses: the one chosen on the HUD (SetTitleLuck), at most all
-- of it (titresLuck); all of it when none was chosen.
local function chosenLuck(s: Session): number
	local most = titresLuck(s)
	local chosen = s.titleLuck
	if type(chosen) ~= "number" or chosen ~= chosen then
		return most
	end
	return math.clamp(chosen, 1, math.max(1, most))
end

-- Titles one roll gives: 1, or the merchant's triple roll once bought (rule 32).
local function titlesPerRoll(s: Session): number
	if QuaisTuning.Merchant.tripleRoll.enabled and s.merchant and s.merchant.tripleRoll then
		return QuaisTuning.Merchant.tripleRoll.titlesPerRoll
	end
	return TitresTuning.titlesPerRoll
end

local function spawnCrates(s: Session, rng: Rng, step: number)
	local fx = Arbre.effectsOf(s.state.arbre)
	-- a rebirth never adds crates (rule 88): its bonus is on each crate's
	-- value (Caisses.crateWorth), so the ground holds a fresh run's count
	local maxAlive = Caisses.maxAlive(fx.maxAliveBonus or 0)
	if #s.crates >= maxAlive then
		-- the spawn clock waits while the ground is full
		s.spawnClock = 0
		return
	end
	local interval = Caisses.spawnInterval(s.state.caisses.apparition)
	local goldenShare = fx.goldenShare or 0
	s.spawnClock += step
	while #s.crates < maxAlive and s.spawnClock + EPS >= interval do
		s.spawnClock = math.max(0, s.spawnClock - interval)
		local golden = goldenShare > 0 and rng:NextNumber() < goldenShare
		table.insert(s.crates, { id = s.nextCrateId, golden = golden })
		s.nextCrateId += 1
	end
	if #s.crates >= maxAlive then
		s.spawnClock = 0
	end
end

-- Pays one roll, starts the cooldown and keeps the titles: titlesPerRoll of
-- them, each drawn at the chosen luck, counted in titleRolls; the last one is
-- lastTitle. Checks are done by the caller. A new title is worn only when
-- nothing is worn yet (Titres.fill), never over the worn one. Returns the ids
-- drawn, in order.
local function doRoll(s: Session, rng: Rng): { string }
	s.money = BigNum.sub(s.money, rollPrice())
	s.rollCooldown += Titres.rollInterval(s.state.titres.vitesseLevel)
	local drawn = {}
	for _ = 1, titlesPerRoll(s) do
		-- the luck is read again per title: a title found by the first one
		-- already helps the next (rule 25)
		local id = Titres.roll(rng, chosenLuck(s))
		table.insert(drawn, id)
		s.titleRolls[id] = (s.titleRolls[id] or 0) + 1
		s.lastTitle = id
		if table.find(s.ownedTitles, id) == nil then
			table.insert(s.ownedTitles, id)
			s.state.titres.equipped = Titres.fill(s.state.titres.equipped, id, s.ownedTitles)
		end
	end
	return drawn
end

--- Advances the session by `dt` seconds (clamped to [0, 1]; NaN -> 0).
--- `rng` draws the chest finds, the golden crates and the auto rolls.
function QuaisSession.tick(s: Session, dt: number, rng: Rng)
	local step = cleanDt(dt)
	if step <= 0 then
		return
	end

	-- Registre: whole payouts, everywhere
	local interval = Registre.interval(s.state.registre.frequence)
	s.registreClock += step
	local payouts = math.floor(s.registreClock / interval + EPS)
	if payouts > 0 then
		s.registreClock = math.max(0, s.registreClock - payouts * interval)
		local gain = BigNum.mulN(registrePayout(s), payouts * Income.moneyMultiplier(s.state))
		s.money = BigNum.add(s.money, gain)
	end

	if s.room == "den" then
		if s.striking then
			local strikeInterval = Income.strikeInterval(s.state)
			s.strikeClock += step
			while s.strikeClock + EPS >= strikeInterval do
				s.strikeClock = math.max(0, s.strikeClock - strikeInterval)
				strike(s, rng)
			end
		end
	elseif s.room == "sables" or s.room == "profonds" then
		if s.striking then
			local room = s.room :: any
			local strikeInterval = Chests.strikeInterval(
				if room == "sables" then SABLES else PROFONDS,
				HelionSands.treeMult((s.state :: any).arbre2, "strikeSpeed")
			)
			s.strikeClock += step
			while s.strikeClock + EPS >= strikeInterval do
				s.strikeClock = math.max(0, s.strikeClock - strikeInterval)
				strikeChest(s, rng, room)
			end
		end
	elseif s.room == "caisses" then
		spawnCrates(s, rng, step)
	end

	-- the special ramassage picks crates up away from their room
	ramassage(s, step)

	-- the incubators spin everywhere once their room is open (rule 133); the
	-- first one is ready as the door opens (Incubators.openRoom)
	local _, incubators = zone2(s)
	if s.doors.incubateurs and incubators.unlocked == 0 then
		Incubators.openRoom(incubators, rng)
	end
	Incubators.tick(incubators, step, rng, HelionSands.incubatorExtra(s.state))

	-- the merchant of zone 2 restocks once his door is open (the first
	-- restock as it opens)
	if s.doors.marchand then
		Bazaar.tick((s.state :: any).bazaar, step, rng)
	end

	-- the roulette cooldown runs everywhere; auto rolls only in the titres
	s.rollCooldown -= step
	if s.autoRoll and s.room == "titres" then
		while s.rollCooldown <= EPS and BigNum.gte(s.money, rollPrice()) do
			s.lastAuto = doRoll(s, rng)
			s.autoRolls += 1
		end
	end
	s.rollCooldown = math.max(0, s.rollCooldown)

	local fight = s.fight
	if fight then
		fight.hitCooldown = math.max(0, fight.hitCooldown - step)
	end
	local fight2 = s.fight2
	if fight2 then
		fight2.hitCooldown = math.max(0, fight2.hitCooldown - step)
	end
end

-- Stairs and rooms --------------------------------------------------------------

--- Buys the next stair (index stairs + 1), from anywhere.
function QuaisSession.buyStair(s: Session): (boolean, Reason?)
	if s.stairs >= LAST_STAIR then
		return false, "max_level"
	elseif
		HelionSands.isZoneStair(s.stairs + 1)
		and not HelionSands.rebirthsOpen((s.state :: any).rebirths)
	then
		return false, "rebirth"
	end
	local cost = stairCost(s.stairs + 1)
	if not BigNum.gte(s.money, cost) then
		return false, "not_enough_money"
	end
	s.money = BigNum.sub(s.money, cost)
	s.stairs += 1
	return true
end

--- Opens the door of `room`, from anywhere, once its steps are owned
--- (Stairs.roomSteps), for Doors[room] money. A door is paid once: buying an
--- open door succeeds and charges nothing. A free door must still be bought.
function QuaisSession.buyDoor(s: Session, room: any): (boolean, Reason?)
	local price = QuaisSession.doorPrice(room)
	if price == nil then
		return false, "unknown"
	elseif s.doors[room] then
		return true
	elseif s.stairs < (QuaisSession.roomUnlockStairs(room) :: number) then
		return false, "locked"
	end
	local cost = BigNum.new(price)
	if not BigNum.gte(s.money, cost) then
		return false, "not_enough_money"
	end
	s.money = BigNum.sub(s.money, cost)
	s.doors[room] = true
	return true
end

--- Moves the player to `room` (nil: walking). A room must be reached first:
--- its steps owned and its door open (buyDoor).
--- Any change of room clears the crates and stops the strike (a teleport or a
--- death lands out of the Smugglers' Den). Leaving during a boss fight loses it: the
--- fight ends (no reward); a new one can start at once (rule 76).
function QuaisSession.setRoom(s: Session, room: Room?): (boolean, Reason?)
	if room ~= nil then
		if not QuaisRequests.validateRoom(room) then
			return false, "unknown"
		elseif not isUnlocked(s, room) then
			return false, "locked"
		end
	end
	if room == s.room then
		return true
	end
	s.room = room
	s.fight = nil
	s.crates = {}
	s.spawnClock = 0
	s.striking = false
	s.strikeClock = 0
	return true
end

--- Whether the player stands in the strike square of a chest room (the
--- Smugglers' Den, or the sables and profonds of zone 2): the server checks the
--- character's position every frame. Striking is only in a chest room (true
--- elsewhere is refused; false is always fine). Any change
--- puts the strike clock back to 0, so stepping out of the square and back in
--- never gives a free strike.
function QuaisSession.setStriking(s: Session, on: any): (boolean, Reason?)
	if type(on) ~= "boolean" then
		return false, "unknown"
	elseif on and s.room ~= "den" and s.room ~= "sables" and s.room ~= "profonds" then
		return false, "wrong_room"
	end
	if on ~= s.striking then
		s.striking = on
		s.strikeClock = 0
	end
	return true
end

-- Incubators (zone 2) -------------------------------------------------------------

--- Buys the next incubator (2 to 6), in relics, from anywhere: the first one
--- comes with the door (rule 133).
function QuaisSession.buyIncubator(s: Session): (boolean, Reason?)
	local _, incubators = zone2(s)
	return Incubators.buy(incubators)
end

--- Buys one level of an incubator upgrade ("value", "speed" or "money"), in
--- relics, from anywhere once the room is open.
function QuaisSession.upgradeIncubator(s: Session, key: any): (boolean, Reason?)
	if not QuaisRequests.validateIncubatorKey(key) then
		return false, "unknown"
	end
	local _, incubators = zone2(s)
	if incubators.unlocked == 0 then
		return false, "not_unlocked"
	end
	return Incubators.upgrade(incubators, key)
end

--- Collects the relics of incubator `index` and starts it again: the player
--- steps on its red plate (the server checks the plate; rule 133). Only in
--- the incubators' room. The third value is the relics paid.
function QuaisSession.collectIncubator(s: Session, index: any): (boolean, Reason?, number?)
	if not QuaisRequests.validateIncubatorIndex(index) then
		return false, "unknown"
	elseif s.room ~= "incubateurs" then
		return false, "wrong_room"
	end
	local _, incubators = zone2(s)
	return Incubators.collect(incubators, index, HelionSands.incubatorExtra(s.state))
end

-- The tree of zone 2 (back of the tree room, from the first rebirth) ------------------

--- Buys plate `id` of the zone 2 tree, standing in the tree room, after the
--- first rebirth ("rebirth"), the plate it needs owned ("locked"), in money
--- or relics.
function QuaisSession.buyNode2(s: Session, id: any): (boolean, Reason?)
	if not HelionSands.isTreePlate(id) then
		return false, "unknown"
	elseif not (type(s.state.rebirths) == "number" and s.state.rebirths >= 1) then
		return false, "rebirth"
	elseif s.room ~= "arbre" then
		return false, "wrong_room"
	end
	local _, incubators = zone2(s)
	local owned = (s.state :: any).arbre2
	if owned[id] then
		return false, "already_owned"
	elseif not HelionSands.treeCanBuy(owned, id) then
		return false, "locked"
	end
	local plate = HelionSands.treePlate(id)
	if plate.currency == "reliques" then
		if incubators.relics < plate.cost then
			return false, "not_enough_relics"
		end
		incubators.relics -= plate.cost
	else
		local price = BigNum.new(plate.cost)
		if not BigNum.gte(s.money, price) then
			return false, "not_enough_money"
		end
		s.money = BigNum.sub(s.money, price)
	end
	owned[id] = true
	return true
end

-- The merchant of zone 2 (landing 132) ---------------------------------------------

--- Buys the next level of merchant item `id`, in money, in the bazaar (the
--- window opens at the merchant or a stall): in stock ("out_of_stock").
function QuaisSession.buyBazaar(s: Session, id: any): (boolean, Reason?)
	if not Bazaar.isItem(id) then
		return false, "unknown"
	elseif s.room ~= "marchand" then
		return false, "wrong_room"
	end
	zone2(s)
	local ok, reason, left = Bazaar.buy((s.state :: any).bazaar, id, s.money)
	if ok then
		s.money = left
	end
	return ok, reason
end

-- Special upgrades (zone 2, landing 165) -------------------------------------------

--- Buys the next level of special `key` (garderZone1, ramassage, grandBoost)
--- in money, at its button in the observatory (the room is checked here).
function QuaisSession.buySpecial(s: Session, key: any): (boolean, Reason?)
	if not QuaisRequests.validateSpecial(key) then
		return false, "unknown"
	elseif s.room ~= "speciales" then
		return false, "wrong_room"
	end
	local specials = HelionSands.specials(s.state)
	local price = HelionSands.specialPrice(specials, key)
	if price == nil then
		return false, "max_level"
	elseif not BigNum.gte(s.money, price) then
		return false, "not_enough_money"
	end
	s.money = BigNum.sub(s.money, price)
	if key == "garderZone1" then
		specials.garderZone1 = true
	elseif key == "ramassage" then
		specials.ramassage += 1
	else
		specials.grandBoost += 1
	end
	(s.state :: any).speciales = specials
	return true
end

-- Buttons and tree --------------------------------------------------------------

--- Buys one level of `button`. `expectedLevel` is the level the client expects
--- to reach: only current + 1 is accepted, so a repeated request pays once.
function QuaisSession.buy(s: Session, button: any, expectedLevel: any): (boolean, Reason?)
	local info = QuaisRequests.buttonInfo(button)
	if info == nil then
		return false, "unknown"
	elseif s.room ~= info.room then
		return false, "wrong_room"
	end
	local level = levelOf(s, info.id)
	if level >= info.maxLevel then
		return false, "max_level"
	elseif expectedLevel ~= level + 1 or not QuaisRequests.validateBuy(button, expectedLevel) then
		return false, "stale_level"
	end
	if info.currency == "jetons" then
		local price = Pricing.jetonsCost(info.baseCost, info.costGrowth, level)
		if s.jetons < price then
			return false, "not_enough_jetons"
		end
		s.jetons = math.max(0, s.jetons - price)
	else
		local cost = Pricing.upgradeCost(info.baseCost, info.costGrowth, level)
		if not BigNum.gte(s.money, cost) then
			return false, "not_enough_money"
		end
		s.money = BigNum.sub(s.money, cost)
	end
	setLevel(s, info.id, level + 1)
	return true
end

--- Buys as many levels of `button` as the money (or jetons) allows, one by one
--- through QuaisSession.buy, so every level costs what the next one costs.
--- Succeeds when at least one level was bought; otherwise the reason of the
--- first refusal (max_level, not_enough_money, ...) is returned.
function QuaisSession.buyMax(s: Session, button: any): (boolean, Reason?)
	local info = QuaisRequests.buttonInfo(button)
	if info == nil then
		return false, "unknown"
	end
	local bought = 0
	for _ = 1, info.maxLevel do
		local ok, reason = QuaisSession.buy(s, button, levelOf(s, info.id) + 1)
		if not ok then
			if bought == 0 then
				return false, reason
			end
			break
		end
		bought += 1
	end
	return bought > 0, nil
end

--- Buys a tree node, standing in the arbre, in the node's own currency.
function QuaisSession.buyNode(s: Session, nodeId: any): (boolean, Reason?)
	if not QuaisRequests.validateNode(nodeId) then
		return false, "unknown"
	elseif s.room ~= "arbre" then
		return false, "wrong_room"
	elseif s.state.arbre[nodeId] then
		return false, "already_owned"
	elseif not Arbre.canBuy(s.state.arbre, nodeId) then
		return false, "locked"
	end
	local cost, currency = Arbre.cost(nodeId)
	local price = cost :: number
	if currency == "jetons" then
		if s.jetons < price then
			return false, "not_enough_jetons"
		end
		s.jetons = math.max(0, s.jetons - price)
	else
		local money = BigNum.new(price)
		if not BigNum.gte(s.money, money) then
			return false, "not_enough_money"
		end
		s.money = BigNum.sub(s.money, money)
	end
	s.state.arbre[nodeId] = true
	return true
end

-- Crates --------------------------------------------------------------------------

--- Picks up an alive crate: jetons per crate x the jetons multiplier (titles
--- and the chests; x goldenMultiplier for a golden one). A crate pays once.
function QuaisSession.collectCrate(s: Session, crateId: any): (boolean, Reason?)
	if not QuaisRequests.validateCrateId(crateId) then
		return false, "unknown"
	elseif s.room ~= "caisses" then
		return false, "wrong_room"
	end
	local index = nil
	for i, crate in s.crates do
		if crate.id == crateId then
			index = i
			break
		end
	end
	if index == nil then
		return false, "no_crate"
	end
	local crate = table.remove(s.crates, index) :: Crate
	-- the rebirths' crate bonus, all of it on the value (rule 88)
	local worth = Caisses.crateWorth(s.state.rebirths)
	local value = Caisses.jetonsPerCrate(s.state.caisses.valeur)
		* Income.jetonsMultiplier(s.state)
		* worth
	if crate.golden then
		value *= QuaisTuning.Caisses.goldenMultiplier
	end
	s.jetons += value
	return true
end

-- Titres --------------------------------------------------------------------------

--- One roll of the roulette, in the titres, once per roll interval, for
--- rollCost money. Returns the titles drawn, a list of titlesPerRoll ids (1;
--- 3 with the merchant's triple roll), each kept once however often drawn.
function QuaisSession.rollTitle(s: Session, rng: Rng): (boolean, Reason?, { string }?)
	if s.room ~= "titres" then
		return false, "wrong_room"
	elseif s.rollCooldown > EPS then
		return false, "cooldown"
	elseif not BigNum.gte(s.money, rollPrice()) then
		return false, "not_enough_money"
	end
	return true, nil, doRoll(s, rng)
end

--- The luck the rolls use, chosen on the roll HUD: a number from 1 to the
--- player's whole luck (snapshot roll.luck), clamped into it; kept (a
--- rebirth keeps it) until changed. Anything not a finite number: "unknown".
function QuaisSession.setTitleLuck(s: Session, value: any): (boolean, Reason?)
	if type(value) ~= "number" or value ~= value or value == math.huge or value == -math.huge then
		return false, "unknown"
	end
	s.titleLuck = math.clamp(value, 1, math.max(1, titresLuck(s)))
	return true
end

--- Buys a merchant upgrade (QuaisTuning.Merchant) with money, once and for
--- good: "unknown" for an id it does not sell, "owned" when bought already.
function QuaisSession.buyMerchant(s: Session, id: any): (boolean, Reason?)
	local item = if type(id) == "string" then (QuaisTuning.Merchant :: any)[id] else nil
	if item == nil or not item.enabled then
		return false, "unknown"
	elseif s.merchant[id] then
		return false, "owned"
	end
	local price = BigNum.new(item.price)
	if not BigNum.gte(s.money, price) then
		return false, "not_enough_money"
	end
	s.money = BigNum.sub(s.money, price)
	s.merchant[id] = true
	return true
end

--- Turns the automatic roll on or off (it rolls only in the titres).
function QuaisSession.setAutoRoll(s: Session, on: any): (boolean, Reason?)
	if type(on) ~= "boolean" then
		return false, "unknown"
	end
	s.autoRoll = on
	return true
end

--- Wears an owned title (rule 84: one worn at a time): it REPLACES the worn
--- one, there is no "full" refusal. An older list of two keeps only its first
--- (Titres.worn), so the second of such a list counts as not worn.
function QuaisSession.equipTitle(s: Session, titleId: any): (boolean, Reason?)
	if not QuaisRequests.validateTitle(titleId) then
		return false, "unknown"
	elseif table.find(s.ownedTitles, titleId) == nil then
		return false, "not_owned"
	end
	local worn = Titres.worn(s.state.titres.equipped)
	if table.find(worn, titleId) ~= nil then
		return false, "already_equipped"
	end
	s.state.titres.equipped = Titres.equip(worn, titleId, s.ownedTitles)
	return true
end

--- Takes the worn title off (nothing worn after it).
function QuaisSession.unequipTitle(s: Session, titleId: any): (boolean, Reason?)
	if not QuaisRequests.validateTitle(titleId) then
		return false, "unknown"
	end
	local worn = Titres.worn(s.state.titres.equipped)
	local index = table.find(worn, titleId)
	if index == nil then
		return false, "not_equipped"
	end
	table.remove(worn, index)
	s.state.titres.equipped = worn
	return true
end

-- Boss ------------------------------------------------------------------------------

local function settle(s: Session, fight: Fight, result: BossFight.Result)
	if result.outcome == "won" then
		s.bossDefeated = true
		s.fight = nil
	elseif result.outcome == "lost" then
		s.fight = nil
	else
		fight.lives = result.lives
		fight.hp = result.hp
	end
end

--- Starts a fight, when the player asks for it (the Fight button, rule 76):
--- in the boss room, not fighting, boss not beaten. No countdown: after a loss
--- a new fight can start at once, as often as the player wants.
function QuaisSession.startBoss(s: Session): (boolean, Reason?)
	if s.room ~= "boss" then
		return false, "wrong_room"
	elseif s.bossDefeated then
		return false, "defeated"
	elseif s.fight ~= nil then
		return false, "fighting"
	end
	local fresh = BossFight.newFight(BossReference.maxHp())
	s.fight = { lives = fresh.lives, hp = fresh.hp, hitCooldown = 0 }
	return true
end

--- A sword hit, at most one per Boss.hitInterval: exactly the money per
--- second in the boss room (BossFight.damage, rule 76). The third value is
--- the damage dealt (a fresh BigNum), for the damage number.
function QuaisSession.bossHit(s: Session): (boolean, Reason?, BigNum?)
	local fight = s.fight
	if fight == nil then
		return false, "not_fighting"
	elseif fight.hitCooldown > EPS then
		return false, "cooldown"
	end
	local dmg = BossFight.damage(Income.perSecond(s.state, "boss"))
	local result = BossFight.hit({ lives = fight.lives, hp = fight.hp }, dmg, false)
	fight.hitCooldown = BossTuning.hitInterval
	settle(s, fight, result)
	return true, nil, dmg
end

--- The boss touched the player: one life lost; the last one loses the fight.
function QuaisSession.bossTouched(s: Session): (boolean, Reason?)
	local fight = s.fight
	if fight == nil then
		return false, "not_fighting"
	end
	local result = BossFight.hit({ lives = fight.lives, hp = fight.hp }, BigNum.new(0), true)
	settle(s, fight, result)
	return true
end

-- Zone 2's boss, the Dune Sovereign (landing 176) ------------------------------------
-- The same fight as Ronce's (rule 76): the Fight button in his arena, one
-- sword hit a second dealing the money per second, 3 lives, a fixed hp
-- (Zone2Tuning.Boss.hp, rule 18b).

local function settle2(s: Session, fight: Fight, result: BossFight.Result)
	if result.outcome == "won" then
		s.boss2Defeated = true
		s.fight2 = nil
	elseif result.outcome == "lost" then
		s.fight2 = nil
	else
		fight.lives = result.lives
		fight.hp = result.hp
	end
end

--- Max hp of the Dune Sovereign (Zone2Tuning.Boss.hp, a fresh BigNum).
function QuaisSession.boss2MaxHp(): BigNum
	return BigNum.new(Boss2Tuning.hp)
end

--- Starts the Sovereign's fight: in his palace, not fighting, not beaten.
function QuaisSession.startBoss2(s: Session): (boolean, Reason?)
	if s.room ~= "palais" then
		return false, "wrong_room"
	elseif s.boss2Defeated then
		return false, "defeated"
	elseif s.fight2 ~= nil then
		return false, "fighting"
	end
	s.fight2 = { lives = Boss2Tuning.lives, hp = QuaisSession.boss2MaxHp(), hitCooldown = 0 }
	return true
end

--- A sword hit on the Sovereign: the money per second, as in Ronce's room
--- (only the Registre pays there). The third value is the damage.
function QuaisSession.boss2Hit(s: Session): (boolean, Reason?, BigNum?)
	local fight = s.fight2
	if fight == nil then
		return false, "not_fighting"
	elseif fight.hitCooldown > EPS then
		return false, "cooldown"
	end
	local dmg = BossFight.damage(Income.perSecond(s.state, "boss"))
	local result = BossFight.hit({ lives = fight.lives, hp = fight.hp }, dmg, false)
	fight.hitCooldown = Boss2Tuning.hitInterval
	settle2(s, fight, result)
	return true, nil, dmg
end

--- The Sovereign touched the player: one life lost.
function QuaisSession.boss2Touched(s: Session): (boolean, Reason?)
	local fight = s.fight2
	if fight == nil then
		return false, "not_fighting"
	end
	settle2(s, fight, BossFight.hit({ lives = fight.lives, hp = fight.hp }, BigNum.new(0), true))
	return true
end

-- Rebirth ---------------------------------------------------------------------------
-- Spec docs/superpowers/specs/2026-12-02-rebirth-design.md. A rebirth starts a
-- new run of the zone: the climb, the money, the jetons, every purchase and
-- level (buttons, tree, titres buttons, the chest room's upgrades), the chest
-- room's finds (counts and shinies, rule 85), the doors and the boss of the run
-- start again (the titles' Chance and Roll speed are bought again, owner 2026-12-08);
-- the titles (owned and equipped) and the count of rebirths
-- (state.rebirths, Income.rebirthMultiplier) stay.

local function rebirthsOf(s: Session): number
	local n = s.state.rebirths
	if type(n) ~= "number" or n ~= n or n < 0 or n == math.huge then
		return 0
	end
	return math.floor(n)
end

--- Price of rebirth number `rebirths` + 1 (`rebirths` done before it, from
--- 0): Rebirth.price x Rebirth.priceGrowth^rebirths in money, rounded as every
--- price of the zone. A broken count prices the first rebirth.
function QuaisSession.rebirthPrice(rebirths: any): BigNum
	local R = QuaisTuning.Rebirth
	local n = if type(rebirths) == "number"
			and rebirths == rebirths
			and rebirths >= 0
			and rebirths ~= math.huge
		then math.floor(rebirths)
		else 0
	return Pricing.upgradeCost(R.price, R.priceGrowth, n)
end

--- Whether the door from the boss room to the rebirth room is open: once the
--- boss is beaten, and for good after a first rebirth.
function QuaisSession.rebirthDoorOpen(s: Session): boolean
	return s.bossDefeated or rebirthsOf(s) > 0
end

-- A new run after a rebirth: a fresh session that keeps what is not part of
-- the run (the titles owned and worn, the roll preferences, the zone 1
-- merchant, the stats of the finds, the friends, the daily calendar, the
-- server boost and the special upgrades of zone 2, rule 8), with `rebirths`
-- rebirths done; then `s` becomes it.
local function startOver(s: Session, rebirths: number): Session
	local fresh = QuaisSession.new()
	local state = s.state
	fresh.state.titres.equipped = Titres.worn(state.titres.equipped)
	-- the chest room's finds and its upgrades start again from zero (rule 85):
	-- fresh's smugglersDen and denUpgrades are empty
	fresh.state.rebirths = rebirths
	fresh.ownedTitles = s.ownedTitles
	fresh.autoRoll = s.autoRoll
	fresh.titleLuck = s.titleLuck
	fresh.titleRolls = s.titleRolls
	fresh.lastTitle = s.lastTitle
	fresh.autoRolls = s.autoRolls
	fresh.lastAuto = s.lastAuto
	fresh.inRollCircle = s.inRollCircle
	fresh.merchant = s.merchant
	fresh.strikes = s.strikes
	fresh.lastFind = s.lastFind
	fresh.sablesStrikes = s.sablesStrikes
	fresh.profondsStrikes = s.profondsStrikes
	-- the special upgrades of zone 2 are for good (rule 8)
	local specials = (state :: any).speciales
	if type(specials) == "table" then
		(fresh.state :: any).speciales = table.clone(specials)
	end
	-- not part of the run: the friends in the server, the daily calendar and
	-- the server boost
	fresh.friends = s.friends
	fresh.daily = s.daily
	fresh.state.serverBoost = s.state.serverBoost
	return fresh
end

local function become(s: Session, fresh: Session)
	for key in s :: any do
		(s :: any)[key] = nil
	end
	for key, value in fresh :: any do
		(s :: any)[key] = value
	end
end

--- Rebirth of zone 1, at the portal behind Ronce (rule 16): only the first
--- one ("zone_done" after it: the next rebirth is zone 2's, rebirth2). The
--- boss of this run beaten ("boss") and the price in money held
--- ("not_enough_money"), from anywhere (the server checks the room). Pays the
--- price, then resets the run (see above); rebirths + 1.
function QuaisSession.rebirth(s: Session): (boolean, Reason?)
	local done = rebirthsOf(s)
	if done >= 1 then
		return false, "zone_done"
	elseif not s.bossDefeated then
		return false, "boss"
	end
	if not BigNum.gte(s.money, QuaisSession.rebirthPrice(done)) then
		return false, "not_enough_money"
	end
	become(s, startOver(s, done + 1))
	return true
end

-- Rebirth 2, at the Dune Sovereign's portal (landing 176) ---------------------------
-- Rules of Économie (2026-12-09, RULES 8, 15, 16, 67, 85, 129): the second
-- rebirth, after the first and only there ("zone_done" before or after it),
-- once the Sovereign is beaten ("boss"), for Zone2Tuning.Rebirth.price. It
-- resets zones 1 and 2 alike (money, stairs, doors, every room's upgrades,
-- the finds of every chest room, the tree, the incubators and the relics,
-- the titres' Chance and Roll speed); the titles, the count of rebirths and
-- the special upgrades stay. With the special `garderZone1` bought, all of
-- zone 1 stays but its money: stairs 1 to 88 and their doors, the upgrades
-- of its rooms, the Smugglers' Den's finds, its tree, the jetons, the
-- titres' Chance and Roll speed (Économie's default, owner to confirm).

--- Price of rebirth 2 (Zone2Tuning.Rebirth.price, a fresh BigNum).
function QuaisSession.rebirth2Price(): BigNum
	return BigNum.new(Zone2Tuning.Rebirth.price)
end

--- Whether the veil over the Sovereign's throne is open: once he is beaten,
--- and for good after rebirth 2.
function QuaisSession.rebirth2DoorOpen(s: Session): boolean
	return s.boss2Defeated == true or rebirthsOf(s) >= 2
end

function QuaisSession.rebirth2(s: Session): (boolean, Reason?)
	local done = rebirthsOf(s)
	if done ~= 1 then
		return false, "zone_done"
	elseif not s.boss2Defeated then
		return false, "boss"
	elseif not BigNum.gte(s.money, QuaisSession.rebirth2Price()) then
		return false, "not_enough_money"
	end
	local fresh = startOver(s, done + 1)
	if HelionSands.specials(s.state).garderZone1 then
		local state, keep = s.state, fresh.state
		keep.registre = table.clone(state.registre)
		keep.caisses = table.clone(state.caisses)
		keep.smugglersDen = state.smugglersDen
		keep.denUpgrades = state.denUpgrades
		keep.arbre = state.arbre
		keep.titres.chanceLevel = state.titres.chanceLevel
		keep.titres.vitesseLevel = state.titres.vitesseLevel
		fresh.jetons = s.jetons
		fresh.stairs = math.min(s.stairs, TOTAL_STAIRS)
		for _, room in ROOMS do
			if s.doors[room] then
				fresh.doors[room] = true
			end
		end
		fresh.bossDefeated = s.bossDefeated
	end
	become(s, fresh)
	return true
end

-- Friends and the daily reward ---------------------------------------------------

--- The friends of the player in the same server, counted by the server (rule
--- 95): kept whole within 0..Friends.MAX; anything else counts as 0.
function QuaisSession.setFriends(s: Session, n: any)
	s.friends = Friends.count(n)
end

--- The server boost's multiplier now (rule 107), set by the server on every
--- player each frame (ServerBoostService): kept as Income.boostFactor reads
--- it, x1 to x2, never more; 1 (no boost) is stored as nil.
function QuaisSession.setBoost(s: Session, m: any)
	local factor = ServerBoost.factor(m)
	s.state.serverBoost = if factor > 1 then factor else nil
end

-- What day `d` of the daily calendar pays this player now: the Registre's
-- money per second (wherever he stands) and the crates pier's jetons per
-- second, at his current levels (Core/Daily).
local function dailyReward(s: Session, d: number): Daily.Reward
	return Daily.reward(
		d,
		Income.perSecond(s.state, nil, false),
		BigNum.toNumber(Income.jetonsPerSecond(s.state, "caisses"))
	)
end

--- Claims the daily reward at server time `now` (os.time() of the server):
--- refused with "cooldown" while the 24 h run (Core/Daily). Adds the day's
--- money and jetons; returns the day claimed as the third value.
function QuaisSession.claimDaily(s: Session, now: number): (boolean, Reason?, number?)
	local ok, day, nextState = Daily.claim(s.daily, now)
	if not ok or day == nil or nextState == nil then
		return false, "cooldown"
	end
	local reward = dailyReward(s, day)
	s.money = BigNum.add(s.money, reward.money)
	s.jetons += reward.jetons
	s.daily = nextState
	return true, nil, day
end

-- Upgrades within reach -------------------------------------------------------------

-- Whether the money or jetons held cover `price` in `currency`.
local function affords(s: Session, currency: string, price: number | BigNum): boolean
	if currency == "jetons" then
		return s.jetons >= (price :: number)
	end
	local cost = if type(price) == "number" then BigNum.new(price) else price :: BigNum
	return BigNum.gte(s.money, cost)
end

--- Whether the player can afford, right now, at least one purchase that
--- belongs to `room`: a level of one of its buttons (not maxed), or a tree
--- node that can be bought (arbre). False for a room not unlocked (steps and
--- door), a room with nothing to buy (den, boss), or anything not a room.
--- Doors, stairs and roulette rolls are not upgrades. A visual cue only (the
--- red "!" of the teleport window, spec "Téléportation").
function QuaisSession.canUpgrade(s: Session, room: any): boolean
	if not QuaisRequests.validateRoom(room) or not isUnlocked(s, room) then
		return false
	end
	for _, info in QuaisRequests.BUTTONS do
		if info.room == room then
			local level = levelOf(s, info.id)
			if level < info.maxLevel then
				local price: number | BigNum = if info.currency == "jetons"
					then Pricing.jetonsCost(info.baseCost, info.costGrowth, level)
					else Pricing.upgradeCost(info.baseCost, info.costGrowth, level)
				if affords(s, info.currency, price) then
					return true
				end
			end
		end
	end
	if room == "incubateurs" then
		local _, incubators = zone2(s)
		local cost = Incubators.buyCost(incubators)
		if incubators.unlocked > 0 and cost ~= nil and incubators.relics >= cost then
			return true
		end
		for key in Incubators.UPGRADES do
			local price = Incubators.upgradeCost(incubators, key :: any)
			if price ~= nil and incubators.relics >= price then
				return true
			end
		end
	end
	if room == "speciales" then
		local specials = HelionSands.specials(s.state)
		for _, key in HelionSands.SPECIALS do
			local price = HelionSands.specialPrice(specials, key)
			if price ~= nil and BigNum.gte(s.money, price) then
				return true
			end
		end
	end
	if room == "arbre" then
		for _, node in ArbreLayout do
			if
				not s.state.arbre[node.id]
				and Arbre.canBuy(s.state.arbre, node.id)
				and affords(s, node.currency, node.cost)
			then
				return true
			end
		end
	end
	return false
end

-- Snapshot --------------------------------------------------------------------------

local function finite(n: number): number
	if n ~= n or n == math.huge or n == -math.huge then
		return 0
	end
	return n
end

local function parts(value: BigNum): { [string]: any }
	return { m = finite(value.m), e = finite(value.e), text = BigNum.format(value) }
end

-- Jetons are plain numbers: m x 10^e does not always give them back exactly
-- (8.22 x 100 is 822.0000000000001), so `amount` carries the exact value.
local function jetonsParts(amount: number): { [string]: any }
	local out = parts(BigNum.new(finite(amount)))
	out.amount = finite(amount)
	return out
end

--- Everything the client shows, as plain data safe for a RemoteEvent: strings,
--- finite numbers, booleans, arrays and string-keyed tables, no function.
--- `room` is absent while walking (`walking` is then true). `now` is the
--- server time (os.time()) the daily calendar is read at; without it the
--- calendar reads as never claimed.
function QuaisSession.snapshot(s: Session, now: number?): { [string]: any }
	local state = s.state

	-- the daily calendar (rule 95) and what each of its days pays now
	local dailyStatus = Daily.status(s.daily, now or 0)
	local dailyRewards: { any } = {}
	for d = 1, Daily.DAYS do
		local reward = dailyReward(s, d)
		dailyRewards[d] = { money = parts(reward.money), jetons = jetonsParts(reward.jetons) }
	end
	local friendCount = Friends.count(s.friends)

	-- the merchant's upgrades: bought or not, and the money price
	local merchant: { [string]: any } = {}
	for id, item in QuaisTuning.Merchant :: any do
		if item.enabled then
			merchant[id] = { owned = s.merchant[id] == true, price = parts(BigNum.new(item.price)) }
		end
	end

	local buttons: { [string]: any } = {}
	for _, info in QuaisRequests.BUTTONS do
		local level = levelOf(s, info.id)
		local maxed = level >= info.maxLevel
		local price = if maxed
			then table.clone(MAXED_PRICE)
			elseif info.currency == "jetons" then jetonsParts(
				Pricing.jetonsCost(info.baseCost, info.costGrowth, level)
			)
			else parts(Pricing.upgradeCost(info.baseCost, info.costGrowth, level))
		buttons[info.id] = {
			level = level,
			maxLevel = info.maxLevel,
			maxed = maxed,
			currency = info.currency,
			room = info.room,
			price = price,
		}
	end

	local unlocked: { string } = {}
	local nextRoom: string? = nil
	local doors: { [string]: boolean } = {}
	local teleport: { [string]: boolean } = {}
	local doorPrices: { [string]: any } = {}
	local canUpgrade: { [string]: boolean } = {}
	local allRooms = table.clone(ROOMS)
	if HelionSands.rebirthsOpen((s.state :: any).rebirths) then
		-- zone 2's rooms come after zone 1's, once the rebirth opens them
		table.move(ZONE2_ROOMS, 1, #ZONE2_ROOMS, #allRooms + 1, allRooms)
	end
	for _, room in allRooms do
		canUpgrade[room] = QuaisSession.canUpgrade(s, room)
		if isUnlocked(s, room) then
			table.insert(unlocked, room)
		elseif nextRoom == nil then
			nextRoom = room
		end
		doors[room] = s.doors[room] == true
		-- a room is teleported to through its open door (spec, "Téléportation")
		teleport[room] = QuaisSession.canTeleport(s, room)
		doorPrices[room] = parts(BigNum.new(QuaisSession.doorPrice(room) :: number))
	end
	-- 0 once the steps are owned but the door is still shut
	local stairsToNextRoom = if nextRoom
		then math.max(0, (QuaisSession.roomUnlockStairs(nextRoom) :: number) - s.stairs)
		else 0

	-- the Smugglers' Den: its items from the most common to the rarest, counts as the
	-- rules read them (whole, within the caps)
	local chestItems: { any } = {}
	for _, item in SmugglersDen.items do
		local count, shiny = Chests.countOf(SmugglersDen, state.smugglersDen, item.id)
		table.insert(chestItems, {
			id = item.id,
			oneIn = item.oneIn,
			count = count,
			cap = item.cap,
			shiny = shiny,
			shinyCap = item.cap,
		})
	end
	local chestsMult = Chests.multipliers(SmugglersDen, state.smugglersDen)
	local lastFind = s.lastFind
	local smugglersDen = {
		name = (QuaisText.ui.chests.names :: any)[SmugglersDen.id] or SmugglersDen.id,
		striking = s.striking and s.room == "den",
		strikes = finite(s.strikes),
		moneyPerStrike = finite(BigNum.toNumber(Income.moneyPerStrike(state))),
		-- with every stack (tree, rebirths, the room's upgrades: rule 87)
		rollsPerHit = finite(Income.rollsPerHit(state)),
		strikeInterval = finite(Income.strikeInterval(state)),
		strikeLuck = finite(Income.strikeLuck(state, s.friends)),
		items = chestItems,
		-- absent until a strike finds something
		lastFinds = if lastFind
			then { seq = lastFind.seq, id = lastFind.id, shiny = lastFind.shiny }
			else nil,
		mult = {
			money = finite(chestsMult.money),
			jetons = finite(chestsMult.jetons),
			luck = finite(chestsMult.luck),
		},
	}

	local owned: { string } = {}
	local buyable: { string } = {}
	local nodePrices: { [string]: any } = {}
	for _, node in ArbreLayout do
		local price = if node.currency == "jetons"
			then jetonsParts(node.cost)
			else parts(BigNum.new(node.cost))
		price.currency = node.currency
		nodePrices[node.id] = price
		if state.arbre[node.id] then
			table.insert(owned, node.id)
		elseif Arbre.canBuy(state.arbre, node.id) then
			table.insert(buyable, node.id)
		end
	end

	local crates: { any } = {}
	for _, crate in s.crates do
		table.insert(crates, { id = crate.id, golden = crate.golden })
	end

	local fight = s.fight
	local maxHp = BossReference.maxHp()
	local zone2Open = HelionSands.rebirthsOpen((state :: any).rebirths)
	-- before the rebirth zone 1's last stair is the top (zone 2 is shut)
	local lastStair = if zone2Open then LAST_STAIR else TOTAL_STAIRS
	local stairsMaxed = s.stairs >= lastStair
	local sables, incubators = zone2(s)
	local sablesItems: { any } = {}
	for _, item in SABLES.items do
		local count, shiny = Chests.countOf(SABLES, sables, item.id)
		table.insert(sablesItems, { id = item.id, count = count, shiny = shiny, cap = item.cap })
	end
	local sablesBonus = HelionSands.sablesBonus(sables)
	local profonds = (state :: any).profonds
	local profondsItems: { any } = {}
	for _, item in PROFONDS.items do
		local count, shiny = Chests.countOf(PROFONDS, profonds, item.id)
		table.insert(profondsItems, { id = item.id, count = count, shiny = shiny, cap = item.cap })
	end
	local profondsBonus = HelionSands.profondsBonus(profonds)
	local tree2View: { any } = {}
	local tree2Owned = (state :: any).arbre2
	for _, plate in HelionSands.TREE do
		table.insert(tree2View, {
			id = plate.id,
			needs = plate.needs,
			cost = plate.cost,
			currency = plate.currency,
			key = plate.effect.key,
			value = plate.effect.value,
			owned = type(tree2Owned) == "table" and tree2Owned[plate.id] == true,
			canBuy = rebirthsOf(s) >= 1 and HelionSands.treeCanBuy(tree2Owned, plate.id),
		})
	end
	local bazaar = (state :: any).bazaar
	local bazaarItems: { any } = {}
	for _, item in Bazaar.ITEMS do
		local price = Bazaar.price(bazaar, item.id)
		table.insert(bazaarItems, {
			id = item.id,
			rarity = item.rarity,
			level = Bazaar.level(bazaar, item.id),
			max = item.levels,
			price = if price then parts(price) else nil,
			inStock = type(bazaar) == "table" and bazaar.stock[item.id] == true,
		})
	end
	local bazaarMult = Bazaar.multipliers(bazaar)
	local bazaarView = {
		items = bazaarItems,
		restockIn = finite(Bazaar.restockIn(bazaar)),
		moneyMult = finite(bazaarMult.moneyMult),
		relicsMult = finite(bazaarMult.relicsMult),
		strikeLuck = finite(bazaarMult.strikeLuck),
		spinSpeed = finite(bazaarMult.spinSpeed),
	}
	local specials = HelionSands.specials(state)
	local specialsOut: { [string]: any } = {}
	for _, key in HelionSands.SPECIALS do
		local level, max = HelionSands.specialLevel(specials, key)
		local price = HelionSands.specialPrice(specials, key)
		specialsOut[key] = {
			level = level,
			max = max,
			price = if price then parts(price) else nil, -- nil at MAX
		}
	end
	local extra = HelionSands.incubatorExtra(state)
	local machines: { any } = {}
	for i = 1, incubators.unlocked do
		local m = incubators.machines[i]
		table.insert(machines, {
			ready = m.phase == "ready",
			clock = finite(m.clock),
			-- relics the plate pays now (the reveal x the value upgrade)
			relics = if m.phase == "ready"
				then finite(m.result * Incubators.relicValue(incubators, extra))
				else 0,
			result = if m.phase == "ready" then m.result else nil,
		})
	end
	local upgrades: { [string]: any } = {}
	for key, tuning in Incubators.UPGRADES do
		upgrades[key] = {
			level = incubators.levels[key],
			max = (tuning :: any).maxLevel,
			price = Incubators.upgradeCost(incubators, key :: any), -- nil at MAX
		}
	end

	return {
		money = parts(s.money),
		jetons = jetonsParts(s.jetons),
		incomePerSecond = parts(Income.perSecond(state, s.room, s.striking)),
		jetonsPerSecond = parts(Income.jetonsPerSecond(state, s.room)),
		stairs = {
			count = s.stairs,
			total = lastStair,
			maxed = stairsMaxed,
			-- zone 2's stairs are open (the zone 1 rebirth, rule 16)
			zone2Open = zone2Open,
			price = if stairsMaxed
				then table.clone(MAXED_PRICE)
				else parts(stairCost(s.stairs + 1)),
		},
		room = s.room,
		walking = s.room == nil,
		unlockedRooms = unlocked,
		nextRoom = nextRoom, -- absent once every room is open
		stairsToNextRoom = stairsToNextRoom,
		doors = doors, -- room -> door open
		teleport = teleport, -- room -> can be teleported to (steps owned, door open)
		doorPrices = doorPrices, -- room -> money price of its door
		canUpgrade = canUpgrade, -- room -> an upgrade of that room is affordable now
		buttons = buttons,
		roll = {
			price = parts(rollPrice()),
			cooldown = finite(s.rollCooldown),
			interval = Titres.rollInterval(state.titres.vitesseLevel),
			-- the most luck: the Chance button (x4 at most) x the chests' luck x
			-- the titles owned (1 + 0.1 per title)
			luck = finite(titresLuck(s)),
			chosenLuck = finite(chosenLuck(s)), -- the luck the rolls use (SetTitleLuck)
			titlesPerRoll = titlesPerRoll(s), -- 1, or 3 with the merchant's triple roll
			inCircle = s.inRollCircle == true, -- standing in the roll circle
		},
		merchant = merchant, -- id -> { owned, price }
		autoRoll = s.autoRoll,
		smugglersDen = smugglersDen,
		-- zone 2's chest room (landing 99): its items from the most common to
		-- the rarest, the bonuses they give, the last find
		sables = {
			items = sablesItems,
			money = finite(sablesBonus.money),
			relics = finite(sablesBonus.relics),
			luck = finite(sablesBonus.luck),
			strikes = s.sablesStrikes or 0,
			lastFind = if s.sablesFind then table.clone(s.sablesFind) else nil,
		},
		-- the merchant of zone 2 (landing 132): each item in the spots' order,
		-- its level, MAX, next price (nil at MAX) and whether it is in stock;
		-- the seconds to the next restock; what the levels give
		bazaar = bazaarView,
		-- the tree of zone 2 (open from the first rebirth): each plate in
		-- order, what it needs, its cost and currency ("argent" or
		-- "reliques"), its effect (key, x value), owned and buyable now
		arbre2 = tree2View,
		-- zone 2's deep chest room (landing 154), as the sables
		profonds = {
			items = profondsItems,
			money = finite(profondsBonus.money),
			relics = finite(profondsBonus.relics),
			luck = finite(profondsBonus.luck),
			strikes = s.profondsStrikes or 0,
			lastFind = if s.profondsFind then table.clone(s.profondsFind) else nil,
		},
		-- the special upgrades (landing 165): key -> { level, max, price };
		-- ramassageShare the crates' share picked up away from their room,
		-- grandBoost the money multiplier past the crates' boost MAX (1 below it)
		speciales = {
			upgrades = specialsOut,
			ramassageShare = HelionSands.ramassageShare(specials),
			grandBoost = finite(
				HelionSands.grandBoostMultiplier(
					specials,
					state.caisses.boost,
					QuaisTuning.Caisses.boost.maxLevel
				)
			),
		},
		-- the incubators (landing 110, rule 133): relics, the machines owned,
		-- the next one's price (nil when all are owned), the three upgrades
		incubators = {
			relics = finite(incubators.relics),
			owned = incubators.unlocked,
			count = Incubators.COUNT,
			machines = machines,
			spinTime = finite(Incubators.spinTime(incubators, extra)),
			buyPrice = if incubators.unlocked > 0 then Incubators.buyCost(incubators) else nil,
			upgrades = upgrades,
			moneyMultiplier = finite(Incubators.moneyMultiplier(incubators)),
		},
		tree = { owned = owned, buyable = buyable, prices = nodePrices },
		titles = {
			owned = table.clone(s.ownedTitles),
			equipped = Titres.worn(state.titres.equipped), -- one at most (rule 84)
			rolls = table.clone(s.titleRolls), -- title id -> times rolled
			last = s.lastTitle, -- the last title rolled, nil before the first
			autoRolls = s.autoRolls, -- automatic rolls so far: a new one when it moves
			lastAuto = table.clone(s.lastAuto), -- the titles of the last automatic roll
		},
		crates = crates,
		boss = {
			active = fight ~= nil,
			hpFraction = if fight
				then math.clamp(finite(BigNum.ratio(fight.hp, maxHp)), 0, 1)
				else if s.bossDefeated then 0 else 1,
			-- the health bar's numbers (rule 66): hp left and max hp
			hp = parts(if fight then fight.hp elseif s.bossDefeated then BigNum.ZERO else maxHp),
			maxHp = parts(maxHp),
			lives = if fight then fight.lives else BossTuning.lives,
			defeated = s.bossDefeated,
			hitCooldown = if fight then finite(fight.hitCooldown) else 0,
		},
		-- zone 2's boss, the Dune Sovereign (landing 176), as `boss`; the veil
		-- over the throne's apse opens once he is beaten (defeated)
		boss2 = {
			active = s.fight2 ~= nil,
			hpFraction = if s.fight2
				then math.clamp(finite(BigNum.ratio(s.fight2.hp, QuaisSession.boss2MaxHp())), 0, 1)
				else if s.boss2Defeated then 0 else 1,
			hp = parts(
				if s.fight2
					then s.fight2.hp
					elseif s.boss2Defeated then BigNum.ZERO
					else QuaisSession.boss2MaxHp()
			),
			maxHp = parts(QuaisSession.boss2MaxHp()),
			lives = if s.fight2 then s.fight2.lives else Boss2Tuning.lives,
			defeated = s.boss2Defeated == true,
			hitCooldown = if s.fight2 then finite(s.fight2.hitCooldown) else 0,
		},
		rebirth = {
			count = rebirthsOf(s),
			price = parts(QuaisSession.rebirthPrice(rebirthsOf(s))),
			doorOpen = QuaisSession.rebirthDoorOpen(s),
			canRebirth = s.bossDefeated
				and rebirthsOf(s) == 0
				and BigNum.gte(s.money, QuaisSession.rebirthPrice(rebirthsOf(s))),
			-- zone 1's rebirth is done (one per zone, rule 16): its portal only
			-- leads on to zone 2
			zoneDone = rebirthsOf(s) >= 1,
			multiplier = finite(Income.rebirthMultiplier(rebirthsOf(s))),
			nextMultiplier = finite(Income.rebirthMultiplier(rebirthsOf(s) + 1)),
			cratesMultiplier = finite(Caisses.rebirthMultiplier(rebirthsOf(s))),
			nextCratesMultiplier = finite(Caisses.rebirthMultiplier(rebirthsOf(s) + 1)),
		},
		-- rebirth 2 at the Dune Sovereign's portal (landing 176): its price,
		-- the veil open (he is beaten), whether it can be paid now, whether it
		-- is done (the portal then says "Zone 3 - Coming soon"), whether the
		-- special Keep Zone 1 keeps zone 1, and what it gives (x money, x crates
		-- and x relics after it)
		rebirth2 = {
			price = parts(QuaisSession.rebirth2Price()),
			doorOpen = QuaisSession.rebirth2DoorOpen(s),
			canRebirth = rebirthsOf(s) == 1
				and s.boss2Defeated == true
				and BigNum.gte(s.money, QuaisSession.rebirth2Price()),
			done = rebirthsOf(s) >= 2,
			keepZone1 = HelionSands.specials(state).garderZone1,
			multiplier = finite(Income.rebirthMultiplier(2)),
			cratesMultiplier = finite(Caisses.rebirthMultiplier(2)),
			relicsMultiplier = finite(HelionSands.rebirthRelics(2)),
		},
		-- the friends bonus (rule 95): friends counted, the most that count,
		-- the luck bonus in whole percent
		friends = {
			count = friendCount,
			max = Friends.MAX,
			percent = Friends.percent(friendCount),
		},
		-- the daily reward (rule 95): the day the next claim gives, whether it
		-- can be claimed now, seconds before it can, days claimed, and what
		-- each day pays now
		daily = {
			day = dailyStatus.day,
			ready = dailyStatus.ready,
			readyIn = finite(dailyStatus.readyIn),
			claimed = dailyStatus.claimed,
			rewards = dailyRewards,
		},
	}
end

return QuaisSession
