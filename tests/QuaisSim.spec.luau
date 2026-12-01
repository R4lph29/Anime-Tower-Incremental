--!strict
local QuaisSim = require("../tools/sim_quais/simulate")
local QuaisTuning = require("../src/shared/Config/QuaisTuning")

local POLICY = "achat le plus rentable"

-- The reference run is shared by several tests: the simulator is
-- deterministic, so running it once is enough (the determinism test runs it a
-- second time on purpose).
local cached: any = nil
local function reference(): any
	if cached == nil then
		cached = QuaisSim.run(POLICY)
	end
	return cached
end

local ROOM_ORDER = { "registre", "cale", "caisses", "arbre", "titres", "boss" }

local function sameMap(a: { [string]: number }, b: { [string]: number }): boolean
	for k, v in a do
		if b[k] ~= v then
			return false
		end
	end
	for k, v in b do
		if a[k] ~= v then
			return false
		end
	end
	return true
end

local function slowerWithout(button: string)
	local base = reference()
	local r = QuaisSim.run(POLICY, { disable = { button } })
	assert(
		not r.bossWon or r.minutes > base.minutes,
		`{button} frozen at 0 should slow the run: {r.minutes} vs {base.minutes}`
	)
end

return {
	["a free player beats the zone in about 70 minutes"] = function()
		local r = reference()
		assert(r.bossWon)
		assert(r.minutes > 60 and r.minutes < 80, "got " .. tostring(r.minutes))
	end,

	["two runs are identical"] = function()
		local a = reference()
		local b = QuaisSim.run(POLICY)
		assert(a.minutes == b.minutes, "minutes differ")
		assert(a.bossWon == b.bossWon and a.bossAttempts == b.bossAttempts)
		assert(sameMap(a.timeline, b.timeline), "timeline differs")
		assert(sameMap(a.purchases, b.purchases), "purchases differ")
	end,

	["an unknown policy errors"] = function()
		local ok = pcall(QuaisSim.run, "acheter au hasard")
		assert(not ok)
	end,

	["every button is bought and every stair is climbed"] = function()
		local p = reference().purchases
		for _, button in { "rendement", "frequence", "vitesse", "valeur", "apparition", "boost" } do
			assert((p[button] or 0) >= 1, button .. " never bought")
		end
		assert((p.arbre or 0) >= 3, "arbre: " .. tostring(p.arbre))
		assert((p.titleRolls or 0) >= 1, "no title roll")
		assert(p.stairs == 25, "stairs: " .. tostring(p.stairs))
	end,

	["rooms are reached in order"] = function()
		local timeline = reference().timeline
		local previous = -1
		for _, room in ROOM_ORDER do
			local minute = timeline[room]
			assert(minute ~= nil, room .. " never reached")
			assert(minute > previous, room .. " reached out of order")
			previous = minute
		end
	end,

	["no button is maxed before three quarters of the run"] = function()
		local r = reference()
		for button, minute in r.maxedAt do
			assert(minute >= 0.75 * r.minutes, `{button} maxed at minute {minute}`)
		end
	end,

	["something stays worth buying all along the run"] = function()
		local r = reference()
		assert(r.longestGap <= 10, "longest gap without an upgrade: " .. tostring(r.longestGap))
	end,

	["rendement matters"] = function()
		slowerWithout("rendement")
	end,

	["boost matters"] = function()
		slowerWithout("boost")
	end,

	["frequence matters"] = function()
		slowerWithout("frequence")
	end,

	["the boss is beatable"] = function()
		local r = reference()
		assert(r.bossWon)
		assert(r.bossAttempts >= 1)
	end,

	["the free player hits the boss above the damage floor"] = function()
		local r = reference()
		assert(r.bossHitShare > 0.03, "hit share at boss start: " .. tostring(r.bossHitShare))
		assert(r.bossAttempts <= 3, "attempts: " .. tostring(r.bossAttempts))
	end,

	["late upgrades shorten the fight"] = function()
		local r = reference()
		local atTitres = r.stairHitShares[20]
		assert(atTitres ~= nil)
		assert(
			r.bossHitShare > atTitres,
			`hit share {r.bossHitShare} at the boss vs {atTitres} at the Titres stair`
		)
	end,

	["the boss reference titles exist and are reachable"] = function()
		local reference = QuaisTuning.Boss.reference
		assert(#reference.titles == 2)
		for _, id in reference.titles do
			local found = nil
			for _, entry in QuaisTuning.Titres.list do
				if entry.id == id then
					found = entry
				end
			end
			assert(found ~= nil, id .. " is not a title")
			assert(found.oneIn <= 600, id .. " is too rare for the reference")
		end
	end,
}
