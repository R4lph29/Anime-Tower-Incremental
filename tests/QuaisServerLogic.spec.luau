--!strict
local QuaisServerLogic = require("../src/shared/Core/QuaisServerLogic")
local QuaisSession = require("../src/shared/Core/QuaisSession")
local QuaisWorld = require("../src/shared/Core/QuaisWorld")
local QuaisRequests = require("../src/shared/Core/QuaisRequests")
local BigNum = require("../src/shared/Core/BigNum")
local Registre = require("../src/shared/Core/Registre")
local QuaisTuning = require("../src/shared/Config/QuaisTuning")
local StepConfig = require("../src/shared/Config/StepConfig")

type Pos = QuaisWorld.Pos
type Context = QuaisServerLogic.Context

local Boss = QuaisTuning.Boss
local Server = QuaisTuning.Server
local NAN = 0 / 0

local function newRng(seed: number)
	local state = seed % 4294967296
	return {
		NextNumber = function(_self: any): number
			state = (state * 1664525 + 1013904223) % 4294967296
			return state / 4294967296
		end,
	}
end

-- A context as a player who just joined: the client has not called Ready.
local function joinedContext(): Context
	return QuaisServerLogic.newContext(newRng(1), newRng(2))
end

-- A context whose client is listening (Ready called): what most tests need.
local function newContext(): Context
	local ctx = joinedContext()
	ctx.ready = true
	return ctx
end

local function room(id: string): QuaisWorld.Room
	for _, r in QuaisWorld.rooms() do
		if r.id == id then
			return r
		end
	end
	error("no room " .. id)
end

-- Where a character's root part is when it stands in a room (dx, dz from the
-- room centre).
local function standIn(id: string, dx: number?, dz: number?): Pos
	local r = room(id)
	return { x = r.center.x + (dx or 0), y = r.floorY + 3, z = r.center.z + (dz or 0) }
end

-- Where a character stands `dx`, `dz` studs from the boss (on the arena's
-- floor, root part height): the boss stands at the arena's far side.
local function nearBoss(dx: number, dz: number): QuaisWorld.Pos
	local c = QuaisWorld.bossCenter()
	return { x = c.x + dx, y = room("boss").floorY + 3, z = c.z + dz }
end

-- Where a character pressed against the door of `id` stands (root part): on
-- its landing, 1.2 studs out of the wall.
local function atDoor(id: string): Pos
	local door = assert(QuaisWorld.door(id))
	local landing = assert(QuaisWorld.landing(id))
	return {
		x = door.center.x + door.facing.x * 1.2,
		y = landing.y,
		z = door.center.z + door.facing.z * 1.2,
	}
end

local function rich(ctx: Context)
	ctx.session.money = BigNum.new(1e40)
	ctx.session.jetons = 1e9
	ctx.session.stairs = QuaisSession.TOTAL_STAIRS
	for _, id in QuaisRequests.ROOMS do
		ctx.session.doors[id] = true
	end
end

local function deepEqual(a: any, b: any): boolean
	if type(a) ~= type(b) then
		return false
	end
	if type(a) ~= "table" then
		return a == b or (a ~= a and b ~= b)
	end
	for k, v in a do
		if not deepEqual(v, b[k]) then
			return false
		end
	end
	for k in b do
		if a[k] == nil then
			return false
		end
	end
	return true
end

-- What a RemoteEvent carries intact: strings, finite numbers, booleans, and
-- tables that are either arrays or string-keyed.
local function assertPlain(value: any, path: string)
	local t = type(value)
	if t == "number" then
		assert(value == value and value ~= math.huge and value ~= -math.huge, path .. " not finite")
	elseif t == "table" then
		local n = #value
		for k, v in value do
			if type(k) == "number" then
				assert(k >= 1 and k <= n and k % 1 == 0, path .. " sparse array")
			else
				assert(type(k) == "string" and n == 0, path .. " mixed table")
			end
			assertPlain(v, `{path}.{k}`)
		end
	else
		assert(t == "string" or t == "boolean", `{path} is a {t}`)
	end
end

local HOSTILE: { any } =
	{ NAN, math.huge, -math.huge, {}, { 1 }, true, "", string.rep("x", 100000), -1, 1.5 }

-- Method -> a builder of hostile argument lists.
local BAD_ARGS: { [string]: { { any } } } = {
	Buy = {
		{},
		{ "rendement" },
		{ "rendement", NAN },
		{ "rendement", 1.5 },
		{ "rendement", 0 },
		{ "rendement", QuaisTuning.Registre.rendement.maxLevel + 1 },
		{ "nope", 1 },
		{ 1, 1 },
		{ {}, {} },
	},
	BuyNode = {},
	CollectCrate = {},
	SetAutoRoll = { {}, { "true" }, { 1 }, { NAN } },
	EquipTitle = {},
	UnequipTitle = {},
}
for _, method in { "BuyNode", "CollectCrate", "EquipTitle", "UnequipTitle", "BuyDoor" } do
	local list = { {} }
	for _, value in HOSTILE do
		table.insert(list, { value })
	end
	BAD_ARGS[method] = list
end
table.insert(BAD_ARGS.BuyNode, { "nope" })
table.insert(BAD_ARGS.EquipTitle, { "nope" })
table.insert(BAD_ARGS.CollectCrate, { 0 })
table.insert(BAD_ARGS.BuyDoor, { "grenier" })
BAD_ARGS.Teleport = table.clone(BAD_ARGS.BuyDoor)
BAD_ARGS.SetTitleLuck =
	{ {}, { NAN }, { math.huge }, { -math.huge }, { "2" }, { true }, { {} }, { { 2 } } }
BAD_ARGS.BuyMerchant = { {}, { "nope" }, { "" }, { 1 }, { NAN }, { true }, { {} }, { "__index" } }

