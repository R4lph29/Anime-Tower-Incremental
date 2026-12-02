--!strict
-- Les Quais in the world: every number of the grey rooms, of the tower of the
-- Studio place and of the doors between them, in studs. Pure data; QuaisWorld
-- turns it into rooms, tiles, landings and prompt spots.
--
-- The real staircase is the tower of the Studio place (187 steps, every 11th
-- a landing, drawn and sold by its own scripts). The registre is played in the real first-floor
-- room of the tower (`realRooms`): the workshop behind the grille that the
-- place's script AccesAtelierArlong opens once the door is bought (the tower's
-- BuyDoor); it is entered on foot, with no prompt. Each other room of the
-- zone is a grey room built far away from the user's map (Map_desert-iles,
-- about 2048 studs wide around the origin) and from the tower; it is entered
-- through a door prompt on the tower's landing of that room and left through
-- an exit prompt inside it.
--
-- The grey rooms keep their stacked shape: two columns of square rooms side
-- by side along x, going up in turn left, right, left... (the bottom left slot,
-- once the grey registre, stays empty; cale right, caisses left...),
-- floorSpacing apart in height. No stairs join them.

local QuaisWorldLayout = {
	-- centre of the bottom slot's floor surface (the bottom of the grey rooms),
	-- far from the user's map and from the tower
	origin = { x = 12000, y = 0, z = 0 },

	-- rooms played in the real, decorated rooms of the tower: the inner faces
	-- measured in the Studio place by raycasts from the room's centre. The
	-- registre: x 5011.0 to 5041.1, z -162.3 (the back wall, "Mur du fond") to
	-- -129.2 (the grille, "Grille de l'atelier", its door, on the +z face),
	-- floor top y 188.3, ceiling y 206.3. No grey geometry and no prompt.
	realRooms = {
		registre = {
			center = { x = 5026.05, y = 197.3, z = -145.75 },
			size = { x = 30.1, y = 18.0, z = 33.1 },
			-- studs inside the door face (+z) where roomEntry stands
			entryInset = 4,
		},
	},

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

	-- top surface of the tower's landing at each room's step threshold
	-- (QuaisTuning.Stairs.roomSteps: the landing is that step), as rebuilt by
	-- tools/studio/stairs_187.luau in the Studio place (14 x 14, the tower
	-- wall corner kept)
	landings = {
		registre = { x = 5024.04, y = 188.33, z = -121.05 }, -- step 11
		cale = { x = 5024.04, y = 287.33, z = -121.05 }, -- step 55
		caisses = { x = 5024.04, y = 386.33, z = -121.05 }, -- step 99
		arbre = { x = 5024.04, y = 485.33, z = -121.05 }, -- step 143
		titres = { x = 4951.81, y = 534.83, z = -53.36 }, -- step 165
		boss = { x = 5024.04, y = 584.33, z = -121.05 }, -- step 187
	},
	landingSize = 14, -- a landing block is this wide, square (a step is as wide)

	-- a character's root part stands this far above the surface it is on
	standHeight = 3,

	-- the price plate stuck on a real room's door (QuaisDoorController, a
	-- local part): against the outer face of the registre's grille (the part
	-- "Grille de l'atelier", centre 5025.6, 194.9, -129.0, 11.4 x 13.2 x 0.3,
	-- measured in the Studio place), facing the landing (+z)
	doorPlate = {
		registre = {
			center = { x = 5025.6, y = 195.4, z = -128.55 },
			size = { x = 10, y = 5.62, z = 0.3 }, -- 16:9, the frame's ratio
			facing = { x = 0, y = 0, z = 1 },
		},
	},

	-- the door prompts: one invisible part on the landing of each grey room
	-- ("Entrer") and one inside it ("Sortir"); none for a real room
	door = {
		partSize = 2, -- the invisible, non-colliding prompt part, a cube
		promptDistance = 8, -- studs, ProximityPrompt.MaxActivationDistance
		-- studs from the root part to the prompt part's centre for the server
		-- to accept a prompt: a bit more than promptDistance
		reach = 12,
		exitInset = 6, -- studs from the room's -z edge to the exit part
		entryGap = 5, -- an entering player stands this far from the exit, inwards
	},

	-- the room panel's sign standing in each room (a dark board the client
	-- draws the panel on, QuaisPanelController): `center` in world studs,
	-- `size` in the sign's own frame (x across, y up, z its thickness),
	-- `facing` the world unit vector the readable face (the Front face of the
	-- part, CFrame.lookAt(center, center + facing)) looks to.
	-- The registre's stands 1.5 studs off the back wall (z = -162.3, straight
	-- ahead of the player coming in through the grille), centred on the room's
	-- x, facing +z (the entry), measured in the Studio place; its top at
	-- y 201.6 stays under the roof beams. Every sign is 20 x 10 studs. The grey rooms have no walls: each sign stands free 4
	-- studs inside the room's +z edge (the side away from the exit and the
	-- entry spot, which are near the -z edge), centred on the room's x, its
	-- middle 10 studs above the floor, facing -z (towards the entry). Grey
	-- room centres: x 12000 (caisses, titres) or 12090 (cale, arbre, boss),
	-- z 0, floor y 10 (cale), 20, 30, 40, 50 (boss); see QuaisWorld.
	signs = {
		registre = {
			center = { x = 5026.05, y = 196.6, z = -160.55 },
			size = { x = 20, y = 10, z = 0.5 },
			facing = { x = 0, y = 0, z = 1 },
		},
		cale = {
			center = { x = 12090, y = 20, z = 26 },
			size = { x = 20, y = 10, z = 0.5 },
			facing = { x = 0, y = 0, z = -1 },
		},
		caisses = {
			center = { x = 12000, y = 30, z = 26 },
			size = { x = 20, y = 10, z = 0.5 },
			facing = { x = 0, y = 0, z = -1 },
		},
		arbre = {
			center = { x = 12090, y = 40, z = 26 },
			size = { x = 20, y = 10, z = 0.5 },
			facing = { x = 0, y = 0, z = -1 },
		},
		titres = {
			center = { x = 12000, y = 50, z = 26 },
			size = { x = 20, y = 10, z = 0.5 },
			facing = { x = 0, y = 0, z = -1 },
		},
		boss = {
			center = { x = 12090, y = 60, z = 26 },
			size = { x = 20, y = 10, z = 0.5 },
			facing = { x = 0, y = 0, z = -1 },
		},
	},
	signColor = { 14, 22, 48 },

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

	-- a plate under the grey rooms, its top one floor slab below the origin
	-- (the bottom slot): a fall lands there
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
