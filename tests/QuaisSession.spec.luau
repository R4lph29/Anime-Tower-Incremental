--!strict
local QuaisSession = require("../src/shared/Core/QuaisSession")
local BigNum = require("../src/shared/Core/BigNum")
local Income = require("../src/shared/Core/Income")
local Pricing = require("../src/shared/Core/Pricing")
local BossFight = require("../src/shared/Core/BossFight")
local Caisses = require("../src/shared/Core/Caisses")
local BossReference = require("../src/shared/Core/BossReference")
local Titres = require("../src/shared/Core/Titres")
local ArbreLayout = require("../src/shared/Config/ArbreLayout")
local Arbre = require("../src/shared/Core/Arbre")
local Chests = require("../src/shared/Core/Chests")
local QuaisTuning = require("../src/shared/Config/QuaisTuning")

type Session = QuaisSession.Session

-- stairs a player must own to enter each room, and every stair of the tower
local STEPS = QuaisTuning.Stairs.roomSteps
local TOTAL = QuaisTuning.Stairs.total

-- Lune has no global Random: a seeded LCG (Numerical Recipes constants) with
-- the same NextNumber() contract, uniform in [0, 1).
local function newRng(seed: number)
	local state = seed % 4294967296
	return {
		NextNumber = function(_self: any): number
			state = (state * 1664525 + 1013904223) % 4294967296
			return state / 4294967296
		end,
	}
end

-- Always returns the same number (0 makes every roll hit the rarest entry).
local function constRng(value: number)
	return {
		NextNumber = function(_self: any): number
			return value
		end,
	}
end

local function deepCopy(value: any): any
	if type(value) ~= "table" then
		return value
	end
	local out = {}
	for k, v in value do
		out[deepCopy(k)] = deepCopy(v)
	end
	return out
end

local function deepEqual(a: any, b: any, path: string?): (boolean, string?)
	local here = path or "session"
	if type(a) ~= type(b) then
		return false, here
	end
	if type(a) ~= "table" then
		if a == b or (a ~= a and b ~= b) then
			return true
		end
		return false, `{here}: {a} vs {b}`
	end
	for k, v in a do
		local ok, where = deepEqual(v, b[k], `{here}.{k}`)
		if not ok then
			return false, where
		end
	end
	for k in b do
		if a[k] == nil then
			return false, `{here}.{k} appeared`
		end
	end
	return true
end

-- Runs `action` and asserts it was refused and changed nothing.
local function assertRefused(s: Session, label: string, action: (Session) -> (boolean, string?))
	local before = deepCopy(s)
	local ok, reason = action(s)
	assert(ok == false, `{label}: should be refused`)
	assert(type(reason) == "string" and reason ~= "", `{label}: no reason`)
	local same, where = deepEqual(s, before)
	assert(same, `{label} ({reason}) changed the session at {where}`)
end

local ALL_ROOMS = { "registre", "den", "caisses", "arbre", "titres", "boss" }

-- Owns `stairs` steps and every door those steps reach, as if bought (setup
-- of a test, not a rule: the door rules have their own tests).
local function reach(s: Session, stairs: number)
	s.stairs = stairs
	for _, room in ALL_ROOMS do
		if stairs >= STEPS[room] then
			s.doors[room] = true
		end
	end
end

local function rich(): Session
	local s = QuaisSession.new()
	s.money = BigNum.new(1e12)
	s.jetons = 1e12
	reach(s, TOTAL)
	return s
end

local function enter(s: Session, room: any)
	local ok, reason = QuaisSession.setRoom(s, room)
	assert(ok, `could not enter {room}: {reason}`)
end

-- Every item of the Smugglers' Den at MAX, shinies too: a strike then finds nothing and
-- the multipliers stay put.
local function fullDen(): Chests.Finds
	local finds: Chests.Finds = { counts = {}, shiny = {} }
	for _, item in QuaisTuning.SmugglersDen.items do
		finds.counts[item.id] = item.cap
		finds.shiny[item.id] = item.cap
	end
	return finds
end

-- Enters the Smugglers' Den and stands in its strike square.
local function strike(s: Session)
	enter(s, "den")
	local ok, reason = QuaisSession.setStriking(s, true)
	assert(ok, `could not strike: {reason}`)
end

-- Ticks `seconds` in steps of at most 1 s (tick clamps each step to 1 s).
local function advance(s: Session, seconds: number, rng: any?)
	local r = rng or newRng(1)
	local left = seconds
	while left > 1e-12 do
		local step = math.min(1, left)
		QuaisSession.tick(s, step, r)
		left -= step
	end
end

-- Ticks half seconds until the first crate is on the ground.
local function waitCrate(s: Session, rng: any)
	for _ = 1, 20 do
		if #s.crates > 0 then
			return
		end
		QuaisSession.tick(s, 0.5, rng)
	end
	error("no crate spawned")
end

-- The crate specs pin arrimeur to one jetons x1.25 line for their body only (as
-- tests/Income.spec.luau does), so they do not follow the titles' real jetons.
local function withJetonsTitle(body: () -> ())
	local entry: any = nil
	for _, title in QuaisTuning.Titres.list do
		if title.id == "arrimeur" then
			entry = title
		end
	end
	local saved = entry.lines
	entry.lines = { { key = "jetonsMult", value = 1.25 } }
	local ok, err = pcall(body)
	entry.lines = saved
	assert(ok, err)
end

local function moneyNumber(s: Session): number
	return BigNum.toNumber(s.money)
end

-- Money earned over `seconds` of ticks of `dt` in `room` (standing in the
-- strike square when `striking`), against the model.
local function measuredRate(room: any, striking: boolean?): (number, number)
	local s = QuaisSession.new()
	reach(s, TOTAL)
	s.state.registre.rendement = 6
	s.state.registre.frequence = 3
	s.state.caisses.boost = 4
	s.state.smugglersDen = fullDen()
	s.state.arbre = { depart_argent = true, plus_coffres_1 = true }
	s.ownedTitles = { "docker" }
	s.state.titres.equipped = { "docker" }
	enter(s, room)
	if striking then
		assert(QuaisSession.setStriking(s, true))
	end
	local rng = newRng(7)
	local seconds, dt = 600, 0.1
	for _ = 1, math.floor(seconds / dt + 0.5) do
		QuaisSession.tick(s, dt, rng)
	end
	local expected = BigNum.toNumber(Income.perSecond(s.state, room, striking)) * seconds
	return moneyNumber(s), expected
end

local function assertSerialisable(value: any, path: string)
	local kind = type(value)
	if kind == "number" then
		assert(value == value, path .. " is NaN")
		assert(value ~= math.huge and value ~= -math.huge, path .. " is infinite")
		return
	elseif kind == "string" or kind == "boolean" then
		return
	end
	assert(kind == "table", `{path} has type {kind}`)
	assert(getmetatable(value) == nil, path .. " has a metatable")
	local n = #value
	local count = 0
	local stringKeys, numberKeys = 0, 0
	for k, v in value do
		count += 1
		if type(k) == "string" then
			stringKeys += 1
		elseif type(k) == "number" then
			numberKeys += 1
			assert(k >= 1 and k <= n and k == math.floor(k), `{path}[{k}] is not an array index`)
		else
			error(`{path} has a {type(k)} key`)
		end
		assertSerialisable(v, `{path}.{k}`)
	end
	assert(stringKeys == 0 or numberKeys == 0, path .. " is a mixed table")
	assert(numberKeys == 0 or numberKeys == n, path .. " is a sparse array")
	assert(count == stringKeys + numberKeys)
end

-- A small scripted bot that plays a session through the public API only:
-- buys the next stair whenever it can, then goes round the rooms on a fixed
-- 120 s cycle (caisses, arbre, registre, titres, then the Smugglers' Den, where it
-- stands in the strike square), buying in
-- each room the cheapest thing it can afford that costs no more than the
-- next stair. Once every stair is bought it fights the boss, touched with
-- the simulator's chance per hit, and goes shopping again after a lost fight.
local TITLE_RANK = {
	amiral_des_marees = 6,
	maitre_de_quai = 5,
	capitaine_de_port = 4,
	arrimeur = 3,
	docker = 2,
	calfat = 1,
}

local function priceOf(entry: any): BigNum.BigNum
	return BigNum.fromParts(entry.price.m, entry.price.e)
end

