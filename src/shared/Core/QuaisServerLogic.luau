--!strict
-- Every decision of the Les Quais server, pure: one player's context (session,
-- rngs, rate limiter, crate positions, boss attacks), the per-frame step, the
-- client requests and the snapshot sent to the client. QuaisService only reads
-- the character, calls these functions and fires the remotes. No Roblox
-- service, no engine type; positions are { x, y, z } tables (QuaisWorld).
--
-- The server decides everything: the room comes from where the character is
-- (QuaisWorld.roomAt), never from the client; crate and attack positions are
-- drawn here; a crate is picked up and the boss is hit only from within range
-- of the server's own positions.
-- selene: allow(incorrect_standard_library_use)
local QuaisSession = require("./QuaisSession")

-- selene: allow(incorrect_standard_library_use)
local QuaisRequests = require("./QuaisRequests")

-- selene: allow(incorrect_standard_library_use)
local QuaisWorld = require("./QuaisWorld")

-- selene: allow(incorrect_standard_library_use)
local BossAttacks = require("./BossAttacks")

-- selene: allow(incorrect_standard_library_use)
local RateLimiter = require("./RateLimiter")

-- selene: allow(incorrect_standard_library_use)
local Registre = require("./Registre")

-- selene: allow(incorrect_standard_library_use)
local Arbre = require("./Arbre")

-- selene: allow(incorrect_standard_library_use)
local BigNum = require("./BigNum")

-- selene: allow(incorrect_standard_library_use)
local QuaisTuning = require("../Config/QuaisTuning")

-- selene: allow(incorrect_standard_library_use)
local QuaisWorldLayout = require("../Config/QuaisWorldLayout")

type Session = QuaisSession.Session
type Pos = QuaisWorld.Pos
export type Rng = QuaisSession.Rng

--- Reasons added by the server on top of QuaisSession.Reason.
export type ServerReason =
	"rate_limited" -- too many requests from this player
	| "bad_request" -- unknown method, or arguments of the wrong type or range
	| "too_far" -- the character is out of reach of the crate, the boss, the door or the prompt
	| "no_character" -- no living character to move
	| "repeat" -- the same door touched again within touchCooldown: ignored
	| "error" -- a bug: logged on the server

export type Pending = { attack: BossAttacks.Attack, landsIn: number }

export type BossState = {
	attacks: { Pending },
	clock: number, -- seconds before the next attack
	nextId: number,
}

--- `refused`: a door was refused (it has no answer of its own); `id` is the
--- room, `reason` the stable reason, `text` it in English.
export type Notice = {
	kind: "title" | "boss_won" | "boss_lost" | "refused",
	id: string?,
	reason: string?,
	text: string?,
}

type Seen = { titles: { [string]: boolean }, fighting: boolean, defeated: boolean }

export type Context = {
	session: Session,
	rng: Rng, -- the session's rng (chest finds, golden crates, rolls)
	worldRng: Rng, -- crate spots and boss attacks
	limiter: RateLimiter.RateLimiter, -- client methods and prompts
	-- the tower's Action remote (BuyStep is re-sent on every Touched): its own
	-- bucket, so touch spam on the stairs cannot starve the Quais clicks
	towerLimiter: RateLimiter.RateLimiter,
	crates: { [number]: Pos }, -- crate id -> where the server put it
	boss: BossState,
	snapshotClock: number,
	seen: Seen, -- what the notices have already told
	-- notices not sent yet (prompts, titles, fights), oldest first, at most
	-- NOTICE_QUEUE; sent by drainNotices once the client is ready
	pending: { Notice },
	-- the client called Ready: snapshots and notices go out only then
	ready: boolean,
	-- Ready asked for one snapshot at once (taken by snapshotDue)
	sendNow: boolean,
	-- room -> server clock of the last door touch answered (touchDoor)
	doorTouches: { [string]: number },
	-- server clock of the last door refusal told (one per refusalGap)
	doorRefusedAt: number?,
}