return {
	["advance: dt above 1 s is split, broken dt does nothing, long gaps capped"] = function()
		local ctx = newContext()
		local manual = QuaisSession.new()
		ctx.session.state.registre.rendement = 5
		manual.state.registre.rendement = 5
		QuaisServerLogic.advance(ctx.session, 3.5, newRng(9))
		for _, d in { 1, 1, 1, 0.5 } do
			QuaisSession.tick(manual, d, newRng(9))
		end
		assert(deepEqual(ctx.session.money, manual.money), "3.5 s = 1 + 1 + 1 + 0.5")

		local before = table.clone(ctx.session.money)
		for _, bad in { NAN, -1, 0, math.huge, -math.huge, "2" } :: { any } do
			QuaisServerLogic.advance(ctx.session, bad, newRng(1))
		end
		assert(deepEqual(ctx.session.money, before))

		local capped = QuaisSession.new()
		local exact = QuaisSession.new()
		QuaisServerLogic.advance(capped, 1e9, newRng(1))
		QuaisServerLogic.advance(exact, Server.maxCatchUp, newRng(1))
		assert(deepEqual(capped.money, exact.money), "a huge dt counts as maxCatchUp")
	end,

	["syncRoom: the real registre room counts only once its grille is bought"] = function()
		local s = QuaisSession.new()
		-- a player inside the workshop behind the grille (Studio place)
		local inWorkshop = { x = 5024.5, y = 192.2, z = -142.8 }
		local landing = assert(QuaisWorld.landing("registre"))
		s.stairs = QuaisSession.roomUnlockStairs("registre") :: number
		-- the grille is shut but the player somehow stands in the room: walking
		QuaisServerLogic.syncRoom(s, inWorkshop)
		assert(s.room == nil, "a shut grille gives no registre")
		-- the grille is bought (the tower's BuyDoor): the same spot is the room
		assert(QuaisServerLogic.towerAction(s, "BuyDoor") == false, "no money yet")
		s.money = BigNum.new(QuaisTuning.Doors.registre)
		assert(QuaisServerLogic.towerAction(s, "BuyDoor"))
		QuaisServerLogic.syncRoom(s, inWorkshop)
		assert(s.room == "registre")
		-- out through the grille onto the landing: walking again
		QuaisServerLogic.syncRoom(s, landing)
		assert(s.room == nil, "the landing is in front of the grille, in no room")
		-- the entry spot of the registre is in the room too
		QuaisServerLogic.syncRoom(s, QuaisWorld.roomEntry("registre"))
		assert(s.room == "registre")
	end,

	["syncRoom: the world decides the room, a locked room gives walking"] = function()
		local s = QuaisSession.new()
		QuaisServerLogic.syncRoom(s, standIn("registre"))
		assert(s.room == nil, "the registre is locked at stair 0")
		s.stairs = QuaisSession.roomUnlockStairs("registre") :: number
		QuaisServerLogic.syncRoom(s, standIn("registre"))
		assert(s.room == nil, "the registre door is shut")
		s.doors.registre = true
		QuaisServerLogic.syncRoom(s, standIn("registre"))
		assert(s.room == "registre")
		QuaisServerLogic.syncRoom(s, standIn("den"))
		assert(s.room == nil, "the Smugglers' Den is locked at the registre's stair")
		s.stairs = QuaisSession.roomUnlockStairs("den") :: number
		s.doors.den = true
		QuaisServerLogic.syncRoom(s, standIn("den"))
		assert(s.room == "den")
		QuaisServerLogic.syncRoom(s, QuaisWorld.landing("caisses"))
		assert(s.room == nil, "on the tower's stairs")
		QuaisServerLogic.syncRoom(s, standIn("den"))
		QuaisServerLogic.syncRoom(s, nil)
		assert(s.room == nil, "no character")
		QuaisServerLogic.syncRoom(s, { x = NAN, y = NAN, z = NAN })
		assert(s.room == nil)
	end,

	["syncRoom: staying in the room keeps the crates; leaving the boss loses the fight"] = function()
		local ctx = newContext()
		rich(ctx)
		local pos = standIn("caisses")
		QuaisServerLogic.step(ctx, 4, pos)
		local n = #ctx.session.crates
		assert(n > 0)
		QuaisServerLogic.step(ctx, 0.01, standIn("caisses", 5, 5))
		assert(#ctx.session.crates >= n, "moving inside the room keeps the crates")

		QuaisServerLogic.syncRoom(ctx.session, standIn("boss"))
		assert(QuaisSession.startBoss(ctx.session))
		QuaisServerLogic.syncRoom(ctx.session, standIn("titres"))
		assert(ctx.session.fight == nil and ctx.session.restartIn > 0)
	end,

	["syncCrates: a position per alive crate, stable, dropped when gone"] = function()
		local positions: { [number]: Pos } = {}
		local rng = newRng(4)
		local crates = { { id = 1, golden = false }, { id = 2, golden = true } }
		QuaisServerLogic.syncCrates(positions, crates, rng)
		local p1, p2 = positions[1], positions[2]
		assert(p1 and p2)
		for _, p in { p1, p2 } do
			local found = QuaisWorld.roomAt(p)
			assert(found and found.id == "caisses")
		end
		QuaisServerLogic.syncCrates(positions, { crates[2], { id = 3, golden = false } }, rng)
		assert(positions[1] == nil, "a picked crate loses its position")
		assert(positions[2] == p2, "a crate does not move")
		assert(positions[3] ~= nil)
		QuaisServerLogic.syncCrates(positions, {}, rng)
		assert(next(positions) == nil)
	end,

	["updateBoss: an attack every interval, landing after its telegraph"] = function()
		local boss = QuaisServerLogic.newBoss()
		local rng = newRng(3)
		local pos = standIn("boss", 10, 10)
		assert(QuaisServerLogic.updateBoss(boss, 10, false, rng, pos) == 0)
		assert(#boss.attacks == 0)
		assert(QuaisServerLogic.updateBoss(boss, Boss.attackInterval - 0.1, true, rng, pos) == 0)
		assert(#boss.attacks == 0, "nothing before the first interval")
		assert(QuaisServerLogic.updateBoss(boss, 0.1, true, rng, pos) == 0)
		assert(#boss.attacks == 1)
		assert(math.abs(boss.attacks[1].landsIn - Boss.telegraph) < 1e-9)
		assert(QuaisServerLogic.updateBoss(boss, Boss.telegraph - 0.1, true, rng, pos) == 0)
		assert(#boss.attacks == 1, "still telegraphing")
		-- a player standing still where it was aimed is hit
		assert(QuaisServerLogic.updateBoss(boss, 0.1, true, rng, pos) == 1)
		assert(#boss.attacks == 0)
	end,

	["updateBoss: a dodged attack does not touch; the end of the fight clears"] = function()
		local boss = QuaisServerLogic.newBoss()
		local rng = newRng(3)
		QuaisServerLogic.updateBoss(boss, Boss.attackInterval, true, rng, standIn("boss", -20, -20))
		assert(#boss.attacks == 1)
		-- far from anything aimed at (-20, -20): the far corner
		local touches =
			QuaisServerLogic.updateBoss(boss, Boss.telegraph, true, rng, standIn("boss", 28, 28))
		assert(touches == 0, "dodged")
		QuaisServerLogic.updateBoss(boss, Boss.attackInterval, true, rng, standIn("boss"))
		assert(#boss.attacks == 1)
		assert(QuaisServerLogic.updateBoss(boss, 5, false, rng, standIn("boss")) == 0)
		assert(#boss.attacks == 0, "no fight, no attack")
		-- no character: nothing to touch
		QuaisServerLogic.updateBoss(boss, Boss.attackInterval, true, rng, nil)
		assert(QuaisServerLogic.updateBoss(boss, Boss.telegraph, true, rng, nil) == 0)
	end,

	["step: a player who never dodges loses the fight, with a notice"] = function()
		local ctx = newContext()
		rich(ctx)
		local pos = nearBoss(-8, 0)
		QuaisServerLogic.step(ctx, 0.1, pos)
		assert(ctx.session.room == "boss")
		local ok = QuaisServerLogic.request(ctx, 1, pos, "StartBoss")
		assert(ok)
		QuaisServerLogic.drainNotices(ctx)
		local lost = false
		for _ = 1, 100 do
			QuaisServerLogic.step(ctx, 0.5, pos)
			for _, notice in QuaisServerLogic.drainNotices(ctx) do
				if notice.kind == "boss_lost" then
					lost = true
				end
			end
			if lost then
				break
			end
		end
		assert(lost, "three touches lose the fight")
		assert(ctx.session.fight == nil and not ctx.session.bossDefeated)
		assert(#ctx.boss.attacks == 0)
	end,

	["notices: a new title, a won fight"] = function()
		local ctx = newContext()
		rich(ctx)
		QuaisServerLogic.step(ctx, 0.1, standIn("titres"))
		assert(#QuaisServerLogic.drainNotices(ctx) == 0)
		local ok, _, titles = QuaisServerLogic.request(ctx, 1, standIn("titres"), "RollTitle")
		-- one title a roll (rule 32): a list of one id
		assert(ok and type(titles) == "table" and #titles == 1 and type(titles[1]) == "string")
		local title = titles[1]
		local notices = QuaisServerLogic.drainNotices(ctx)
		assert(#notices == 1 and notices[1].kind == "title" and notices[1].id == title)
		assert(#QuaisServerLogic.drainNotices(ctx) == 0, "said once")

		local pos = nearBoss(-8, 0)
		QuaisServerLogic.step(ctx, 0.1, pos)
		assert(QuaisServerLogic.request(ctx, 2, pos, "StartBoss"))
		local fight = assert(ctx.session.fight)
		fight.hp = BigNum.new(1)
		assert(QuaisServerLogic.request(ctx, 3, pos, "BossHit"))
		local won = QuaisServerLogic.drainNotices(ctx)
		assert(#won == 1 and won[1].kind == "boss_won")
	end,

	["step: a snapshot is due five times a second"] = function()
		local ctx = newContext()
		local due = 0
		for _ = 1, 100 do
			if QuaisServerLogic.step(ctx, 0.01, standIn("registre")) then
				due += 1
			end
		end
		assert(due == math.floor(1 / Server.snapshotInterval), `{due} snapshots in 1 s`)
	end,

	["request: the burst passes, then rate_limited, and time refills"] = function()
		local ctx = newContext()
		local pos = standIn("registre")
		local refused = 0
		for _ = 1, Server.requestBurst + 10 do
			local ok, reason = QuaisServerLogic.request(ctx, 5, pos, "BuyStair")
			if not ok and reason == "rate_limited" then
				refused += 1
			end
		end
		assert(refused == 10, `{refused} refused`)
		local _, reason = QuaisServerLogic.request(ctx, 6, pos, "BuyStair")
		assert(reason ~= "rate_limited")
	end,

	["request: hostile arguments are bad_request and change nothing"] = function()
		local ctx = newContext()
		rich(ctx)
		local pos = standIn("caisses")
		QuaisServerLogic.step(ctx, 3, pos)
		local before = QuaisSession.snapshot(ctx.session)
		local now = 0
		for method, lists in BAD_ARGS do
			for _, args in lists do
				now += 1
				local ok, reason =
					QuaisServerLogic.request(ctx, now, pos, method, table.unpack(args))
				assert(not ok and reason == "bad_request", `{method} {#args} args: {reason}`)
			end
		end
		for _, method in { "Nope", "", "request", "__index" } do
			now += 1
			local ok, reason = QuaisServerLogic.request(ctx, now, pos, method)
			assert(not ok and reason == "bad_request", method)
		end
		local ok, reason = QuaisServerLogic.request(ctx, now + 1, pos, {} :: any)
		assert(not ok and reason == "bad_request")
		assert(deepEqual(before, QuaisSession.snapshot(ctx.session)), "nothing changed")
	end,

	["request: the session's answer comes back unchanged"] = function()
		local ctx = newContext()
		ctx.session.stairs = QuaisSession.roomUnlockStairs("registre") :: number
		ctx.session.doors.registre = true
		local pos = standIn("registre")
		QuaisServerLogic.syncRoom(ctx.session, pos)
		local ok, reason = QuaisServerLogic.request(ctx, 1, pos, "BuyStair")
		assert(not ok and reason == "not_enough_money")
		ok, reason = QuaisServerLogic.request(ctx, 2, pos, "Buy", "valeur", 1)
		assert(not ok and reason == "wrong_room")
		ok, reason = QuaisServerLogic.request(ctx, 3, pos, "EquipTitle", "docker")
		assert(not ok and reason == "not_owned")
		ok, reason = QuaisServerLogic.request(ctx, 4, pos, "SetAutoRoll", true)
		assert(ok and reason == nil and ctx.session.autoRoll)
		ok, reason = QuaisServerLogic.request(ctx, 5, pos, "StartBoss")
		assert(not ok and reason == "wrong_room")
		ok, reason = QuaisServerLogic.request(ctx, 6, pos, "BossHit")
		assert(not ok and reason == "not_fighting")
		ok, reason = QuaisServerLogic.request(ctx, 7, pos, "CollectCrate", 1)
		assert(not ok and reason == "wrong_room")
		ctx.session.money = BigNum.new(1e6)
		ok, reason = QuaisServerLogic.request(ctx, 8, pos, "Buy", "rendement", 1)
		assert(ok and ctx.session.state.registre.rendement == 1, tostring(reason))
		ok, reason = QuaisServerLogic.request(ctx, 9, pos, "Buy", "rendement", 1)
		assert(not ok and reason == "stale_level", "a repeated buy pays once")
	end,

	["request: a crate is collected only from within the pickup range"] = function()
		local ctx = newContext()
		rich(ctx)
		local pos = standIn("caisses")
		QuaisServerLogic.step(ctx, 3, pos)
		local crate = assert(ctx.session.crates[1])
		local at = assert(ctx.crates[crate.id])
		local range = QuaisServerLogic.pickupRange(ctx.session)
		assert(range == QuaisTuning.Caisses.basePickupRange)
		-- a point in the room farther than the range from the crate
		local far = standIn("caisses", if at.x > room("caisses").center.x then -25 else 25, 0)
		assert(not QuaisWorld.within(far, at, range))
		local ok, reason = QuaisServerLogic.request(ctx, 1, far, "CollectCrate", crate.id)
		assert(not ok and reason == "too_far")
		ok, reason = QuaisServerLogic.request(ctx, 2, nil, "CollectCrate", crate.id)
		assert(not ok, "no character")
		local jetons = ctx.session.jetons
		local near = { x = at.x, y = at.y + 1.5, z = at.z + 2 }
		ok, reason = QuaisServerLogic.request(ctx, 3, near, "CollectCrate", crate.id)
		assert(ok and reason == nil, tostring(reason))
		assert(ctx.session.jetons > jetons)
		ok, reason = QuaisServerLogic.request(ctx, 4, near, "CollectCrate", crate.id)
		assert(not ok and reason == "no_crate", "a crate pays once")
	end,

	["request: a crate the server has not placed cannot be collected"] = function()
		local ctx = newContext()
		rich(ctx)
		local pos = standIn("caisses")
		QuaisServerLogic.step(ctx, 0.1, pos)
		-- a crate spawned without a server position (never happens through step)
		table.insert(ctx.session.crates, { id = 999, golden = false })
		local ok, reason = QuaisServerLogic.request(ctx, 1, pos, "CollectCrate", 999)
		assert(not ok and reason == "too_far")
	end,

	["request: a tree node is bought standing on its tile"] = function()
		local ctx = newContext()
		rich(ctx)
		local tile = assert(QuaisWorld.treeTile("depart_argent"))
		local onTile = { x = tile.center.x, y = room("arbre").floorY + 3, z = tile.center.z }
		-- a back corner of the room, far from the start plate by the door
		local corner = standIn("arbre", 20, -28)
		QuaisServerLogic.step(ctx, 0.1, corner)
		assert(ctx.session.room == "arbre")
		local ok, reason = QuaisServerLogic.request(ctx, 1, corner, "BuyNode", "depart_argent")
		assert(not ok and reason == "too_far")
		ok, reason = QuaisServerLogic.request(ctx, 2, nil, "BuyNode", "depart_argent")
		assert(not ok and reason == "too_far")
		ok, reason = QuaisServerLogic.request(ctx, 3, onTile, "BuyNode", "depart_argent")
		assert(ok, tostring(reason))
		assert(ctx.session.state.arbre.depart_argent)
		-- outside the arbre the session answers first
		QuaisServerLogic.step(ctx, 0.1, standIn("registre"))
		ok, reason = QuaisServerLogic.request(ctx, 4, onTile, "BuyNode", "plus_argent_2")
		assert(not ok and reason == "wrong_room")
	end,

	["request: the pickup range grows with the tree"] = function()
		local s = QuaisSession.new()
		s.state.arbre.portee_ramassage_1 = true
		assert(QuaisServerLogic.pickupRange(s) == QuaisTuning.Caisses.basePickupRange + 1.5)
	end,

	["request: a sword hit needs the boss within reach"] = function()
		local ctx = newContext()
		rich(ctx)
		local far = standIn("boss", 15, 15)
		QuaisServerLogic.step(ctx, 0.1, far)
		assert(QuaisServerLogic.request(ctx, 1, far, "StartBoss"))
		local ok, reason = QuaisServerLogic.request(ctx, 2, far, "BossHit")
		assert(not ok and reason == "too_far")
		ok, reason = QuaisServerLogic.request(ctx, 3, nil, "BossHit")
		assert(not ok and reason == "too_far")
		local near = nearBoss(-8, 0)
		assert(QuaisWorld.within(near, QuaisWorld.bossCenter(), Boss.hitRange))
		ok, reason = QuaisServerLogic.request(ctx, 4, near, "BossHit")
		assert(ok, tostring(reason))
		ok, reason = QuaisServerLogic.request(ctx, 5, near, "BossHit")
		assert(not ok and reason == "cooldown")
	end,

	["request: a bug answers error instead of throwing"] = function()
		local ctx = newContext()
		ctx.session = {} :: any
		local ok, reason = QuaisServerLogic.request(ctx, 1, nil, "BuyStair")
		assert(not ok and reason == "error")
	end,

	["snapshot: the session's snapshot plus a plain world table"] = function()
		local ctx = newContext()
		rich(ctx)
		local pos = standIn("caisses")
		QuaisServerLogic.step(ctx, 3, pos)
		local snap = QuaisServerLogic.snapshot(ctx, pos)
		assertPlain(snap, "snapshot")
		assert(snap.room == "caisses" and snap.stairs.count == QuaisSession.TOTAL_STAIRS)
		local world = snap.world
		assert(world.inZone == true)
		assert(#world.crates == #ctx.session.crates and #world.crates > 0)
		for _, c in world.crates do
			local at = ctx.crates[c.id]
			assert(at.x == c.x and at.y == c.y and at.z == c.z and type(c.golden) == "boolean")
		end
		assert(#world.attacks == 0)

		local bossPos = nearBoss(-8, 0)
		QuaisServerLogic.step(ctx, 0.1, bossPos)
		assert(QuaisServerLogic.request(ctx, 1, bossPos, "StartBoss"))
		for _ = 1, 3 do
			QuaisServerLogic.step(ctx, Boss.attackInterval, standIn("boss", -15, -15))
		end
		local snap2 = QuaisServerLogic.snapshot(ctx, bossPos)
		assertPlain(snap2, "snapshot")
		assert(#snap2.world.attacks >= 1)
		for _, a in snap2.world.attacks do
			assert(type(a.id) == "number" and type(a.x) == "number" and type(a.z) == "number")
			assert(a.landsIn >= 0 and a.landsIn <= Boss.telegraph)
			if a.shape == "circle" then
				assert(a.radius == Boss.circleRadius)
			else
				assert(
					a.shape == "rect" and a.sizeX == Boss.rectSize.x and a.sizeZ == Boss.rectSize.z
				)
				assert(type(a.yaw) == "number")
			end
		end
		local outside = QuaisServerLogic.snapshot(ctx, nil)
		assert(outside.world.inZone == false)
	end,

	["walk speed: 16 x the Registre vitesse multiplier"] = function()
		local s = QuaisSession.new()
		assert(QuaisServerLogic.walkSpeed(s) == Server.baseWalkSpeed)
		s.state.registre.vitesse = QuaisTuning.Registre.vitesse.maxLevel
		assert(QuaisServerLogic.walkSpeed(s) == Server.baseWalkSpeed * Registre.speedMultiplier(10))
		assert(QuaisServerLogic.walkSpeed(s) == 2 * Server.baseWalkSpeed, "x2 cap")
	end,

	["walk speed is rewritten only when it really differs (float32 property)"] = function()
		local s = QuaisSession.new()
		s.state.registre.vitesse = 1
		local want = QuaisServerLogic.walkSpeed(s) -- 16 x 1.1, not a float32 value
		-- what Humanoid.WalkSpeed reads back after being set to `want`
		local stored = string.unpack("<f", string.pack("<f", want))
		assert(stored ~= want, "the test needs a value float32 cannot hold")
		assert(not QuaisServerLogic.walkSpeedNeedsSet(stored, want))
		assert(not QuaisServerLogic.walkSpeedNeedsSet(want, want))
		assert(QuaisServerLogic.walkSpeedNeedsSet(16, want))
		assert(QuaisServerLogic.walkSpeedNeedsSet(0 / 0, want), "a broken value is reset")
		assert(QuaisServerLogic.walkSpeedNeedsSet(100, want), "a changed value is reset")
	end,

	["every client method is listed"] = function()
		local expected = {
			"BuyStair",
			"Buy",
			"BuyMax",
			"BuyNode",
			"CollectCrate",
			"RollTitle",
			"SetAutoRoll",
			"EquipTitle",
			"UnequipTitle",
			"StartBoss",
			"BossHit",
			"BuyDoor",
			"Teleport",
			"Ready",
			"Rebirth",
			"SetTitleLuck",
			"BuyMerchant",
		}
		assert(#QuaisServerLogic.METHODS == #expected)
		for i, name in expected do
			assert(QuaisServerLogic.METHODS[i] == name)
		end
	end,

	-- rebirth -----------------------------------------------------------------
	["rebirth: only standing in the rebirth room, with a character"] = function()
		local ctx = newContext()
		rich(ctx)
		ctx.session.bossDefeated = true
		local before = QuaisSession.snapshot(ctx.session)
		local ok, reason = QuaisServerLogic.rebirth(ctx, 1, nil)
		assert(not ok and reason == "no_character", tostring(reason))
		ok, reason = QuaisServerLogic.rebirth(ctx, 2, QuaisWorld.bossCenter())
		assert(not ok and reason == "too_far", tostring(reason))
		ok, reason = QuaisServerLogic.rebirth(ctx, 3, assert(QuaisWorld.landing("boss")))
		assert(not ok and reason == "too_far", tostring(reason))
		assert(deepEqual(before, QuaisSession.snapshot(ctx.session)), "nothing changed")
		assert((ctx.session.state.rebirths or 0) == 0)
	end,

	["rebirth: in the room, the session's rules: the boss first, then the money"] = function()
		local ctx = newContext()
		local spot = QuaisWorld.rebirthSpot()
		ctx.session.money = BigNum.new(QuaisTuning.Rebirth.price * 10)
		local ok, reason = QuaisServerLogic.rebirth(ctx, 1, spot)
		assert(not ok and reason == "boss", tostring(reason))
		ctx.session.bossDefeated = true
		ctx.session.money = BigNum.new(QuaisTuning.Rebirth.price / 2)
		ok, reason = QuaisServerLogic.rebirth(ctx, 2, spot)
		assert(not ok and reason == "not_enough_money", tostring(reason))
		assert(math.abs(BigNum.toNumber(ctx.session.money) - QuaisTuning.Rebirth.price / 2) < 1e-3)
	end,

	["rebirth: a double click resets once and pays once; the world of the run is cleared"] = function()
		local ctx = newContext()
		rich(ctx)
		local s = ctx.session
		s.bossDefeated = true
		s.ownedTitles = { "t1" }
		-- a crate and a boss attack of the old run
		QuaisServerLogic.step(ctx, 3, standIn("caisses"))
		assert(next(ctx.crates) ~= nil, "a crate is out")
		ctx.boss.attacks = { { attack = {} :: any, landsIn = 1 } }
		local spot = QuaisWorld.rebirthSpot()
		local ok, reason = QuaisServerLogic.rebirth(ctx, 10, spot)
		assert(ok and reason == nil, tostring(reason))
		assert(s.state.rebirths == 1 and s.stairs == 0 and BigNum.toNumber(s.money) == 0)
		assert(deepEqual(s.ownedTitles, { "t1" }), "the titles stay")
		assert(next(ctx.crates) == nil and #ctx.boss.attacks == 0, "the old run's world is gone")
		-- the second click of a double click
		ok, reason = QuaisServerLogic.rebirth(ctx, 10.1, spot)
		assert(not ok and reason == "boss", tostring(reason))
		assert(s.state.rebirths == 1, "one rebirth")
		-- the snapshot after it: walking, nothing owned, the count told
		local snap = QuaisServerLogic.snapshot(ctx, spot)
		assert(snap.rebirth.count == 1 and snap.rebirth.doorOpen == true)
		assert(snap.world.inZone == true)
	end,

	["rebirth: the same rate limit as the other methods; through request too"] = function()
		local ctx = newContext()
		for _ = 1, Server.requestBurst do
			QuaisServerLogic.request(ctx, 5, nil, "BuyStair")
		end
		local ok, reason = QuaisServerLogic.rebirth(ctx, 5, QuaisWorld.rebirthSpot())
		assert(not ok and reason == "rate_limited", tostring(reason))
		local ctx2 = newContext()
		ok, reason = QuaisServerLogic.request(ctx2, 1, QuaisWorld.rebirthSpot(), "Rebirth")
		assert(not ok and reason == "boss", tostring(reason))
		ok, reason = QuaisServerLogic.request(ctx2, 2, QuaisWorld.rebirthSpot(), "Rebirth", "x")
		assert(not ok and reason == "bad_request", "no argument")
	end,

	-- doors through the client methods ----------------------------------------
	["request BuyDoor: the session's door rules, paid once"] = function()
		local ctx = newContext()
		local pos = standIn("registre")
		local ok, reason = QuaisServerLogic.request(ctx, 1, pos, "BuyDoor", "registre")
		assert(not ok and reason == "locked", tostring(reason))
		ctx.session.stairs = QuaisSession.roomUnlockStairs("registre") :: number
		ok, reason = QuaisServerLogic.request(ctx, 2, pos, "BuyDoor", "registre")
		assert(not ok and reason == "not_enough_money", tostring(reason))
		ctx.session.money = BigNum.new(QuaisTuning.Doors.registre)
		ok, reason = QuaisServerLogic.request(ctx, 3, pos, "BuyDoor", "registre")
		assert(ok, tostring(reason))
		assert(BigNum.isZero(ctx.session.money) and ctx.session.doors.registre)
		ok = QuaisServerLogic.request(ctx, 4, pos, "BuyDoor", "registre")
		assert(ok, "an open door answers yes")
		QuaisServerLogic.step(ctx, 0.01, pos)
		assert(ctx.session.room == "registre", "the room follows the door")
	end,

	-- landings, room doors and teleports ----------------------------------------
	["Teleport: refused with a closed door, accepted with an open one"] = function()
		local ctx = newContext()
		local pos = standIn("registre")
		ctx.session.stairs = QuaisSession.roomUnlockStairs("den") :: number
		local ok, reason, target = QuaisServerLogic.request(ctx, 1, pos, "Teleport", "den")
		assert(not ok and reason == "locked" and target == nil, tostring(reason))
		ctx.session.doors.den = true
		ok, reason, target = QuaisServerLogic.request(ctx, 2, pos, "Teleport", "den")
		assert(ok and reason == nil, tostring(reason))
		local landing = assert(QuaisWorld.landing("den"))
		assert(target and target.x == landing.x and target.y == landing.y and target.z == landing.z)
		-- the landing is on the tower: no room, but the zone
		QuaisServerLogic.step(ctx, 0.01, target)
		assert(ctx.session.room == nil)
		ok, reason = QuaisServerLogic.request(ctx, 3, nil, "Teleport", "den")
		assert(not ok and reason == "no_character", tostring(reason))
	end,

	["Teleport follows snapshot.teleport for every room and state"] = function()
		local ctx = newContext()
		local s = ctx.session
		local pos = standIn("registre")
		local now = 0
		-- door open without its steps cannot happen through the rules, but the
		-- method and the snapshot must still agree on it
		for _, stairs in { 0, 49, 50, 170 } do
			for _, open in { false, true } do
				s.stairs = stairs
				for _, id in QuaisRequests.ROOMS do
					s.doors[id] = open
				end
				local snap = QuaisSession.snapshot(s)
				for _, id in QuaisRequests.ROOMS do
					now += 1
					local ok, reason = QuaisServerLogic.request(ctx, now, pos, "Teleport", id)
					assert(ok == snap.teleport[id], `{id} at {stairs}, door {open}`)
					assert(ok or reason == "locked", tostring(reason))
				end
			end
		end
	end,

	["Teleport: refused mid boss fight, and the fight goes on"] = function()
		local ctx = newContext()
		rich(ctx)
		local pos = nearBoss(-8, 0)
		QuaisServerLogic.step(ctx, 0.1, pos)
		assert(QuaisServerLogic.request(ctx, 1, pos, "StartBoss"))
		local ok, reason, target = QuaisServerLogic.request(ctx, 2, pos, "Teleport", "registre")
		assert(not ok and reason == "fighting" and target == nil, tostring(reason))
		assert(ctx.session.fight ~= nil)
	end,

	["door touch: the titres and boss doors are bought once and walked through, never a move"] = function()
		for _, id in { "titres", "boss" } do
			local ctx = newContext()
			local s = ctx.session
			local at = atDoor(id)
			s.stairs = QuaisSession.roomUnlockStairs(id) :: number
			s.money = BigNum.new((QuaisTuning.Doors :: any)[id] + 50)
			local ok, reason, target = QuaisServerLogic.touchDoor(ctx, 1, at, id)
			assert(ok and reason == nil and target == nil, `{id}: {reason}`)
			assert(s.doors[id] and math.abs(BigNum.toNumber(s.money) - 50) < 1e-6, `{id}: bought`)
			assert(#QuaisServerLogic.drainNotices(ctx) == 0, "no notice on success")
			-- on foot: still on the landing, in no room, then walks in
			QuaisServerLogic.step(ctx, 0.01, QuaisWorld.landing(id))
			assert(s.room == nil, `{id}: the landing is no room`)
			QuaisServerLogic.step(ctx, 0.01, assert(QuaisWorld.roomEntry(id)))
			assert(s.room == id, `{id}: walked in through the open door`)
			-- through the open door again: nothing more to pay, no move
			ok, reason, target = QuaisServerLogic.touchDoor(ctx, 3, at, id)
			assert(ok and target == nil, tostring(reason))
			assert(math.abs(BigNum.toNumber(s.money) - 50) < 1e-6, `{id}: bought once`)
		end
	end,

	["door touch: the Smugglers' Den door is bought and walked through, never a move"] = function()
		local ctx = newContext()
		local s = ctx.session
		local at = atDoor("den")
		s.stairs = QuaisSession.roomUnlockStairs("den") :: number
		s.money = BigNum.new(QuaisTuning.Doors.den + 50)
		local ok, reason, target = QuaisServerLogic.touchDoor(ctx, 1, at, "den")
		assert(ok and reason == nil and target == nil, "no teleport: " .. tostring(reason))
		assert(s.doors.den and math.abs(BigNum.toNumber(s.money) - 50) < 1e-6, "door bought")
		assert(#QuaisServerLogic.drainNotices(ctx) == 0, "no notice on success")
		-- on foot: the character is still on the landing, in no room, then walks in
		QuaisServerLogic.step(ctx, 0.01, QuaisWorld.landing("den"))
		assert(s.room == nil, "the landing is no room")
		QuaisServerLogic.step(ctx, 0.01, assert(QuaisWorld.roomEntry("den")))
		assert(s.room == "den", "walked in through the open door")
		-- the open door answers again without a move or a second payment
		ok, reason, target = QuaisServerLogic.touchDoor(ctx, 3, at, "den")
		assert(ok and target == nil, tostring(reason))
		assert(math.abs(BigNum.toNumber(s.money) - 50) < 1e-6, "bought once")
	end,

	["step: standing on the den's square strikes, off it does not, and leaving resets"] = function()
		local ctx = newContext()
		local s = ctx.session
		s.stairs = QuaisSession.roomUnlockStairs("den") :: number
		s.doors.den = true
		local onSquare = standIn("den")
		local c = onSquare
		-- 1 stud outside the square's +x edge (32 wide, at the floor's centre)
		local sq = assert(QuaisWorld.strikeSquare("den"))
		assert(sq.size.x == 32, "the den's square is 32 wide")
		local off = { x = sq.center.x + sq.size.x / 2 + 1, y = c.y, z = c.z }
		assert(QuaisWorld.roomAt(off) and (QuaisWorld.roomAt(off) :: any).id == "den")
		QuaisServerLogic.step(ctx, 0.01, off)
		assert(s.room == "den" and not s.striking, "in the den, off the square")
		QuaisServerLogic.step(ctx, 0.01, onSquare)
		assert(s.striking, "on the square")
		assert(ctx.session.strikeClock > 0, "the strike clock runs")
		QuaisServerLogic.step(ctx, 0.01, off)
		assert(not s.striking and s.strikeClock == 0, "stepping off stops and resets")
		QuaisServerLogic.step(ctx, 0.01, onSquare)
		QuaisServerLogic.step(ctx, 0.01, nil)
		assert(not s.striking and s.room == nil, "no character: no strike")
		-- the square without the door open (a locked room gives walking): no strike
		local locked = newContext()
		QuaisServerLogic.step(locked, 0.01, onSquare)
		assert(locked.session.room == nil and not locked.session.striking)
	end,

	["door touch: the registre's door is bought and walked through, no move"] = function()
		local ctx = newContext()
		local s = ctx.session
		local at = atDoor("registre")
		s.stairs = QuaisSession.roomUnlockStairs("registre") :: number
		s.money = BigNum.new(QuaisTuning.Doors.registre + 50)
		local ok, reason, target = QuaisServerLogic.touchDoor(ctx, 1, at, "registre")
		assert(ok and reason == nil and target == nil, tostring(reason))
		assert(s.doors.registre, "door bought")
		assert(math.abs(BigNum.toNumber(s.money) - 50) < 1e-6, "paid once")
		ok, reason, target = QuaisServerLogic.touchDoor(ctx, 3, at, "registre")
		assert(ok and target == nil, "open: walked through, never moved")
		assert(math.abs(BigNum.toNumber(s.money) - 50) < 1e-6, "paid once")
		-- no room has an exit prompt any more: nothing answers one
		assert((QuaisServerLogic :: any).exitRoom == nil, "an exit prompt rule is left")
		assert(#QuaisServerLogic.drainNotices(ctx) == 0)
	end,

	["door touch: refused before its landing is bought, or when poor, in English"] = function()
		local ctx = newContext()
		local s = ctx.session
		s.money = BigNum.new(1e9)
		s.stairs = (QuaisSession.roomUnlockStairs("caisses") :: number) - 1 -- the landing missing
		local ok, reason, target = QuaisServerLogic.touchDoor(ctx, 1, atDoor("caisses"), "caisses")
		assert(not ok and reason == "locked" and target == nil, tostring(reason))
		assert(not s.doors.caisses and BigNum.toNumber(s.money) == 1e9, "nothing paid")
		local notices = QuaisServerLogic.drainNotices(ctx)
		assert(#notices == 1, `{#notices} notices`)
		local n = notices[1]
		assert(n.kind == "refused" and n.id == "caisses" and n.reason == "locked")
		assert(type(n.text) == "string" and string.find(n.text :: string, "Steps missing"))

		s.stairs += 1 -- the landing bought: now only the money is missing
		s.money = BigNum.new(QuaisTuning.Doors.caisses - 1)
		ok, reason = QuaisServerLogic.touchDoor(ctx, 10, atDoor("caisses"), "caisses")
		assert(not ok and reason == "not_enough_money", tostring(reason))
		notices = QuaisServerLogic.drainNotices(ctx)
		assert(#notices == 1 and notices[1].text == "Not enough money")
		assert(not s.doors.caisses)
	end,

	["door touch: leaning on a door answers once a second, one refusal every 2 s"] = function()
		local ctx = newContext()
		local s = ctx.session
		s.stairs = QuaisSession.roomUnlockStairs("den") :: number
		s.money = BigNum.ZERO
		local at = atDoor("den")
		local refused, repeats = 0, 0
		-- 16 touches a second for 5 s, as the limbs of a walking character
		-- (a sixteenth of a second: exact in binary)
		for i = 0, 79 do
			local now = 100 + i / 16
			local ok, reason = QuaisServerLogic.touchDoor(ctx, now, at, "den")
			assert(not ok)
			if reason == "repeat" then
				repeats += 1
			else
				assert(reason == "not_enough_money", tostring(reason))
				refused += 1
			end
		end
		assert(refused == 5, `{refused} answered in 5 s`)
		assert(repeats == 75)
		local notices = QuaisServerLogic.drainNotices(ctx)
		assert(#notices == 3, `{#notices} notices in 5 s`) -- at 100, 102 and 104
		-- a repeat never touches the rate limiter: a click still goes through
		local ok, reason = QuaisServerLogic.request(ctx, 105, nil, "BuyStair")
		assert(reason ~= "rate_limited", tostring(reason))
		-- another door answers at once
		ok, reason = QuaisServerLogic.touchDoor(ctx, 105.01, atDoor("registre"), "registre")
		assert(not ok and reason ~= "repeat", tostring(reason))
	end,

	["door touch: only at the door, with a character, for a room; server bound"] = function()
		local ctx = newContext()
		ctx.session.money = BigNum.new(1e40)
		ctx.session.stairs = QuaisSession.TOTAL_STAIRS -- every door shut, all payable
		-- standing in the registre, not at the Smugglers' Den door
		local ok, reason = QuaisServerLogic.touchDoor(ctx, 1, standIn("registre"), "den")
		assert(not ok and reason == "too_far", tostring(reason))
		ok, reason = QuaisServerLogic.touchDoor(ctx, 2, nil, "den")
		assert(not ok and reason == "no_character", tostring(reason))
		ok, reason = QuaisServerLogic.touchDoor(ctx, 3, atDoor("den"), "grenier")
		assert(not ok and reason == "bad_request", tostring(reason))
		for _, bad in { 1, nil, {}, 0 / 0 } :: { any } do
			ok, reason = QuaisServerLogic.touchDoor(ctx, 4, atDoor("den"), bad)
			assert(not ok and reason == "bad_request", tostring(reason))
		end
		-- inside the titles room, not at its door
		ok, reason = QuaisServerLogic.touchDoor(ctx, 5, standIn("titres"), "titres")
		assert(not ok and reason == "too_far", tostring(reason))
		assert(not ctx.session.doors.den, "nothing bought from afar")
		assert(not ctx.session.doors.titres, "nothing bought from afar")
		QuaisServerLogic.drainNotices(ctx)
		-- doors, prompts and methods share the player's one rate limiter
		for _ = 1, Server.requestBurst + 5 do
			QuaisServerLogic.request(ctx, 10, nil, "BuyStair")
		end
		ok, reason = QuaisServerLogic.touchDoor(ctx, 10, atDoor("den"), "den")
		assert(not ok and reason == "rate_limited", tostring(reason))
		assert(not ctx.session.doors.den)
	end,

	["walking out of the boss room mid fight to its landing loses it"] = function()
		local ctx = newContext()
		rich(ctx)
		local inside = assert(QuaisWorld.roomEntry("boss"))
		QuaisServerLogic.step(ctx, 0.1, inside)
		assert(ctx.session.room == "boss")
		assert(QuaisServerLogic.request(ctx, 1, inside, "StartBoss"))
		QuaisServerLogic.drainNotices(ctx)
		local landing = assert(QuaisWorld.landing("boss"))
		QuaisServerLogic.step(ctx, 0.01, landing)
		assert(ctx.session.fight == nil and ctx.session.restartIn > 0, "the fight is lost")
		local notices = QuaisServerLogic.drainNotices(ctx)
		assert(#notices == 1 and notices[1].kind == "boss_lost")
	end,

	["snapshot: world.inZone on a landing, in a room, not at the origin"] = function()
		local ctx = newContext()
		assert(QuaisServerLogic.snapshot(ctx, QuaisWorld.landing("arbre")).world.inZone)
		assert(QuaisServerLogic.snapshot(ctx, QuaisWorld.roomEntry("arbre")).world.inZone)
		assert(not QuaisServerLogic.snapshot(ctx, { x = 0, y = 3, z = 0 }).world.inZone)
	end,

	-- the tower's own actions (the Studio stair and door scripts) ---------------
	["towerAction BuyStep: buys the next stair, English messages on refusal"] = function()
		local s = QuaisSession.new()
		local ok, message = QuaisServerLogic.towerAction(s, "BuyStep")
		assert(ok == false and message == "Not enough money", tostring(message))
		assert(s.stairs == 0)
		s.money = BigNum.new(QuaisTuning.Stairs.flights[1].start - 1)
		ok, message = QuaisServerLogic.towerAction(s, "BuyStep")
		assert(ok == false and message == "Not enough money", tostring(message))
		s.money = BigNum.new(QuaisTuning.Stairs.flights[1].start)
		ok, message = QuaisServerLogic.towerAction(s, "BuyStep")
		assert(ok == true and message == nil, tostring(message))
		assert(s.stairs == 1 and BigNum.isZero(s.money))
		s.stairs = QuaisSession.TOTAL_STAIRS
		s.money = BigNum.new(1e40)
		ok, message = QuaisServerLogic.towerAction(s, "BuyStep")
		assert(ok == false and message == "Staircase finished", tostring(message))
	end,

	["towerAction BuyDoor: the registre door, the only one the tower knows"] = function()
		local s = QuaisSession.new()
		s.money = BigNum.new(1000)
		local ok, message = QuaisServerLogic.towerAction(s, "BuyDoor")
		assert(ok == false and type(message) == "string", "locked before its landing")
		assert(not s.doors.registre)
		s.stairs = QuaisSession.roomUnlockStairs("registre") :: number
		ok, message = QuaisServerLogic.towerAction(s, "BuyDoor")
		assert(ok == true and message == nil, tostring(message))
		assert(s.doors.registre == true)
		assert(math.abs(BigNum.toNumber(s.money) - (1000 - QuaisTuning.Doors.registre)) < 1e-6)
		assert(QuaisServerLogic.towerAction(s, "BuyDoor"), "already open")
		assert(
			math.abs(BigNum.toNumber(s.money) - (1000 - QuaisTuning.Doors.registre)) < 1e-6,
			"paid once"
		)
		assert(not s.doors.den, "the tower's door is the registre's only")
		-- the tower's door takes no argument: a room sent along is ignored
		s.stairs = QuaisSession.TOTAL_STAIRS
		assert((QuaisServerLogic.towerAction :: any)(s, "BuyDoor", "den"))
		assert(not s.doors.den)

		local poor = QuaisSession.new()
		poor.stairs = QuaisSession.roomUnlockStairs("registre") :: number
		ok, message = QuaisServerLogic.towerAction(poor, "BuyDoor")
		assert(ok == false and message == "Not enough money", tostring(message))
	end,

	["towerAction: any other name is unavailable, garbage never errors"] = function()
		local s = QuaisSession.new()
		s.money = BigNum.new(1e9)
		local before = QuaisSession.snapshot(s)
		local names: { any } = {
			"Rebirth",
			"BuySword",
			"buystep",
			"",
			"BuyStair",
			1,
			0 / 0,
			{},
			{ "BuyStep" },
			true,
			string.rep("x", 100000),
		}
		for _, name in names do
			local ok, message = QuaisServerLogic.towerAction(s, name)
			assert(ok == false and message == "Unavailable", `{tostring(name)}: {message}`)
		end
		local ok, message = QuaisServerLogic.towerAction(s, nil)
		assert(ok == false and message == "Unavailable", tostring(message))
		ok, message = QuaisServerLogic.towerAction(s)
		assert(ok == false and message == "Unavailable", tostring(message))
		assert(deepEqual(before, QuaisSession.snapshot(s)), "nothing changed")
	end,

	["towerRequest: its own rate limiter, never throws"] = function()
		local ctx = newContext()
		ctx.session.money = BigNum.new(1e40)
		local refused = 0
		for _ = 1, Server.requestBurst + 10 do
			local ok, message = QuaisServerLogic.towerRequest(ctx, 5, "BuyStep")
			if not ok then
				assert(message == "Too many requests", tostring(message))
				refused += 1
			end
		end
		assert(refused == 10, `{refused} refused`)
		assert(ctx.session.stairs == Server.requestBurst)
		-- a spent tower bucket (touch-spammed BuyStep) leaves the client methods
		-- and prompts alone
		local accepted, reason = QuaisServerLogic.request(ctx, 5, nil, "BuyStair")
		assert(accepted and reason == nil, tostring(reason))
		assert(QuaisServerLogic.towerRequest(ctx, 6, "BuyStep"), "time refills")
		local ok, message = QuaisServerLogic.towerRequest(ctx, 7, { 1 } :: any)
		assert(not ok and message == "Unavailable")

		local broken = newContext()
		broken.session = {} :: any
		ok, message = QuaisServerLogic.towerRequest(broken, 1, "BuyStep")
		assert(not ok and type(message) == "string")
	end,

	["towerRequest: a spent client bucket leaves the tower actions alone"] = function()
		local ctx = newContext()
		ctx.session.money = BigNum.new(1e40)
		local limited = 0
		for _ = 1, Server.requestBurst + 5 do
			local _, reason = QuaisServerLogic.request(ctx, 5, nil, "BuyStair")
			if reason == "rate_limited" then
				limited += 1
			end
		end
		assert(limited == 5, `{limited} limited`)
		local ok, message = QuaisServerLogic.towerRequest(ctx, 5, "BuyStep")
		assert(ok and message == nil, tostring(message))
	end,

	["towerAttributes: Cash, Steps and DoorOpen from the session"] = function()
		local s = QuaisSession.new()
		local a = QuaisServerLogic.towerAttributes(s)
		assert(a.Cash == 0 and a.Steps == 0 and a.DoorOpen == false)
		s.money = BigNum.new(1234.5)
		s.stairs = 42
		s.doors.registre = true
		s.doors.den = true
		a = QuaisServerLogic.towerAttributes(s)
		assert(a.Cash == BigNum.toNumber(s.money) and a.Steps == 42 and a.DoorOpen == true)
		local count = 0
		for _ in a do
			count += 1
		end
		assert(count == 3)
	end,

	["towerAttributes: Cash covers every stair price the server would accept"] = function()
		local s = QuaisSession.new()
		for n = 1, QuaisSession.TOTAL_STAIRS do
			local price = StepConfig.price(n)
			s.money = BigNum.new(price)
			local cash = QuaisServerLogic.towerAttributes(s).Cash
			assert(cash >= price, `stair {n}: Cash {cash} below its price {price}`)
			assert(cash == price, `stair {n}: Cash {cash} is not the whole {price}`)
			s.money = BigNum.new(price - 0.5)
			cash = QuaisServerLogic.towerAttributes(s).Cash
			assert(cash < price, `stair {n}: Cash {cash} at price - 0.5 reads as enough`)
			-- the server agrees: it buys at the price, refuses below it
			s.stairs = n - 1
			s.money = BigNum.new(price)
			assert(QuaisSession.buyStair(s), `stair {n} refused at its price`)
		end
	end,

	["towerAttributes: Cash keeps real fractions and is never above the money"] = function()
		local s = QuaisSession.new()
		for _, x in { 0.5, 99.5, 1234.25, 1e6 + 0.75 } do
			s.money = BigNum.new(x)
			local cash = QuaisServerLogic.towerAttributes(s).Cash
			assert(math.abs(cash - x) <= 1e-6 * x, `{x} -> {cash}`)
			assert(cash ~= math.floor(x + 0.5), `{x} rounded to a whole`)
		end
		-- a sum of payouts that lands a hair off a whole number reads as it
		s.money = BigNum.add(BigNum.new(112.4), BigNum.new(0.6))
		assert(QuaisServerLogic.towerAttributes(s).Cash == 113)
	end,

	["attributeChanges: only what changed since the last write"] = function()
		local first =
			QuaisServerLogic.attributeChanges(nil, { Cash = 0, Steps = 0, DoorOpen = false })
		assert(first.Cash == 0 and first.Steps == 0 and first.DoorOpen == false, "all at first")
		local last = { Cash = 0, Steps = 0, DoorOpen = false }
		local none =
			QuaisServerLogic.attributeChanges(last, { Cash = 0, Steps = 0, DoorOpen = false })
		assert(next(none) == nil)
		local some =
			QuaisServerLogic.attributeChanges(last, { Cash = 5, Steps = 0, DoorOpen = true })
		assert(some.Cash == 5 and some.DoorOpen == true and some.Steps == nil)
	end,

	-- the "ready" handshake -------------------------------------------------------
	["ready: a context that just joined sends no snapshot and no notice"] = function()
		local ctx = joinedContext()
		assert(ctx.ready == false)
		local sent = 0
		for _ = 1, 50 do
			local due = QuaisServerLogic.step(ctx, 0.1, standIn("registre"))
			if QuaisServerLogic.snapshotDue(ctx, due) then
				sent += 1
			end
		end
		assert(sent == 0, `{sent} snapshots before Ready`)
		-- a refused door touch queues a notice, kept for later
		QuaisServerLogic.touchDoor(ctx, 1, nil, "registre")
		assert(#QuaisServerLogic.drainNotices(ctx) == 0, "nothing goes out before Ready")
		assert(#ctx.pending == 1, "the notice is kept")
	end,

	["ready: Ready answers true and yields exactly one snapshot at once"] = function()
		local ctx = joinedContext()
		local pos = standIn("registre")
		QuaisServerLogic.step(ctx, 0.05, pos)
		local ok, reason = QuaisServerLogic.request(ctx, 1, pos, "Ready")
		assert(ok == true and reason == nil)
		assert(ctx.ready)
		assert(QuaisServerLogic.snapshotDue(ctx, false), "one snapshot right away")
		assert(not QuaisServerLogic.snapshotDue(ctx, false), "only one")
		-- then the regular rhythm
		local sent = 0
		for _ = 1, 100 do
			local due = QuaisServerLogic.step(ctx, 0.01, pos)
			if QuaisServerLogic.snapshotDue(ctx, due) then
				sent += 1
			end
		end
		assert(sent == math.floor(1 / Server.snapshotInterval), `{sent} snapshots in 1 s`)
		-- calling it again is harmless: one more snapshot, nothing else changes
		local before = QuaisSession.snapshot(ctx.session)
		assert(QuaisServerLogic.request(ctx, 2, pos, "Ready"))
		assert(QuaisServerLogic.snapshotDue(ctx, false))
		assert(not QuaisServerLogic.snapshotDue(ctx, false))
		assert(deepEqual(before, QuaisSession.snapshot(ctx.session)))
	end,

	["ready: Ready is rate limited like the other methods"] = function()
		local ctx = joinedContext()
		for _ = 1, Server.requestBurst do
			QuaisServerLogic.request(ctx, 5, nil, "BuyStair")
		end
		local ok, reason = QuaisServerLogic.request(ctx, 5, nil, "Ready")
		assert(not ok and reason == "rate_limited")
		assert(not ctx.ready and not QuaisServerLogic.snapshotDue(ctx, true))
	end,

	["ready: notices queued before Ready arrive after it, in order"] = function()
		local ctx = joinedContext()
		rich(ctx)
		QuaisServerLogic.step(ctx, 0.1, standIn("titres"))
		QuaisServerLogic.touchDoor(ctx, 1, nil, "den") -- refused: no character
		local ok, _, titles = QuaisServerLogic.request(ctx, 2, standIn("titres"), "RollTitle")
		assert(ok and #titles == 1)
		local title = titles[1]
		assert(#QuaisServerLogic.drainNotices(ctx) == 0)
		assert(QuaisServerLogic.request(ctx, 3, standIn("titres"), "Ready"))
		local notices = QuaisServerLogic.drainNotices(ctx)
		assert(#notices == 2, `{#notices} notices`)
		assert(notices[1].kind == "refused" and notices[1].id == "den")
		assert(notices[2].kind == "title" and notices[2].id == title)
		assert(#QuaisServerLogic.drainNotices(ctx) == 0, "said once")
	end,

	["ready: the notice queue keeps the 50 newest"] = function()
		local ctx = joinedContext()
		local rooms = QuaisRequests.ROOMS
		local function roomOf(i: number): string
			return rooms[(i - 1) % #rooms + 1]
		end
		for i = 1, 70 do
			-- one door touch every 2 s (the refusal gap): never rate limited,
			-- always refused (no character), each refusal told
			QuaisServerLogic.touchDoor(ctx, 2 * i, nil, roomOf(i))
			QuaisServerLogic.drainNotices(ctx)
		end
		assert(#ctx.pending == 50, `{#ctx.pending} queued`)
		assert(QuaisServerLogic.NOTICE_QUEUE == 50)
		ctx.ready = true
		local notices = QuaisServerLogic.drainNotices(ctx)
		assert(#notices == 50)
		-- the 20 oldest were dropped, the order kept
		assert(notices[1].id == roomOf(21), tostring(notices[1].id))
		assert(notices[50].id == roomOf(70), tostring(notices[50].id))
		assert(#ctx.pending == 0)
	end,

	["devUnlockAll: every stair, every door, a lot of money; the den is entered and struck at once"] = function()
		local ctx = newContext()
		local s = ctx.session
		assert(QuaisSession.setRoom(s, "den") == false, "locked before")
		QuaisServerLogic.devUnlockAll(s)
		assert(s.stairs == QuaisSession.TOTAL_STAIRS and s.stairs == 88)
		for _, id in QuaisRequests.ROOMS do
			assert(s.doors[id] == true, `{id}: door`)
			assert(QuaisSession.canTeleport(s, id), `{id}: locked`)
			assert(QuaisSession.setRoom(s, id), `{id}: refused`)
		end
		assert(BigNum.gte(s.money, BigNum.new(QuaisServerLogic.DEV_MONEY)))
		assert(s.jetons == QuaisServerLogic.DEV_JETONS)
		-- nothing else: no upgrade level, no tree node, no item found
		assert(s.state.registre.rendement == 0 and next(s.state.arbre) == nil)
		-- a character at the den's square: the room, then striking, at once
		local square = assert(QuaisWorld.strikeSquare("den"))
		local pos = {
			x = square.center.x,
			y = square.center.y - square.size.y / 2 + 3,
			z = square.center.z,
		}
		QuaisSession.setRoom(s, nil)
		QuaisServerLogic.step(ctx, 0.1, pos)
		assert(s.room == "den", `room {tostring(s.room)}`)
		assert(s.striking == true, "striking")
		assert(QuaisSession.snapshot(s).smugglersDen.striking == true, "the snapshot says so")
	end,

	["devGiveMoney: 1e12 money and 1e9 jetons more on every call, nothing else"] = function()
		local ctx = newContext()
		local s = ctx.session
		s.money = BigNum.new(500)
		s.jetons = 7
		local stairs = s.stairs
		QuaisServerLogic.devGiveMoney(s)
		local once = BigNum.toNumber(s.money)
		assert(math.abs(once - (1e12 + 500)) < 1, tostring(once))
		assert(s.jetons == 1e9 + 7, tostring(s.jetons))
		QuaisServerLogic.devGiveMoney(s)
		local twice = BigNum.toNumber(s.money)
		assert(math.abs(twice - (2e12 + 500)) < 1, tostring(twice))
		assert(s.jetons == 2e9 + 7, tostring(s.jetons))
		assert(QuaisServerLogic.DEV_GIVE_MONEY == 1e12 and QuaisServerLogic.DEV_GIVE_JETONS == 1e9)
		-- nothing else: no stair, no door, no upgrade
		assert(s.stairs == stairs and next(s.doors) == nil)
		assert(s.state.registre.rendement == 0 and s.bossDefeated == false)
	end,

	["devBeatBoss: a fight on ends beaten, the rebirth door opens and the rebirth goes through"] = function()
		local ctx = newContext()
		local s = ctx.session
		assert(QuaisSession.rebirthDoorOpen(s) == false, "shut before")
		assert(select(2, QuaisSession.rebirth(s)) == "boss", "refused before")
		-- a fight on, and a lost one's restart delay
		s.fight = { lives = 1, hp = BigNum.new(10), hitCooldown = 0 }
		s.restartIn = 5
		QuaisServerLogic.devBeatBoss(s)
		assert(s.bossDefeated == true and s.fight == nil and s.restartIn == 0)
		assert(QuaisSession.rebirthDoorOpen(s), "the door opens")
		-- no reward: the money is unchanged, and a new fight is refused
		assert(BigNum.isZero(s.money), "no money given")
		s.room = "boss"
		local ok, reason = QuaisSession.startBoss(s)
		assert(not ok and reason == "defeated", tostring(reason))
		local snap = QuaisSession.snapshot(s)
		assert(snap.boss.defeated == true and snap.rebirth.doorOpen == true)
		-- with the price in hand, the rebirth goes through
		s.money = QuaisSession.rebirthPrice(0)
		local done, why = QuaisSession.rebirth(s)
		assert(done, tostring(why))
		assert(s.state.rebirths == 1 and s.bossDefeated == false)
		-- twice in a row stays beaten, nothing else moves
		QuaisServerLogic.devBeatBoss(s)
		QuaisServerLogic.devBeatBoss(s)
		assert(s.bossDefeated == true and s.state.rebirths == 1)
	end,

	["syncCrates: every crate on its own slot, none overlapping, while the slots last"] = function()
		local positions: { [number]: Pos } = {}
		local rng = newRng(9)
		local slots = QuaisWorld.crateSlots()
		local crates = {}
		for id = 1, #slots do
			table.insert(crates, { id = id, golden = false })
		end
		QuaisServerLogic.syncCrates(positions, crates, rng)
		local used: { [Pos]: boolean } = {}
		for id = 1, #slots do
			local p = positions[id]
			assert(p and table.find(slots, p), `crate {id} not on a slot`)
			assert(not used[p], `crate {id} shares a slot`)
			used[p] = true
		end
		-- a picked crate frees its slot for the next one
		local freed = positions[5]
		table.remove(crates, 5)
		table.insert(crates, { id = #slots + 1, golden = false })
		QuaisServerLogic.syncCrates(positions, crates, rng)
		assert(positions[5] == nil and positions[#slots + 1] == freed)
		-- one more than the slots (never with Caisses.crowd): still in the caisses
		table.insert(crates, { id = #slots + 2, golden = false })
		QuaisServerLogic.syncCrates(positions, crates, rng)
		local extra = positions[#slots + 2]
		local found = extra and QuaisWorld.roomAt(extra)
		assert(found and found.id == "caisses")
	end,

	["roll circle: roll.inCircle is true only standing in the titres' circle"] = function()
		local ctx = newContext()
		rich(ctx)
		local circle = QuaisWorld.rollCircle()
		local c = circle.center
		local floor = room("titres").floorY
		local function at(dx: number, dz: number): Pos
			return { x = c.x + dx, y = floor + 3, z = c.z + dz }
		end
		local now = 0
		local function check(p: Pos, want: boolean, what: string)
			now += 1
			QuaisServerLogic.step(ctx, 0.1, p)
			local snap = QuaisSession.snapshot(ctx.session)
			assert(snap.roll.inCircle == want, what)
		end
		check(at(0, 0), true, "the circle's centre")
		check(at(circle.radius - 0.5, 0), true, "inside its rim")
		check(at(circle.radius + 2, 0), false, "past its rim")
		check({ x = c.x, y = floor + 20, z = c.z }, false, "high over it")
		check(standIn("caisses"), false, "another room")
		check(at(0, 0), true, "back in it")
	end,

	["request: SetTitleLuck and BuyMerchant answer the session's reasons"] = function()
		local ctx = newContext()
		rich(ctx)
		local pos = standIn("titres")
		QuaisServerLogic.step(ctx, 0.1, pos)
		local ok, reason = QuaisServerLogic.request(ctx, 1, pos, "SetTitleLuck", 1)
		assert(ok and reason == nil, reason)
		assert(QuaisSession.snapshot(ctx.session).roll.chosenLuck == 1)
		ok, reason = QuaisServerLogic.request(ctx, 2, pos, "BuyMerchant", "tripleRoll")
		assert(ok and reason == nil, reason)
		assert(QuaisSession.snapshot(ctx.session).roll.titlesPerRoll == 3)
		ok, reason = QuaisServerLogic.request(ctx, 3, pos, "BuyMerchant", "tripleRoll")
		assert(not ok and reason == "owned", reason)
		-- three titles a roll through the server too
		local ids
		ok, reason, ids = QuaisServerLogic.request(ctx, 4, pos, "RollTitle")
		assert(ok, reason)
		assert(type(ids) == "table" and #ids == 3, "the three ids come back")
		local counted = 0
		for _, n in ctx.session.titleRolls do
			counted += n
		end
		assert(counted == 3, tostring(counted))
	end,
}
