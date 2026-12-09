--!strict
-- The Dune Sovereign's fight (landing 176, the boss of Helion Sands), as
-- QuaisTuning.Boss.ronce is Capitaine Ronce's: the order of his patterns,
-- how he moves between them and each pattern's times and zones. Times in
-- seconds from the model's clips (work/souverain/attacks.json, 24 fps: a
-- frame f is (f - 1) / 24 s into its clip). The zones keep the file's sizes,
-- without Ronce's +30 % (Game design 2026-12-09: the ring would then reach
-- 33, past the arena's radius 32). World-feel numbers, NOT simulated: the
-- simulator only knows Zone2Tuning.Boss (hp, lives, touchChance).
--
-- Kept apart from Zone2Tuning so Économie's file has no fight data in it;
-- Core/SouverainPattern reads it.

local function at(frame: number): number
	return (frame - 1) / 24
end

local SouverainTuning = {
	cycle = { "lame_des_dunes", "sables_mouvants", "plongee", "oeil_du_cyclone" },
	-- patterns that follow the one before at once, with no walk between
	chained = { oeil_du_cyclone = true },
	-- between two patterns he walks slowly and keeps his distance (no chase):
	-- away from a player nearer than keepMin, toward one farther than keepMax
	walkSpeed = 5, -- studs per second
	keepMin = 9,
	keepMax = 16,
	gap = 2, -- seconds between two patterns
	wallMargin = 4, -- studs kept between him and the arena's wall
	hitRange = 12, -- studs from the character to him for a sword hit
	-- the looping clips
	marche = { duration = 40 / 24 },
	arret = { duration = 2 },
	-- a cone from his feet toward the player (aimed as the windup starts)
	lame_des_dunes = {
		duration = 3,
		radius = 14,
		halfAngle = 50, -- degrees each side of his facing
		appear = at(1),
		hit = at(36),
		hitEnd = at(40),
	},
	-- three pits, each on the player where they stand as it opens
	sables_mouvants = {
		duration = 3.5,
		radius = 3.6,
		pits = {
			{ appear = at(16), hit = at(46), hitEnd = at(49) },
			{ appear = at(24), hit = at(54), hitEnd = at(57) },
			{ appear = at(32), hit = at(62), hitEnd = at(65) },
		},
	},
	-- he dives under the sand; a circle follows the player, locks 0.5 s
	-- before the hit and he bursts out at its centre
	plongee = {
		duration = 4,
		radius = 5,
		appear = at(20),
		followUntil = at(50),
		hit = at(62),
		hitEnd = at(66),
		under = at(15), -- out of sight and out of reach from here
		out = at(62), -- to here, standing at the circle's centre
	},
	-- a ring around him: the safe eye is the disc inside `inner`
	oeil_du_cyclone = {
		duration = 4,
		inner = 6.5,
		radius = 25.5,
		appear = at(1),
		hit = at(44),
		hitEnd = at(66),
	},
}

return SouverainTuning