local Boss = QuaisTuning.Boss
local Server = QuaisTuning.Server
local TREE_RANGE = QuaisWorldLayout.tree.buyRange
local MAX_TICK = 1 -- QuaisSession.tick caps one call at 1 s
local EPS = 1e-9

local QuaisServerLogic = {}

--- Most notices kept for a client that is not listening yet: beyond it the
--- oldest are dropped, so an absent client cannot grow the queue forever.
QuaisServerLogic.NOTICE_QUEUE = 50

local function isFinite(n: any): boolean
	return type(n) == "number" and n == n and n ~= math.huge and n ~= -math.huge
end

local function bossRoom(): QuaisWorld.Room
	return QuaisWorld.room("boss") :: QuaisWorld.Room
end

local function seenOf(s: Session): Seen
	local titles = {}
	for _, id in s.ownedTitles do
		titles[id] = true
	end
	return { titles = titles, fighting = s.fight ~= nil, defeated = s.bossDefeated }
end

function QuaisServerLogic.newBoss(): BossState
	return { attacks = {}, clock = Boss.attackInterval, nextId = 1 }
end

--- A fresh context for a player who just joined. No saving (out of scope of
--- this lot): a session starts from zero and dies with the player.
function QuaisServerLogic.newContext(rng: Rng, worldRng: Rng): Context
	local session = QuaisSession.new()
	return QuaisServerLogic.contextFor(session, rng, worldRng)
end

function QuaisServerLogic.contextFor(session: any, rng: Rng, worldRng: Rng): Context
	return {
		session = session,
		rng = rng,
		worldRng = worldRng,
		limiter = RateLimiter.new(Server.requestsPerSecond, Server.requestBurst),
		towerLimiter = RateLimiter.new(Server.requestsPerSecond, Server.requestBurst),
		crates = {},
		boss = QuaisServerLogic.newBoss(),
		snapshotClock = 0,
		seen = seenOf(session),
		pending = {},
		ready = false,
		sendNow = false,
		doorTouches = {},
		doorRefusedAt = nil,
	}
end

-- Queues a notice; past NOTICE_QUEUE the oldest goes.
local function queueNotice(ctx: Context, notice: Notice)
	table.insert(ctx.pending, notice)
	while #ctx.pending > QuaisServerLogic.NOTICE_QUEUE do
		table.remove(ctx.pending, 1)
	end
end

--- Whether a snapshot goes out now: never before the client is ready; then on
--- the regular rhythm (`due`, from step) or once right after Ready. Takes the
--- "right after Ready" request, so it yields one snapshot, not more.
function QuaisServerLogic.snapshotDue(ctx: Context, due: boolean): boolean
	if not ctx.ready then
		ctx.sendNow = false
		return false
	end
	local now = ctx.sendNow
	ctx.sendNow = false
	return due or now
end

-- Seconds of a server frame: 0 for anything broken, at most maxCatchUp.
local function cleanDt(dt: any): number
	if not isFinite(dt) or dt <= 0 then
		return 0
	end
	return math.min(dt, Server.maxCatchUp)
end

--- The room the character stands in becomes the session's room. setRoom is
--- called only on a change; a room not unlocked yet gives nil (walking: the
--- player earns nothing of that room). `pos` nil: no character.
function QuaisServerLogic.syncRoom(s: Session, pos: Pos?)
	local found = QuaisWorld.roomAt(pos)
	local derived: QuaisSession.Room? = if found then found.id :: any else nil
	if derived == s.room then
		return
	end
	if not QuaisSession.setRoom(s, derived) then
		QuaisSession.setRoom(s, nil)
	end
end

--- Moves the session by `dt` seconds, in ticks of at most 1 s.
function QuaisServerLogic.advance(s: Session, dt: any, rng: Rng)
	local left = cleanDt(dt)
	while left > EPS do
		local step = math.min(left, MAX_TICK)
		QuaisSession.tick(s, step, rng)
		left -= step
	end
end

