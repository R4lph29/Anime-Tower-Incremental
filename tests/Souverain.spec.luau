--!strict
-- The Dune Sovereign (zone 2's boss, landing 176): his patterns
-- (Core/SouverainPattern), the cone and ring zones (BossAttacks.hits) and his
-- fight through the session and the server's step.
local SouverainPattern = require("../src/shared/Core/SouverainPattern")
local SouverainTuning = require("../src/shared/Config/SouverainTuning")
local BossAttacks = require("../src/shared/Core/BossAttacks")
local QuaisSession = require("../src/shared/Core/QuaisSession")
local QuaisServerLogic = require("../src/shared/Core/QuaisServerLogic")
local QuaisWorld = require("../src/shared/Core/QuaisWorld")
local QuaisRequests = require("../src/shared/Core/QuaisRequests")
local HelionSands = require("../src/shared/Core/HelionSands")
local BigNum = require("../src/shared/Core/BigNum")
local Zone2Tuning = require("../src/shared/Config/Zone2Tuning")

local ARENA = { x = 0, y = 0, z = 0, radius = 32 }

local function rng(value: number): any
	return {
		NextNumber = function()
			return value
		end,
	}
end

-- Steps the pattern `seconds` long in frames of 1/30 s, the player at `at`
-- (a function of the time, or a fixed place); returns the touches.
local function run(state: any, seconds: number, at: any): number
	local touches = 0
	local t = 0
	while t < seconds - 1e-9 do
		local p = if type(at) == "function" then at(t) else at
		touches += SouverainPattern.step(state, 1 / 30, ARENA, p)
		t += 1 / 30
	end
	return touches
end

-- A session in the palace, zone 2 open, its door bought.
local function inPalace(): any
	local ctx = QuaisServerLogic.newContext(rng(0.5), rng(0.5))
	local s = ctx.session
	s.state.rebirths = 1
	s.stairs = HelionSands.LAST_STAIR
	for _, room in QuaisRequests.ROOMS do
		s.doors[room] = true
	end
	for _, room in HelionSands.ROOMS do
		s.doors[room] = true
	end
	s.money = BigNum.new(1e16)
	return ctx
end

return {
	["a cone covers its reach and angle only; a ring spares its eye"] = function()
		local cone = {
			id = 1,
			shape = "cone",
			center = { x = 0, y = 0, z = 0 },
			radius = 14,
			halfAngle = 50,
			dir = { x = 0, z = -1 },
			telegraph = 1,
		}
		assert(BossAttacks.hits(cone, { x = 0, y = 0, z = -10 }))
		assert(BossAttacks.hits(cone, { x = 0, y = 0, z = 0 }))
		assert(not BossAttacks.hits(cone, { x = 0, y = 0, z = -15 }), "past its reach")
		assert(not BossAttacks.hits(cone, { x = 0, y = 0, z = 10 }), "behind him")
		assert(not BossAttacks.hits(cone, { x = 10, y = 0, z = -1 }), "out of its angle")
		local ring = {
			id = 2,
			shape = "ring",
			center = { x = 0, y = 0, z = 0 },
			radius = 25.5,
			inner = 6.5,
			telegraph = 1,
		}
		assert(not BossAttacks.hits(ring, { x = 3, y = 0, z = 0 }), "the eye is safe")
		assert(BossAttacks.hits(ring, { x = 12, y = 0, z = 0 }))
		assert(not BossAttacks.hits(ring, { x = 27, y = 0, z = 0 }), "past the ring")
	end,

	["he plays his cycle in order, the ring straight after the dive"] = function()
		local state = SouverainPattern.new({ x = 0, y = 0, z = 10 }, 0, -1)
		local seen: { string } = {}
		local last: string? = nil
		local player = { x = 0, y = 0, z = -2 }
		for _ = 1, 30 * 40 do
			SouverainPattern.step(state, 1 / 30, ARENA, player)
			local now = SouverainPattern.current(state)
			if now and now ~= last then
				table.insert(seen, now)
			end
			if now == "oeil_du_cyclone" and last == "plongee" then
				-- no walk between: the dive's last frame leads to the ring
				assert(state.phase == "attack")
			end
			last = now
		end
		for i = 1, 4 do
			assert(seen[i] == SouverainTuning.cycle[i], tostring(seen[i]))
		end
		assert(seen[5] == SouverainTuning.cycle[1], "the cycle starts again")
	end,

	["between patterns he keeps his distance, no chase"] = function()
		local state = SouverainPattern.new({ x = 0, y = 0, z = 0 }, 0, -1)
		-- a player at 4 studs: he backs away while he walks
		SouverainPattern.step(state, 1, ARENA, { x = 0, y = 0, z = -4 })
		assert(state.z > 0, "he steps back")
		local near = SouverainPattern.new({ x = 0, y = 0, z = 0 }, 0, -1)
		-- a player in his band: he stays put
		SouverainPattern.step(near, 1, ARENA, { x = 0, y = 0, z = -12 })
		assert(near.x == 0 and near.z == 0 and near.clip == "arret")
	end,

	["each zone touches once; a player in the eye is never hit"] = function()
		local state = SouverainPattern.new({ x = 0, y = 0, z = 0 }, 0, -1)
		-- right beside him for a whole cycle: the cone, the pits and the dive
		-- reach him; the ring's eye spares him
		local touches = run(state, SouverainTuning.gap + 3 + 3.5 + 4 + 4, { x = 0, y = 0, z = -2 })
		-- the cone, three pits, the dive: 5 zones at most
		assert(touches >= 1 and touches <= 5, tostring(touches))
		local far = SouverainPattern.new({ x = 0, y = 0, z = 0 }, 0, -1)
		-- a player who walks away from every telegraph is not touched by the
		-- cone: he stands behind him
		local t = run(far, SouverainTuning.gap + 3, { x = 0, y = 0, z = 25 })
		assert(t == 0, tostring(t))
	end,

	["the dive's circle follows the player, then locks; he comes out on it"] = function()
		local state = SouverainPattern.new({ x = 0, y = 0, z = 0 }, 0, -1)
		state.nextPattern = 3 -- plongee
		local p = SouverainTuning.plongee
		run(state, SouverainTuning.gap + p.under + 0.05, { x = 6, y = 0, z = 6 })
		assert(state.clip == "plongee" and state.hidden, "under the sand")
		assert(not SouverainPattern.reachable(state, { x = state.x, y = 0, z = state.z }, 12))
		-- the player moves while the circle follows
		run(state, p.followUntil - p.under, { x = -10, y = 0, z = 4 })
		-- then moves again after the lock: the circle stays
		run(state, p.out - p.followUntil + 0.2, { x = 10, y = 0, z = -10 })
		assert(not state.hidden)
		assert(
			math.abs(state.x + 10) < 1e-6 and math.abs(state.z - 4) < 1e-6,
			`{state.x} {state.z}`
		)
	end,

	["the fight: Fight in his arena, a sword hit, his fixed hp, then won"] = function()
		local ctx = inPalace()
		local s = ctx.session
		local arena = QuaisWorld.palaisArena()
		local inside = { x = arena.center.x, y = arena.center.y + 3, z = arena.center.z }
		QuaisServerLogic.step(ctx, 0.1, inside)
		assert(s.room == "palais", tostring(s.room))
		local ok, reason = QuaisServerLogic.request(ctx, 0, inside, "StartBoss")
		assert(ok, tostring(reason))
		assert(s.fight2 ~= nil and s.fight == nil)
		assert(BigNum.ratio(s.fight2.hp, BigNum.new(Zone2Tuning.Boss.hp)) == 1)
		local snap = QuaisServerLogic.snapshot(ctx, inside)
		assert(snap.boss2.active and snap.world.souverain ~= nil)
		-- one hit left: the next one wins
		s.fight2.hp = BigNum.new(1)
		ctx.souverain.x, ctx.souverain.z = inside.x, inside.z
		ctx.sword.queued = true
		QuaisServerLogic.step(ctx, 0.1, inside)
		assert(s.boss2Defeated and s.fight2 == nil)
		local won = false
		for _, n in QuaisServerLogic.drainNotices(ctx) do
			if n.kind == "boss_won" and n.id == "souverain" then
				won = true
			end
		end
		ctx.ready = true
		won = won
			or (function()
				for _, n in QuaisServerLogic.drainNotices(ctx) do
					if n.kind == "boss_won" and n.id == "souverain" then
						return true
					end
				end
				return false
			end)()
		assert(won)
		ok, reason = QuaisServerLogic.request(ctx, 1, inside, "StartBoss")
		assert(not ok and reason == "defeated")
	end,

	["outside his arena the Fight button is too far; Ronce's room is untouched"] = function()
		local ctx = inPalace()
		local entry = QuaisWorld.roomEntry("palais") :: any
		QuaisServerLogic.step(ctx, 0.1, entry)
		assert(ctx.session.room == "palais")
		local ok, reason = QuaisServerLogic.request(ctx, 0, entry, "StartBoss")
		assert(not ok and reason == "too_far", tostring(reason))
		assert(QuaisSession.startBoss2(QuaisSession.new()) == false)
	end,

	["a lost fight puts the player in the vestibule; teleport waits for the end"] = function()
		local ctx = inPalace()
		local s = ctx.session
		local arena = QuaisWorld.palaisArena()
		local inside = { x = arena.center.x, y = arena.center.y + 3, z = arena.center.z }
		QuaisServerLogic.step(ctx, 0.1, inside)
		assert(QuaisServerLogic.request(ctx, 0, inside, "StartBoss"))
		local ok, reason = QuaisServerLogic.request(ctx, 1, inside, "Teleport", "sables")
		assert(not ok and reason == "fighting")
		-- the last life, and a pit hitting under the player now
		s.fight2.lives = 1
		ctx.souverain.zones = {
			{
				attack = { id = 99, shape = "circle", center = inside, radius = 5, telegraph = 0 },
				landsIn = 0,
				lasts = 1,
				follows = 0,
				touched = false,
			},
		}
		QuaisServerLogic.step(ctx, 0.1, inside)
		assert(s.fight2 == nil and not s.boss2Defeated)
		local to = QuaisServerLogic.takeMove(ctx) :: any
		assert(to ~= nil)
		assert(math.abs(to.x - arena.exit.x) < 1e-6 and math.abs(to.z - arena.exit.z) < 1e-6)
	end,

	-- rebirth 2 (Économie 2026-12-09) ----------------------------------------------
	["zone 1's rebirth is the first only; rebirth 2 needs the Sovereign"] = function()
		local s = QuaisSession.new()
		s.state.rebirths = 1
		s.bossDefeated = true
		s.money = BigNum.new(1e30)
		local ok, reason = QuaisSession.rebirth(s)
		assert(not ok and reason == "zone_done", tostring(reason))
		ok, reason = QuaisSession.rebirth2(s)
		assert(not ok and reason == "boss")
		s.boss2Defeated = true
		s.money = BigNum.new(1e14)
		ok, reason = QuaisSession.rebirth2(s)
		assert(not ok and reason == "not_enough_money")
		local fresh = QuaisSession.new()
		ok, reason = QuaisSession.rebirth2(fresh)
		assert(not ok and reason == "zone_done", "rebirth 2 comes after the first")
		assert(QuaisSession.snapshot(s).rebirth.zoneDone)
	end,

	["rebirth 2 resets both zones and keeps titles, rebirths and specials"] = function()
		local ctx = inPalace()
		local s = ctx.session
		s.boss2Defeated = true
		s.money = BigNum.new(2e15)
		s.jetons = 500
		s.state.registre.rendement = 10
		s.state.speciales = { garderZone1 = false, ramassage = 1, grandBoost = 3 }
		s.state.incubators.relics = 99
		table.insert(s.ownedTitles, "maitre_de_quai")
		local snap = QuaisSession.snapshot(s)
		assert(snap.rebirth2.canRebirth and not snap.rebirth2.done)
		-- asked from the throne's apse only
		local apse = QuaisWorld.zone2Spot("rebirth") :: any
		local arena = QuaisWorld.palaisArena()
		local ok, reason = QuaisServerLogic.request(
			ctx,
			0,
			{ x = arena.center.x, y = apse.y, z = arena.center.z },
			"Rebirth"
		)
		assert(not ok and reason == "too_far", tostring(reason))
		ok, reason = QuaisServerLogic.request(ctx, 1, apse, "Rebirth")
		assert(ok, tostring(reason))
		assert(s.state.rebirths == 2 and s.stairs == 0 and s.jetons == 0)
		assert(BigNum.isZero(s.money) and s.state.registre.rendement == 0)
		assert(s.state.incubators.relics == 0 and not s.boss2Defeated)
		assert(table.find(s.ownedTitles, "maitre_de_quai") ~= nil)
		assert(s.state.speciales.grandBoost == 3 and s.state.speciales.ramassage == 1)
		assert(QuaisSession.snapshot(s).rebirth2.done)
		-- the relics x3 after the first rebirth
		assert(HelionSands.rebirthRelics(2) == 3 and HelionSands.rebirthRelics(1) == 1)
		ok, reason = QuaisSession.rebirth2(s)
		assert(not ok and reason == "zone_done")
	end,

	["Keep Zone 1 keeps all of zone 1 but its money"] = function()
		local s = QuaisSession.new()
		s.state.rebirths = 1
		s.boss2Defeated = true
		s.bossDefeated = true
		s.money = BigNum.new(2e15)
		s.stairs = HelionSands.LAST_STAIR
		for _, room in QuaisRequests.ROOMS do
			s.doors[room] = true
		end
		s.doors.sables = true
		s.jetons = 777
		s.state.registre.rendement = 12
		s.state.caisses.boost = 5
		s.state.titres.chanceLevel = 4
		s.state.arbre = { racine = true }
		s.state.incubators.relics = 50
		s.state.speciales = { garderZone1 = true, ramassage = 0, grandBoost = 0 }
		assert(QuaisSession.rebirth2(s))
		assert(s.state.rebirths == 2 and BigNum.isZero(s.money))
		assert(s.stairs == QuaisSession.TOTAL_STAIRS and s.doors.registre and not s.doors.sables)
		assert(s.jetons == 777 and s.state.registre.rendement == 12 and s.state.caisses.boost == 5)
		assert(s.state.titres.chanceLevel == 4 and s.state.arbre.racine)
		assert(s.state.incubators.relics == 0, "zone 2 starts again")
		assert(s.state.speciales.garderZone1)
	end,
}
