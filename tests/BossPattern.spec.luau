--!strict
local BossPattern = require("../src/shared/Core/BossPattern")
local BossAttacks = require("../src/shared/Core/BossAttacks")
local QuaisTuning = require("../src/shared/Config/QuaisTuning")

local Ronce = QuaisTuning.Boss.ronce
local ARENA: BossPattern.Arena = { x = 0, y = 2, z = 0, radius = 40 }

local function pos(x: number, z: number): BossPattern.Pos
	return { x = x, y = 0, z = z }
end

-- Steps `state` in small frames for `seconds`; returns every attack shown,
-- with the second it was shown at.
local function run(state: BossPattern.State, seconds: number, target: BossPattern.Pos?)
	local shown: { { at: number, attack: BossPattern.Attack } } = {}
	local t = 0
	while t < seconds - 1e-9 do
		t += 0.05
		for _, a in BossPattern.step(state, 0.05, ARENA, target) do
			table.insert(shown, { at = t, attack = a })
		end
	end
	return shown
end

-- Steps until `name` is the pattern being played (at most 20 s).
local function untilPattern(state: BossPattern.State, name: string, target: BossPattern.Pos?)
	local shown: { BossPattern.Attack } = {}
	for _ = 1, 400 do
		if BossPattern.current(state) == name then
			return shown
		end
		for _, a in BossPattern.step(state, 0.05, ARENA, target) do
			table.insert(shown, a)
		end
	end
	error(`{name} never came`)
end