--- Gives every alive crate a position (drawn once, kept until the crate goes)
--- and forgets the positions of crates that are gone.
function QuaisServerLogic.syncCrates(
	positions: { [number]: Pos },
	crates: { QuaisSession.Crate },
	rng: Rng
)
	local alive: { [number]: boolean } = {}
	for _, crate in crates do
		alive[crate.id] = true
	end
	for id in positions do
		if not alive[id] then
			positions[id] = nil
		end
	end
	-- a new crate takes a free slot drawn at random (no two overlap); past
	-- the last free slot, a point of the area (never with Caisses.crowd)
	local slots = QuaisWorld.crateSlots()
	local taken: { [Pos]: boolean } = {}
	for _, p in positions do
		taken[p] = true
	end
	for _, crate in crates do
		if positions[crate.id] == nil then
			local free: { Pos } = {}
			for _, slot in slots do
				if not taken[slot] then
					table.insert(free, slot)
				end
			end
			local spot: Pos
			if #free == 0 then
				spot = QuaisWorld.cratePosition(rng, crate.id)
			else
				local u = rng:NextNumber()
				local k = if u == u then math.clamp(math.floor(u * #free) + 1, 1, #free) else 1
				spot = free[k]
			end
			positions[crate.id] = spot
			taken[spot] = true
		end
	end
end

--- Moves the boss attacks by `dt`. Out of a fight: no attack, and the first
--- one comes attackInterval after the fight starts. In a fight: attacks whose
--- telegraph is over land and are tested against `pos` (the character now);
--- new attacks are aimed at `pos` and land at the earliest on the next call,
--- so a telegraph is always shown. Returns how many landed attacks touched.
function QuaisServerLogic.updateBoss(
	boss: BossState,
	dt: any,
	active: boolean,
	rng: Rng,
	pos: Pos?
): number
	if not active then
		boss.attacks = {}
		boss.clock = Boss.attackInterval
		return 0
	end
	local step = cleanDt(dt)
	local touches = 0
	local kept: { Pending } = {}
	for _, pending in boss.attacks do
		pending.landsIn -= step
		if pending.landsIn <= EPS then
			if pos ~= nil and BossAttacks.hits(pending.attack, pos) then
				touches += 1
			end
		else
			table.insert(kept, pending)
		end
	end
	boss.attacks = kept
	boss.clock -= step
	local room = bossRoom()
	while boss.clock <= EPS do
		boss.clock += Boss.attackInterval
		local attack = BossAttacks.next(rng, QuaisWorld.arenaCenter(), room.size, pos, boss.nextId)
		boss.nextId += 1
		table.insert(boss.attacks, { attack = attack, landsIn = attack.telegraph })
	end
	return touches
end

--- One server frame for one player: room and strike square from the character, session ticks,
--- crate positions, boss attacks. Returns whether a snapshot is due (every
--- Server.snapshotInterval).
function QuaisServerLogic.step(ctx: Context, dt: any, pos: Pos?): boolean
	local s = ctx.session
	local step = cleanDt(dt)
	QuaisServerLogic.syncRoom(s, pos)
	-- standing on the den's strike square is striking its chest (refused, and
	-- so false, anywhere but in the den: setStriking checks the room)
	QuaisSession.setStriking(s, QuaisWorld.strikeSquareAt(pos) ~= nil)
	-- the roll HUD shows while the player stands in the titres' roll circle
	s.inRollCircle = s.room == "titres" and QuaisWorld.inRollCircle(pos)
	QuaisServerLogic.advance(s, step, ctx.rng)
	QuaisServerLogic.syncCrates(ctx.crates, s.crates, ctx.worldRng)

	local touches = QuaisServerLogic.updateBoss(ctx.boss, step, s.fight ~= nil, ctx.worldRng, pos)
	for _ = 1, touches do
		if s.fight == nil then
			break
		end
		QuaisSession.bossTouched(s)
	end
	if s.fight == nil then
		QuaisServerLogic.updateBoss(ctx.boss, 0, false, ctx.worldRng, pos)
	end

	ctx.snapshotClock += step
	if ctx.snapshotClock + EPS >= Server.snapshotInterval then
		ctx.snapshotClock = math.max(0, ctx.snapshotClock - Server.snapshotInterval)
		if ctx.snapshotClock >= Server.snapshotInterval then
			ctx.snapshotClock = 0 -- a long frame does not owe a burst of snapshots
		end
		return true
	end
	return false
end

--- What happened since the last call: door prompts refused, titles found (by
--- a roll, manual or automatic), a fight won or lost. Call after every step,
--- request and prompt. Before the client is ready nothing is returned: the
--- notices stay queued (at most NOTICE_QUEUE, the oldest dropped) and come out
--- on the first call after Ready, oldest first.
function QuaisServerLogic.drainNotices(ctx: Context): { Notice }
	local s = ctx.session
	local before = ctx.seen
	local now = seenOf(s)
	for _, id in s.ownedTitles do
		if not before.titles[id] then
			queueNotice(ctx, { kind = "title", id = id })
		end
	end
	if now.defeated and not before.defeated then
		queueNotice(ctx, { kind = "boss_won" })
	elseif before.fighting and not now.fighting and not now.defeated then
		queueNotice(ctx, { kind = "boss_lost" })
	end
	ctx.seen = now
	if not ctx.ready then
		return {}
	end
	local out = ctx.pending
	ctx.pending = {}
	return out
end

function QuaisServerLogic.walkSpeed(s: Session): number
	return Server.baseWalkSpeed * Registre.speedMultiplier(s.state.registre.vitesse)
end

--- Whether Humanoid.WalkSpeed must be set: it is a float32, so it never reads
--- back exactly the double it was given (16 x 1.1); a gap within
--- Server.walkSpeedTolerance counts as equal. NaN or junk is always reset.
function QuaisServerLogic.walkSpeedNeedsSet(current: any, wanted: number): boolean
	if not isFinite(current) then
		return true
	end
	return math.abs(current - wanted) > Server.walkSpeedTolerance
end

function QuaisServerLogic.pickupRange(s: Session): number
	return QuaisTuning.Caisses.basePickupRange + (Arbre.effectsOf(s.state.arbre).pickupRange or 0)
end

-- Requests ------------------------------------------------------------------------

type Handler = {
	valid: (...any) -> boolean,
	run: (ctx: Context, pos: Pos?, ...any) -> (boolean, string?, any),
}

local function noArgs(): boolean
	return true
end

local function hasCrate(s: Session, id: number): boolean
	for _, crate in s.crates do
		if crate.id == id then
			return true
		end
	end
	return false
end

local HANDLERS: { [string]: Handler } = {
	BuyStair = {
		valid = noArgs,
		run = function(ctx)
			return QuaisSession.buyStair(ctx.session)
		end,
	},
	Buy = {
		valid = QuaisRequests.validateBuy,
		run = function(ctx, _pos, button, expectedLevel)
			return QuaisSession.buy(ctx.session, button, expectedLevel)
		end,
	},
	BuyMax = {
		valid = QuaisRequests.validateBuyMax,
		run = function(ctx, _pos, button)
			return QuaisSession.buyMax(ctx.session, button)
		end,
	},
	BuyNode = {
		valid = QuaisRequests.validateNode,
		run = function(ctx, pos, nodeId)
			local s = ctx.session
			local tile = QuaisWorld.treeTile(nodeId)
			if
				s.room == "arbre"
				and (tile == nil or not QuaisWorld.within(pos, tile.center, TREE_RANGE))
			then
				return false, "too_far" -- a node is bought standing on its tile
			end
			return QuaisSession.buyNode(s, nodeId)
		end,
	},
	CollectCrate = {
		valid = QuaisRequests.validateCrateId,
		run = function(ctx, pos, crateId)
			local s = ctx.session
			if s.room == "caisses" and hasCrate(s, crateId) then
				-- a crate is picked from where the server put it, nowhere else
				local at = ctx.crates[crateId]
				if at == nil or not QuaisWorld.within(pos, at, QuaisServerLogic.pickupRange(s)) then
					return false, "too_far"
				end
			end
			return QuaisSession.collectCrate(s, crateId)
		end,
	},
	RollTitle = {
		valid = noArgs,
		run = function(ctx)
			return QuaisSession.rollTitle(ctx.session, ctx.rng)
		end,
	},
	SetTitleLuck = {
		valid = function(value)
			return type(value) == "number" and value == value and math.abs(value) ~= math.huge
		end,
		run = function(ctx, _pos, value)
			return QuaisSession.setTitleLuck(ctx.session, value)
		end,
	},
	BuyMerchant = {
		valid = function(id)
			return type(id) == "string" and (QuaisTuning.Merchant :: any)[id] ~= nil
		end,
		run = function(ctx, _pos, id)
			return QuaisSession.buyMerchant(ctx.session, id)
		end,
	},
	SetAutoRoll = {
		valid = function(on)
			return type(on) == "boolean"
		end,
		run = function(ctx, _pos, on)
			return QuaisSession.setAutoRoll(ctx.session, on)
		end,
	},
	EquipTitle = {
		valid = QuaisRequests.validateTitle,
		run = function(ctx, _pos, titleId)
			return QuaisSession.equipTitle(ctx.session, titleId)
		end,
	},
	UnequipTitle = {
		valid = QuaisRequests.validateTitle,
		run = function(ctx, _pos, titleId)
			return QuaisSession.unequipTitle(ctx.session, titleId)
		end,
	},
	StartBoss = {
		valid = noArgs,
		run = function(ctx)
			return QuaisSession.startBoss(ctx.session)
		end,
	},
	BossHit = {
		valid = noArgs,
		run = function(ctx, pos)
			local s = ctx.session
			if
				s.fight ~= nil
				and not QuaisWorld.within(pos, QuaisWorld.bossCenter(), Boss.hitRange)
			then
				return false, "too_far"
			end
			return QuaisSession.bossHit(s)
		end,
	},
	BuyDoor = {
		valid = QuaisRequests.validateRoom,
		run = function(ctx, _pos, room)
			return QuaisSession.buyDoor(ctx.session, room)
		end,
	},
	-- to the tower's landing of a room one can teleport to (steps owned and
	-- door open, QuaisSession.canTeleport); the third value is
	-- where the service moves the character (never sent to the client)
	Teleport = {
		valid = QuaisRequests.validateRoom,
		run = function(ctx, pos, room)
			local s = ctx.session
			if pos == nil then
				return false, "no_character"
			elseif s.fight ~= nil then
				return false, "fighting"
			elseif not QuaisSession.canTeleport(s, room) then
				return false, "locked" -- the rule of snapshot.teleport
			end
			return true, nil, QuaisWorld.landing(room)
		end,
	},
	-- standing in the rebirth room (QuaisWorld.inRebirthRoom), then the
	-- session's rules (QuaisSession.rebirth: the boss of the run beaten, the
	-- price held). On success the old run's world goes too (crates, boss
	-- attacks, door touches); the service then respawns the character at the
	-- start of the zone. Takes no argument.
	Rebirth = {
		valid = function(...)
			return select("#", ...) == 0
		end,
		run = function(ctx, pos)
			if pos == nil then
				return false, "no_character"
			elseif not QuaisWorld.inRebirthRoom(pos) then
				return false, "too_far"
			end
			local ok, reason = QuaisSession.rebirth(ctx.session)
			if ok then
				ctx.crates = {}
				ctx.boss = QuaisServerLogic.newBoss()
				ctx.doorTouches = {}
			end
			return ok, reason
		end,
	},
	-- the client listens now: snapshots and notices go out from here, and one
	-- snapshot at once (snapshotDue); calling it again only sends one more
	Ready = {
		valid = noArgs,
		run = function(ctx)
			ctx.ready = true
			ctx.sendNow = true
			return true, nil, nil
		end,
	},
}