local function playthrough(seed: number): (Session, number, { any })
	local s = QuaisSession.new()
	local rng = newRng(seed)
	local touchRng = newRng(seed + 99)
	local snapshots: { any } = {}
	local t = 0
	local limit = 4 * 3600
	local shopRooms = {
		registre = { "rendement", "frequence", "vitesse" },
		caisses = { "valeur", "apparition", "boost" },
		titres = { "titresChance", "titresVitesse" },
	}

	local function snap(): any
		return QuaisSession.snapshot(s)
	end

	local function unlocked(view: any, room: string): boolean
		return table.find(view.unlockedRooms, room) ~= nil
	end

	-- Every door its stairs reach comes first: the bot climbs on only once
	-- they are all open.
	local function buyStairs()
		while true do
			for _, room in ALL_ROOMS do
				QuaisSession.buyDoor(s, room)
			end
			for _, room in ALL_ROOMS do
				if s.stairs >= STEPS[room] and not s.doors[room] then
					return
				end
			end
			if not QuaisSession.buyStair(s) then
				return
			end
		end
	end

	-- Cheapest affordable button of the room that costs no more than the
	-- next stair (any price once every stair is bought).
	local function shopButtons(room: string)
		while true do
			local view = snap()
			local ceiling = if view.stairs.maxed then nil else priceOf(view.stairs)
			local best, bestPrice = nil, nil
			for _, id in shopRooms[room] do
				local b = view.buttons[id]
				local price = priceOf(b)
				local wallet = if b.currency == "jetons"
					then BigNum.fromParts(view.jetons.m, view.jetons.e)
					else BigNum.fromParts(view.money.m, view.money.e)
				local cheapEnough = b.currency == "jetons"
					or ceiling == nil
					or BigNum.gte(ceiling, price)
				if
					not b.maxed
					and cheapEnough
					and BigNum.gte(wallet, price)
					and (bestPrice == nil or BigNum.cmp(price, bestPrice) < 0)
				then
					best, bestPrice = id, price
				end
			end
			if best == nil then
				return
			end
			local ok = QuaisSession.buy(s, best, view.buttons[best].level + 1)
			assert(ok, "bot buy refused: " .. best)
			buyStairs()
		end
	end

	local function shopTree()
		local bought = true
		while bought do
			bought = false
			for _, id in snap().tree.buyable do
				if QuaisSession.buyNode(s, id) then
					bought = true
					break
				end
			end
		end
	end

	local function equipBest()
		local view = snap()
		local owned = table.clone(view.titles.owned)
		table.sort(owned, function(a, b)
			return (TITLE_RANK[a] or 0) > (TITLE_RANK[b] or 0)
		end)
		for _, id in view.titles.equipped do
			QuaisSession.unequipTitle(s, id)
		end
		for i = 1, math.min(2, #owned) do
			assert(QuaisSession.equipTitle(s, owned[i]))
		end
	end

	local function goTo(view: any, room: string?)
		if view.room ~= room then
			enter(s, room)
		end
	end

	local beaten = false
	while t < limit and not beaten do
		t += 1
		QuaisSession.tick(s, 1, rng)
		buyStairs()
		local view = snap()
		if unlocked(view, "boss") and not view.boss.active then
			goTo(view, "boss")
			assert(QuaisSession.startBoss(s))
			table.insert(snapshots, snap())
			view = snap()
		end
		if view.boss.active then
			if QuaisSession.bossHit(s) then
				local after = snap().boss
				beaten = after.defeated
				if after.active and touchRng:NextNumber() < QuaisTuning.Boss.touchChance then
					QuaisSession.bossTouched(s)
				end
			end
			continue
		end
		local phase = t % 120
		-- before the registre opens the player waits on the stairs (room nil)
		local room: string? = if unlocked(view, "den")
			then "den"
			elseif unlocked(view, "registre") then "registre"
			else nil
		if phase < 30 and unlocked(view, "caisses") then
			room = "caisses"
		elseif phase < 32 and unlocked(view, "arbre") then
			room = "arbre"
		elseif phase < 34 and unlocked(view, "registre") then
			room = "registre"
		elseif phase < 50 and unlocked(view, "titres") then
			room = "titres"
		end
		goTo(view, room)
		if room == "den" then
			-- the bot stands in the strike square (staying in it keeps the clock)
			assert(QuaisSession.setStriking(s, true))
		elseif room == "caisses" then
			for _, crate in snap().crates do
				assert(QuaisSession.collectCrate(s, crate.id))
			end
			shopButtons("caisses")
		elseif room == "arbre" then
			shopTree()
		elseif room == "registre" then
			shopButtons("registre")
		elseif room == "titres" then
			local stairPrice = if view.stairs.maxed then nil else priceOf(view.stairs)
			local rollPrice = priceOf(view.roll)
			local cheap = stairPrice == nil or BigNum.gte(stairPrice, BigNum.mulN(rollPrice, 20))
			QuaisSession.setAutoRoll(s, cheap)
			shopButtons("titres")
			equipBest()
		end
		if t % 600 == 0 then
			table.insert(snapshots, snap())
		end
	end
	return s, t, snapshots
end

local playthroughCache: any = nil
local function reference(): any
	if playthroughCache == nil then
		local s, t, snaps = playthrough(1)
		playthroughCache = { session = s, seconds = t, snapshots = snaps }
	end
	return playthroughCache
end

return {
	-- new -------------------------------------------------------------------
	["a new session starts empty, outside every room"] = function()
		local s = QuaisSession.new()
		assert(BigNum.isZero(s.money))
		assert(s.jetons == 0 and s.stairs == 0)
		assert(s.room == nil, tostring(s.room))
		assert(s.fight == nil and s.bossDefeated == false)
		assert(#s.crates == 0 and #s.ownedTitles == 0 and #s.state.titres.equipped == 0)
		for _, v in s.state.registre :: any do
			assert(v == 0)
		end
		for _, v in s.state.caisses :: any do
			assert(v == 0)
		end
		assert(next(s.state.arbre) == nil)
		assert(next(s.state.smugglersDen.counts) == nil and next(s.state.smugglersDen.shiny) == nil)
		assert(s.striking == false and s.strikes == 0 and s.strikeClock == 0 and s.lastFind == nil)
		assert(s.state.titres.chanceLevel == 0 and s.state.titres.vitesseLevel == 0)
		assert(s.autoRoll == false)
		assert(next(s.doors) == nil, "every door starts shut")
	end,

	-- tick ------------------------------------------------------------------
	["tick money matches Income.perSecond on the stairs"] = function()
		local got, expected = measuredRate(nil)
		assert(math.abs(got / expected - 1) < 0.02, `{got} vs {expected}`)
	end,

	["tick money matches Income.perSecond in the registre"] = function()
		local got, expected = measuredRate("registre")
		assert(math.abs(got / expected - 1) < 0.02, `{got} vs {expected}`)
	end,

	["tick money matches Income.perSecond in the strike square of the Smugglers' Den"] = function()
		local got, expected = measuredRate("den", true)
		assert(math.abs(got / expected - 1) < 0.02, `{got} vs {expected}`)
		local registre = measuredRate("registre")
		-- the strikes pay their fixed amount on top of the Registre (rule 83:
		-- the items found raise the Registre, not a strike)
		local s = QuaisSession.new()
		s.state.arbre = { depart_argent = true, plus_coffres_1 = true }
		local strikes = BigNum.toNumber(Income.moneyPerStrike(s.state))
			/ Income.strikeInterval(s.state)
			* 600
		assert(got > registre, "the strike pays on top of the Registre")
		assert(math.abs((got - registre) / strikes - 1) < 0.02, `{got - registre} vs {strikes}`)
	end,

	["tick money matches Income.perSecond in the Smugglers' Den out of the square"] = function()
		local got, expected = measuredRate("den", false)
		assert(math.abs(got / expected - 1) < 0.02, `{got} vs {expected}`)
		local registre = measuredRate("registre")
		assert(math.abs(got / registre - 1) < 0.02, "out of the square: the Registre only")
	end,

	["the registre income falls from the start, before the registre is open"] = function()
		local s = QuaisSession.new()
		assert(s.stairs < STEPS.registre and s.room == nil)
		for _ = 1, 10 do
			QuaisSession.tick(s, 1, newRng(1))
		end
		assert(moneyNumber(s) == 10 * QuaisTuning.Income.baseTickMoney, tostring(moneyNumber(s)))
	end,

	["the registre pays whole payouts, one per interval"] = function()
		local s = QuaisSession.new()
		QuaisSession.tick(s, 0.5, newRng(1))
		assert(BigNum.isZero(s.money), "half an interval pays nothing")
		QuaisSession.tick(s, 0.5, newRng(1))
		assert(moneyNumber(s) == QuaisTuning.Income.baseTickMoney)
	end,

	-- the strike of the Smugglers' Den (Review Focus 1 and 5) ----------------------
	["no strike out of the square, even in the Smugglers' Den; strikes only in the square"] = function()
		local s = QuaisSession.new()
		reach(s, STEPS.den)
		advance(s, 30, newRng(3))
		assert(
			s.strikes == 0 and next(s.state.smugglersDen.counts) == nil,
			"no strike on the stairs"
		)
		enter(s, "den")
		advance(s, 30, newRng(3))
		assert(
			s.strikes == 0 and next(s.state.smugglersDen.counts) == nil,
			"no strike in the Smugglers' Den out of the square"
		)
		assert(QuaisSession.setStriking(s, true))
		advance(s, 30, newRng(3))
		assert(s.strikes == 30, tostring(s.strikes))
		assert(
			(s.state.smugglersDen.counts.nail or 0) >= 15,
			tostring(s.state.smugglersDen.counts.nail)
		)
		assert(QuaisSession.setStriking(s, false))
		advance(s, 30, newRng(3))
		assert(s.strikes == 30, "the strike stops once out of the square")
	end,

	["one strike per strikeInterval, divided by the tree's strike speed"] = function()
		local s = QuaisSession.new()
		reach(s, STEPS.den)
		strike(s)
		local interval = QuaisTuning.SmugglersDen.strikeInterval
		for _ = 1, 100 do
			QuaisSession.tick(s, interval / 10, newRng(1))
		end
		assert(s.strikes == 10, tostring(s.strikes))
		s.state.arbre = { depart_argent = true, plus_coffres_1 = true }
		local before = s.strikes
		for _ = 1, 100 do
			QuaisSession.tick(s, interval / 10, newRng(1))
		end
		-- 10 intervals at speed x1.25
		assert(s.strikes - before == 12, tostring(s.strikes - before))
	end,

	["leaving the square then coming back restarts the strike clock: no free strike"] = function()
		local s = QuaisSession.new()
		reach(s, STEPS.den)
		strike(s)
		local interval = QuaisTuning.SmugglersDen.strikeInterval
		QuaisSession.tick(s, interval * 0.9, newRng(1))
		assert(s.strikes == 0)
		assert(QuaisSession.setStriking(s, false))
		assert(s.strikeClock == 0, "the clock goes back to 0 out of the square")
		QuaisSession.tick(s, interval * 0.5, newRng(1))
		assert(QuaisSession.setStriking(s, true))
		QuaisSession.tick(s, interval * 0.5, newRng(1))
		assert(s.strikes == 0, "the time spent before leaving does not count")
		QuaisSession.tick(s, interval * 0.5, newRng(1))
		assert(s.strikes == 1, tostring(s.strikes))
		-- standing still in the square keeps the clock
		QuaisSession.tick(s, interval * 0.6, newRng(1))
		assert(QuaisSession.setStriking(s, true))
		QuaisSession.tick(s, interval * 0.4, newRng(1))
		assert(s.strikes == 2, tostring(s.strikes))
	end,

	["changing room, a teleport or a death stops the strike until the square again"] = function()
		local s = QuaisSession.new()
		reach(s, TOTAL)
		-- "walking": a teleport out of the zone or a death (no room)
		for _, place in { "registre", "walking", "boss" } do
			local away = if place == "walking" then nil else place
			strike(s)
			QuaisSession.tick(s, 0.5, newRng(1))
			enter(s, away)
			assert(s.striking == false and s.strikeClock == 0, place)
			assert(QuaisSession.snapshot(s).smugglersDen.striking == false)
			local strikes = s.strikes
			advance(s, 10, newRng(1))
			assert(s.strikes == strikes, "no strike away from the Smugglers' Den")
			enter(s, "den")
			advance(s, 10, newRng(1))
			assert(
				s.strikes == strikes and s.striking == false,
				"back in the Smugglers' Den, out of the square"
			)
		end
	end,

	["setStriking is refused out of the Smugglers' Den, and for anything but a boolean"] = function()
		local s = QuaisSession.new()
		reach(s, TOTAL)
		enter(s, "registre")
		assertRefused(s, "strike from the registre", function(x)
			return QuaisSession.setStriking(x, true)
		end)
		local _, reason = QuaisSession.setStriking(s, true)
		assert(reason == "wrong_room", tostring(reason))
		assert(QuaisSession.setStriking(s, false), "stopping is always fine")
		enter(s, "den")
		for _, bad in { "yes", 1, {}, 0 / 0, nil } :: { any } do
			assertRefused(s, "setStriking " .. tostring(bad), function(x)
				return QuaisSession.setStriking(x, bad)
			end)
		end
	end,

	-- rule 34: the Registre's levels and the Caisses boost raise the Registre
	-- payout, never a strike
	["a strike pays the den's fixed moneyPerStrike, beside the Registre payout"] = function()
		local s = QuaisSession.new()
		reach(s, STEPS.den)
		s.state.registre.rendement = 3
		s.state.caisses.boost = 10
		strike(s)
		local multiplier = Income.moneyMultiplier(s.state)
		local payout = QuaisTuning.Income.baseTickMoney * QuaisTuning.Registre.rendement.growth ^ 3
		local hit = BigNum.toNumber(Income.moneyPerStrike(s.state))
		assert(hit == QuaisTuning.SmugglersDen.moneyPerStrike, tostring(hit))
		-- one second: one Registre payout and one strike (it finds the nail)
		QuaisSession.tick(s, 1, constRng(0.99))
		local expected = payout * multiplier + hit
		assert(math.abs(moneyNumber(s) / expected - 1) < 1e-9, `{moneyNumber(s)} vs {expected}`)
		assert(s.strikes == 1 and s.state.smugglersDen.counts.nail == 1)
		local snap = QuaisSession.snapshot(s)
		local perStrike = BigNum.toNumber(Income.moneyPerStrike(s.state))
		assert(
			math.abs(snap.smugglersDen.moneyPerStrike / perStrike - 1) < 1e-9,
			tostring(snap.smugglersDen.moneyPerStrike)
		)
	end,

	["an item found goes up in snap.smugglersDen.items and in lastFinds.seq"] = function()
		local s = QuaisSession.new()
		reach(s, STEPS.den)
		strike(s)
		assert(QuaisSession.snapshot(s).smugglersDen.lastFinds == nil, "nothing found yet")
		QuaisSession.tick(s, 1, constRng(0.99)) -- the nail, no shiny
		local snap = QuaisSession.snapshot(s)
		assert(snap.smugglersDen.items[1].id == "nail" and snap.smugglersDen.items[1].count == 1)
		local last = snap.smugglersDen.lastFinds
		assert(last.seq == 1 and last.id == "nail" and last.shiny == false)
		-- an rng at 0: the Midnight Pearl, then the shinies of the nail and the pearl
		QuaisSession.tick(s, 1, constRng(0))
		snap = QuaisSession.snapshot(s)
		local pearl = snap.smugglersDen.items[#snap.smugglersDen.items]
		assert(pearl.id == "pearl" and pearl.count == 1 and pearl.shiny == 1)
		assert(snap.smugglersDen.items[1].shiny == 1)
		last = snap.smugglersDen.lastFinds
		assert(last.seq == 4 and last.id == "pearl" and last.shiny == true, `{last.seq} {last.id}`)
		assert(snap.smugglersDen.strikes == 2)
	end,

	["every item at MAX: the strike pays its money, finds nothing, the shinies go on"] = function()
		local s = QuaisSession.new()
		reach(s, STEPS.den)
		for _, item in QuaisTuning.SmugglersDen.items do
			s.state.smugglersDen.counts[item.id] = item.cap
		end
		strike(s)
		local multiplier = Income.moneyMultiplier(s.state)
		-- the items at MAX leave a strike at its fixed amount (rule 83) and raise
		-- the Registre's payout instead (in `multiplier`)
		local items = Chests.multipliers(QuaisTuning.SmugglersDen, s.state.smugglersDen).money
		assert(items > 1)
		local hit = BigNum.toNumber(Income.moneyPerStrike(s.state))
		assert(math.abs(hit / QuaisTuning.SmugglersDen.moneyPerStrike - 1) < 1e-9)
		QuaisSession.tick(s, 1, constRng(0.5))
		local expected = QuaisTuning.Income.baseTickMoney * multiplier + hit
		assert(math.abs(moneyNumber(s) / expected - 1) < 1e-9, `{moneyNumber(s)} vs {expected}`)
		assert(s.lastFind == nil, "nothing found")
		QuaisSession.tick(s, 1, constRng(0))
		assert(s.strikes == 2 and s.lastFind ~= nil and s.lastFind.shiny, "a shiny is still found")
		for _, item in QuaisTuning.SmugglersDen.items do
			assert(s.state.smugglersDen.counts[item.id] == item.cap, item.id)
		end
	end,

	["strike luck comes from the tree only, not the titres chance nor the chests luck"] = function()
		-- an rng stuck between 1/oneIn and 1.5/oneIn of the salt finds the salt
		-- only with luck 1.5, else the rope (the item under it)
		local s = QuaisSession.new()
		reach(s, STEPS.den)
		s.state.titres.chanceLevel = QuaisTuning.Titres.chance.maxLevel
		s.state.smugglersDen.counts.map = 4 -- chests luck +1
		strike(s)
		local saltOneIn = 0
		for _, item in QuaisTuning.SmugglersDen.items do
			if item.id == "salt" then
				saltOneIn = item.oneIn
			end
		end
		local roll = 1.25 / saltOneIn
		QuaisSession.tick(s, 1, constRng(roll))
		assert(s.lastFind and s.lastFind.id == "rope", "only the tree feeds the strike luck")
		s.state.arbre = { depart_argent = true, plus_coffres_1 = true, chance_contrebande_1 = true }
		QuaisSession.tick(s, 1, constRng(roll))
		assert(s.lastFind and s.lastFind.id == "salt", "the tree luck finds the salt")
	end,

	["the chests luck raises the titres luck beyond the button's 4"] = function()
		-- an rng stuck at 4.5 / its odds draws the amiral only with luck > 4.5
		local amiralOdds = 0
		for _, title in QuaisTuning.Titres.list do
			if title.id == "amiral_des_marees" then
				amiralOdds = title.oneIn
			end
		end
		local stuck = 4.5 / amiralOdds
		local s = rich()
		s.state.titres.chanceLevel = QuaisTuning.Titres.chance.maxLevel
		enter(s, "titres")
		assert(QuaisSession.snapshot(s).roll.luck == 4)
		local _, _, plain = QuaisSession.rollTitle(s, constRng(stuck))
		assert(plain and plain[1] ~= "amiral_des_marees", tostring(plain and plain[1]))
		s.state.smugglersDen.counts.salt = 30 -- chests luck x1.25: 5
		-- (x the title now owned, rule 25)
		local luck = 4
			* Chests.multipliers(QuaisTuning.SmugglersDen, s.state.smugglersDen).luck
			* Titres.ownedLuck(#s.ownedTitles)
		assert(luck > 4.5 and math.abs(QuaisSession.snapshot(s).roll.luck - luck) < 1e-9)
		advance(s, 5)
		local _, _, lucky = QuaisSession.rollTitle(s, constRng(stuck))
		assert(lucky and lucky[1] == "amiral_des_marees", tostring(lucky and lucky[1]))
	end,

	["jetons from picking every crate at once match Income.jetonsPerSecond"] = function()
		local s = QuaisSession.new()
		reach(s, STEPS.caisses)
		s.state.caisses.valeur = 7
		s.state.caisses.apparition = 4
		enter(s, "caisses")
		local rng = newRng(11)
		local seconds, dt = 600, 0.1
		for _ = 1, math.floor(seconds / dt + 0.5) do
			QuaisSession.tick(s, dt, rng)
			for _, crate in table.clone(s.crates) do
				assert(QuaisSession.collectCrate(s, crate.id))
			end
		end
		local expected = BigNum.toNumber(Income.jetonsPerSecond(s.state, "caisses")) * seconds
		assert(math.abs(s.jetons / expected - 1) < 0.1, `{s.jetons} vs {expected}`)
	end,

	["crates spawn only in the caisses, up to the max alive"] = function()
		local s = QuaisSession.new()
		reach(s, STEPS.caisses)
		for _ = 1, 20 do
			QuaisSession.tick(s, 1, newRng(1))
		end
		assert(#s.crates == 0)
		enter(s, "caisses")
		local rng = newRng(1)
		for _ = 1, 60 do
			QuaisSession.tick(s, 1, rng)
		end
		assert(#s.crates == Caisses.maxAlive(0), tostring(#s.crates))
		s.state.arbre = { depart_argent = true, plus_caisses_1 = true }
		for _ = 1, 60 do
			QuaisSession.tick(s, 1, rng)
		end
		assert(#s.crates == Caisses.maxAlive(2), tostring(#s.crates))
	end,

	["crate ids are fresh increasing integers"] = function()
		local s = QuaisSession.new()
		reach(s, STEPS.caisses)
		enter(s, "caisses")
		local rng = newRng(1)
		local last = 0
		for _ = 1, 40 do
			QuaisSession.tick(s, 1, rng)
			for _, crate in table.clone(s.crates) do
				assert(crate.id > last and crate.id == math.floor(crate.id))
				last = crate.id
				QuaisSession.collectCrate(s, crate.id)
			end
		end
		assert(last > 10)
	end,

	["leaving the caisses clears the crates"] = function()
		local s = QuaisSession.new()
		reach(s, STEPS.caisses)
		enter(s, "caisses")
		for _ = 1, 5 do
			QuaisSession.tick(s, 1, newRng(1))
		end
		assert(#s.crates > 0)
		enter(s, "registre")
		assert(#s.crates == 0)
		enter(s, "caisses")
		assert(#s.crates == 0)
	end,

	["golden crates are worth the golden multiplier"] = function()
		local s = QuaisSession.new()
		reach(s, STEPS.caisses)
		s.state.arbre = { depart_argent = true, plus_caisses_1 = true, caisses_dorees_1 = true }
		enter(s, "caisses")
		waitCrate(s, constRng(0))
		local crate = s.crates[1]
		assert(crate and crate.golden, "an rng at 0 makes golden crates")
		assert(QuaisSession.collectCrate(s, crate.id))
		local expected = Caisses.jetonsPerCrate(0) * QuaisTuning.Caisses.goldenMultiplier
		assert(math.abs(s.jetons - expected) < 1e-9, tostring(s.jetons))
		assert(QuaisTuning.Caisses.goldenMultiplier == 5)
	end,

	["no golden crate without the tree node"] = function()
		local s = QuaisSession.new()
		reach(s, STEPS.caisses)
		enter(s, "caisses")
		for _ = 1, 10 do
			QuaisSession.tick(s, 1, constRng(0))
			for _, crate in table.clone(s.crates) do
				assert(not crate.golden)
				QuaisSession.collectCrate(s, crate.id)
			end
		end
	end,

	["a crate pays valeur x the titles jetons multiplier"] = function()
		withJetonsTitle(function()
			local s = QuaisSession.new()
			reach(s, STEPS.caisses)
			s.state.caisses.valeur = 10
			s.ownedTitles = { "arrimeur" }
			s.state.titres.equipped = { "arrimeur" }
			enter(s, "caisses")
			waitCrate(s, newRng(1))
			assert(QuaisSession.collectCrate(s, s.crates[1].id))
			local expected = Caisses.jetonsPerCrate(10) * 1.25
			assert(math.abs(s.jetons - expected) < 1e-9, tostring(s.jetons))
		end)
	end,

	-- collectCrate (Review Focus 2) ---------------------------------------
	["a crate claimed twice pays once"] = function()
		local s = QuaisSession.new()
		reach(s, STEPS.caisses)
		enter(s, "caisses")
		waitCrate(s, newRng(1))
		local id = s.crates[1].id
		assert(QuaisSession.collectCrate(s, id))
		local jetons = s.jetons
		assertRefused(s, "second claim", function(x)
			return QuaisSession.collectCrate(x, id)
		end)
		assert(s.jetons == jetons)
	end,

	["crates are collected only in the caisses and only when alive"] = function()
		local s = QuaisSession.new()
		reach(s, STEPS.caisses)
		enter(s, "caisses")
		waitCrate(s, newRng(1))
		assertRefused(s, "unknown id", function(x)
			return QuaisSession.collectCrate(x, 999)
		end)
		local id = s.crates[1].id
		enter(s, "registre")
		assertRefused(s, "stale id after leaving", function(x)
			return QuaisSession.collectCrate(x, id)
		end)
	end,

	-- stairs ------------------------------------------------------------------
	["a stair costs Pricing.stairCost of the next index"] = function()
		local s = QuaisSession.new()
		local Stairs = QuaisTuning.Stairs
		local price = Pricing.stairCost(1, Stairs.flights)
		-- left over: half the price of stair 2, not enough for it
		local left = BigNum.toNumber(Pricing.stairCost(2, Stairs.flights)) / 2
		s.money = BigNum.add(price, BigNum.new(left))
		assert(QuaisSession.buyStair(s))
		assert(s.stairs == 1)
		assert(math.abs(moneyNumber(s) - left) < 1e-6)
		assertRefused(s, "stair without money", QuaisSession.buyStair)
	end,

	["stairs stop at the boss's landing, the last step"] = function()
		local s = rich()
		s.stairs = 0
		for _ = 1, 400 do
			QuaisSession.buyStair(s)
		end
		assert(TOTAL == QuaisTuning.Stairs.total and QuaisSession.TOTAL_STAIRS == TOTAL)
		assert(STEPS.boss == TOTAL, "the boss door is on the last step")
		assert(s.stairs == TOTAL, tostring(s.stairs))
		assertRefused(s, "stair past the boss", QuaisSession.buyStair)
	end,

	["stair prices never decrease from one step to the next"] = function()
		local Stairs = QuaisTuning.Stairs
		local previous = Pricing.stairCost(1, Stairs.flights)
		for index = 2, TOTAL do
			local price = Pricing.stairCost(index, Stairs.flights)
			assert(BigNum.gte(price, previous), `stair {index} is cheaper than stair {index - 1}`)
			previous = price
		end
	end,

	-- rooms -------------------------------------------------------------------
	-- every 11th step is a landing (10 steps, then the landing); a door stands
	-- on the landing of its floor, which must be bought like any step
	["rooms unlock exactly at their landing, 11, 22, 44, 55, 77, 88, not one step before"] = function()
		local expected =
			{ registre = 11, den = 22, caisses = 44, arbre = 55, titres = 77, boss = 88 }
		local s = QuaisSession.new()
		s.money = BigNum.new(1e12)
		for _, room in ALL_ROOMS do
			local needed = expected[room]
			assert(QuaisSession.roomUnlockStairs(room) == needed, room)
			assert(STEPS[room] == needed, room)
			s.stairs = needed - 1
			assertRefused(s, room .. " locked", function(x)
				return QuaisSession.setRoom(x, room)
			end)
			assertRefused(s, room .. " door before its stair", function(x)
				return QuaisSession.buyDoor(x, room)
			end)
			s.stairs = needed
			assert(QuaisSession.buyDoor(s, room))
			enter(s, room)
			enter(s, nil)
		end
	end,

	-- doors -------------------------------------------------------------------
	["every door costs money, more at each floor; the registre's is the Studio's 100"] = function()
		local Doors = QuaisTuning.Doors
		assert(Doors.registre == 100, tostring(Doors.registre))
		local previous = 0
		for _, room in ALL_ROOMS do
			assert(Doors[room] > previous, room)
			previous = Doors[room]
		end
		local count = 0
		for _ in Doors do
			count += 1
		end
		assert(count == #ALL_ROOMS, "one door per room")
	end,

	["a door is refused before its room's stair, with the reason locked"] = function()
		local s = QuaisSession.new()
		s.money = BigNum.new(1e6)
		for _, room in ALL_ROOMS do
			s.stairs = STEPS[room] - 1
			local before = deepCopy(s)
			local ok, reason = QuaisSession.buyDoor(s, room)
			assert(not ok and reason == "locked", `{room}: {reason}`)
			assert(deepEqual(s, before), room .. " changed the session")
		end
	end,

	["a door is paid once: a second buy succeeds and charges nothing"] = function()
		local s = QuaisSession.new()
		s.stairs = STEPS.registre
		s.money = BigNum.new(250)
		assert(QuaisSession.buyDoor(s, "registre"))
		assert(
			math.abs(moneyNumber(s) - (250 - QuaisTuning.Doors.registre)) < 1e-6,
			tostring(moneyNumber(s))
		)
		assert(s.doors.registre == true)
		local ok, reason = QuaisSession.buyDoor(s, "registre")
		assert(ok and reason == nil, tostring(reason))
		assert(
			math.abs(moneyNumber(s) - (250 - QuaisTuning.Doors.registre)) < 1e-6,
			"the second buy paid again"
		)
		s.money = BigNum.new(0)
		assert(QuaisSession.buyDoor(s, "registre"), "an open door needs no money")
	end,

	["a door needs its price in money"] = function()
		local s = QuaisSession.new()
		s.stairs = STEPS.registre
		s.money = BigNum.new(QuaisTuning.Doors.registre - 1)
		assertRefused(s, "door short of money", function(x)
			return QuaisSession.buyDoor(x, "registre")
		end)
		local _, reason = QuaisSession.buyDoor(s, "registre")
		assert(reason == "not_enough_money", tostring(reason))
		s.money = BigNum.new(QuaisTuning.Doors.registre)
		assert(QuaisSession.buyDoor(s, "registre"))
		assert(BigNum.isZero(s.money))
	end,

	["an unknown door is refused"] = function()
		local s = rich()
		for _, room in { "grenier", 3, {}, 0 / 0, true, string.rep("x", 10000) } :: { any } do
			assertRefused(s, "door " .. tostring(room), function(x)
				return QuaisSession.buyDoor(x, room)
			end)
		end
		assertRefused(s, "door nil", function(x)
			return QuaisSession.buyDoor(x, nil :: any)
		end)
	end,

	["a room is not enterable with its stairs but no door"] = function()
		local s = QuaisSession.new()
		s.stairs = TOTAL
		s.money = BigNum.new(1e6)
		for _, room in ALL_ROOMS do
			assertRefused(s, room .. " without its door", function(x)
				return QuaisSession.setRoom(x, room)
			end)
		end
		local snap = QuaisSession.snapshot(s)
		assert(#snap.unlockedRooms == 0, "no room is open without its door")
		assert(snap.nextRoom == "registre" and snap.stairsToNextRoom == 0)
	end,

	["owning the landing is not enough: the door must be bought"] = function()
		local s = QuaisSession.new()
		s.stairs = STEPS.den
		s.money = BigNum.new(QuaisTuning.Doors.den)
		assertRefused(s, "the Smugglers' Den before its door", function(x)
			return QuaisSession.setRoom(x, "den")
		end)
		assert(QuaisSession.buyDoor(s, "den"))
		assert(BigNum.isZero(s.money), "the door costs its price")
		enter(s, "den")
		-- the registre door is not implied by the Smugglers' Den's
		assertRefused(s, "registre without its door", function(x)
			return QuaisSession.setRoom(x, "registre")
		end)
	end,

	["room actions follow the doors: no door, no room, no room action"] = function()
		local s = QuaisSession.new()
		s.stairs = TOTAL
		s.money = BigNum.new(1e12)
		s.jetons = 1e12
		-- the character stands in the titres: without the door it stays walking
		QuaisSession.setRoom(s, "titres")
		assert(s.room == nil)
		assertRefused(s, "roll without the titres door", function(x)
			return QuaisSession.rollTitle(x, newRng(1))
		end)
		assertRefused(s, "buy without the registre door", function(x)
			return QuaisSession.buy(x, "rendement", 1)
		end)
		assertRefused(s, "boss without its door", QuaisSession.startBoss)
		assert(QuaisSession.buyDoor(s, "titres"))
		enter(s, "titres")
		assert(QuaisSession.rollTitle(s, newRng(1)))
	end,

	["the snapshot shows the doors and the rooms one can teleport to"] = function()
		local s = QuaisSession.new()
		local snap = QuaisSession.snapshot(s)
		for _, room in ALL_ROOMS do
			assert(snap.doors[room] == false, room)
			assert(snap.teleport[room] == false, room)
			local price = snap.doorPrices[room]
			assert(price.text == BigNum.format(BigNum.new(QuaisTuning.Doors[room])), room)
		end
		s.stairs = STEPS.caisses
		s.money = BigNum.new(QuaisTuning.Doors.registre + QuaisTuning.Doors.caisses)
		assert(QuaisSession.buyDoor(s, "registre"))
		assert(QuaisSession.buyDoor(s, "caisses"))
		snap = QuaisSession.snapshot(s)
		assert(snap.doors.registre and snap.doors.caisses and not snap.doors.den)
		assert(snap.teleport.registre and snap.teleport.caisses and not snap.teleport.den)
		assert(snap.teleport.boss == false)
		assertSerialisable(snap, "doors snapshot")
	end,

	["canUpgrade: false with no money, true once one purchase of that room is affordable"] = function()
		local s = QuaisSession.new()
		s.stairs = TOTAL
		for _, room in ALL_ROOMS do
			s.doors[room] = true
		end
		for _, room in ALL_ROOMS do
			assert(QuaisSession.canUpgrade(s, room) == false, `{room} with no money`)
			assert(QuaisSession.snapshot(s).canUpgrade[room] == false, room)
		end
		-- exactly the first rendement level: the registre, and only it (in money)
		s.money = Pricing.upgradeCost(
			QuaisTuning.Registre.rendement.baseCost,
			QuaisTuning.Registre.rendement.costGrowth,
			0
		)
		assert(QuaisSession.canUpgrade(s, "registre"))
		local snap = QuaisSession.snapshot(s)
		assert(snap.canUpgrade.registre == true)
		assert(snap.canUpgrade.den == false and snap.canUpgrade.boss == false)
		-- a hair below the price is not enough
		s.money = BigNum.sub(s.money, BigNum.new(1e-3))
		assert(not QuaisSession.canUpgrade(s, "registre"))
		-- jetons buy the caisses buttons
		s.money = BigNum.new(0)
		s.jetons = Pricing.jetonsCost(
			QuaisTuning.Caisses.valeur.baseCost,
			QuaisTuning.Caisses.valeur.costGrowth,
			0
		)
		assert(QuaisSession.canUpgrade(s, "caisses"))
		assert(not QuaisSession.canUpgrade(s, "registre"))
		-- the tree: a buyable node in its currency
		s.jetons = 0
		s.money = BigNum.new(1e12)
		assert(QuaisSession.canUpgrade(s, "arbre"))
		assert(QuaisSession.canUpgrade(s, "titres"))
		-- a maxed button is no purchase
		s.state.registre.rendement = QuaisTuning.Registre.rendement.maxLevel
		s.state.registre.frequence = QuaisTuning.Registre.frequence.maxLevel
		s.state.registre.vitesse = QuaisTuning.Registre.vitesse.maxLevel
		assert(not QuaisSession.canUpgrade(s, "registre"), "every registre button maxed")
		-- a room behind a shut door shows nothing to buy there
		s.state.registre.rendement = 0
		s.doors.registre = false
		assert(not QuaisSession.canUpgrade(s, "registre"), "door shut")
		for _, bad in { "grenier", 1, {}, nil } :: { any } do
			assert(QuaisSession.canUpgrade(s, bad) == false)
		end
		assertSerialisable(QuaisSession.snapshot(s), "canUpgrade snapshot")
	end,

	["an unknown room is refused, nil means walking"] = function()
		local s = QuaisSession.new()
		for _, room in { "grenier", 3, {}, 0 / 0, true } do
			assertRefused(s, "room " .. tostring(room), function(x)
				return QuaisSession.setRoom(x, room :: any)
			end)
		end
		enter(s, nil)
		assert(s.room == nil)
	end,

	["the registre pays while walking"] = function()
		local s = QuaisSession.new()
		enter(s, nil)
		QuaisSession.tick(s, 1, newRng(1))
		assert(moneyNumber(s) > 0)
	end,

	-- buy (Review Focus 1) ----------------------------------------------------
	["two identical buy requests pay once"] = function()
		local s = QuaisSession.new()
		reach(s, STEPS.registre)
		enter(s, "registre")
		s.money = BigNum.new(1000)
		assert(QuaisSession.buy(s, "rendement", 1))
		local after = moneyNumber(s)
		local first = QuaisTuning.Registre.rendement.baseCost
		assert(math.abs(after - (1000 - first)) < 1e-6, tostring(after))
		assertRefused(s, "same request again", function(x)
			return QuaisSession.buy(x, "rendement", 1)
		end)
		assert(s.state.registre.rendement == 1)
		assert(QuaisSession.buy(s, "rendement", 2))
		assert(s.state.registre.rendement == 2)
	end,

	["buyMax buys every level the money pays for, each at its own price"] = function()
		local s = QuaisSession.new()
		reach(s, STEPS.registre)
		enter(s, "registre")
		local tune = QuaisTuning.Registre.rendement
		s.money = BigNum.new(1000)
		assert(QuaisSession.buyMax(s, "rendement"))
		local level = s.state.registre.rendement
		assert(level >= 1, "at least one level")
		local spent = 0
		for l = 0, level - 1 do
			spent += BigNum.toNumber(Pricing.upgradeCost(tune.baseCost, tune.costGrowth, l))
		end
		local left = moneyNumber(s)
		assert(math.abs(left - (1000 - spent)) < 1e-6, `spent {spent}, left {left}`)
		local nextCost = BigNum.toNumber(Pricing.upgradeCost(tune.baseCost, tune.costGrowth, level))
		assert(left < nextCost, "the next level is not affordable")
		assertRefused(s, "buyMax once broke", function(x)
			return QuaisSession.buyMax(x, "rendement")
		end)
	end,

	["buyMax refusals: unknown button, wrong room, not enough money"] = function()
		local s = QuaisSession.new()
		reach(s, STEPS.registre)
		s.money = BigNum.new(1000)
		assertRefused(s, "unknown button", function(x)
			return QuaisSession.buyMax(x, "pas-un-bouton")
		end)
		assertRefused(s, "outside the room", function(x)
			return QuaisSession.buyMax(x, "rendement")
		end)
		enter(s, "registre")
		s.money = BigNum.new(0)
		local ok, reason = QuaisSession.buyMax(s, "rendement")
		assert(ok == false and reason == "not_enough_money", tostring(reason))
	end,

	["a buy charges Pricing.upgradeCost of the current level"] = function()
		local s = rich()
		-- a wallet close to the prices keeps the subtraction exact enough
		s.money = BigNum.new(1e6)
		for _, case in
			{
				{ "registre", "frequence", QuaisTuning.Registre.frequence },
				{ "titres", "titresChance", QuaisTuning.Titres.chance },
			}
		do
			enter(s, case[1])
			for level = 0, 3 do
				local before = s.money
				assert(QuaisSession.buy(s, case[2], level + 1))
				local cost = Pricing.upgradeCost(case[3].baseCost, case[3].costGrowth, level)
				local paid = BigNum.sub(before, s.money)
				assert(math.abs(BigNum.ratio(paid, cost) - 1) < 1e-6, case[2])
			end
		end
	end,

	["caisses buttons are paid in jetons"] = function()
		local s = QuaisSession.new()
		reach(s, STEPS.caisses)
		s.money = BigNum.fromParts(1, 50)
		enter(s, "caisses")
		assertRefused(s, "boost without jetons", function(x)
			return QuaisSession.buy(x, "boost", 1)
		end)
		s.jetons = 100
		assert(QuaisSession.buy(s, "boost", 1))
		assert(math.abs(s.jetons - (100 - QuaisTuning.Caisses.boost.baseCost)) < 1e-9)
		assert(BigNum.cmp(s.money, BigNum.fromParts(1, 50)) == 0, "money untouched")
	end,

	["a button is bought only in its room"] = function()
		local s = rich()
		enter(s, "den")
		for _, button in
			{
				"rendement",
				"frequence",
				"vitesse",
				"valeur",
				"apparition",
				"boost",
				"titresChance",
				"titresVitesse",
			}
		do
			assertRefused(s, button .. " from the Smugglers' Den", function(x)
				return QuaisSession.buy(x, button, 1)
			end)
		end
		enter(s, "registre")
		assertRefused(s, "boost from the registre", function(x)
			return QuaisSession.buy(x, "boost", 1)
		end)
		enter(s, "caisses")
		assert(QuaisSession.buy(s, "boost", 1))
		enter(s, "titres")
		assert(QuaisSession.buy(s, "titresVitesse", 1))
	end,

	["a button stops at its max level"] = function()
		local s = rich()
		enter(s, "registre")
		local maxLevel = QuaisTuning.Registre.frequence.maxLevel
		for level = 1, maxLevel do
			assert(QuaisSession.buy(s, "frequence", level))
		end
		assertRefused(s, "past the max", function(x)
			return QuaisSession.buy(x, "frequence", maxLevel + 1)
		end)
	end,

	-- arbre -------------------------------------------------------------------
	["tree nodes are bought in the arbre, linked, in their currency"] = function()
		local s = QuaisSession.new()
		reach(s, STEPS.arbre)
		s.money = BigNum.new(1e6)
		s.jetons = 100000
		assertRefused(s, "node outside the arbre", function(x)
			return QuaisSession.buyNode(x, "depart_argent")
		end)
		enter(s, "arbre")
		assertRefused(s, "unlinked node", function(x)
			return QuaisSession.buyNode(x, "plus_coffres_1")
		end)
		assert(QuaisSession.buyNode(s, "depart_argent"))
		local first = (Arbre.cost("depart_argent")) :: number
		assert(math.abs(moneyNumber(s) - (1e6 - first)) < 1e-3)
		assertRefused(s, "node twice", function(x)
			return QuaisSession.buyNode(x, "depart_argent")
		end)
		assert(QuaisSession.buyNode(s, "chance_contrebande_1"))
		assert(s.jetons == 100000 - (Arbre.cost("chance_contrebande_1") :: number))
		s.jetons = 10
		assertRefused(s, "node without jetons", function(x)
			return QuaisSession.buyNode(x, "argent_jetons_1")
		end)
		assertRefused(s, "unknown node", function(x)
			return QuaisSession.buyNode(x, "inconnu")
		end)
	end,

	-- titres ------------------------------------------------------------------
	["a roll costs rollCost, only in the titres, once per interval"] = function()
		local s = rich()
		-- a wallet close to the price keeps the subtraction exact enough
		s.money = BigNum.new(QuaisTuning.Titres.rollCost * 3)
		assertRefused(s, "roll outside the titres", function(x)
			return QuaisSession.rollTitle(x, newRng(1))
		end)
		enter(s, "titres")
		local before = s.money
		local ok, reason, ids = QuaisSession.rollTitle(s, newRng(1))
		assert(ok, reason)
		-- one title a roll by default (rule 32)
		assert(type(ids) == "table" and #ids == 1 and type(ids[1]) == "string")
		local paid = BigNum.sub(before, s.money)
		assert(math.abs(BigNum.toNumber(paid) / QuaisTuning.Titres.rollCost - 1) < 1e-6)
		assertRefused(s, "roll in cooldown", function(x)
			return QuaisSession.rollTitle(x, newRng(2))
		end)
		local interval = Titres.rollInterval(0)
		advance(s, interval - 0.05)
		assertRefused(s, "roll just before the interval", function(x)
			return QuaisSession.rollTitle(x, newRng(2))
		end)
		QuaisSession.tick(s, 0.05, newRng(1))
		assert(QuaisSession.rollTitle(s, newRng(2)))
	end,

	["a roll is paid exactly rollCost"] = function()
		local s = QuaisSession.new()
		reach(s, STEPS.titres)
		s.money = BigNum.new(QuaisTuning.Titres.rollCost + 3)
		enter(s, "titres")
		assert(QuaisSession.rollTitle(s, newRng(1)))
		assert(math.abs(moneyNumber(s) - 3) < 1e-6, tostring(moneyNumber(s)))
		advance(s, 5)
		assertRefused(s, "roll without money", function(x)
			return QuaisSession.rollTitle(x, newRng(1))
		end)
	end,

	["the roll interval follows the vitesse level"] = function()
		local s = rich()
		enter(s, "titres")
		s.state.titres.vitesseLevel = QuaisTuning.Titres.vitesse.maxLevel
		assert(QuaisSession.rollTitle(s, newRng(1)))
		advance(s, Titres.rollInterval(s.state.titres.vitesseLevel))
		assert(QuaisSession.rollTitle(s, newRng(1)))
	end,

	["the roll uses the titres chance as luck"] = function()
		-- an rng stuck at 0.006 hits maitre_de_quai (1 in 600) only with luck > 3.6
		local s = rich()
		enter(s, "titres")
		local _, _, plain = QuaisSession.rollTitle(s, constRng(0.006))
		assert(plain and plain[1] ~= "maitre_de_quai", tostring(plain and plain[1]))
		s.state.titres.chanceLevel = QuaisTuning.Titres.chance.maxLevel
		advance(s, 5)
		local _, _, lucky = QuaisSession.rollTitle(s, constRng(0.006))
		assert(lucky and lucky[1] == "maitre_de_quai", tostring(lucky and lucky[1]))
	end,

	["a title rolled twice is kept once"] = function()
		local s = rich()
		enter(s, "titres")
		for _ = 1, 5 do
			assert(QuaisSession.rollTitle(s, constRng(0.99)))
			advance(s, 5)
		end
		assert(#s.ownedTitles == 1 and s.ownedTitles[1] == "docker")
	end,

	["a new title is worn when none is, never over the worn one (rule 84)"] = function()
		local s = rich()
		enter(s, "titres")
		assert(QuaisSession.rollTitle(s, constRng(0.99))) -- docker
		assert(#s.state.titres.equipped == 1 and s.state.titres.equipped[1] == "docker")
		advance(s, 5)
		assert(QuaisSession.rollTitle(s, constRng(0.015))) -- arrimeur (1 in 50)
		assert(table.find(s.ownedTitles, "arrimeur"))
		assert(
			#s.state.titres.equipped == 1 and s.state.titres.equipped[1] == "docker",
			"the worn title must not be replaced by a roll"
		)
		-- nothing worn: the next new title is worn
		assert(QuaisSession.unequipTitle(s, "docker"))
		advance(s, 5)
		-- calfat (1 in 400): at the luck of two titles owned, x1.2, 0.0024 < 0.003
		local _, _, ids = QuaisSession.rollTitle(s, constRng(0.0024))
		assert(ids and ids[1] == "calfat", tostring(ids and ids[1]))
		assert(#s.state.titres.equipped == 1 and s.state.titres.equipped[1] == "calfat")
	end,

	-- Review Focus 5, rule 84: one title worn, equipping another replaces it
	["equipping another title replaces the worn one"] = function()
		local s = rich()
		s.ownedTitles = { "docker", "arrimeur", "calfat" }
		s.state.titres.equipped = { "docker" }
		assert(QuaisSession.equipTitle(s, "arrimeur"))
		assert(#s.state.titres.equipped == 1 and s.state.titres.equipped[1] == "arrimeur")
		assert(QuaisSession.equipTitle(s, "calfat"))
		assert(#s.state.titres.equipped == 1 and s.state.titres.equipped[1] == "calfat")
		assertRefused(s, "title not owned", function(x)
			return QuaisSession.equipTitle(x, "amiral_des_marees")
		end)
		assertRefused(s, "title already equipped", function(x)
			return QuaisSession.equipTitle(x, "calfat")
		end)
		assertRefused(s, "unknown title", function(x)
			return QuaisSession.equipTitle(x, "roi")
		end)
		-- unequip still works: nothing worn after it
		assert(QuaisSession.unequipTitle(s, "calfat"))
		assert(#s.state.titres.equipped == 0)
		assertRefused(s, "unequip a title not equipped", function(x)
			return QuaisSession.unequipTitle(x, "calfat")
		end)
		assert(QuaisSession.equipTitle(s, "docker"))
		assert(#s.state.titres.equipped == 1 and s.state.titres.equipped[1] == "docker")
	end,

	["an older list of two titles keeps only the first (rule 84)"] = function()
		local s = rich()
		s.ownedTitles = { "docker", "arrimeur", "calfat" }
		s.state.titres.equipped = { "docker", "arrimeur" }
		-- only the first counts and shows
		assert(deepEqual(QuaisSession.snapshot(s).titles.equipped, { "docker" }))
		local one = QuaisSession.new()
		one.state.titres.equipped = { "docker" }
		assert(
			BigNum.toNumber(Income.perSecond(s.state, nil))
				== BigNum.toNumber(Income.perSecond(one.state, nil)),
			"the second of an old pair adds nothing"
		)
		-- the second is not worn: removing it is refused, equipping it replaces
		assertRefused(s, "unequip the second of an old pair", function(x)
			return QuaisSession.unequipTitle(x, "arrimeur")
		end)
		assert(QuaisSession.equipTitle(s, "arrimeur"))
		assert(deepEqual(s.state.titres.equipped, { "arrimeur" }))
		-- a rebirth carries the first only
		s.state.titres.equipped = { "calfat", "docker" }
		s.bossDefeated = true
		s.money = BigNum.mul(QuaisSession.rebirthPrice(0), BigNum.new(2))
		assert(QuaisSession.rebirth(s))
		assert(deepEqual(s.state.titres.equipped, { "calfat" }))
	end,

	["auto roll rolls in the titres while money covers the cost"] = function()
		local s = QuaisSession.new()
		reach(s, STEPS.titres)
		s.money = BigNum.new(QuaisTuning.Titres.rollCost * 3)
		QuaisSession.setAutoRoll(s, true)
		QuaisSession.tick(s, 1, newRng(1))
		assert(#s.ownedTitles == 0, "no roll outside the titres")
		enter(s, "titres")
		local rng = newRng(1)
		for _ = 1, 30 do
			QuaisSession.tick(s, 1, rng)
		end
		assert(#s.ownedTitles >= 1)
		-- the three rolls the money covered were paid, nothing more
		assert(moneyNumber(s) < QuaisTuning.Titres.rollCost, tostring(moneyNumber(s)))
		-- (what is left is under a few seconds of income, not another roll; the
		-- worn title multiplies that income)
		local worn = Titres.effectsOf(s.state.titres.equipped).moneyMult
		assert(
			moneyNumber(s) < QuaisTuning.Income.baseTickMoney * 50 * worn,
			tostring(moneyNumber(s))
		)
	end,

	-- rule 74: the snapshot counts the automatic rolls and names the titles of
	-- the last one, so the client shows every one of them (duplicates too)
	["each automatic roll is counted in the snapshot with its titles"] = function()
		local s = rich()
		enter(s, "titres")
		s.money = BigNum.new(QuaisTuning.Titres.rollCost * 100)
		local rng = constRng(0.99) -- always the docker: duplicates after the first
		QuaisSession.tick(s, 1, rng)
		assert(
			QuaisSession.snapshot(s).titles.autoRolls == 0,
			"no automatic roll while auto is off"
		)
		QuaisSession.setAutoRoll(s, true)
		local interval = Titres.rollInterval(0)
		local seen = 0
		for _ = 1, 3 do
			for _ = 1, math.ceil(interval * 10) do
				QuaisSession.tick(s, 0.1, rng)
			end
			local titles = QuaisSession.snapshot(s).titles
			assert(titles.autoRolls > seen, `{titles.autoRolls} automatic rolls after {seen}`)
			assert(#titles.lastAuto == 1 and titles.lastAuto[1] == titles.last)
			seen = titles.autoRolls
		end
		assert(#s.ownedTitles == 1, "the same title each time: duplicates count as rolls")
		-- a manual roll is not an automatic one
		QuaisSession.setAutoRoll(s, false)
		for _ = 1, math.ceil(interval * 10) do
			QuaisSession.tick(s, 0.1, rng)
		end
		assert(QuaisSession.rollTitle(s, rng))
		assert(QuaisSession.snapshot(s).titles.autoRolls == seen)
	end,

	["auto roll keeps one roll per interval"] = function()
		local s = rich()
		enter(s, "titres")
		QuaisSession.setAutoRoll(s, true)
		s.money = BigNum.new(QuaisTuning.Titres.rollCost * 100)
		local before = s.money
		-- always the docker: its money multiplier is on after the first roll
		local rng = constRng(0.99)
		local seconds = 120
		for _ = 1, seconds * 10 do
			QuaisSession.tick(s, 0.1, rng)
		end
		-- money spent on rolls = what left the wallet + the registre income meanwhile
		local income = BigNum.mulN(Income.perSecond(s.state, "titres"), seconds)
		local spent = BigNum.sub(BigNum.add(before, income), s.money)
		local rolls = BigNum.ratio(spent, BigNum.new(QuaisTuning.Titres.rollCost))
		local expected = seconds / Titres.rollInterval(0)
		assert(math.abs(rolls - expected) <= 2, `{rolls} rolls vs {expected}`)
		QuaisSession.setAutoRoll(s, false)
		local stopped = s.money
		for _ = 1, 50 do
			QuaisSession.tick(s, 0.1, rng)
		end
		-- only the registre income comes in: no roll is paid any more
		assert(BigNum.gte(s.money, stopped), "no roll once auto roll is off")
	end,

	-- boss (Review Focus 3) ---------------------------------------------------
	["a new session never has a fight"] = function()
		local s = QuaisSession.new()
		assert(s.fight == nil)
		local snap = QuaisSession.snapshot(s)
		assert(snap.boss.active == false)
		assert(snap.boss.lives == QuaisTuning.Boss.lives)
	end,

	["the boss max hp is the simulator's reference"] = function()
		local hp = QuaisSession.bossMaxHp()
		assert(hp.m >= 1 and hp.e > 0)
		local again = QuaisSession.bossMaxHp()
		assert(hp.m == again.m and hp.e == again.e)
		hp.m = 0 -- a caller mutating the result must not change the next one
		assert(QuaisSession.bossMaxHp().m == again.m)
	end,

	["a fight starts only in the boss room, once"] = function()
		local s = rich()
		assertRefused(s, "fight from the registre", QuaisSession.startBoss)
		enter(s, "boss")
		assert(QuaisSession.startBoss(s))
		assert(s.fight ~= nil and s.fight.lives == QuaisTuning.Boss.lives)
		assertRefused(s, "second start", QuaisSession.startBoss)
	end,

	["hits are limited to one per hitInterval and deal BossFight.damage"] = function()
		local s = rich()
		s.state.registre.rendement = 20
		enter(s, "boss")
		assert(QuaisSession.startBoss(s))
		local maxHp = QuaisSession.bossMaxHp()
		-- exactly the money per second in the boss room (rule 76)
		local dmg = BossFight.damage(Income.perSecond(s.state, "boss"))
		assert(BigNum.ratio(dmg, Income.perSecond(s.state, "boss")) == 1)
		assert(QuaisSession.bossHit(s))
		local fight = s.fight :: any
		local expectedHp = BigNum.sub(maxHp, dmg)
		assert(math.abs(BigNum.ratio(fight.hp, expectedHp) - 1) < 1e-9)
		assertRefused(s, "hit in cooldown", QuaisSession.bossHit)
		advance(s, QuaisTuning.Boss.hitInterval - 0.5)
		assertRefused(s, "hit just before the interval", QuaisSession.bossHit)
		QuaisSession.tick(s, 0.5, newRng(1))
		assert(QuaisSession.bossHit(s))
	end,

	["three touches lose the fight, a new one can start at once"] = function()
		local s = rich()
		enter(s, "boss")
		assert(QuaisSession.startBoss(s))
		assert(QuaisSession.bossHit(s))
		for _ = 1, QuaisTuning.Boss.lives do
			assert(QuaisSession.bossTouched(s))
		end
		assert(s.fight == nil, "the lost fight is gone")
		assert(not s.bossDefeated)
		assertRefused(s, "touched without a fight", QuaisSession.bossTouched)
		assertRefused(s, "hit without a fight", QuaisSession.bossHit)
		-- no countdown (rule 76): the Fight button works again at once
		assert(QuaisSession.startBoss(s))
		local fight = s.fight :: any
		assert(fight.lives == QuaisTuning.Boss.lives)
		assert(BigNum.cmp(fight.hp, QuaisSession.bossMaxHp()) == 0, "a new fight has full hp")
	end,

	["beating the boss marks it defeated for good"] = function()
		local s = rich()
		-- the zone's reference player: the boss's hp is incomeSeconds of his
		-- money per second, so one hit a second wins in incomeSeconds hits
		s.state = BossReference.state()
		enter(s, "boss")
		assert(QuaisSession.startBoss(s))
		local hits = 0
		local most = QuaisTuning.Boss.incomeSeconds
		while s.fight and hits < 2 * most do
			if QuaisSession.bossHit(s) then
				hits += 1
			end
			QuaisSession.tick(s, 1, newRng(1))
		end
		assert(s.bossDefeated and s.fight == nil, "hits: " .. hits)
		assert(hits <= most + 1, "hits: " .. hits)
		assertRefused(s, "fight after the win", QuaisSession.startBoss)
	end,

	-- rule 76, no floor: a player at a tenth of the reference income needs ten
	-- times the hits
	["a player far under the reference income needs many more hits"] = function()
		local s = rich()
		s.state = BossReference.state()
		enter(s, "boss")
		assert(QuaisSession.startBoss(s))
		local full = BigNum.ratio(QuaisSession.bossMaxHp(), Income.perSecond(s.state, "boss"))
		s.state.registre.rendement = 0
		s.state.registre.frequence = 0
		local weak = BigNum.ratio(QuaisSession.bossMaxHp(), Income.perSecond(s.state, "boss"))
		assert(full <= QuaisTuning.Boss.incomeSeconds + 1e-6, tostring(full))
		assert(weak > 10 * full, `{weak} hits against {full}`)
		local _, _, dmg = QuaisSession.bossHit(s)
		assert(dmg and BigNum.ratio(dmg, Income.perSecond(s.state, "boss")) == 1)
	end,

	["leaving the boss room mid-fight loses it, a new fight can start on return"] = function()
		local s = rich()
		enter(s, "boss")
		assert(QuaisSession.startBoss(s))
		assert(QuaisSession.bossHit(s))
		assert(QuaisSession.bossTouched(s))
		enter(s, nil)
		assert(s.fight == nil and not s.bossDefeated)
		assertRefused(s, "a fight from the stairs", QuaisSession.startBoss)
		enter(s, "boss")
		assert(QuaisSession.startBoss(s))
		local fight = s.fight :: any
		assert(fight.lives == QuaisTuning.Boss.lives)
		assert(BigNum.cmp(fight.hp, QuaisSession.bossMaxHp()) == 0)
	end,

	["leaving the boss room without a fight changes nothing of the boss"] = function()
		local s = rich()
		enter(s, "boss")
		enter(s, "registre")
		assert(s.fight == nil and not s.bossDefeated)
		enter(s, "boss")
		assert(QuaisSession.startBoss(s))
	end,

	-- prices shown == prices charged ---------------------------------------
	["five three-jeton crates buy the first valeur level (rule 89)"] = function()
		local s = QuaisSession.new()
		reach(s, STEPS.caisses)
		enter(s, "caisses")
		local rng = newRng(1)
		local picked = 0
		while picked < 5 do
			QuaisSession.tick(s, 0.5, rng)
			for _, crate in table.clone(s.crates) do
				if picked < 5 then
					assert(QuaisSession.collectCrate(s, crate.id))
					picked += 1
				end
			end
		end
		local snap = QuaisSession.snapshot(s)
		assert(snap.jetons.text == "15", snap.jetons.text)
		assert(snap.buttons.valeur.price.text == "15", snap.buttons.valeur.price.text)
		local ok, reason = QuaisSession.buy(s, "valeur", 1)
		assert(ok, reason)
		assert(s.jetons == 0, tostring(s.jetons))
	end,

	["every jetons button level is bought with exactly its shown price"] = function()
		local s = QuaisSession.new()
		reach(s, STEPS.caisses)
		enter(s, "caisses")
		for _, button in { "valeur", "apparition", "boost" } do
			local maxLevel = QuaisTuning.Caisses[button].maxLevel
			for level = 0, maxLevel - 1 do
				local price = QuaisSession.snapshot(s).buttons[button].price
				s.jetons = price.amount
				assert(s.jetons == math.floor(s.jetons), `{button} {level}: {s.jetons}`)
				assert(price.text == BigNum.format(BigNum.new(price.amount)))
				local ok, reason = QuaisSession.buy(s, button, level + 1)
				assert(ok, `{button} {level}: {reason}`)
				assert(s.jetons == 0, `{button} {level}: {s.jetons} left`)
			end
		end
	end,

	["every money button level is bought with exactly its shown price"] = function()
		local s = rich()
		for _, case in
			{
				{ "registre", "rendement" },
				{ "registre", "frequence" },
				{ "registre", "vitesse" },
				{ "titres", "titresChance" },
				{ "titres", "titresVitesse" },
			}
		do
			enter(s, case[1])
			local button = case[2]
			local maxLevel = QuaisSession.snapshot(s).buttons[button].maxLevel
			for level = 0, maxLevel - 1 do
				local price = QuaisSession.snapshot(s).buttons[button].price
				s.money = BigNum.fromParts(price.m, price.e)
				local ok, reason = QuaisSession.buy(s, button, level + 1)
				assert(ok, `{button} {level}: {reason}`)
				assert(BigNum.isZero(s.money), `{button} {level}: {BigNum.format(s.money)} left`)
			end
		end
	end,

	["every stair is bought with exactly its shown price"] = function()
		local s = QuaisSession.new()
		for index = 1, QuaisSession.TOTAL_STAIRS do
			local price = QuaisSession.snapshot(s).stairs.price
			s.money = BigNum.fromParts(price.m, price.e)
			local ok, reason = QuaisSession.buyStair(s)
			assert(ok, `stair {index}: {reason}`)
			assert(BigNum.isZero(s.money), `stair {index}: {BigNum.format(s.money)} left`)
		end
	end,

	["every tree node is bought with exactly its shown price"] = function()
		local s = QuaisSession.new()
		reach(s, STEPS.arbre)
		enter(s, "arbre")
		while true do
			local snap = QuaisSession.snapshot(s)
			local id = snap.tree.buyable[1]
			if id == nil then
				break
			end
			local price = snap.tree.prices[id]
			if price.currency == "jetons" then
				s.jetons = price.amount
			else
				s.money = BigNum.fromParts(price.m, price.e)
			end
			local ok, reason = QuaisSession.buyNode(s, id)
			assert(ok, `{id}: {reason}`)
			assert(s.jetons == 0 and BigNum.isZero(s.money), id .. " left a balance")
		end
		assert(#QuaisSession.snapshot(s).tree.owned == #ArbreLayout)
	end,

	["the snapshot shows the next room and the hit cooldown"] = function()
		local s = QuaisSession.new()
		local snap = QuaisSession.snapshot(s)
		assert(snap.nextRoom == "registre" and snap.stairsToNextRoom == STEPS.registre)
		s.stairs = STEPS.registre
		snap = QuaisSession.snapshot(s)
		assert(snap.nextRoom == "registre" and snap.stairsToNextRoom == 0, "its door is shut")
		reach(s, STEPS.registre)
		snap = QuaisSession.snapshot(s)
		assert(snap.nextRoom == "den" and snap.stairsToNextRoom == STEPS.den - STEPS.registre)
		reach(s, STEPS.den + 5)
		snap = QuaisSession.snapshot(s)
		assert(
			snap.nextRoom == "caisses" and snap.stairsToNextRoom == STEPS.caisses - STEPS.den - 5
		)
		reach(s, TOTAL)
		snap = QuaisSession.snapshot(s)
		assert(snap.nextRoom == nil and snap.stairsToNextRoom == 0)
		assert(snap.boss.hitCooldown == 0)
		enter(s, "boss")
		assert(QuaisSession.startBoss(s))
		assert(QuaisSession.snapshot(s).boss.hitCooldown == 0, "ready at the start")
		assert(QuaisSession.bossHit(s))
		snap = QuaisSession.snapshot(s)
		assert(snap.boss.hitCooldown == QuaisTuning.Boss.hitInterval)
		QuaisSession.tick(s, 1, newRng(1))
		snap = QuaisSession.snapshot(s)
		assert(snap.boss.hitCooldown == QuaisTuning.Boss.hitInterval - 1)
		assertSerialisable(snap, "boss snapshot")
	end,

	["nothing of a fight lives outside the fight table"] = function()
		local s = rich()
		enter(s, "boss")
		local before = deepCopy(s)
		assert(QuaisSession.startBoss(s))
		assert(QuaisSession.bossHit(s))
		assert(QuaisSession.bossTouched(s))
		s.fight = nil
		local same, where = deepEqual(s, before)
		assert(same, "fight state leaked into " .. tostring(where))
	end,

	-- hostile input ---------------------------------------------------------
	["hostile tick durations never error nor break the session"] = function()
		local s = QuaisSession.new()
		reach(s, STEPS.caisses)
		enter(s, "caisses")
		local before = deepCopy(s)
		for _, dt in { 0 / 0, -5, -math.huge, "1", {}, nil, 0 } do
			QuaisSession.tick(s, dt :: any, newRng(1))
		end
		local same, where = deepEqual(s, before)
		assert(same, "a hostile dt changed " .. tostring(where))
		QuaisSession.tick(s, math.huge, newRng(1))
		QuaisSession.tick(s, 1e300, newRng(1))
		-- clamped to 1 s each: at most two payouts of 1
		assert(moneyNumber(s) <= 2 * QuaisTuning.Income.baseTickMoney + 1e-9)
		assert(moneyNumber(s) == moneyNumber(s))
	end,

	["hostile requests are refused without any change"] = function()
		local s = rich()
		enter(s, "registre")
		local values: { any } = { 0 / 0, math.huge, -1, 0, 1e9, 1.5, "x", {}, true, nil }
		for _, v in values do
			assertRefused(s, "buy level " .. tostring(v), function(x)
				return QuaisSession.buy(x, "rendement", v)
			end)
			assertRefused(s, "buy button " .. tostring(v), function(x)
				return QuaisSession.buy(x, v, 1)
			end)
			assertRefused(s, "node " .. tostring(v), function(x)
				return QuaisSession.buyNode(x, v)
			end)
			assertRefused(s, "equip " .. tostring(v), function(x)
				return QuaisSession.equipTitle(x, v)
			end)
			assertRefused(s, "unequip " .. tostring(v), function(x)
				return QuaisSession.unequipTitle(x, v)
			end)
			assertRefused(s, "crate " .. tostring(v), function(x)
				return QuaisSession.collectCrate(x, v)
			end)
		end
		assertRefused(s, "buy 1e9", function(x)
			return QuaisSession.buy(x, "rendement", 1e9)
		end)
	end,

	["the boss room is refused while locked"] = function()
		local s = QuaisSession.new()
		s.money = BigNum.fromParts(1, 100)
		s.stairs = TOTAL - 1
		assertRefused(s, "boss at 169 stairs", function(x)
			return QuaisSession.setRoom(x, "boss")
		end)
		assertRefused(s, "boss start from the registre", QuaisSession.startBoss)
	end,

	["money never goes negative"] = function()
		local s = QuaisSession.new()
		reach(s, TOTAL)
		local rng = newRng(4)
		for i = 1, 400 do
			QuaisSession.tick(s, 1, rng)
			QuaisSession.buyStair(s)
			local room = ALL_ROOMS[(i % #ALL_ROOMS) + 1]
			QuaisSession.setRoom(s, room)
			QuaisSession.buy(s, "rendement", s.state.registre.rendement + 1)
			QuaisSession.rollTitle(s, rng)
			QuaisSession.buyNode(s, "depart_argent")
			assert(s.money.m == 0 or (s.money.m >= 1 and s.money.m < 10), "bad BigNum")
			assert(s.jetons >= 0 and s.jetons == s.jetons)
		end
	end,

	-- snapshot ----------------------------------------------------------------
	["a snapshot is serialisable at every stage"] = function()
		local s = rich()
		assertSerialisable(QuaisSession.snapshot(QuaisSession.new()), "new")
		enter(s, "caisses")
		waitCrate(s, newRng(1))
		assertSerialisable(QuaisSession.snapshot(s), "caisses")
		enter(s, nil)
		assertSerialisable(QuaisSession.snapshot(s), "walking")
		enter(s, "boss")
		QuaisSession.startBoss(s)
		QuaisSession.bossHit(s)
		local snap = QuaisSession.snapshot(s)
		assertSerialisable(snap, "boss")
		assert(snap.boss.active and snap.boss.hpFraction > 0 and snap.boss.hpFraction < 1)
		for _, snapshot in reference().snapshots do
			assertSerialisable(snapshot, "playthrough")
		end
	end,

	["a snapshot shows what the HUD needs"] = function()
		local s = QuaisSession.new()
		reach(s, STEPS.caisses)
		s.money = BigNum.new(1234)
		enter(s, "caisses")
		waitCrate(s, newRng(1))
		local snap = QuaisSession.snapshot(s)
		assert(snap.money.text == BigNum.format(s.money))
		assert(snap.room == "caisses" and snap.walking == false)
		assert(#snap.unlockedRooms == 3)
		assert(#snap.crates == #s.crates and snap.crates[1].id == s.crates[1].id)
		assert(snap.buttons.rendement.level == 0)
		assert(snap.buttons.rendement.maxLevel == QuaisTuning.Registre.rendement.maxLevel)
		assert(snap.buttons.boost.currency == "jetons")
		local rendement = QuaisTuning.Registre.rendement
		assert(
			snap.buttons.rendement.price.text
				== BigNum.format(Pricing.upgradeCost(rendement.baseCost, rendement.costGrowth, 0))
		)
		assert(snap.stairs.count == STEPS.caisses and snap.stairs.total == TOTAL)
		assert(snap.contraband == nil, "the old contraband is gone")
		assert(snap.smugglersDen.items[1].id == "nail" and snap.smugglersDen.items[1].cap == 50)
		assert(table.find(snap.tree.buyable, "depart_argent"))
		assert(type(snap.incomePerSecond.text) == "string")
		assert(snap.boss.active == false and snap.boss.defeated == false)
		assert(snap.autoRoll == false)
		enter(s, nil)
		snap = QuaisSession.snapshot(s)
		assert(snap.room == nil and snap.walking == true)
	end,

	["the snapshot shows the Smugglers' Den: items, strikes, money per strike, multipliers"] = function()
		local s = QuaisSession.new()
		reach(s, STEPS.den)
		local snap = QuaisSession.snapshot(s)
		local den = snap.smugglersDen
		assert(den.name == "The Smuggler's Chest", tostring(den.name))
		assert(den.striking == false and den.strikes == 0 and den.lastFinds == nil)
		assert(#den.items == #QuaisTuning.SmugglersDen.items)
		for i, item in QuaisTuning.SmugglersDen.items do
			local row = den.items[i]
			assert(row.id == item.id and row.oneIn == item.oneIn, item.id)
			assert(row.count == 0 and row.cap == item.cap, item.id)
			assert(row.shiny == 0 and row.shinyCap == item.cap, item.id)
		end
		assert(den.mult.money == 1 and den.mult.jetons == 1 and den.mult.luck == 1)
		local perStrike = QuaisTuning.SmugglersDen.moneyPerStrike
		assert(math.abs(den.moneyPerStrike - perStrike) < 1e-9, tostring(den.moneyPerStrike))
		-- standing in the square: striking, and the strike in the money per second
		strike(s)
		s.state.smugglersDen.counts.pearl = 2
		s.state.smugglersDen.shiny.pearl = 1
		snap = QuaisSession.snapshot(s)
		assert(snap.smugglersDen.striking == true)
		local pearl = snap.smugglersDen.items[#snap.smugglersDen.items]
		assert(pearl.count == 2 and pearl.shiny == 1)
		local mult = Chests.multipliers(QuaisTuning.SmugglersDen, s.state.smugglersDen)
		assert(
			snap.smugglersDen.mult.money == mult.money and snap.smugglersDen.mult.luck == mult.luck
		)
		assert(snap.smugglersDen.mult.jetons == mult.jetons)
		local income = BigNum.fromParts(snap.incomePerSecond.m, snap.incomePerSecond.e)
		local expected = Income.perSecond(s.state, "den", true)
		assert(math.abs(BigNum.ratio(income, expected) - 1) < 1e-9, "the strike is in the income")
		assertSerialisable(snap, "Smugglers' Den snapshot")
		-- hostile counts never show past the cap, nor below 0
		s.state.smugglersDen.counts.nail = 0 / 0
		s.state.smugglersDen.counts.rope = 1e9
		s.state.smugglersDen.shiny.pearl = -4
		snap = QuaisSession.snapshot(s)
		assert(snap.smugglersDen.items[1].count == 0 and snap.smugglersDen.items[2].count == 40)
		assert(snap.smugglersDen.items[#snap.smugglersDen.items].shiny == 0)
		assertSerialisable(snap, "hostile Smugglers' Den snapshot")
	end,

	["a crate pays valeur x the titles jetons x the chests jetons"] = function()
		withJetonsTitle(function()
			local s = QuaisSession.new()
			reach(s, STEPS.caisses)
			s.state.caisses.valeur = 10
			s.ownedTitles = { "arrimeur" }
			s.state.titres.equipped = { "arrimeur" }
			s.state.smugglersDen.counts.compass = 20 -- chests jetons x1.25
			enter(s, "caisses")
			waitCrate(s, newRng(1))
			assert(QuaisSession.collectCrate(s, s.crates[1].id))
			local chests = Chests.multipliers(QuaisTuning.SmugglersDen, s.state.smugglersDen).jetons
			assert(chests > 1)
			local expected = Caisses.jetonsPerCrate(10) * 1.25 * chests
			assert(math.abs(s.jetons - expected) < 1e-9, tostring(s.jetons))
		end)
	end,

	["a maxed button shows as maxed"] = function()
		local s = rich()
		s.state.registre.frequence = QuaisTuning.Registre.frequence.maxLevel
		local snap = QuaisSession.snapshot(s)
		assert(snap.buttons.frequence.maxed == true)
		assert(snap.stairs.maxed == true)
	end,

	-- end to end ----------------------------------------------------------------
	["a scripted bot beats the boss within 4 hours through the public API"] = function()
		local r = reference()
		assert(r.session.bossDefeated, `not beaten after {r.seconds} s`)
		assert(r.seconds <= 4 * 3600)
		print(`     (bot beat the boss in {string.format("%.1f", r.seconds / 60)} min)`)
	end,

	-- rebirth -----------------------------------------------------------------
	["rebirth: the price is price x priceGrowth^n, and grows every rebirth"] = function()
		local R = QuaisTuning.Rebirth
		local first = QuaisSession.rebirthPrice(0)
		assert(BigNum.toNumber(first) == R.price, tostring(BigNum.toNumber(first)))
		local second = QuaisSession.rebirthPrice(1)
		assert(math.abs(BigNum.toNumber(second) - R.price * R.priceGrowth) < 1e-3)
		for n = 0, 20 do
			assert(
				BigNum.cmp(QuaisSession.rebirthPrice(n + 1), QuaisSession.rebirthPrice(n)) > 0,
				`{n}`
			)
		end
		-- a broken count prices the first rebirth
		for _, bad in { -1, 0 / 0, math.huge, "2", nil } :: { any } do
			assert(BigNum.toNumber(QuaisSession.rebirthPrice(bad)) == R.price, tostring(bad))
		end
	end,

	["rebirth: refused while the boss of this run is not beaten, nothing changes"] = function()
		local s = QuaisSession.new()
		s.money = BigNum.new(QuaisTuning.Rebirth.price * 1000)
		reach(s, TOTAL)
		assertRefused(s, "rebirth before the boss", QuaisSession.rebirth)
		local ok, reason = QuaisSession.rebirth(s)
		assert(not ok and reason == "boss", tostring(reason))
	end,

	["rebirth: refused without the money, nothing paid"] = function()
		local s = QuaisSession.new()
		reach(s, TOTAL)
		s.bossDefeated = true
		s.money = BigNum.new(QuaisTuning.Rebirth.price - 1)
		assertRefused(s, "rebirth too poor", QuaisSession.rebirth)
		local ok, reason = QuaisSession.rebirth(s)
		assert(not ok and reason == "not_enough_money", tostring(reason))
		assert(
			math.abs(BigNum.toNumber(s.money) - (QuaisTuning.Rebirth.price - 1)) < 1e-3,
			"nothing paid"
		)
	end,

	["rebirth: resets the run and the chest room (rule 85), keeps the titles and the count"] = function()
		local s = QuaisSession.new()
		reach(s, TOTAL)
		s.bossDefeated = true
		s.money = BigNum.new(QuaisTuning.Rebirth.price + 5000)
		s.jetons = 1234
		s.state.registre.rendement = 30
		s.state.registre.frequence = 7
		s.state.registre.vitesse = 3
		s.state.caisses.valeur = 4
		s.state.arbre.depart_argent = true
		s.state.titres.chanceLevel = 2
		s.state.titres.vitesseLevel = 1
		s.ownedTitles = { "docker", "cordier" }
		s.state.titres.equipped = { "docker" }
		s.state.smugglersDen.counts.nail = 12
		s.state.smugglersDen.shiny.nail = 1
		s.state.denUpgrades = { loot = 2, speed = 3, luck = 4 }
		s.strikes = 99
		s.autoRoll = true
		s.room = "boss"
		local ok, reason = QuaisSession.rebirth(s)
		assert(ok and reason == nil, tostring(reason))
		-- reset: the climb, the money, every purchase and level, the doors
		assert(s.stairs == 0 and BigNum.toNumber(s.money) == 0 and s.jetons == 0)
		assert(next(s.doors) == nil, "every door shut again")
		local fresh = QuaisSession.new()
		assert(deepEqual(s.state.registre, fresh.state.registre))
		assert(deepEqual(s.state.caisses, fresh.state.caisses))
		assert(next(s.state.arbre) == nil, "tree nodes reset")
		-- the Chance and Roll speed buttons are bought again (owner, 2026-12-08)
		assert(s.state.titres.chanceLevel == 0 and s.state.titres.vitesseLevel == 0)
		assert(s.room == nil and s.fight == nil and #s.crates == 0 and not s.striking)
		-- the boss can be fought again in the new run
		assert(s.bossDefeated == false)
		-- rule 85: the chest room's finds (counts and shinies) and its upgrades
		assert(next(s.state.smugglersDen.counts) == nil, "chest counts reset")
		assert(next(s.state.smugglersDen.shiny) == nil, "chest shinies reset")
		assert(deepEqual(s.state.denUpgrades, { loot = 0, speed = 0, luck = 0 }))
		-- kept: the titles (owned and equipped), the count
		assert(deepEqual(s.ownedTitles, { "docker", "cordier" }))
		assert(deepEqual(s.state.titres.equipped, { "docker" }))
		assert(s.strikes == 99 and s.autoRoll == true)
		assert(s.state.rebirths == 1)
		-- the money income is now x moneyMultiplier
		assert(Income.rebirthMultiplier(s.state.rebirths) == QuaisTuning.Rebirth.moneyMultiplier)
		-- the next one costs more, and needs the boss again
		assert(BigNum.cmp(QuaisSession.rebirthPrice(1), QuaisSession.rebirthPrice(0)) > 0)
		s.money = BigNum.new(QuaisTuning.Rebirth.price * 1000)
		local again, why = QuaisSession.rebirth(s)
		assert(not again and why == "boss", tostring(why))
	end,

	["rebirth: two requests in a row reset once and pay once"] = function()
		local s = QuaisSession.new()
		reach(s, TOTAL)
		s.bossDefeated = true
		local price = QuaisTuning.Rebirth.price
		s.money = BigNum.new(price * 50)
		assert(QuaisSession.rebirth(s))
		local ok, reason = QuaisSession.rebirth(s)
		assert(not ok and reason == "boss", tostring(reason))
		assert(s.state.rebirths == 1)
	end,

	["rebirth: the snapshot tells the count, the price and the door"] = function()
		local s = QuaisSession.new()
		local snap = QuaisSession.snapshot(s)
		local r = snap.rebirth
		assert(r.count == 0 and r.doorOpen == false and r.canRebirth == false)
		assert(r.multiplier == 1 and r.nextMultiplier == QuaisTuning.Rebirth.moneyMultiplier)
		assert(r.price.text == BigNum.format(QuaisSession.rebirthPrice(0)))
		s.bossDefeated = true
		assert(QuaisSession.snapshot(s).rebirth.doorOpen == true)
		assert(QuaisSession.snapshot(s).rebirth.canRebirth == false, "too poor")
		s.money = BigNum.new(QuaisTuning.Rebirth.price)
		assert(QuaisSession.snapshot(s).rebirth.canRebirth == true)
		assert(QuaisSession.rebirth(s))
		local after = QuaisSession.snapshot(s).rebirth
		-- the door stays open after a rebirth, the boss alive again
		assert(after.count == 1 and after.doorOpen == true and after.canRebirth == false)
		assert(after.multiplier == QuaisTuning.Rebirth.moneyMultiplier)
		assert(after.price.text == BigNum.format(QuaisSession.rebirthPrice(1)))
	end,

	-- the boss's hp is its zone's, the same after a rebirth -------------------------
	["boss: max hp is the same after a rebirth"] = function()
		local base = QuaisSession.bossMaxHp()
		local s = QuaisSession.new()
		reach(s, TOTAL)
		enter(s, "boss")
		assert(QuaisSession.startBoss(s))
		local before = QuaisSession.snapshot(s).boss
		for _, n in { 1, 2, 5 } do
			local r = QuaisSession.new()
			reach(r, TOTAL)
			r.state.rebirths = n
			enter(r, "boss")
			assert(QuaisSession.startBoss(r))
			local fight = assert(r.fight)
			assert(
				BigNum.cmp(fight.hp, base) == 0,
				`{n} rebirths: the fight starts at {BigNum.format(fight.hp)}`
			)
			local snap = QuaisSession.snapshot(r).boss
			assert(snap.hpFraction == 1 and before.hpFraction == 1)
		end
	end,

	["boss: after a rebirth the same build beats it in fewer hits (x10 money)"] = function()
		local function hitsOf(rebirths: number): number
			local s = QuaisSession.new()
			reach(s, TOTAL)
			-- the zone's reference build, 20 rendement levels short: a hit of
			-- about 0.24 x a full one before the rebirth, a full one after
			local ref = BossReference.state()
			for key, value in ref :: any do
				(s.state :: any)[key] = value
			end
			s.state.registre.rendement -= 20
			s.state.rebirths = rebirths
			enter(s, "boss")
			assert(QuaisSession.startBoss(s))
			local hits = 0
			while s.fight ~= nil and hits < 1000 do
				assert(QuaisSession.bossHit(s))
				hits += 1
				for _ = 1, QuaisTuning.Boss.hitInterval do
					QuaisSession.tick(s, 1, constRng(0.5))
				end
			end
			assert(s.bossDefeated, "won")
			return hits
		end
		local first, second = hitsOf(0), hitsOf(1)
		assert(second < first, `{first} hits before, {second} after a rebirth`)
		assert(first > 3, "not a one-hit fight before")
	end,

	["rule 87: the chest room's upgrades are bought with money in the den, n/max then MAX"] = function()
		local s = QuaisSession.new()
		reach(s, STEPS.den)
		s.money = BigNum.new(1e6)
		-- an old save without the table: level 0, and the first buy makes it
		s.state.denUpgrades = nil
		local ok, reason = QuaisSession.buy(s, "denLoot", 1)
		assert(not ok and reason == "wrong_room", tostring(reason))
		enter(s, "den")
		local snap = QuaisSession.snapshot(s)
		assert(snap.buttons.denLoot.level == 0 and snap.buttons.denLoot.room == "den")
		local before = s.money
		assert(QuaisSession.buy(s, "denLoot", 1))
		local c = QuaisTuning.DenUpgrades.loot
		local paid = BigNum.toNumber(BigNum.sub(before, s.money))
		local price = BigNum.toNumber(Pricing.upgradeCost(c.baseCost, c.costGrowth, 0))
		assert(math.abs(paid / price - 1) < 1e-6, tostring(paid))
		assert(s.state.denUpgrades and s.state.denUpgrades.loot == 1)
		-- a repeated request pays once
		ok, reason = QuaisSession.buy(s, "denLoot", 1)
		assert(not ok and reason == "stale_level")
		-- buy max: every level up to the cap, then MAX
		s.money = BigNum.new(1e15)
		for _, id in { "denLoot", "denSpeed", "denLuck" } do
			assert(QuaisSession.buyMax(s, id))
		end
		snap = QuaisSession.snapshot(s)
		for _, id in { "denLoot", "denSpeed", "denLuck" } do
			local b = snap.buttons[id]
			assert(b.maxed and b.level == b.maxLevel and b.price.text == "MAX", id)
		end
		local luckCap = QuaisTuning.DenUpgrades.luck.maxLevel
		assert(select(2, QuaisSession.buy(s, "denLuck", luckCap + 1)) == "max_level")
		-- the den's numbers in the snapshot
		assert(snap.smugglersDen.rollsPerHit == 1 + c.maxLevel)
		-- Faster Hits alone at max: 1 s -> 0.7 s (rule 101: nothing abusive)
		assert(math.abs(snap.smugglersDen.strikeInterval - 0.7) < 1e-9)
		-- no money: refused
		local poor = QuaisSession.new()
		reach(poor, STEPS.den)
		enter(poor, "den")
		ok, reason = QuaisSession.buy(poor, "denSpeed", 1)
		assert(not ok and reason == "not_enough_money")
	end,

	["rule 87: More Loot rolls the chest several times a hit"] = function()
		local s = QuaisSession.new()
		reach(s, STEPS.den)
		enter(s, "den")
		QuaisSession.setStriking(s, true)
		s.state.denUpgrades = { loot = 2, speed = 0, luck = 0 }
		-- a draw of 0.99 finds only the nail (1 in 1) and never a shiny
		QuaisSession.tick(s, 1, constRng(0.99))
		assert(s.strikes == 1)
		assert(s.state.smugglersDen.counts.nail == 3, tostring(s.state.smugglersDen.counts.nail))
	end,

	["rule 88: after 1 and 2 rebirths the crates on the ground are a fresh run's, worth x3 and x9"] = function()
		local function run(rebirths: number): (Session, number)
			local s = QuaisSession.new()
			s.state.rebirths = rebirths
			reach(s, STEPS.caisses)
			enter(s, "caisses")
			local rng = newRng(1)
			-- 3 s from an empty ground, 1.5 s between two crates
			for _ = 1, 3 do
				QuaisSession.tick(s, 1, rng)
			end
			return s, #s.crates
		end
		local fresh, early = run(0)
		local rng = newRng(2)
		for _ = 1, 60 do
			QuaisSession.tick(fresh, 1, rng)
		end
		local alive = #fresh.crates
		assert(alive == Caisses.maxAlive(0), tostring(alive))
		for _, rebirths in { 1, 2 } do
			local s, spawned = run(rebirths)
			-- the same spawn pace and the same count on a full ground
			assert(spawned == early, `{rebirths}: {spawned} vs {early} after 3 s`)
			rng = newRng(2)
			for _ = 1, 60 do
				QuaisSession.tick(s, 1, rng)
			end
			assert(#s.crates == alive, `{rebirths}: {#s.crates} alive vs {alive}`)
			-- each crate worth x3, x9
			local factor = 3 ^ rebirths
			local jetons = s.jetons
			assert(QuaisSession.collectCrate(s, s.crates[1].id))
			local each = Caisses.jetonsPerCrate(0) * Income.jetonsMultiplier(s.state)
			local got = s.jetons - jetons
			assert(math.abs(got / each - factor) < 1e-9, `{rebirths}: x{got / each}`)
			-- the jetons per second of the caisses: x3, x9
			assert(
				math.abs(
					BigNum.toNumber(Income.jetonsPerSecond(s.state, "caisses"))
							/ BigNum.toNumber(Income.jetonsPerSecond(fresh.state, "caisses"))
						- factor
				) < 1e-9
			)
		end
	end,

	["rule 88: a rebirth brings the crate count back to the start number plus the tree"] = function()
		local s = QuaisSession.new()
		s.state.rebirths = 3
		s.state.arbre.plus_caisses_1 = true
		reach(s, STEPS.caisses)
		enter(s, "caisses")
		local rng = newRng(3)
		for _ = 1, 60 do
			QuaisSession.tick(s, 1, rng)
		end
		local bonus = 0
		for _, node in ArbreLayout do
			if node.id == "plus_caisses_1" then
				bonus = node.effect.value
			end
		end
		assert(#s.crates == QuaisTuning.Caisses.baseMaxAlive + bonus, tostring(#s.crates))
	end,

	["rebirth crates: the snapshot tells the crates multiplier, now and after the next rebirth"] = function()
		local s = QuaisSession.new()
		local snap = QuaisSession.snapshot(s)
		assert(snap.rebirth.cratesMultiplier == 1 and snap.rebirth.nextCratesMultiplier == 3)
		s.state.rebirths = 1
		snap = QuaisSession.snapshot(s)
		assert(snap.rebirth.cratesMultiplier == 3 and snap.rebirth.nextCratesMultiplier == 9)
		assert(snap.rebirth.multiplier == 10 and snap.rebirth.nextMultiplier == 100)
	end,

	["numbers to 1e120: money, prices, income and the boss stay finite and readable"] = function()
		local function sane(a: any, label: string)
			assert(type(a) == "table" and a.m == a.m and a.e == a.e, `{label}: nan`)
			assert(a.m ~= math.huge and a.e ~= math.huge, `{label}: inf`)
		end
		local s = QuaisSession.new()
		reach(s, TOTAL)
		s.money = BigNum.fromParts(1.5, 120)
		s.state.rebirths = 100 -- money x1e100
		local snap = QuaisSession.snapshot(s)
		assert(snap.money.text == "1.50Notg", snap.money.text)
		-- the rebirth price after 90 rebirths: Rebirth.price x 10^90
		local price = QuaisSession.rebirthPrice(90)
		sane(price, "rebirth price")
		local expected = BigNum.mul(BigNum.new(QuaisTuning.Rebirth.price), BigNum.fromParts(1, 90))
		assert(math.abs(BigNum.ratio(price, expected) - 1) < 1e-9, BigNum.format(price))
		assert(price.e >= 97 and price.e <= 100, BigNum.format(price))
		local income = Income.perSecond(s.state, "boss")
		sane(income, "income")
		assert(income.e >= 100, `income {BigNum.format(income)}`)
		-- a hit deals the money per second (rule 66) and the zone's boss never
		-- grows (rule 18b): at that income one hit beats it
		enter(s, "boss")
		assert(QuaisSession.startBoss(s))
		sane(QuaisSession.bossMaxHp(), "boss hp")
		assert(QuaisSession.bossHit(s))
		assert(s.bossDefeated and s.fight == nil, "one hit beats the boss")
	end,

	-- titres: rule 32, the chosen luck, the roll counts ---------------------------
	["rule 32: the triple roll is reserved for later, even for an existing owner"] = function()
		local s = rich()
		enter(s, "titres")
		local money = s.money
		local bought, reason = QuaisSession.buyMerchant(s, "tripleRoll")
		assert(not bought and reason == "unknown")
		assert(BigNum.toNumber(money) == BigNum.toNumber(s.money))
		s.merchant.tripleRoll = true
		local snap = QuaisSession.snapshot(s)
		assert(snap.roll.titlesPerRoll == 1 and snap.merchant.tripleRoll == nil)
		local ok, _, ids = QuaisSession.rollTitle(s, newRng(3))
		assert(ok and ids and #ids == 1)
	end,

	["the chosen title luck: 1 to the player's luck, clamped, used by the rolls"] = function()
		local s = rich()
		s.state.titres.chanceLevel = QuaisTuning.Titres.chance.maxLevel -- x4
		enter(s, "titres")
		local snap = QuaisSession.snapshot(s)
		assert(snap.roll.luck == 4 and snap.roll.chosenLuck == 4, "all of it until chosen")
		assert(QuaisSession.setTitleLuck(s, 2.5))
		assert(QuaisSession.snapshot(s).roll.chosenLuck == 2.5)
		assert(QuaisSession.setTitleLuck(s, 99))
		assert(QuaisSession.snapshot(s).roll.chosenLuck == 4, "clamped to the luck")
		assert(QuaisSession.setTitleLuck(s, 0.2))
		assert(QuaisSession.snapshot(s).roll.chosenLuck == 1, "clamped to x1")
		for _, bad in { 0 / 0, math.huge, -math.huge, "2", nil, {} } :: { any } do
			local ok, why = QuaisSession.setTitleLuck(s, bad)
			assert(not ok and why == "unknown", tostring(bad))
		end
		-- an rng stuck at 0.006 hits maitre_de_quai (1 in 600) only with luck > 3.6:
		-- at the chosen x1 it does not
		local _, _, low = QuaisSession.rollTitle(s, constRng(0.006))
		assert(low and low[1] ~= "maitre_de_quai", tostring(low and low[1]))
		advance(s, 5)
		assert(QuaisSession.setTitleLuck(s, 4))
		local _, _, high = QuaisSession.rollTitle(s, constRng(0.006))
		assert(high and high[1] == "maitre_de_quai", tostring(high and high[1]))
	end,

	["every title rolled is counted, the last one kept; a rebirth keeps them, the chosen luck and the merchant"] = function()
		local s = rich()
		enter(s, "titres")
		local snap = QuaisSession.snapshot(s)
		assert(next(snap.titles.rolls) == nil and snap.titles.last == nil)
		assert(QuaisSession.rollTitle(s, constRng(0.99))) -- docker
		advance(s, 5)
		assert(QuaisSession.rollTitle(s, constRng(0.99))) -- docker again
		advance(s, 5)
		assert(QuaisSession.rollTitle(s, constRng(0.015))) -- arrimeur
		snap = QuaisSession.snapshot(s)
		assert(snap.titles.rolls.docker == 2 and snap.titles.rolls.arrimeur == 1)
		assert(snap.titles.last == "arrimeur")
		-- the snapshot is a copy
		snap.titles.rolls.docker = 99
		assert(s.titleRolls.docker == 2)
		-- auto rolls count too
		s.autoRoll = true
		advance(s, 5, constRng(0.99))
		assert(s.titleRolls.docker > 2 and s.lastTitle == "docker")
		-- kept by a rebirth
		-- luck x1.04 with two titles owned: choose a little less
		assert(QuaisSession.setTitleLuck(s, 1.01))
		s.merchant.tripleRoll = true
		s.bossDefeated = true
		s.money = BigNum.new(1e12)
		local rolls = table.clone(s.titleRolls)
		assert(QuaisSession.rebirth(s))
		assert(deepEqual(s.titleRolls, rolls) and s.lastTitle == "docker")
		assert(s.titleLuck == 1.01 and s.merchant.tripleRoll == true)
	end,
}
