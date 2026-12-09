--!strict
local RonceAnim = require("../src/shared/Core/RonceAnim")
local RonceClips = require("../src/shared/Config/RonceClips")
local QuaisTuning = require("../src/shared/Config/QuaisTuning")

local Ronce = QuaisTuning.Boss.ronce

local function near(a: number, b: number, eps: number?): boolean
	return math.abs(a - b) <= (eps or 1e-6)
end

local function pose(clip: string): RonceAnim.Pose
	return { x = 0, z = 0, toX = 15, toZ = 0, clip = clip, hidden = false }
end

return {
	["every clip the server plays has baked samples"] = function()
		local names = { "arret", "marche" }
		for _, name in Ronce.cycle do
			table.insert(names, name)
		end
		for _, name in names do
			local clip = RonceClips.clips[name]
			assert(clip ~= nil, `{name} is baked`)
			-- the server's durations and the model's agree (the hits line up)
			local tuned = (Ronce :: any)[name]
			if tuned then
				assert(
					near(clip.duration, tuned.duration, 1e-3),
					`{name} lasts as long as its pattern`
				)
			end
			for bone, flat in clip.tracks do
				assert(RonceClips.bones[bone] ~= nil, `{name}: bone {bone} exists`)
				assert(#flat % RonceAnim.STRIDE == 0, `{name}: whole samples`)
				assert(
					#flat // RonceAnim.STRIDE >= math.floor(clip.duration * clip.rate),
					`{name}: samples cover the clip`
				)
			end
		end
	end,

	["every part of the model follows a bone"] = function()
		local count = 0
		for _, bone in RonceClips.parts do
			count += 1
			assert(RonceClips.bones[bone] ~= nil, "a part's bone exists")
		end
		assert(count == 173, "the 173 meshes of the model")
	end,

	["an unknown clip shows the idle"] = function()
		assert(RonceAnim.clip("nope") == RonceClips.clips.arret, "idle")
	end,

	["a loop wraps, an attack holds its last pose"] = function()
		local arret = RonceClips.clips.arret
		assert(near(RonceAnim.localTime(arret, arret.duration + 0.5), 0.5), "wraps")
		local marteau = RonceClips.clips.marteau_abordage
		assert(near(RonceAnim.localTime(marteau, 99), marteau.duration), "clamps")
		assert(RonceAnim.localTime(marteau, 0 / 0) == 0, "nan is the start")
	end,

	["the sample index runs with the clip's rate and stays in range"] = function()
		local clip = RonceClips.clips.marteau_abordage
		local j, k = RonceAnim.sample(clip, 0.5)
		assert(j == math.floor(0.5 * clip.rate), "sample at 0.5 s")
		assert(near(k, 0.5 * clip.rate - j), "blend")
		local count = 0
		for _, flat in clip.tracks do
			count = #flat // RonceAnim.STRIDE
			break
		end
		local lastJ, lastK = RonceAnim.sample(clip, clip.duration + 5)
		assert(lastJ + 1 <= count - 1, "never past the last sample")
		assert(lastK >= 0 and lastK <= 1, "blend in range")
	end,

	["the clock runs between snapshots and only jumps on a new clip or a drift"] = function()
		local clock = RonceAnim.newClock("marche", 0, 10)
		assert(near(RonceAnim.time(clock, 10.2), 0.2), "runs")
		RonceAnim.sync(clock, "marche", 0.15, 10.2) -- 0.05 s of lag: kept
		assert(near(RonceAnim.time(clock, 10.2), 0.2), "no jump for a small lag")
		RonceAnim.sync(clock, "marche", 0.8, 10.2)
		assert(near(RonceAnim.time(clock, 10.2), 0.8), "jumps on a drift")
		RonceAnim.sync(clock, "charge_scie", 0.1, 10.3)
		assert(
			clock.clip == "charge_scie" and near(RonceAnim.time(clock, 10.3), 0.1),
			"jumps on a new clip"
		)
	end,

	["the dash glides with the clip from where he stood"] = function()
		local p = Ronce.charge_scie
		local x, _, shown, exact = RonceAnim.place(pose("charge_scie"), p.telegraph - 0.1, 0, 0)
		assert(x == 0 and shown and not exact, "still before the dash")
		local mid = (p.telegraph + p.dashEnd) / 2
		x, _, shown, exact = RonceAnim.place(pose("charge_scie"), mid, 0, 0)
		assert(near(x, 7.5) and shown and exact, "half way at half the dash")
		x = RonceAnim.place(pose("charge_scie"), p.dashEnd + 1, 0, 0)
		assert(near(x, 15), "at the end of the dash after it")
	end,

	["the jump leaves sight with the clip and comes down on its circle"] = function()
		local gone = RonceClips.clips.saut_abyssal.gone :: { number }
		local p = Ronce.saut_abyssal
		-- the model's gone frames start when the server hides him, and he is
		-- back in sight before he lands (the drop is the hit)
		assert(near(gone[1], p.leaveAt, 1e-3), "leaves with the server")
		assert(gone[2] < p.leaveAt + p.telegraph, "seen dropping before the landing")
		local x, _, shown = RonceAnim.place(pose("saut_abyssal"), gone[1] - 0.1)
		assert(x == 0 and shown, "crouching where he stood")
		_, _, shown = RonceAnim.place(pose("saut_abyssal"), (gone[1] + gone[2]) / 2)
		assert(not shown, "out of sight")
		local exact
		x, _, shown, exact = RonceAnim.place(pose("saut_abyssal"), gone[2] + 0.05)
		assert(x == 15 and shown and exact, "dropping on the landing spot")
	end,

	["hidden by the server and not jumping: not shown"] = function()
		local p = pose("arret")
		p.hidden = true
		local _, _, shown = RonceAnim.place(p, 0)
		assert(not shown, "hidden")
	end,
}