--- The client methods, in contract order.
QuaisServerLogic.METHODS = table.freeze({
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
})

--- The rebirth request of the player standing at `pos` (the "Rebirth"
--- method): (ok, reason?). Rate limited like every method.
function QuaisServerLogic.rebirth(ctx: Context, now: number, pos: Pos?): (boolean, string?)
	local ok, reason = QuaisServerLogic.request(ctx, now, pos, "Rebirth")
	return ok, reason
end

-- The Studio-only test helpers -----------------------------------------------------

QuaisServerLogic.DEV_MONEY = 1e15
QuaisServerLogic.DEV_JETONS = 1e9

--- For tests in Studio only (the service refuses it anywhere else): owns every
--- stair, opens every door and gives a large amount of money and jetons.
--- Nothing else changes (no upgrade, no tree node, no item).
function QuaisServerLogic.devUnlockAll(s: Session)
	s.stairs = QuaisSession.TOTAL_STAIRS
	for _, room in QuaisRequests.ROOMS do
		s.doors[room] = true
	end
	s.money = BigNum.new(QuaisServerLogic.DEV_MONEY)
	s.jetons = QuaisServerLogic.DEV_JETONS
end

QuaisServerLogic.DEV_GIVE_MONEY = 1e12
QuaisServerLogic.DEV_GIVE_JETONS = 1e9

