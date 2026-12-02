--!strict
-- Les Quais in the world: every number of the grey rooms, of the tower of the
-- Studio place and of the doors between them, in studs. Pure data; QuaisWorld
-- turns it into rooms, tiles, landings and prompt spots.
--
-- The real staircase is the tower of the Studio place (170 steps, drawn and
-- sold by its own scripts). Each room of the zone is a grey room built far
-- away from the user's map (Map_desert-iles, about 2048 studs wide around the
-- origin) and from the tower; it is entered through a door prompt on the
-- tower's landing of that room and left through an exit prompt inside it.
--
-- The grey rooms keep their stacked shape: two columns of square rooms side
-- by side along x, going up in turn left, right, left... (registre left, cale
-- right, caisses left...), floorSpacing apart in height. No stairs join them.

local QuaisWorldLayout = {
	-- centre of the registre floor surface (the bottom of the grey rooms), far
	-- from the user's map and from the tower
	origin = { x = 12000, y = 0, z = 0 },

	room = {
		size = 60, -- square side of a room platform
		height = 16, -- height of a room's volume above its floor
		floorThickness = 2,
	},
	columnGap = 30, -- studs between the two columns of rooms
	floorSpacing = 10, -- height between two consecutive floors

	-- the room of the tower in the Studio place (`Piece carree`), bounding box
	-- measured there: standing in it is being in the zone
	tower = {
		center = { x = 4983.93, y = 394.33, z = -87.33 },
		size = { x = 162.40, y = 462.17, z = 154.40 },
	},

	-- top surface of the tower's landing reached at each room's step
	-- threshold (QuaisTuning.Stairs.roomSteps), measured in the Studio place
	landings = {
		registre = { x = 5025.39, y = 188.33, z = -122.32 }, -- step 10
		cale = { x = 5025.39, y = 287.33, z = -122.32 }, -- step 50
		caisses = { x = 5025.39, y = 386.33, z = -122.32 }, -- step 90
		arbre = { x = 5025.39, y = 485.33, z = -122.32 }, -- step 130
		titres = { x = 4950.46, y = 534.83, z = -52.09 }, -- step 150
		boss = { x = 5025.39, y = 584.33, z = -122.32 }, -- step 170
	},
	landingSize = 11.385, -- a landing block is this wide, square

	-- a character's root part stands this far above the surface it is on
	standHeight = 3,

	-- the door prompts: one invisible part on each landing ("Entrer") and one
	-- inside each grey room ("Sortir")
	door = {
		partSize = 2, -- the invisible, non-colliding prompt part, a cube
		promptDistance = 8, -- studs, ProximityPrompt.MaxActivationDistance
		-- studs from the root part to the prompt part's centre for the server
		-- to accept a prompt: a bit more than promptDistance
		reach = 12,
		exitInset = 6, -- studs from the room's -z edge to the exit part
		entryGap = 5, -- an entering player stands this far from the exit, inwards
	},

	-- the French names shown on the floors and the prompts, by room id
	names = {
		registre = "Le Registre",
		cale = "La Cale",
		caisses = "Les Caisses",
		arbre = "L'Arbre",
		titres = "Les Titres",
		boss = "Le Boss",
	},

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

	-- a plate under the grey rooms, its top flush with the bottom of the
	-- registre floor: a fall lands there and the registre is one step up
	ground = { size = 400, thickness = 2 },

	-- How the server's greybox looks (RGB 0-255; label sizes in pixels).
	look = {
		floorColor = { 163, 162, 165 },
		groundColor = { 99, 95, 98 },
		tileColor = { 120, 144, 130 },
		bossColor = { 160, 50, 50 },
		labelHeight = 8, -- studs above the part's top
		labelWidth = 260,
		labelTextHeight = 50,
		labelMaxDistance = 150, -- studs
		promptDistance = 10, -- studs, tree tiles
	},
}

return QuaisWorldLayout
