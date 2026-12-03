--!strict
-- The timing of a strike (Core/QuaisStrike): the three beats of the arm, the
-- free-running loop and its impact, the nudge towards the server's strikes,
-- the period from the tree, the flight of a found item and the shake.
local QuaisStrike = require("../src/shared/Core/QuaisStrike")

local function near(a: number, b: number, eps: number?): boolean
	return math.abs(a - b) <= (eps or 1e-6)
end

-- runs `seconds` of 60 Hz frames, returns the impacts counted and their times
local function run(clock: QuaisStrike.Clock, seconds: number, period: number, go: boolean)
	local impacts: { number } = {}
	local t = 0
	while t < seconds do
		t += 1 / 60
		if QuaisStrike.step(clock, 1 / 60, period, go) then
			table.insert(impacts, t)
		end
	end
	return impacts
end

return {
	["the arm rests at 0 and 1, is up before the strike, and hits at the impact"] = function()
		local rest = QuaisStrike.pose(0)
		assert(near(rest.shoulder, 0) and near(rest.elbow, 0))
		local up = QuaisStrike.pose(QuaisStrike.WIND_END)
		assert(
			near(up.shoulder, math.rad(QuaisStrike.SHOULDER.up)),
			"overhead at the end of the wind-up"
		)
		local hit = QuaisStrike.pose(QuaisStrike.IMPACT)
		assert(near(hit.shoulder, math.rad(QuaisStrike.SHOULDER.hit)), "down at the impact")
		local back = QuaisStrike.pose(1)
		assert(near(back.shoulder, 0), "phase 1 is the rest pose again")
	end,

	["the arm is continuous across the three beats"] = function()
		local last = QuaisStrike.pose(0).shoulder
		for i = 1, 1000 do
			local now = QuaisStrike.pose(i / 1000).shoulder
			assert(math.abs(now - last) < 0.12, `jump at {i / 1000}: {last} -> {now}`)
			last = now
		end
	end,

	["the wind-up goes up, the strike comes down, the recover goes back to rest"] = function()
		assert(QuaisStrike.pose(0.2).shoulder > QuaisStrike.pose(0.05).shoulder)
		assert(QuaisStrike.pose(0.45).shoulder < QuaisStrike.pose(0.4).shoulder)
		assert(QuaisStrike.pose(0.8).shoulder < QuaisStrike.pose(0.55).shoulder)
	end,

	["one impact per period while running"] = function()
		local clock = QuaisStrike.newClock()
		local impacts = run(clock, 5.05, 1, true)
		assert(#impacts == 5, `{#impacts} impacts in 5 s`)
		-- the first at half the loop
		assert(near(impacts[1], 0.5, 0.03), `first impact at {impacts[1]}`)
		for i = 2, #impacts do
			assert(near(impacts[i] - impacts[i - 1], 1, 0.03))
		end
	end,

	["a shorter period gives faster impacts"] = function()
		local clock = QuaisStrike.newClock()
		local impacts = run(clock, 4, 0.8, true)
		assert(#impacts == 5, `{#impacts} impacts in 4 s at 0.8 s`)
	end,

	["nothing happens while stopped"] = function()
		local clock = QuaisStrike.newClock()
		assert(#run(clock, 3, 1, false) == 0)
		assert(not clock.active and clock.phase == 0)
	end,

	["stopping mid-swing finishes it without another impact, then rests"] = function()
		local clock = QuaisStrike.newClock()
		run(clock, 0.2, 1, true) -- in the wind-up
		assert(clock.active)
		local impacts = run(clock, 1.2, 1, false)
		assert(#impacts == 0, "no effect after leaving the square")
		assert(not clock.active and clock.phase == 0)
		local rest = QuaisStrike.pose(clock.phase)
		assert(near(rest.shoulder, 0))
	end,

	["a server strike lines the impacts up without ever going backwards"] = function()
		local clock = QuaisStrike.newClock()
		run(clock, 0.1, 1, true)
		-- the server counted a strike 0.3 of a loop later than the clock's impact
		clock.phase = 0.8
		QuaisStrike.serverStrike(clock)
		assert(near(clock.correction, -0.3, 1e-9))
		local last = clock.phase
		local total = 0
		for _ = 1, 120 do
			local before = clock.phase
			QuaisStrike.step(clock, 1 / 60, 1, true)
			local moved = (clock.phase - before) % 1
			assert(moved > 0, "the loop never stops nor goes back")
			total += moved
			last = clock.phase
		end
		assert(last >= 0, "kept running")
		assert(near(clock.correction, 0, 1e-3), "the correction was spent")
	end,

	["a server strike is ignored while the loop is stopped"] = function()
		local clock = QuaisStrike.newClock()
		QuaisStrike.serverStrike(clock)
		assert(clock.correction == 0)
	end,

	["after the nudge the clock's impact falls on the server's strikes"] = function()
		local clock = QuaisStrike.newClock()
		-- server strikes land every 1 s at t = 0.9, 1.9, ... (the clock's own impacts at 0.5, 1.5, ...)
		local offsets: { number } = {}
		local t = 0
		local nextServer = 0.9
		for _ = 1, 60 * 12 do
			t += 1 / 60
			local crossed = QuaisStrike.step(clock, 1 / 60, 1, true)
			if crossed then
				-- distance to the closest server strike
				local k = math.floor(t - 0.9 + 0.5)
				table.insert(offsets, math.abs(t - (0.9 + k)))
			end
			if t >= nextServer then
				QuaisStrike.serverStrike(clock)
				nextServer += 1
			end
		end
		assert(offsets[#offsets] < 0.1, `last impact {offsets[#offsets]} s from the server's`)
		assert(offsets[#offsets] < offsets[1], "it got closer")
	end,

	["the period follows the tree's strike speed"] = function()
		assert(near(QuaisStrike.period({}), 1))
		assert(near(QuaisStrike.period({ tree = { owned = {} } }), 1))
		local fast = QuaisStrike.period({ tree = { owned = { "plus_coffres_1" } } })
		assert(near(fast, 1 / 1.25, 1e-9), `period {fast}`)
		local asSet = QuaisStrike.period({ tree = { owned = { plus_coffres_1 = true } } })
		assert(near(asSet, fast))
		assert(near(QuaisStrike.period(nil), 1))
	end,

	["the found item rises out of the chest then flies to the board and fades"] = function()
		local start = QuaisStrike.pop(0)
		assert(start.rise == 0 and start.travel == 0 and start.alpha == 1 and not start.done)
		local mid = QuaisStrike.pop(QuaisStrike.POP_RISE)
		assert(near(mid.rise, 1) and mid.travel == 0, "out of the chest before it travels")
		local flying = QuaisStrike.pop(QuaisStrike.POP_RISE + QuaisStrike.POP_TRAVEL / 2)
		assert(flying.travel > 0 and flying.travel < 1 and flying.alpha == 1)
		local last = QuaisStrike.pop(QuaisStrike.POP_RISE + QuaisStrike.POP_TRAVEL)
		assert(last.done and near(last.travel, 1) and near(last.alpha, 0))
		local before = 0
		for i = 0, 100 do
			local state = QuaisStrike.pop((QuaisStrike.POP_RISE + QuaisStrike.POP_TRAVEL) * i / 100)
			assert(state.travel >= before - 1e-9, "never goes back")
			before = state.travel
		end
	end,

	["the shake is 1 at the impact and gone after its time"] = function()
		assert(QuaisStrike.shake(0) == 1)
		assert(QuaisStrike.shake(0.1) < 1 and QuaisStrike.shake(0.1) > 0)
		assert(QuaisStrike.shake(QuaisStrike.SHAKE_TIME) == 0)
		assert(QuaisStrike.shake(-1) == 0 and QuaisStrike.shake(5) == 0)
	end,

	["the chest stays on its anchor and turns about its own centre"] = function()
		local worst = 0
		for i = 0, 2000 do
			local elapsed = i * 0.0137
			for _, since in { 0, 0.05, 0.2, 5 } do
				local m = QuaisStrike.chestMotion(elapsed, since)
				local away = math.sqrt(m.x * m.x + m.y * m.y + m.z * m.z)
				worst = math.max(worst, away)
				assert(away <= QuaisStrike.MAX_OFFSET + 1e-9, `{away} studs away at {elapsed}`)
				assert(math.abs(m.roll) <= QuaisStrike.SHAKE_ROLL + 1e-9)
			end
		end
		assert(QuaisStrike.MAX_OFFSET < 1.5, "a small radius, never the world origin")
		assert(worst > 0.3, "it does move")
		-- the yaw grows without moving the centre: at a given moment the
		-- offset does not depend on how far it has turned
		local a = QuaisStrike.chestMotion(0, 5)
		assert(a.x == 0 and a.y == 0 and a.z == 0 and a.yaw == 0 and a.roll == 0)
		assert(QuaisStrike.chestMotion(100, 5).yaw > 50)
	end,

	["a NaN period counts as the default period"] = function()
		local nan = 0 / 0
		local clock = QuaisStrike.newClock()
		local impacts = run(clock, 3.05, nan, true)
		assert(#impacts == 3, `{#impacts} impacts with a NaN period`)
		assert(clock.phase == clock.phase, "the phase is a number")
		assert(near(QuaisStrike.period({ tree = { owned = {} } }), 1))
	end,
}
