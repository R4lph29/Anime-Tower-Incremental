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
-- "titres".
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
local QuaisTuning = require("../Config/QuaisTuning")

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
	spawnClock: number, -- seconds towards the next crate
	rollCooldown: number, -- seconds before the next roll
	fight: Fight?,
	bossDefeated: boolean, -- the boss of this run is beaten (a rebirth starts a new run)
	-- friends of the player in the same server, counted by the server
	-- (setFriends): +5 % on every luck each, at most 5 (Core/Friends)
	friends: number,
	-- the daily reward's calendar (Core/Daily); session only, lost on rejoin
	daily: Daily.State,
}

local Stairs = QuaisTuning.Stairs
local IncomeTuning = QuaisTuning.Income
local BossTuning = QuaisTuning.Boss
local TitresTuning = QuaisTuning.Titres
local SmugglersDen = QuaisTuning.SmugglersDen

local ROOMS = QuaisRequests.ROOMS
local TOTAL_STAIRS = Stairs.total
local MAX_DT = 1
-- clocks add float steps: 0.1 x 7 is a hair under 0.7
local EPS = 1e-9
local MAXED_PRICE = table.freeze({ m = 0, e = 0, text = "MAX" })

local QuaisSession = {}

QuaisSession.TOTAL_STAIRS = TOTAL_STAIRS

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
		},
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
		spawnClock = 0,
		rollCooldown = 0,
		fight = nil,
		bossDefeated = false,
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
	return (Stairs.roomSteps :: any)[room]
end

--- Money price of a room's door (QuaisTuning.Doors); nil for anything that is
--- not a room.
function QuaisSession.doorPrice(room: any): number?
	if not QuaisRequests.validateRoom(room) then
		return nil
	end
	return (QuaisTuning.Doors :: any)[room]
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

local function stairCost(index: number): BigNum
	return Pricing.stairCost(index, Stairs.flights)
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

local function recordFind(s: Session, id: string, shiny: boolean)
	local seq = if s.lastFind then s.lastFind.seq + 1 else 1
	s.lastFind = { seq = seq, id = id, shiny = shiny }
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
	elseif s.room == "caisses" then
		spawnCrates(s, rng, step)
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
end

-- Stairs and rooms --------------------------------------------------------------

--- Buys the next stair (index stairs + 1), from anywhere.
function QuaisSession.buyStair(s: Session): (boolean, Reason?)
	if s.stairs >= TOTAL_STAIRS then
		return false, "max_level"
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

--- Whether the player stands in the strike square of the Smugglers' Den: the
--- server checks the character's position every frame. Striking is only in the
--- Smugglers' Den (true elsewhere is refused; false is always fine). Any change
--- puts the strike clock back to 0, so stepping out of the square and back in
--- never gives a free strike.
function QuaisSession.setStriking(s: Session, on: any): (boolean, Reason?)
	if type(on) ~= "boolean" then
		return false, "unknown"
	elseif on and s.room ~= "den" then
		return false, "wrong_room"
	end
	if on ~= s.striking then
		s.striking = on
		s.strikeClock = 0
	end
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

--- Rebirth: the boss of this run beaten ("boss") and the price in money held
--- ("not_enough_money"), from anywhere (the server checks the room). Pays the
--- price, then resets the run (see above); rebirths + 1.
function QuaisSession.rebirth(s: Session): (boolean, Reason?)
	if not s.bossDefeated then
		return false, "boss"
	end
	local done = rebirthsOf(s)
	if not BigNum.gte(s.money, QuaisSession.rebirthPrice(done)) then
		return false, "not_enough_money"
	end
	local fresh = QuaisSession.new()
	local state = s.state
	fresh.state.titres.equipped = Titres.worn(state.titres.equipped)
	-- the chest room's finds and its upgrades start again from zero (rule 85):
	-- fresh's smugglersDen and denUpgrades are empty
	fresh.state.rebirths = done + 1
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
	-- not part of the run: the friends in the server, the daily calendar and
	-- the server boost
	fresh.friends = s.friends
	fresh.daily = s.daily
	fresh.state.serverBoost = s.state.serverBoost
	for key in s :: any do
		(s :: any)[key] = nil
	end
	for key, value in fresh :: any do
		(s :: any)[key] = value
	end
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
	for _, room in ROOMS do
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
	local stairsMaxed = s.stairs >= TOTAL_STAIRS

	return {
		money = parts(s.money),
		jetons = jetonsParts(s.jetons),
		incomePerSecond = parts(Income.perSecond(state, s.room, s.striking)),
		jetonsPerSecond = parts(Income.jetonsPerSecond(state, s.room)),
		stairs = {
			count = s.stairs,
			total = TOTAL_STAIRS,
			maxed = stairsMaxed,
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
		rebirth = {
			count = rebirthsOf(s),
			price = parts(QuaisSession.rebirthPrice(rebirthsOf(s))),
			doorOpen = QuaisSession.rebirthDoorOpen(s),
			canRebirth = s.bossDefeated
				and BigNum.gte(s.money, QuaisSession.rebirthPrice(rebirthsOf(s))),
			multiplier = finite(Income.rebirthMultiplier(rebirthsOf(s))),
			nextMultiplier = finite(Income.rebirthMultiplier(rebirthsOf(s) + 1)),
			cratesMultiplier = finite(Caisses.rebirthMultiplier(rebirthsOf(s))),
			nextCratesMultiplier = finite(Caisses.rebirthMultiplier(rebirthsOf(s) + 1)),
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