--- For tests in Studio only (the service refuses it anywhere else): adds
--- DEV_GIVE_MONEY money and DEV_GIVE_JETONS jetons to the session, on every
--- call. Nothing else changes.
function QuaisServerLogic.devGiveMoney(s: Session)
	s.money = BigNum.add(s.money, BigNum.new(QuaisServerLogic.DEV_GIVE_MONEY))
	s.jetons += QuaisServerLogic.DEV_GIVE_JETONS
end

--- For tests in Studio only (the service refuses it anywhere else): this
--- run's boss is beaten, as if the last hit had landed (a fight on ends, the
--- restart delay of a lost one is cleared), so the rebirth door opens and the
--- rebirth can be tried. Nothing else changes (no money, no reward).
function QuaisServerLogic.devBeatBoss(s: Session)
	s.fight = nil
	s.restartIn = 0
	s.bossDefeated = true
end

--- One client request: rate limit, then argument check, then the session.
--- Returns (ok, reason?, extra?): the session's own answer unchanged, or a
--- ServerReason. `extra` is the list of titles drawn by RollTitle, or the position a
--- Teleport moves the character to (the service keeps it). `now` is the
--- server's monotonic clock, `pos` the character's root part (nil: none).
--- Never throws: a bug answers (false, "error") and warns.
function QuaisServerLogic.request(
	ctx: Context,
	now: number,
	pos: Pos?,
	method: any,
	...: any
): (boolean, string?, any)
	local handler = if type(method) == "string" then HANDLERS[method] else nil
	if not ctx.limiter:allow(now) then
		return false, "rate_limited"
	end
	if handler == nil then
		return false, "bad_request"
	end
	local args = table.pack(...)
	local ran, ok, reason, extra = pcall(function()
		if not handler.valid(table.unpack(args, 1, args.n)) then
			return false, "bad_request", nil
		end
		return handler.run(ctx, pos, table.unpack(args, 1, args.n))
	end)
	if not ran then
		warn(`[Quais] {method} failed: {ok}`)
		return false, "error"
	end
	return ok, reason, extra
