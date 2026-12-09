--!strict
-- Simulator of zone 2 (docs/economy-loops.md, sections 4 to 6): plays the
-- zone second by second with the numbers of Zone2Tuning, from the first stair
-- (89) to the boss beaten. Headless (Lune), fully deterministic (seeded LCG).
--
--   simulate.run({ seed = 0, rebirths = 1 }?)
--
-- MODEL (1 s steps, plain numbers: zone 2 stays far under 1e300)
-- - The player arrives after rebirth 1 with zone 1 played to its reference:
--   I0 = BossReference.income() x 10 ^ rebirths, paid everywhere (the
--   Registre of zone 1, its title worn). Nothing of zone 1 is bought again.
-- - Rooms in order sables, incubateurs, marchand, profonds, speciales,
--   boss. A room opens when its flight (Zone2Tuning.Stairs) and its door
--   (Zone2Tuning.Doors) are bought. Stairs go by whole flights, as in the
--   zone 1 simulator: the next flight is bought as soon as all of it is
--   affordable, from anywhere; a door as soon as its flight is owned and it is
--   affordable, before the next flight. Stair prices: Pricing.flightStairCost
--   (the rounding of zone 1).
-- - Money per second = I0 x the money multiplier (the two chest rooms' items,
--   the incubators' money upgrade, the tree, the merchant), everywhere; in a
--   chest room, plus its fixed moneyPerStrike per hit (rule 83, nothing
--   raises it). A hit rolls one item with Chests.rollStrike and the shinies
--   with Chests.rollShiny (the Core rules of zone 1; the item's `relics`
--   bonus plays the part of the `jetons` one). Strike luck = the chest
--   rooms' luck x the tree x the merchant.
-- - Incubators: each machine spins `spinTime` / speed, then holds its relics
--   (1, 2 or 5 at 70/25/5) until the player is in the room; in the room it is
--   collected and starts again, `collectSeconds` later (walking to its
--   plate). The first machine is ready when the room opens (firstReady). The
--   relics found are x the relic multiplier (value upgrade, chest items,
--   tree, merchant).
-- - The merchant restocks every restockSeconds: each item not at MAX gets one
--   level in stock with its rarity's chance. Its stock board is seen from
--   anywhere; it is bought in the merchant room only.
--
-- POLICY "achat le plus rentable" (greedy payback, as the zone 1 simulator)
-- - payback = (cost / rate of its currency) / relative gain. Money rate M =
--   income in the best money room; relics rate R = expected relics per second
--   in the incubators x the time share spent there since they opened (floored
--   at SHARE_FLOOR). The relative gain is the relative money gain plus the
--   relative relics gain (relics have no value of their own but feed the
--   money upgrade); a luck effect counts LUCK_WEIGHT x its relative step.
-- - Only paybacks <= PAYBACK_HORIZON are worth it. Each second: flight and
--   door first, then in the current room the best affordable worthwhile
--   purchase, again and again.
-- - Room choice (at once from a shop room, after MIN_STAY in an earning
--   room): boss open -> boss. Else the best worthwhile purchase of every open
--   room: affordable -> its room; paid in relics -> incubators; else the best
--   money room (the open chest room paying most per hit, else stay).
-- - Boss: hp = Boss.incomeSeconds x the reference income (Boss.reference),
--   one hit a second for the income per second, touched with touchChance,
--   lives; after a loss the player fights again RETRY_SECONDS later.

-- selene: allow(incorrect_standard_library_use)
local BigNum = require("../../src/shared/Core/BigNum")
-- selene: allow(incorrect_standard_library_use)
local Pricing = require("../../src/shared/Core/Pricing")
-- selene: allow(incorrect_standard_library_use)
local Chests = require("../../src/shared/Core/Chests")
-- selene: allow(incorrect_standard_library_use)
local BossReference = require("../../src/shared/Core/BossReference")
-- selene: allow(incorrect_standard_library_use)
local Zone2Tuning = require("../../src/shared/Config/Zone2Tuning")

local PAYBACK_HORIZON = 600
local MIN_STAY = 20
local SHARE_FLOOR = 0.1
local LUCK_WEIGHT = 0.1
local MAX_SECONDS = 6 * 3600
local TELEPORT_SECONDS = 3
local WALK_IN_SECONDS = 4
local RETRY_SECONDS = 2

local ROOMS = { "sables", "incubateurs", "marchand", "profonds", "speciales", "boss" }
local EARNING = { sables = true, incubateurs = true, profonds = true }
local Stairs = Zone2Tuning.Stairs
local Inc = Zone2Tuning.Incubators

export type Options = { seed: number?, rebirths: number? }

-- Lune has no global Random: the LCG of the zone 1 simulator.
local function newRng(seed: number)
	local state = seed % 4294967296
	return {
		NextNumber = function(_self: any): number
			state = (state * 1664525 + 1013904223) % 4294967296
			return state / 4294967296
		end,
	}
end

-- A zone 2 chest room as a Core Chests definition (relics in the jetons slot).
local function chestsDef(room: Zone2Tuning.ChestRoom): Chests.ChestsDef
	local items = {}
	for _, item in room.items do
		table.insert(items, {
			id = item.id,
			oneIn = item.oneIn,
			cap = item.cap,
			bonus = { money = item.bonus.money, jetons = item.bonus.relics, luck = item.bonus.luck },
		})
	end
	return {
		id = room.id,
		strikeInterval = room.strikeInterval,
		moneyPerStrike = room.moneyPerStrike,
		items = items,
		shiny = room.shiny,
	}
end

local CHESTS: { [string]: Chests.ChestsDef } = {
	sables = chestsDef(Zone2Tuning.Sables),
	profonds = chestsDef(Zone2Tuning.Profonds),
}

-- Flights: the stairs of each one and their price in all.
local function flights(): { { to: number, stairs: number, cost: number } }
	local out = {}
	local from = Stairs.first
	for _, f in Stairs.flights do
		local cost = 0
		for i = 1, f.to - from + 1 do
			cost += BigNum.toNumber(Pricing.flightStairCost(i, f.start, f.growth))
		end
		table.insert(out, { to = f.to, stairs = f.to - from + 1, cost = cost })
		from = f.to + 1
	end
	return out
end

--- Price of the stair after the zone's last one: the rebirth 2 price.
local function nextStairPrice(): number
	local last = Stairs.flights[#Stairs.flights]
	local prevTo = Stairs.flights[#Stairs.flights - 1].to
	return BigNum.toNumber(Pricing.flightStairCost(last.to - prevTo + 1, last.start, last.growth))
end

type State = {
	finds: { [string]: Chests.Finds },
	incub: { owned: number, value: number, speed: number, money: number },
	tree: { [string]: boolean },
	merchant: { [string]: number },
}

local function newState(): State
	return {
		finds = { sables = { counts = {}, shiny = {} }, profonds = { counts = {}, shiny = {} } },
		incub = { owned = 0, value = 0, speed = 0, money = 0 },
		tree = {},
		merchant = {},
	}
end

local function cloneState(s: State): State
	return {
		finds = {
			sables = {
				counts = table.clone(s.finds.sables.counts),
				shiny = table.clone(s.finds.sables.shiny),
			},
			profonds = {
				counts = table.clone(s.finds.profonds.counts),
				shiny = table.clone(s.finds.profonds.shiny),
			},
		},
		incub = table.clone(s.incub),
		tree = table.clone(s.tree),
		merchant = table.clone(s.merchant),
	}
end

local function treeMult(s: State, key: string): number
	local m = 1
	for _, plate in Zone2Tuning.Arbre do
		if s.tree[plate.id] and plate.effect.key == key then
			m *= plate.effect.value
		end
	end
	return m
end

local function merchantMult(s: State, key: string): number
	local m = 1
	for _, item in Zone2Tuning.Merchant.items do
		local per = item.perLevel[key]
		if per then
			m += per * (s.merchant[item.id] or 0)
		end
	end
	return m
end

local function chestMult(s: State, key: "money" | "jetons" | "luck"): number
	return Chests.multipliers(CHESTS.sables, s.finds.sables)[key]
		* Chests.multipliers(CHESTS.profonds, s.finds.profonds)[key]
end

local function moneyMult(s: State): number
	return chestMult(s, "money")
		* Inc.money.growth ^ s.incub.money
		* treeMult(s, "moneyMult")
		* merchantMult(s, "moneyMult")
end

local function strikeLuck(s: State): number
	return chestMult(s, "luck") * treeMult(s, "strikeLuck") * merchantMult(s, "strikeLuck")
end

local function strikeSpeed(s: State): number
	return treeMult(s, "strikeSpeed")
end

local function relicMult(s: State): number
	return chestMult(s, "jetons")
		* Inc.value.growth ^ s.incub.value
		* treeMult(s, "relicsMult")
		* merchantMult(s, "relicsMult")
end

local function cycleSeconds(s: State): number
	local speed = (1 + Inc.speed.step * s.incub.speed)
		* treeMult(s, "spinSpeed")
		* merchantMult(s, "spinSpeed")
	return Inc.spinTime / speed + Inc.collectSeconds
end

local EXPECTED_ITEM = (function()
	local total, weights = 0, 0
	for _, it in Inc.items do
		total += it.relics * it.weight
		weights += it.weight
	end
	return total / weights
end)()

--- Expected relics per second while standing in the incubators room.
local function relicRate(s: State): number
	return s.incub.owned * EXPECTED_ITEM * relicMult(s) / cycleSeconds(s)
end

local function income(s: State, i0: number, room: string?): number
	local base = i0 * moneyMult(s)
	if room ~= nil and CHESTS[room] then
		local def = CHESTS[room]
		base += def.moneyPerStrike / Chests.strikeInterval(def, strikeSpeed(s))
	end
	return base
end

--- The reference income of the boss (Boss.reference): what a player reaches
--- in zone 2 with the reference levels, room nil.
local function referenceIncome(i0: number): number
	local ref = Zone2Tuning.Boss.reference
	local s = newState()
	s.incub = {
		owned = Inc.count,
		value = ref.incubators.value,
		speed = ref.incubators.speed,
		money = ref.incubators.money,
	}
	for _, id in ref.tree do
		s.tree[id] = true
	end
	for id, level in ref.merchant do
		s.merchant[id] = level
	end
	for _, item in CHESTS.sables.items do
		s.finds.sables.counts[item.id] = math.floor(item.cap * ref.sablesShare)
	end
	for _, item in CHESTS.profonds.items do
		s.finds.profonds.counts[item.id] = math.floor(item.cap * ref.profondsShare)
	end
	return income(s, i0, nil)
end

local function upgradeCost(cfg: any, level: number): number
	return cfg.baseCost * cfg.costGrowth ^ level
end

type Candidate = {
	room: string,
	currency: "argent" | "reliques",
	cost: number,
	relicsCost: number?, -- paid in relics too (a purchase in both currencies)
	label: string,
	apply: (State) -> (),
	luck: number?, -- relative luck step, valued LUCK_WEIGHT
}

local function run(options: Options?): any
	local opts: Options = options or {}
	local seed = opts.seed or 0
	local rebirths = opts.rebirths or Zone2Tuning.start.rebirths
	local i0 = BigNum.toNumber(BossReference.income()) * 10 ^ rebirths
	local rngChest = newRng(seed * 7919 + 1)
	local rngIncub = newRng(seed * 7919 + 2)
	local rngMerchant = newRng(seed * 7919 + 3)
	local rngBoss = newRng(seed * 7919 + 4)

	local s = newState()
	local money, relics = 0, 0
	local flightList = flights()
	local flightsBought = 0
	local opened: { [string]: boolean } = {}
	local timeline: { [string]: number } = {}
	local incomeAt: { [string]: number } = {}
	local purchases: { { t: number, label: string, cost: number, currency: string } } = {}
	local roomSeconds: { [string]: number } = {}
	local stock: { [string]: boolean } = {}
	local machines: { number } = {} -- seconds left per machine, 0 = holding relics
	local incubOpenedAt: number? = nil
	local relicsEarned = 0

	local refIncome = referenceIncome(i0)
	local bossHp = Zone2Tuning.Boss.incomeSeconds * refIncome
	local fight: { lives: number, hp: number }? = nil
	local bossWon = false
	local bossAttempts = 0
	local restartAt = 0

	local room: string? = nil
	local reachedStep = Stairs.first - 1
	local walking = false
	local walkLeft = 0
	local target: string? = nil
	local enteredAt = 0
	local t = 0

	local function bestMoneyRoom(): string?
		if opened.profonds then
			return "profonds"
		elseif opened.sables then
			return "sables"
		end
		return nil
	end

	local function moneyRate(state: State): number
		return income(state, i0, bestMoneyRoom())
	end

	local function relicsShare(): number
		if incubOpenedAt == nil then
			return SHARE_FLOOR
		end
		local since = t - incubOpenedAt
		if since <= 0 then
			return 1
		end
		return math.max(SHARE_FLOOR, math.min(1, (roomSeconds.incubateurs or 0) / since))
	end

	local function candidates(): { Candidate }
		local out: { Candidate } = {}
		if opened.incubateurs then
			if s.incub.owned < Inc.count then
				table.insert(out, {
					room = "incubateurs",
					currency = "reliques",
					cost = Inc.buyCost[s.incub.owned],
					label = `incubateur {s.incub.owned + 1}`,
					apply = function(x: State)
						x.incub.owned += 1
					end,
				})
			end
			for _, key in { "value", "speed", "money" } do
				local cfg = (Inc :: any)[key]
				local level = (s.incub :: any)[key]
				if level < cfg.maxLevel then
					table.insert(out, {
						room = "incubateurs",
						currency = "reliques",
						cost = upgradeCost(cfg, level),
						label = `{key} {level + 1}`,
						apply = function(x: State)
							(x.incub :: any)[key] += 1
						end,
					})
				end
			end
		end
		if opened.arbre then
			for _, plate in Zone2Tuning.Arbre do
				if not s.tree[plate.id] and (plate.needs == nil or s.tree[plate.needs]) then
					local luck = if plate.effect.key == "strikeLuck"
						then plate.effect.value - 1
						else nil
					table.insert(out, {
						room = "arbre",
						currency = plate.currency,
						cost = plate.cost,
						label = `arbre {plate.id}`,
						luck = luck,
						apply = function(x: State)
							x.tree[plate.id] = true
						end,
					})
				end
			end
		end
		if opened.marchand then
			for _, item in Zone2Tuning.Merchant.items do
				local level = s.merchant[item.id] or 0
				if stock[item.id] and level < item.levels then
					local luck = item.perLevel.strikeLuck
					table.insert(out, {
						room = "marchand",
						currency = "argent",
						cost = item.baseCost * item.costGrowth ^ level,
						label = `marchand {item.id} {level + 1}`,
						luck = if luck then luck / merchantMult(s, "strikeLuck") else nil,
						apply = function(x: State)
							x.merchant[item.id] = (x.merchant[item.id] or 0) + 1
						end,
					})
				end
			end
		end
		return out
	end

	-- payback in seconds (math.huge when worthless)
	local function payback(c: Candidate): number
		local after = cloneState(s)
		c.apply(after)
		local m0, m1 = moneyRate(s), moneyRate(after)
		local r0, r1 = relicRate(s), relicRate(after)
		local gain = (m1 / m0 - 1)
			+ (if r0 > 0 then r1 / r0 - 1 else 0)
			+ LUCK_WEIGHT * (c.luck or 0)
		if gain <= 0 then
			return math.huge
		end
		local rate = if c.currency == "argent" then m0 else r0 * relicsShare()
		if rate <= 0 then
			return math.huge
		end
		local seconds = c.cost / rate
		if c.relicsCost then
			local r = r0 * relicsShare()
			if r <= 0 then
				return math.huge
			end
			seconds += c.relicsCost / r
		end
		return seconds / gain
	end

	local function wallet(currency: string): number
		return if currency == "argent" then money else relics
	end

	local function affordable(c: Candidate): boolean
		return wallet(c.currency) >= c.cost and relics >= (c.relicsCost or 0)
	end

	local function buy(c: Candidate)
		relics -= c.relicsCost or 0
		if c.currency == "argent" then
			money -= c.cost
		else
			relics -= c.cost
		end
		c.apply(s)
		if c.room == "marchand" then
			for _, item in Zone2Tuning.Merchant.items do
				if c.label:find(`marchand {item.id} `, 1, true) == 1 then
					stock[item.id] = false
				end
			end
		end
		if c.label:sub(1, 10) == "incubateur" then
			table.insert(machines, cycleSeconds(s))
		end
		table.insert(purchases, { t = t, label = c.label, cost = c.cost, currency = c.currency })
	end

	local function openRoom(r: string)
		opened[r] = true
		timeline[r] = t / 60
		incomeAt[r] = moneyRate(s)
		if r == "incubateurs" then
			incubOpenedAt = t
			s.incub.owned = 1
			table.insert(machines, if Inc.firstReady then 0 else cycleSeconds(s))
		end
	end

	local function buyProgress()
		while true do
			-- the door of the last flight bought, before the next flight
			local lastRoom = ROOMS[flightsBought]
			if flightsBought > 0 and not opened[lastRoom] then
				local door = (Zone2Tuning.Doors :: any)[lastRoom]
				if money >= door then
					money -= door
					table.insert(
						purchases,
						{ t = t, label = `porte {lastRoom}`, cost = door, currency = "argent" }
					)
					openRoom(lastRoom)
				else
					return
				end
			elseif flightsBought < #flightList and money >= flightList[flightsBought + 1].cost then
				flightsBought += 1
				local f = flightList[flightsBought]
				money -= f.cost
				table.insert(
					purchases,
					{ t = t, label = `volée {f.to}`, cost = f.cost, currency = "argent" }
				)
			else
				return
			end
		end
	end

	local function shop()
		if room == nil then
			return
		end
		while true do
			local best: Candidate? = nil
			local bestPayback = PAYBACK_HORIZON
			for _, c in candidates() do
				if c.room == room and affordable(c) then
					local p = payback(c)
					if p <= bestPayback then
						best, bestPayback = c, p
					end
				end
			end
			if best == nil then
				return
			end
			buy(best)
		end
	end

	-- Relative gain per second of standing in a room (the room choice when
	-- nothing is affordable). Incubators: the relics per second x the best
	-- relics purchase's gain per relic. A chest room: the expected gain of one
	-- hit's find x hits per second, each item worth its money bonus / cap
	-- relative to the room's money multiplier, plus its relics bonus likewise
	-- (the sum of relative gains the payback uses), plus LUCK_WEIGHT x luck.
	local function incubGrowth(): number
		local best = 0
		for _, c in candidates() do
			if c.currency == "reliques" then
				local after = cloneState(s)
				c.apply(after)
				local gain = (moneyRate(after) / moneyRate(s) - 1)
					+ (relicRate(after) / relicRate(s) - 1)
				best = math.max(best, gain / c.cost)
			end
		end
		return relicRate(s) * best
	end

	local function chestGrowth(r: string): number
		local def = CHESTS[r]
		local finds = s.finds[r]
		local mult = Chests.multipliers(def, finds)
		local luck = strikeLuck(s)
		local miss = 1 -- chance no rarer item hit
		local perHit = 0
		for i = #def.items, 1, -1 do
			local item = def.items[i]
			local count = Chests.countOf(def, finds, item.id)
			if count < item.cap then
				local q = math.min(1, if item.oneIn > 1 then luck / item.oneIn else 1)
				local p = q * miss
				local b = item.bonus
				local gain = (b.money or 0) / item.cap / mult.money
					+ (b.jetons or 0) / item.cap / mult.jetons
					+ LUCK_WEIGHT * (b.luck or 0) / item.cap / mult.luck
				perHit += p * gain
				miss *= 1 - q
			end
		end
		local hitsPerSecond = 1 / Chests.strikeInterval(def, strikeSpeed(s))
		-- the strike money itself, relative to the income
		local strike = def.moneyPerStrike * hitsPerSecond / income(s, i0, nil)
		return hitsPerSecond * perHit + strike / PAYBACK_HORIZON
	end

	local function chooseRoom(): string?
		if opened.boss then
			return "boss"
		end
		local best: Candidate? = nil
		local bestPayback = PAYBACK_HORIZON
		for _, c in candidates() do
			local p = payback(c)
			if p <= bestPayback then
				best, bestPayback = c, p
			end
		end
		if best ~= nil and affordable(best) then
			return best.room
		end
		-- nothing to buy now: the earning room that grows the income fastest
		local bestRoom, bestGrowth = bestMoneyRoom() or room, 0
		for _, r in { "sables", "profonds", "incubateurs" } do
			if opened[r] then
				local g = if r == "incubateurs" then incubGrowth() else chestGrowth(r)
				if g > bestGrowth then
					bestRoom, bestGrowth = r, g
				end
			end
		end
		return bestRoom
	end

	local function startWalk(nextRoom: string)
		walking = true
		target = nextRoom
		local step = Stairs.roomSteps[nextRoom] or reachedStep
		local steps = if timeline[nextRoom] ~= nil and step <= reachedStep
			then 0
			else math.max(0, step - reachedStep)
		reachedStep = math.max(reachedStep, step)
		walkLeft = (if room == nil then 0 else TELEPORT_SECONDS)
			+ WALK_IN_SECONDS
			+ steps * Stairs.walkSecondsPerStep
	end

	-- the zone 2 tree is in zone 1's tree room, open from the rebirth on
	openRoom("arbre")

	while t < MAX_SECONDS and not bossWon do
		-- merchant restock
		if t % Zone2Tuning.Merchant.restockSeconds == 0 then
			for _, item in Zone2Tuning.Merchant.items do
				if (s.merchant[item.id] or 0) < item.levels then
					stock[item.id] = rngMerchant:NextNumber()
						< Zone2Tuning.Merchant.stockChance[item.rarity]
				end
			end
		end
		t += 1

		-- walking eats the start of the second
		local inRoom = 1
		if walking then
			local used = math.min(walkLeft, 1)
			walkLeft -= used
			inRoom = 1 - used
			if walkLeft <= 0 then
				walking = false
				room = target
				enteredAt = t
			end
		end
		local here = if walking then nil else room
		if here then
			roomSeconds[here] = (roomSeconds[here] or 0) + inRoom
		end

		-- money everywhere, strikes in a chest room
		money += i0 * moneyMult(s)
		if here and CHESTS[here] and inRoom > 0 then
			local def = CHESTS[here]
			local hits = inRoom / Chests.strikeInterval(def, strikeSpeed(s))
			-- whole hits: carry the fraction on the second's clock
			local whole = math.floor(hits + rngChest:NextNumber())
			for _ = 1, whole do
				money += def.moneyPerStrike
				local id = Chests.rollStrike(def, rngChest, strikeLuck(s), s.finds[here])
				if id then
					s.finds[here] = Chests.applyFind(def, s.finds[here], id, false)
				end
				for _, shinyId in Chests.rollShiny(def, rngChest, s.finds[here]) do
					s.finds[here] = Chests.applyFind(def, s.finds[here], shinyId, true)
				end
			end
		end

		-- incubators: spin everywhere, collect in the room
		for i, left in machines do
			left = math.max(0, left - 1)
			if left <= 0 and here == "incubateurs" and inRoom > 0 then
				local roll = rngIncub:NextNumber() * 100
				local found = Inc.items[#Inc.items].relics
				local acc = 0
				for _, it in Inc.items do
					acc += it.weight
					if roll < acc then
						found = it.relics
						break
					end
				end
				local gained = found * relicMult(s)
				relics += gained
				relicsEarned += gained
				left = cycleSeconds(s)
			end
			machines[i] = left
		end

		-- boss
		if here == "boss" and inRoom > 0 then
			if fight == nil and t >= restartAt then
				fight = { lives = Zone2Tuning.Boss.lives, hp = bossHp }
				bossAttempts += 1
			end
			local f = fight
			if f then
				f.hp -= income(s, i0, "boss")
				if rngBoss:NextNumber() < Zone2Tuning.Boss.touchChance then
					f.lives -= 1
				end
				if f.hp <= 0 then
					bossWon = true
				elseif f.lives <= 0 then
					fight = nil
					restartAt = t + RETRY_SECONDS
				end
			end
		end

		buyProgress()
		if not walking and room ~= "boss" then
			shop()
			local free = room == nil or not EARNING[room] or t - enteredAt >= MIN_STAY
			if free then
				local nextRoom = chooseRoom()
				if nextRoom ~= nil and nextRoom ~= room then
					startWalk(nextRoom)
				end
			end
		end
	end

	return {
		minutes = t / 60,
		bossWon = bossWon,
		bossAttempts = bossAttempts,
		timeline = timeline,
		incomeAt = incomeAt,
		purchases = purchases,
		roomSeconds = roomSeconds,
		i0 = i0,
		bossIncome = income(s, i0, "boss"),
		referenceIncome = refIncome,
		bossHp = bossHp,
		moneyAtEnd = money,
		relicsAtEnd = relics,
		relicsEarned = relicsEarned,
		relicRate = relicRate(s),
		state = s,
		multipliers = {
			chests = chestMult(s, "money"),
			incubators = Inc.money.growth ^ s.incub.money,
			tree = treeMult(s, "moneyMult"),
			merchant = merchantMult(s, "moneyMult"),
			relics = relicMult(s),
		},
		flights = flightList,
		rebirthPrice = nextStairPrice(),
	}
end

return {
	run = run,
	flights = flights,
	nextStairPrice = nextStairPrice,
}
