--!strict
-- The greybox of Les Quais: every number of the tower geometry, in studs.
-- Pure data; QuaisWorld turns it into rooms, steps and tiles.
--
-- Shape: two columns of square rooms side by side along x, the rooms going up
-- in turn left, right, left... (registre left, cale right, caisses left...).
-- Between two consecutive rooms a straight flight of stepsPerFlight steps
-- crosses the gap between the columns; flights alternate between two lanes
-- (z = -laneOffset, then +laneOffset) so that a flight never runs under the
-- one just above it. The gap is exactly one flight long and two consecutive
-- floors are exactly one flight high, so the last step of a flight is level
-- with the next floor and touches its edge.

local QuaisWorldLayout = {
	-- centre of the registre floor surface (the bottom of the tower)
	origin = { x = 0, y = 0, z = 0 },

	-- steps of one greybox flight between two rooms. The greybox keeps its own
	-- short flights (25 steps in all); the rules count the 170 steps of the
	-- real tower (QuaisTuning.Stairs), so the two are not tied.
	stepsPerFlight = 5,

	room = {
		size = 60, -- square side of a room platform
		height = 16, -- height of a room's volume above its floor
		floorThickness = 2,
	},

	step = {
		rise = 2, -- a character walks up 2 studs without jumping
		run = 6, -- tread length along the flight
		width = 10,
		thickness = 1,
	},
	laneOffset = 18, -- |z| of a flight's centre line, inside the room's side

	-- the French names shown on the floors, by room id
	names = {
		registre = "Le Registre",
		cale = "La Cale",
		caisses = "Les Caisses",
		arbre = "L'Arbre",
		titres = "Les Titres",
		boss = "Le Boss",
	},

	-- the spawn, as an offset from the registre centre (on its floor)
	spawnOffset = { x = 0, z = 0 },
	spawnSize = { x = 6, y = 1, z = 6 },

	crate = {
		size = 3, -- a crate is a cube; its position is its centre
		margin = 6, -- least distance from a crate's centre to a room edge
	},

	tree = {
		columns = 3, -- tiles per row; rows follow from the node count
		spacing = 14, -- centre to centre
		tileSize = 8,
		tileHeight = 0.4,
		-- studs from the root part to a tile's centre to buy its node (the
		-- spec: a node is bought by walking onto it); a bit more than
		-- look.promptDistance so a prompt that shows is never refused
		buyRange = 12,
	},

	boss = {
		name = "Capitaine Ronce",
		size = { x = 8, y = 12, z = 8 }, -- the dummy, standing on the room centre
	},

	-- a plate under the whole tower, its top flush with the bottom of the
	-- registre floor: a fall lands there and the registre is one step up
	ground = { size = 400, thickness = 2 },

	zoneMargin = 4, -- the zone box is the tower's bounding box grown by this

	-- How the server's greybox looks (RGB 0-255; label sizes in pixels).
	look = {
		floorColor = { 163, 162, 165 },
		groundColor = { 99, 95, 98 },
		tileColor = { 120, 144, 130 },
		spawnColor = { 200, 200, 200 },
		bossColor = { 160, 50, 50 },
		labelHeight = 8, -- studs above the part's top
		labelWidth = 260,
		labelTextHeight = 50,
		labelMaxDistance = 150, -- studs
		promptDistance = 10, -- studs, tree tiles
	},
}

return QuaisWorldLayout