end

-- Doors ---------------------------------------------------------------------------
-- A touch part in front of each room's door on its landing (QuaisWorldService).
-- It has no answer of its own: a refusal is told by a Notice { kind =
-- "refused", id = room, reason, text }.

local DOOR_REACH = QuaisWorldLayout.door.reach
local TOUCH_COOLDOWN = QuaisWorldLayout.doors.touchCooldown
local REFUSAL_GAP = QuaisWorldLayout.doors.refusalGap

local PROMPT_MESSAGES: { [string]: string } = {
	not_enough_money = "Not enough money",
	rate_limited = "Too many requests",
	too_far = "Too far",
	fighting = "Fight under way",
}

--- The English text of a prompt refusal for `room` (locked names the steps the
--- room needs).
function QuaisServerLogic.promptMessage(reason: string?, room: string?): string
	if reason == "locked" then
		local needed = QuaisSession.roomUnlockStairs(room)
		if needed then
			return `Steps missing ({needed} needed)`
		end
		return "Steps missing"
	end
	return PROMPT_MESSAGES[reason or ""] or "Unavailable"
end

--- The character walked into the door of `room` on its landing (its touch
--- part, bound by the server, never named by a client). A shut door is bought
--- (QuaisSession.buyDoor: the room's steps, its landing included, owned, and
--- the price paid). Then it answers (true, nil, nil): every room is a room
--- of the tower, the door opens and the player walks in (nothing moves the
--- character; the third value stays for the service's signature). Touches keep coming while a character leans on a
--- door: the same door answers the same player once per touchCooldown, the
--- others answer (false, "repeat") and do nothing; and of the refusals, one
--- notice per refusalGap goes out. Never throws.
function QuaisServerLogic.touchDoor(
	ctx: Context,
	now: number,
	pos: Pos?,
	room: any
): (boolean, string?, Pos?)
	local touch = if QuaisRequests.validateRoom(room) then QuaisWorld.doorTouch(room) else nil
	if touch == nil then
		return false, "bad_request", nil
	end
	local last = ctx.doorTouches[room]
	if last ~= nil and now - last < TOUCH_COOLDOWN then
		return false, "repeat", nil
	end
	ctx.doorTouches[room] = now
	local ok, reason
	if not ctx.limiter:allow(now) then
		ok, reason = false, "rate_limited"
	elseif pos == nil then
		ok, reason = false, "no_character"
	elseif not QuaisWorld.within(pos, touch.center, DOOR_REACH) then
		ok, reason = false, "too_far"
	else
		local ran, a, b = pcall(function(): (boolean, string?)
			local s = ctx.session
			if not s.doors[room] then
				return QuaisSession.buyDoor(s, room)
			end
			return true, nil
		end)
		if not ran then
			warn(`[Quais] door of {room} failed: {a}`)
			ok, reason = false, "error"
		else
			ok, reason = a, b
		end
	end
	if not ok then
		local told = ctx.doorRefusedAt
		if told == nil or now - told >= REFUSAL_GAP then
			ctx.doorRefusedAt = now
			queueNotice(ctx, {
				kind = "refused",
				id = room,
				reason = reason,
				text = QuaisServerLogic.promptMessage(reason, room),
			})
		end
		return false, reason, nil
	end
	return true, nil, nil
end

-- The tower ------------------------------------------------------------------------
-- The Studio place's own stair and door scripts (StepsClient,
-- AccesAtelierArlong) call one RemoteFunction, UIPack.Remotes.Action, with an
-- action name and read three player attributes. Their answer is
-- (success, message?), the message in French for the player.