return {
	["the three patterns alternate, always in the same order"] = function()
		local state = BossPattern.new(pos(0, 0))
		local target = pos(-6, 0)
		local order: { string } = {}
		local last: string? = nil
		for _ = 1, 1200 do
			BossPattern.step(state, 0.05, ARENA, target)
			local now = BossPattern.current(state)
			if now ~= nil and now ~= last then
				table.insert(order, now)
			end
			last = now
		end
		assert(#order >= 6, `only {#order} patterns in a minute`)
		for i, name in order do
			assert(name == Ronce.cycle[(i - 1) % #Ronce.cycle + 1], `pattern {i} is {name}`)
		end
	end,

	["between two patterns he walks at the player, then stops in reach"] = function()
		local state = BossPattern.new(pos(0, 0))
		local target = pos(-20, 0)
		BossPattern.step(state, 0.5, ARENA, target)
		assert(state.clip == "marche" and state.x < 0, "he walks toward the player")
		assert(math.abs(state.dirX + 1) < 1e-6 and math.abs(state.dirZ) < 1e-6, "and faces him")
		untilPattern(state, "marteau_abordage", target)
		local dist = math.abs(target.x - state.fromX)
		assert(dist <= Ronce.engageRange + 1e-6, `stopped {dist} studs away`)
		assert(state.fromX > target.x, "never through the player")
	end,

	["a player who keeps away is attacked anyway after gapMax"] = function()
		local state = BossPattern.new(pos(30, 0))
		local shown = run(state, Ronce.gapMax + 0.1, pos(-30, 0))
		assert(#shown == 1, "one telegraph")
		assert(shown[1].at >= Ronce.gapMax - 0.06 and shown[1].at <= Ronce.gapMax + 0.06)
	end,

	["marteau: a circle in front of him, where a player in melee stands"] = function()
		local state = BossPattern.new(pos(0, 0))
		local target = pos(0, 5)
		local shown = untilPattern(state, "marteau_abordage", target)
		local a = shown[#shown]
		assert(a.shape == "circle" and a.radius == Ronce.marteau_abordage.radius)
		assert(a.telegraph == Ronce.marteau_abordage.telegraph)
		assert(
			math.abs(a.center.x) < 1e-6
				and math.abs(a.center.z - Ronce.marteau_abordage.reach) < 1e-6
		)
		assert(BossAttacks.hits(a, target), "the player in front is in it")
		assert(not BossAttacks.hits(a, pos(0, -3)), "behind him is safe")
	end,

	["charge: the lane starts at his feet and he ends the dash at its far end"] = function()
		local state = BossPattern.new(pos(0, 0))
		local target = pos(3, 0) -- in melee
		local shown = untilPattern(state, "charge_scie", target)
		local lane = shown[#shown]
		local p = Ronce.charge_scie
		assert(lane.shape == "rect" and lane.size ~= nil)
		assert(math.abs((lane.size :: any).x - (p.dash + p.laneExtra)) < 1e-6)
		assert((lane.size :: any).z == p.laneWidth)
		local x0 = state.x
		assert(BossAttacks.hits(lane, target), "a player in melee is in the lane")
		assert(BossAttacks.hits(lane, pos(x0 + p.dash, 0)), "its far end too")
		assert(not BossAttacks.hits(lane, pos(x0 + 5, p.laneWidth / 2 + 1)), "a side step is out")
		assert(not BossAttacks.hits(lane, pos(x0 - 2, 0)), "behind him is out")
		run(state, p.telegraph - 0.1, target)
		assert(math.abs(state.x - x0) < 1e-6, "he does not move before the lane lands")
		run(state, p.dashEnd - p.telegraph + 0.2, target)
		assert(math.abs(state.x - (x0 + p.dash)) < 1e-6, `dashed to {state.x}`)
		assert(math.abs(state.z) < 1e-6, "in a straight line")
	end,

	["charge: a wall shortens the dash and its lane, never turns it"] = function()
		local state = BossPattern.new(pos(30, 10))
		state.nextPattern = 2
		local shown = run(state, Ronce.gapMin + 0.1, pos(35, 10))
		local lane = shown[1].attack
		-- the round wall (rule 66), wallMargin inside it: x^2 + 10^2 = limit^2
		local limit = ARENA.radius - Ronce.wallMargin
		local edgeX = math.sqrt(limit * limit - 10 * 10)
		assert(math.abs(state.toX - edgeX) < 1e-6 and math.abs(state.toZ - 10) < 1e-6)
		local reach = edgeX - 30 + Ronce.charge_scie.laneExtra
		assert(math.abs((lane.size :: any).x - reach) < 1e-6, "the lane stops with the dash")
	end,

	["saut: he vanishes, the circle marks where the player stood, he lands on it"] = function()
		local state = BossPattern.new(pos(0, 0))
		local p = Ronce.saut_abyssal
		local shownBefore = untilPattern(state, "saut_abyssal", pos(5, 0))
		assert(#shownBefore >= 2, "the two patterns before it showed their zones")
		local early = run(state, p.leaveAt - 0.1, pos(5, 0))
		assert(#early == 0 and not state.hidden, "no zone while he is still on the floor")
		-- the player is here when he leaves, then runs away
		local stood = pos(12, -7)
		local shown = run(state, 0.2, stood)
		assert(#shown == 1 and state.hidden, "gone, and the zone shows")
		local zone = shown[1].attack
		assert(zone.shape == "circle" and zone.radius == p.radius and zone.telegraph == p.telegraph)
		assert(zone.center.x == stood.x and zone.center.z == stood.z)
		assert(not BossPattern.reachable(state, stood, 1000), "out of reach in the air")
		local later = run(state, p.telegraph - 0.3, pos(-20, 20))
		assert(#later == 0 and state.hidden, "the zone does not follow the player")
		run(state, 0.3, pos(-20, 20))
		assert(not state.hidden and state.x == stood.x and state.z == stood.z, "landed on the zone")
		assert(BossPattern.reachable(state, pos(stood.x + 3, stood.z), 12))
	end,

	["saut: the landing stays inside the arena"] = function()
		local state = BossPattern.new(pos(0, 0))
		state.nextPattern = 3
		local shown = run(state, Ronce.gapMax + Ronce.saut_abyssal.leaveAt + 0.2, pos(500, -500))
		local zone = shown[#shown].attack
		-- on the round wall's disc, wallMargin inside it, toward the player
		local limit = ARENA.radius - Ronce.wallMargin
		local edge = limit / math.sqrt(2)
		assert(math.abs(zone.center.x - edge) < 1e-6 and math.abs(zone.center.z + edge) < 1e-6)
	end,

	["no player, a broken position or a broken dt never raise"] = function()
		local state = BossPattern.new(pos(0, 0), 0, 0)
		assert(state.dirX == 1 and state.dirZ == 0, "a null facing falls back to +x")
		local nan = 0 / 0
		for _, target in { nil, pos(nan, 0), { x = 1 } :: any, "x" :: any } do
			for _ = 1, 300 do
				BossPattern.step(state, 0.05, ARENA, target)
			end
			assert(state.x == state.x and state.z == state.z)
		end
		assert(#BossPattern.step(state, nan, ARENA, nil) == 0)
		assert(#BossPattern.step(state, -5, ARENA, nil) == 0)
		assert(#BossPattern.step(state, math.huge, ARENA, nil) == 0)
		-- a very long frame still shows every zone of the patterns it covers
		local fresh = BossPattern.new(pos(0, 0))
		assert(#BossPattern.step(fresh, 10, ARENA, pos(-6, 0)) >= 2)
	end,

	["the clip follows what he does, timed from its start"] = function()
		local state = BossPattern.new(pos(0, 0))
		assert(state.clip == "arret")
		local target = pos(-6, 0)
		untilPattern(state, "marteau_abordage", target)
		assert(state.clipTime == 0)
		run(state, 1, target)
		assert(state.clip == "marteau_abordage" and math.abs(state.clipTime - 1) < 1e-6)
		run(state, Ronce.marteau_abordage.duration - 1 + 0.05, target)
		assert(BossPattern.current(state) == nil and state.clip == "arret")
	end,

	["the round arena: he never leaves the disc wallMargin inside its wall"] = function()
		local state = BossPattern.new(pos(0, 0))
		local limit = ARENA.radius - Ronce.wallMargin
		-- the player stands outside the circle, by the wall, at several angles
		for i = 0, 7 do
			local a = i * math.pi / 4
			local target = pos(math.cos(a) * 60, math.sin(a) * 60)
			for _ = 1, 200 do
				BossPattern.step(state, 0.05, ARENA, target)
				local d = math.sqrt(state.x * state.x + state.z * state.z)
				assert(d <= limit + 1e-6, `{d} from the middle`)
				local td = math.sqrt(state.toX * state.toX + state.toZ * state.toZ)
				assert(td <= limit + 1e-6, `aimed {td} from the middle`)
			end
		end
	end,
}
