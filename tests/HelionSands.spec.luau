--!strict
-- Zone 2 (Helion Sands) as the game plays it: its stairs after the zone 1
-- rebirth, its doors, the sables chest room and the incubators, through
-- QuaisSession and the server's requests.
local QuaisSession = require("../src/shared/Core/QuaisSession")
local QuaisServerLogic = require("../src/shared/Core/QuaisServerLogic")
local QuaisRequests = require("../src/shared/Core/QuaisRequests")
local HelionSands = require("../src/shared/Core/HelionSands")
local QuaisWorld = require("../src/shared/Core/QuaisWorld")
local Incubators = require("../src/shared/Core/Incubators")
local Pricing = require("../src/shared/Core/Pricing")
local BigNum = require("../src/shared/Core/BigNum")
local Zone2Tuning = require("../src/shared/Config/Zone2Tuning")
local QuaisTuning = require("../src/shared/Config/QuaisTuning")

type Session = QuaisSession.Session

-- equal to a part in a million (money far above a price loses its last digits)
local function same(a: BigNum.BigNum, b: BigNum.BigNum): boolean
	return math.abs(BigNum.ratio(a, b) - 1) < 1e-6
end

-- NextNumber returns the given values in turn, then the last.
local function rng(values: { number }): any
	local i = 0
	return {
		NextNumber = function()
			i += 1
			return values[math.min(i, #values)]
		end,
	}
end

local function advance(s: Session, seconds: number, r: any)
	for _ = 1, seconds do
		QuaisSession.tick(s, 1, r)
	end
end

-- After the zone 1 rebirth, zone 1 climbed again, money for anything.
local function reborn(): Session
	local s = QuaisSession.new();
	(s.state :: any).rebirths = 1
	s.stairs = QuaisSession.TOTAL_STAIRS
	for _, room in QuaisRequests.ROOMS do
		s.doors[room] = true
	end
	-- money for anything, small enough that a price still shows in it
	s.money = BigNum.new(1e16)
	return s
end

-- Owns the stairs up to `room`'s landing and its door.
local function reach(s: Session, room: string)
	s.stairs = math.max(s.stairs, HelionSands.roomSteps(room) :: number)
	local ok, reason = QuaisSession.buyDoor(s, room)
	assert(ok, `door {room}: {reason}`)
end

local function incubators(s: Session): Incubators.State
	return (s.state :: any).incubators
end

return {
	-- stairs ----------------------------------------------------------------------
	["zone 2's first stair is refused before the zone 1 rebirth"] = function()
		local s = QuaisSession.new()
		s.stairs = QuaisSession.TOTAL_STAIRS
		s.money = BigNum.new(1e30)
		local ok, reason = QuaisSession.buyStair(s)
		assert(not ok and reason == "rebirth", tostring(reason))
		assert(s.stairs == QuaisSession.TOTAL_STAIRS)
		local snap = QuaisSession.snapshot(s)
		assert(snap.stairs.maxed and not snap.stairs.zone2Open)
		assert(snap.stairs.total == QuaisSession.TOTAL_STAIRS)
	end,

	["after the rebirth the stairs go on to the boss's landing (176), at zone 2's prices"] = function()
		local s = reborn()
		local before = s.money
		assert(QuaisSession.buyStair(s))
		assert(s.stairs == Zone2Tuning.Stairs.first)
		local paid = BigNum.sub(before, s.money)
		local first = Zone2Tuning.Stairs.flights[1]
		assert(same(paid, Pricing.flightStairCost(1, first.start, first.growth)))
		-- the first stair is zone 1's last x10 (QuaisTuning.NextZone)
		local zone1Last = Pricing.stairCost(QuaisSession.TOTAL_STAIRS, QuaisTuning.Stairs.flights)
		local ratio = BigNum.ratio(paid, zone1Last)
		assert(ratio > 5 and ratio < 20, tostring(ratio))
		while s.stairs < QuaisSession.LAST_STAIR do
			assert(QuaisSession.buyStair(s))
		end
		local ok, reason = QuaisSession.buyStair(s)
		assert(not ok and reason == "max_level")
		assert(QuaisSession.LAST_STAIR == Zone2Tuning.Stairs.roomSteps.boss)
		assert(QuaisSession.LAST_STAIR == 176)
	end,

	["the stair of a new flight costs its flight's start"] = function()
		local s = reborn()
		s.stairs = Zone2Tuning.Stairs.flights[1].to
		local snap = QuaisSession.snapshot(s)
		local second = Zone2Tuning.Stairs.flights[2]
		assert(snap.stairs.zone2Open and snap.stairs.total == QuaisSession.LAST_STAIR)
		local price = BigNum.fromParts(snap.stairs.price.m, snap.stairs.price.e)
		assert(same(price, Pricing.flightStairCost(1, second.start, second.growth)))
	end,

	-- rooms and doors ---------------------------------------------------------------
	["the zone 2 rooms are rooms: steps and doors from Zone2Tuning"] = function()
		assert(#HelionSands.ROOMS == 6)
		for _, room in HelionSands.ROOMS do
			-- the boss room is "palais" (zone 1 has its "boss"), "boss" in the tuning
			local key = if room == "palais" then "boss" else room
			assert(QuaisRequests.validateRoom(room), room)
			assert(
				QuaisSession.roomUnlockStairs(room) == (Zone2Tuning.Stairs.roomSteps :: any)[key]
			)
			assert(QuaisSession.doorPrice(room) == (Zone2Tuning.Doors :: any)[key])
		end
		assert(QuaisSession.roomUnlockStairs("palais") == 176)
		-- zone 1's list stays zone 1's (the world and the views walk it)
		assert(#QuaisRequests.ROOMS == 6)
		assert(not QuaisRequests.validateRoom("stele"))
	end,

	["a zone 2 door needs its steps, then opens once"] = function()
		local s = reborn()
		local ok, reason = QuaisSession.buyDoor(s, "sables")
		assert(not ok and reason == "locked")
		s.stairs = Zone2Tuning.Stairs.roomSteps.sables
		local before = s.money
		assert(QuaisSession.buyDoor(s, "sables"))
		assert(same(BigNum.sub(before, s.money), BigNum.new(Zone2Tuning.Doors.sables)))
		assert(QuaisSession.setRoom(s, "sables"))
		local snap = QuaisSession.snapshot(s)
		assert(snap.doors.sables and snap.teleport.sables)
		assert(table.find(snap.unlockedRooms, "sables") ~= nil)
		assert(snap.nextRoom == "incubateurs")
	end,

	["zone 2's rooms are not in the snapshot before the rebirth"] = function()
		local snap = QuaisSession.snapshot(QuaisSession.new())
		assert(snap.doors.sables == nil and snap.doors.incubateurs == nil)
	end,

	["teleporting to a zone 2 room lands on its landing, in front of its door"] = function()
		local ctx = QuaisServerLogic.newContext(rng({ 0.5 }), rng({ 0.5 }))
		local s = ctx.session;
		(s.state :: any).rebirths = 1
		s.money = BigNum.new(1e16)
		reach(s, "sables")
		local ok, reason, to =
			QuaisServerLogic.request(ctx, 1, { x = 0, y = 0, z = 0 }, "Teleport", "sables")
		assert(ok, tostring(reason))
		assert(to == QuaisWorld.landing("sables"))
		-- the landing is outside the room, the entry inside it
		assert(QuaisWorld.roomAt(to) == nil)
		assert((QuaisWorld.roomAt(QuaisWorld.roomEntry("sables")) :: any).id == "sables")
	end,

	-- world -----------------------------------------------------------------------
	["the zone 2 rooms stand behind their doors, into the room away from the landing"] = function()
		for _, room in QuaisWorld.zone2Rooms() do
			local door = QuaisWorld.door(room.id) :: any
			local entry = QuaisWorld.roomEntry(room.id) :: any
			-- the entry is on the far side of the door from its facing
			local dx, dz = entry.x - door.center.x, entry.z - door.center.z
			assert(dx * door.facing.x + dz * door.facing.z < 0, room.id)
			assert(QuaisWorld.doorTouch(room.id) ~= nil)
			-- zone 1's list stays zone 1's
			assert(table.find(QuaisWorld.rooms(), room) == nil)
		end
		-- the spec's directions: 99 runs to -z, 110 to -x
		local sables = QuaisWorld.roomEntry("sables") :: any
		assert(sables.z < (QuaisWorld.door("sables") :: any).center.z)
		local inc = QuaisWorld.roomEntry("incubateurs") :: any
		assert(inc.x < (QuaisWorld.door("incubateurs") :: any).center.x)
	end,

	["the sables strike square is the server's: on it in the room strikes"] = function()
		local square = QuaisWorld.strikeSquare("sables") :: any
		assert(square.size.x == 32 and square.size.z == 32 and square.size.y == 8)
		local onIt = { x = square.center.x, y = square.center.y - 1, z = square.center.z }
		assert(QuaisWorld.strikeSquareAt(onIt) == "sables")
		assert((QuaisWorld.roomAt(onIt) :: any).id == "sables")
		local ctx = QuaisServerLogic.newContext(rng({ 0.99 }), rng({ 0.5 }))
		local s = ctx.session;
		(s.state :: any).rebirths = 1
		s.money = BigNum.new(1e16)
		reach(s, "sables")
		QuaisServerLogic.step(ctx, 0.1, onIt)
		assert(s.room == "sables" and s.striking)
	end,

	["each plate is under its own machine's number; off the plates is nil"] = function()
		local radius, height = QuaisWorld.plateSize()
		assert(radius == 3 and height == 4)
		for i, c in QuaisWorld.plates() do
			assert(QuaisWorld.plateAt({ x = c.x, y = c.y + 3, z = c.z }) == i, `plate {i}`)
			assert(QuaisWorld.plateAt({ x = c.x + 3.5, y = c.y + 3, z = c.z }) == nil)
			assert(QuaisWorld.plateAt({ x = c.x, y = c.y + 5, z = c.z }) == nil)
			assert(
				(QuaisWorld.roomAt({ x = c.x, y = c.y + 3, z = c.z }) :: any).id == "incubateurs"
			)
		end
		assert(#QuaisWorld.plates() == Incubators.COUNT)
		assert(QuaisWorld.plateAt(nil) == nil)
	end,

	["standing on a ready plate collects it and tells the client"] = function()
		local ctx = QuaisServerLogic.newContext(rng({ 0 }), rng({ 0.5 }))
		local s = ctx.session;
		(s.state :: any).rebirths = 1
		s.money = BigNum.new(1e16)
		reach(s, "incubateurs")
		ctx.ready = true
		local c = QuaisWorld.plates()[1]
		local on = { x = c.x, y = c.y + 3, z = c.z }
		QuaisServerLogic.step(ctx, 0.1, on)
		assert(s.room == "incubateurs")
		assert(incubators(s).relics == 1, tostring(incubators(s).relics))
		local notices = QuaisServerLogic.drainNotices(ctx)
		local told = false
		for _, n in notices do
			if n.kind == "relics" and n.id == "1" and n.text == "1" then
				told = true
			end
		end
		assert(told)
		-- still on it: the machine spins, nothing more is paid
		QuaisServerLogic.step(ctx, 0.1, on)
		assert(incubators(s).relics == 1)
	end,

	-- sables -------------------------------------------------------------------------
	["the sables strike: a fixed price per hit, only standing in its square"] = function()
		local s = reborn()
		reach(s, "sables")
		assert(QuaisSession.setRoom(s, "sables"))
		local r = rng({ 0.99 })
		local before = s.money
		advance(s, 3, r)
		assert(same(before, s.money), "no strike outside the square")
		assert(QuaisSession.setStriking(s, true))
		advance(s, 5, r)
		local strikes = math.floor(5 / Zone2Tuning.Sables.strikeInterval)
		-- the Registre pays too: at least the strikes' money
		local gained = BigNum.sub(s.money, before)
		assert(BigNum.gte(gained, BigNum.new(Zone2Tuning.Sables.moneyPerStrike * strikes)))
		assert(s.sablesStrikes == strikes)
		-- the most common item always hits
		assert(s.sablesFind ~= nil and s.sablesFind.id == Zone2Tuning.Sables.items[1].id)
		-- the zone 1 den's finds stay apart
		assert(s.lastFind == nil and s.strikes == 0)
	end,

	["sables finds give money, relics and luck bonuses, 1 when empty"] = function()
		local empty = HelionSands.sablesBonus(nil)
		assert(empty.money == 1 and empty.relics == 1 and empty.luck == 1)
		local full = { counts = {}, shiny = {} }
		local money, relics, luck = 1, 1, 1
		for _, item in Zone2Tuning.Sables.items do
			full.counts[item.id] = item.cap
			money += item.bonus.money or 0
			relics += item.bonus.relics or 0
			luck += item.bonus.luck or 0
		end
		local bonus = HelionSands.sablesBonus(full)
		assert(math.abs(bonus.money - money) < 1e-9)
		assert(math.abs(bonus.relics - relics) < 1e-9)
		assert(math.abs(bonus.luck - luck) < 1e-9)
	end,

	-- incubators -------------------------------------------------------------------
	["the incubators' door gives the first machine, ready at once"] = function()
		local s = reborn()
		reach(s, "incubateurs")
		QuaisSession.tick(s, 0.1, rng({ 0 }))
		local inc = incubators(s)
		assert(inc.unlocked == 1 and inc.machines[1].phase == "ready")
		local snap = QuaisSession.snapshot(s)
		assert(snap.incubators.owned == 1 and snap.incubators.machines[1].ready)
		assert(snap.incubators.buyPrice == Incubators.BUY_COST[1])
	end,

	["a plate pays only in the incubators' room, then the machine spins again"] = function()
		local s = reborn()
		reach(s, "incubateurs")
		QuaisSession.tick(s, 0.1, rng({ 0 }))
		local ok, reason = QuaisSession.collectIncubator(s, 1)
		assert(not ok and reason == "wrong_room")
		assert(QuaisSession.setRoom(s, "incubateurs"))
		local paid
		ok, reason, paid = QuaisSession.collectIncubator(s, 1)
		assert(ok and paid == 1, tostring(reason))
		assert(incubators(s).relics == 1 and incubators(s).machines[1].phase == "spinning")
		ok, reason = QuaisSession.collectIncubator(s, 1)
		assert(not ok and reason == "not_ready")
		ok, reason = QuaisSession.collectIncubator(s, 7)
		assert(not ok and reason == "unknown")
	end,

	["the tornado keeps spinning while the player is away"] = function()
		local s = reborn()
		reach(s, "incubateurs")
		assert(QuaisSession.setRoom(s, "incubateurs"))
		QuaisSession.tick(s, 0.1, rng({ 0 }))
		assert(QuaisSession.collectIncubator(s, 1))
		assert(QuaisSession.setRoom(s, nil))
		advance(s, Incubators.SPIN_TIME, rng({ 0 }))
		assert(incubators(s).machines[1].phase == "ready")
	end,

	["the server's plate touch collects; buy and upgrade are requests"] = function()
		local ctx = QuaisServerLogic.newContext(rng({ 0 }), rng({ 0.5 }))
		local s = ctx.session;
		(s.state :: any).rebirths = 1
		s.money = BigNum.new(1e30)
		reach(s, "incubateurs")
		assert(QuaisSession.setRoom(s, "incubateurs"))
		QuaisSession.tick(s, 0.1, rng({ 0 }))
		local ok, reason, paid = QuaisServerLogic.touchPlate(ctx, 1)
		assert(ok and paid == 1, tostring(reason))
		incubators(s).relics = 1e6
		ok, reason = QuaisServerLogic.request(ctx, 1, nil, "BuyIncubator")
		assert(ok, tostring(reason))
		assert(incubators(s).unlocked == 2)
		ok, reason = QuaisServerLogic.request(ctx, 2, nil, "UpgradeIncubator", "value")
		assert(ok and incubators(s).levels.value == 1, tostring(reason))
		ok, reason = QuaisServerLogic.request(ctx, 3, nil, "UpgradeIncubator", "luck")
		assert(not ok and reason == "bad_request")
	end,

	["upgrades are refused before the room opens"] = function()
		local s = reborn()
		incubators(s).relics = 1e6
		local ok, reason = QuaisSession.upgradeIncubator(s, "value")
		assert(not ok and reason == "not_unlocked")
		ok, reason = QuaisSession.buyIncubator(s)
		assert(not ok and reason == "not_unlocked")
	end,

	["the sables' relics bonus raises what a plate pays"] = function()
		local s = reborn()
		reach(s, "incubateurs")
		assert(QuaisSession.setRoom(s, "incubateurs"))
		QuaisSession.tick(s, 0.1, rng({ 0 }))
		local item = Zone2Tuning.Sables.items[2] -- a relics item
		assert((item.bonus.relics or 0) > 0);
		(s.state :: any).sables = { counts = { [item.id] = item.cap }, shiny = {} }
		local _, _, paid = QuaisSession.collectIncubator(s, 1)
		assert(
			math.abs((paid :: number) - (1 + (item.bonus.relics :: number))) < 1e-9,
			tostring(paid)
		)
	end,

	["zone 2's money multiplier: incubators x sables, 1 for an old state"] = function()
		assert(HelionSands.moneyMultiplier(nil) == 1)
		assert(HelionSands.moneyMultiplier({}) == 1)
		local s = reborn()
		incubators(s).levels.money = 2
		local expected = Incubators.moneyMultiplier(incubators(s))
		assert(math.abs(HelionSands.moneyMultiplier(s.state) - expected) < 1e-9)
		assert(expected > 1)
	end,

	["a rebirth starts zone 2 again"] = function()
		local s = reborn()
		reach(s, "incubateurs")
		QuaisSession.tick(s, 0.1, rng({ 0 }))
		-- zone 2's own rebirth (rebirth 2), after the Sovereign
		s.boss2Defeated = true
		assert(QuaisSession.rebirth2(s))
		assert(incubators(s).unlocked == 0 and s.doors.incubateurs == nil)
	end,

	["the zone 2 snapshot sends plain data"] = function()
		local s = reborn()
		reach(s, "incubateurs")
		QuaisSession.tick(s, 0.1, rng({ 0 }))
		local snap = QuaisSession.snapshot(s)
		local function check(value: any, path: string)
			local t = type(value)
			if t == "number" then
				assert(value == value and math.abs(value) ~= math.huge, path)
			elseif t == "table" then
				for k, v in value do
					check(v, path .. "." .. tostring(k))
				end
			else
				assert(t == "string" or t == "boolean", path .. ": " .. t)
			end
		end
		check(snap.sables, "sables")
		check(snap.incubators, "incubators")
		assert(#snap.sables.items == #Zone2Tuning.Sables.items)
		assert(snap.incubators.upgrades.value.level == 0)
	end,
	-- the upper rooms (132 to 176) ---------------------------------------------------
	["the upper rooms stand where Studio built them (rooms_layout.json)"] = function()
		-- the door's sill on the floor of each landing, as measured
		local measured: { [string]: { number } } = {
			marchand = { 5028.77, 460.583, -50.864 },
			profonds = { 4947.083, 510.083, -123.546 },
			speciales = { 4951.584, 534.833, -46.36 },
			palais = { 5028.77, 559.583, -50.864 },
		}
		for id, o in measured do
			local door = QuaisWorld.door(id) :: any
			assert(door, id)
			assert(
				math.abs(door.center.x - o[1]) < 1e-3 and math.abs(door.center.z - o[3]) < 1e-3,
				id
			)
			assert(math.abs(door.center.y - 8 - o[2]) < 1e-3, id)
		end
		-- 132 and 176 run to +x, 154 to -x, 165 to +z
		assert(
			(QuaisWorld.roomEntry("marchand") :: any).x
				> (QuaisWorld.door("marchand") :: any).center.x
		)
		assert(
			(QuaisWorld.roomEntry("palais") :: any).x > (QuaisWorld.door("palais") :: any).center.x
		)
		assert(
			(QuaisWorld.roomEntry("profonds") :: any).x
				< (QuaisWorld.door("profonds") :: any).center.x
		)
		assert(
			(QuaisWorld.roomEntry("speciales") :: any).z
				> (QuaisWorld.door("speciales") :: any).center.z
		)
		-- the Studio markers, through the frames: the tomb's pit centre, the
		-- portal of light, the merchant's spot (world positions of the file)
		local function near(p: any, x: number, y: number, z: number): boolean
			return math.abs(p.x - x) < 0.05
				and math.abs(p.y - y) < 0.05
				and math.abs(p.z - z) < 0.05
		end
		local pit = QuaisWorld.strikeSquare("profonds") :: any
		assert(pit.size.x == 24 and pit.size.y == 8 and pit.size.z == 24)
		assert(QuaisWorld.zone2Spot("portal") ~= nil)
		assert(near(QuaisWorld.zone2Spot("portal"), 5113.885, 570.983, -48.138))
		assert(near(QuaisWorld.specialButton("ramassage"), 4945.262, 537.433, -36.312))
		assert(QuaisWorld.specialButton("nope") == nil and QuaisWorld.zone2Spot("nope") == nil)
	end,

	["the tomb's room goes down below its door; the observatory is off its axis"] = function()
		-- the pit's floor, 9.6 below the door's sill
		local pit = QuaisWorld.strikeSquare("profonds") :: any
		local inPit = { x = pit.center.x, y = pit.center.y - 1, z = pit.center.z }
		assert((QuaisWorld.roomAt(inPit) :: any).id == "profonds")
		assert(QuaisWorld.strikeSquareAt(inPit) == "profonds")
		-- the observatory's last button stands at across 9.4: in the room
		local b = QuaisWorld.specialButton("grandBoost") :: any
		assert((QuaisWorld.roomAt({ x = b.x, y = b.y, z = b.z }) :: any).id == "speciales")
	end,

	["the deep chest room strikes as the sables, at its own price and items"] = function()
		local s = reborn()
		s.money = BigNum.new(1e15)
		reach(s, "profonds")
		assert(QuaisSession.setRoom(s, "profonds"))
		assert(QuaisSession.setStriking(s, true))
		local before = s.money
		advance(s, 4, rng({ 0.99 }))
		local gained = BigNum.sub(s.money, before)
		assert(BigNum.gte(gained, BigNum.new(Zone2Tuning.Profonds.moneyPerStrike * 4)))
		assert(s.profondsStrikes == 4 and s.sablesStrikes == 0)
		assert(s.profondsFind ~= nil and s.profondsFind.id == Zone2Tuning.Profonds.items[1].id)
		local snap = QuaisSession.snapshot(s)
		assert(snap.profonds.strikes == 4 and #snap.profonds.items == #Zone2Tuning.Profonds.items)
		assert(snap.profonds.items[1].count == 4)
		-- its finds raise the money multiplier of zone 2
		assert(HelionSands.moneyMultiplier(s.state) > 1)
		assert(HelionSands.profondsBonus(nil).money == 1)
	end,

	["the special upgrades are bought in the observatory only, in money"] = function()
		local s = reborn()
		s.money = BigNum.new(1e16)
		reach(s, "speciales")
		local ok, reason = QuaisSession.buySpecial(s, "ramassage")
		assert(not ok and reason == "wrong_room")
		assert(QuaisSession.setRoom(s, "speciales"))
		ok, reason = QuaisSession.buySpecial(s, "nope")
		assert(not ok and reason == "unknown")
		assert(QuaisSession.canUpgrade(s, "speciales"))
		local before = s.money
		assert(QuaisSession.buySpecial(s, "garderZone1"))
		assert(
			same(BigNum.sub(before, s.money), BigNum.new(Zone2Tuning.Speciales.garderZone1.cost))
		)
		ok, reason = QuaisSession.buySpecial(s, "garderZone1")
		assert(not ok and reason == "max_level")
		assert(QuaisSession.buySpecial(s, "ramassage"))
		assert(QuaisSession.buySpecial(s, "grandBoost"))
		local specials = HelionSands.specials(s.state)
		assert(specials.garderZone1 and specials.ramassage == 1 and specials.grandBoost == 1)
		local snap = QuaisSession.snapshot(s)
		assert(
			snap.speciales.upgrades.garderZone1.level == 1
				and snap.speciales.upgrades.garderZone1.price == nil
		)
		assert(snap.speciales.upgrades.ramassage.max == 2)
		assert(snap.speciales.ramassageShare == Zone2Tuning.Speciales.ramassage.shares[1])
		s.money = BigNum.new(1)
		ok, reason = QuaisSession.buySpecial(s, "grandBoost")
		assert(not ok and reason == "not_enough_money")
		-- the BuySpecial request goes the same way
		local ctx = QuaisServerLogic.newContext(rng({ 0.5 }), rng({ 0.5 }))
		ok, reason = QuaisServerLogic.request(ctx, 0, nil, "BuySpecial", "ramassage")
		assert(not ok and reason == "wrong_room", tostring(reason))
		ok, reason = QuaisServerLogic.request(ctx, 1, nil, "BuySpecial", 3)
		assert(not ok)
	end,

	["ramassage picks the crates up away from their room, at its share"] = function()
		local s = reborn()
		assert(QuaisSession.setRoom(s, "registre"))
		advance(s, 30, rng({ 0.99 }))
		assert(s.jetons == 0, "nothing before the special");
		(s.state :: any).speciales = { ramassage = 1 }
		advance(s, 30, rng({ 0.99 }))
		local interval = QuaisTuning.Caisses.apparition.startInterval
		local perCrate = QuaisTuning.Caisses.valeur.baseJetons
		local expected = 30 / interval * perCrate * Zone2Tuning.Speciales.ramassage.shares[1]
		assert(s.jetons > 0 and s.jetons <= expected * 3 + 1, tostring(s.jetons))
		-- in the crates room the player picks them up himself
		s.room = "caisses"
		local held = s.jetons
		advance(s, 10, rng({ 0.99 }))
		assert(s.jetons == held)
	end,

	["grandBoost multiplies the money only past the crates' boost MAX"] = function()
		local max = QuaisTuning.Caisses.boost.maxLevel
		local state: any = { speciales = { grandBoost = 2 }, caisses = { boost = max - 1 } }
		assert(HelionSands.moneyMultiplier(state) == 1)
		state.caisses.boost = max
		local g = Zone2Tuning.Speciales.grandBoost.growth
		assert(math.abs(HelionSands.moneyMultiplier(state) - g * g) < 1e-9)
		-- a broken level is nothing bought
		assert(
			HelionSands.specials({ speciales = { grandBoost = -3, ramassage = 0 / 0 } }).grandBoost
				== 0
		)
	end,
	["zone 2's pages and chests have their supports, facing into their rooms"] = function()
		for _, id in { "sables", "profonds", "incubateurs" } do
			local board = QuaisWorld.board(id) :: any
			assert(board, id)
			assert((QuaisWorld.roomAt(board.center) :: any).id == id, id)
			-- the Front face looks into the room: towards its strike square or
			-- its entry
			local target = (
				QuaisWorld.strikeSquare(id) or { center = QuaisWorld.roomEntry(id) }
			) :: any
			local dx, dz = target.center.x - board.center.x, target.center.z - board.center.z
			assert(dx * board.facing.x + dz * board.facing.z > 0, id)
		end
		assert(QuaisWorld.chestCenter("sables") and QuaisWorld.chestCenter("profonds"))
		assert(#QuaisWorld.machines() == Incubators.COUNT)
	end,

	-- the tree of zone 2 (Zone2Tuning.Arbre) ---------------------------------------
	["the zone 2 tree: after the first rebirth, in order, in money or relics"] = function()
		local s = QuaisSession.new()
		s.money = BigNum.new(1e20)
		s.room = "arbre"
		local ok, reason = QuaisSession.buyNode2(s, "depart")
		assert(not ok and reason == "rebirth", tostring(reason))
		s.state.rebirths = 1
		ok, reason = QuaisSession.buyNode2(s, "r1")
		assert(not ok and reason == "locked", tostring(reason))
		assert(QuaisSession.buyNode2(s, "depart"))
		ok, reason = QuaisSession.buyNode2(s, "depart")
		assert(not ok and reason == "already_owned")
		ok, reason = QuaisSession.buyNode2(s, "r1")
		assert(not ok and reason == "not_enough_relics", tostring(reason))
		s.state.incubators.relics = 1000
		assert(QuaisSession.buyNode2(s, "r1"))
		assert(s.state.incubators.relics == 700)
		s.room = nil
		ok, reason = QuaisSession.buyNode2(s, "m1")
		assert(not ok and reason == "wrong_room")
		local snap = QuaisSession.snapshot(s)
		assert(#snap.arbre2 == #Zone2Tuning.Arbre and snap.arbre2[1].owned)
	end,

	["each zone 2 plate multiplies the key of its effect"] = function()
		local state: any =
			{ arbre2 = { depart = true, m1 = true, m2 = true, r1 = true, r2 = true } }
		assert(math.abs(HelionSands.treeMult(state.arbre2, "moneyMult") - 1.5 * 1.5 * 2) < 1e-9)
		assert(math.abs(HelionSands.moneyMultiplier(state) - 4.5) < 1e-9)
		local extra = HelionSands.incubatorExtra(state)
		assert(math.abs((extra.relics :: number) - 1.5) < 1e-9)
		assert(math.abs((extra.spin :: number) - 1.2) < 1e-9)
		assert(HelionSands.treeMult(nil, "moneyMult") == 1)
	end,

	["the tree annex counts as the tree room and holds the eleven plates"] = function()
		for _, plate in Zone2Tuning.Arbre do
			local tile = QuaisWorld.tree2Tile(plate.id) :: any
			assert(tile, plate.id)
			local standing = { x = tile.center.x, y = tile.center.y + 3, z = tile.center.z }
			assert(QuaisWorld.inTreeAnnex(standing), plate.id)
			assert((QuaisWorld.roomAt(standing) :: any).id == "arbre", plate.id)
			-- never on a plate of zone 1
			for _, other in { "depart_argent" } do
				local t1 = QuaisWorld.treeTile(other) :: any
				assert(math.abs(t1.center.z - tile.center.z) > 8)
			end
		end
		-- the branches: r on the left column, m in the middle, c on the right
		local d = (QuaisWorld.tree2Tile("depart") :: any).center
		local m1 = (QuaisWorld.tree2Tile("m1") :: any).center
		local diag = math.sqrt((m1.x - d.x) ^ 2 + (m1.z - d.z) ^ 2)
		assert(math.abs(diag - 13.5) < 0.01, tostring(diag))
		-- r on the -x side (the door's), c on the +x side
		assert((QuaisWorld.tree2Tile("r1") :: any).center.x < m1.x)
		assert((QuaisWorld.tree2Tile("c1") :: any).center.x > m1.x)
		assert(QuaisWorld.tree2Measured())
		-- the door's middle, inside the annex; E05 in front of the wall is not
		assert(QuaisWorld.inTreeAnnex({ x = 5009.428, y = 290.3, z = -200.768 }))
		assert(not QuaisWorld.inTreeAnnex({ x = 5027.7, y = 290.3, z = -193.4 }))
	end,

	["a zone 2 plate is bought standing on it"] = function()
		local ctx = QuaisServerLogic.newContext(rng({ 0.5 }), rng({ 0.5 }))
		local s = ctx.session
		s.state.rebirths = 1
		s.money = BigNum.new(1e20)
		s.room = "arbre"
		local tile = (QuaisWorld.tree2Tile("depart") :: any).center
		local m3 = (QuaisWorld.tree2Tile("m3") :: any).center
		local ok, reason = QuaisServerLogic.request(
			ctx,
			0,
			{ x = m3.x, y = m3.y + 3, z = m3.z },
			"BuyNode2",
			"depart"
		)
		assert(not ok and reason == "too_far", tostring(reason))
		ok, reason = QuaisServerLogic.request(
			ctx,
			1,
			{ x = tile.x, y = tile.y + 3, z = tile.z },
			"BuyNode2",
			"depart"
		)
		assert(ok, tostring(reason))
	end,
}