--- The money attributes a tower script reads.
export type TowerAttributes = { Cash: number, Steps: number, DoorOpen: boolean }

-- the one door the tower knows: the registre's, at the top of the first flight
local TOWER_DOOR = "registre"

local TOWER_MESSAGES: { [string]: string } = {
	not_enough_money = "Not enough money",
	max_level = "Staircase finished",
	locked = "Steps missing",
}
local UNAVAILABLE = "Unavailable"

local function towerMessage(ok: boolean, reason: string?): (boolean, string?)
	if ok then
		return true, nil
	end
	return false, TOWER_MESSAGES[reason or ""] or UNAVAILABLE
end

local TOWER_ACTIONS: { [string]: (s: Session) -> (boolean, string?) } = {
	BuyStep = function(s)
		return towerMessage(QuaisSession.buyStair(s))
	end,
	-- arguments after the name are never read: the tower has one door
	BuyDoor = function(s)
		return towerMessage(QuaisSession.buyDoor(s, TOWER_DOOR))
	end,
}

--- One tower action on a session: "BuyStep" buys the next stair, "BuyDoor" the
--- registre door. Anything else, a non-string name included, answers
--- (false, "Indisponible") and changes nothing. Only the name is read: no
--- action takes an argument from the client.
function QuaisServerLogic.towerAction(s: Session, name: any): (boolean, string?)
	local action = if type(name) == "string" then TOWER_ACTIONS[name] else nil
	if action == nil then
		return false, UNAVAILABLE
	end
	return action(s)
end

--- A tower action from a client: the player's tower rate limiter (separate
--- from the one of the client methods and prompts), then towerAction. Never
--- throws: a bug answers (false, "Error") and warns.
function QuaisServerLogic.towerRequest(ctx: Context, now: number, name: any): (boolean, string?)
	if not ctx.towerLimiter:allow(now) then
		return false, "Too many requests"
	end
	local ran, ok, message = pcall(QuaisServerLogic.towerAction, ctx.session, name)
	if not ran then
		warn(`[Quais] tower action {tostring(name)} failed: {ok}`)
		return false, "Error"
	end
	return ok, message
end

-- relative gap under which a plain number is a whole number read through
-- m x 10^e (113 can come back as 112.99999999999999)
local WHOLE_NOISE = 1e-9

--- The money as the tower scripts compare it with whole prices: the nearest
--- whole number when the money is within floating-point noise of it (never
--- more than that noise above what the session holds), else the plain value.
function QuaisServerLogic.cashOf(money: BigNum.BigNum): number
	local x = BigNum.toNumber(money)
	if not isFinite(x) then
		return x
	end
	local whole = math.floor(x + 0.5)
	if math.abs(x - whole) <= WHOLE_NOISE * math.max(1, math.abs(x)) then
		return whole
	end
	return x
end

--- The attributes the tower scripts read: Cash (the session's money as a plain
--- number, cashOf), Steps (stairs owned), DoorOpen (the registre door).
function QuaisServerLogic.towerAttributes(s: Session): TowerAttributes
	return {
		Cash = QuaisServerLogic.cashOf(s.money),
		Steps = s.stairs,
		DoorOpen = s.doors[TOWER_DOOR] == true,
	}
end

--- The entries of `now` that differ from `last` (all of them when `last` is
--- nil): only these attributes are written.
function QuaisServerLogic.attributeChanges(
	last: { [string]: any }?,
	now: { [string]: any }
): { [string]: any }
	local out: { [string]: any } = {}
	for key, value in now do
		if last == nil or last[key] ~= value then
			out[key] = value
		end
	end
	return out
end

-- Snapshot -------------------------------------------------------------------------

--- QuaisSession.snapshot plus `world`: whether the character is in the zone,
--- the alive crates with their server positions, and the boss attacks still
--- telegraphing (x, z on the boss floor; landsIn in seconds). Plain data.
function QuaisServerLogic.snapshot(ctx: Context, pos: Pos?): { [string]: any }
	local snap = QuaisSession.snapshot(ctx.session)
	local crates = {}
	for _, crate in ctx.session.crates do
		local at = ctx.crates[crate.id]
		if at then
			table.insert(
				crates,
				{ id = crate.id, golden = crate.golden, x = at.x, y = at.y, z = at.z }
			)
		end
	end
	local attacks = {}
	for _, pending in ctx.boss.attacks do
		local a = pending.attack
		local entry: { [string]: any } = {
			id = a.id,
			shape = a.shape,
			x = a.center.x,
			z = a.center.z,
			landsIn = math.max(0, pending.landsIn),
		}
		if a.shape == "circle" then
			entry.radius = a.radius
		else
			local size = a.size :: { x: number, z: number }
			entry.sizeX = size.x
			entry.sizeZ = size.z
			entry.yaw = a.yaw
		end
		table.insert(attacks, entry)
	end
	snap.world = {
		inZone = QuaisWorld.inZone(pos),
		crates = crates,
		attacks = attacks,
	}
	return snap
end

return QuaisServerLogic
