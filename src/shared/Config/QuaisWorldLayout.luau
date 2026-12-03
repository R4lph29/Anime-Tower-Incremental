--!strict
-- Les Quais in the world: every number of the grey rooms, of the tower of the
-- Studio place and of the doors between them, in studs. Pure data; QuaisWorld
-- turns it into rooms, tiles, landings, doors and prompt spots.
--
-- The real staircase is the tower of the Studio place (187 steps, every 11th
-- a landing, drawn and sold by its own scripts). Each room has a door on the
-- tower wall at the corner of its landing (`doors`), bought by walking into
-- it. The registre is played in the real first-floor room of the tower
-- (`realRooms`), the workshop behind its door, and the den in its own tower
-- room (E02, step 22): once the door is open they are entered on foot. Each other room of the zone is a grey room built far away
-- from the user's map (Map_desert-iles, about 2048 studs wide around the
-- origin) and from the tower; walking into its open door moves the player
-- into it, and an exit prompt inside it leads back to the landing.
--
-- The grey rooms keep their stacked shape: two columns of square rooms side
-- by side along x, going up in turn left, right, left... (the bottom left slot,
-- once the grey registre, and the one right of it, once the grey den, stay
-- empty; caisses left, arbre right...),
-- floorSpacing apart in height. No stairs join them.

local QuaisWorldLayout = {
	-- centre of the bottom slot's floor surface (the bottom of the grey rooms),
	-- far from the user's map and from the tower
	origin = { x = 12000, y = 0, z = 0 },

	-- rooms played in the real, decorated rooms of the tower: the inner faces
	-- measured in the Studio place by raycasts from the room's centre. The
	-- registre: x 5011.0 to 5041.1, z -162.3 (the back wall, "Mur du fond") to
	-- -129.2 (its doorway, on the +z face, where the grille "Grille de
	-- l'atelier" stood before it went to ServerStorage),
	-- floor top y 188.3, ceiling y 206.3. No grey geometry and no prompt.
	realRooms = {
		registre = {
			center = { x = 5026.05, y = 197.3, z = -145.75 },
			size = { x = 30.1, y = 18.0, z = 33.1 },
			-- studs inside the door face (+z) where roomEntry stands
			entryInset = 4,
		},
		-- The Smugglers' Den: the room "E02 - Galerie des prises" behind the
		-- door of step 22 (moved there from E05 at step 55 on 2026-12-04, the
		-- user's room 2), about 50 x 50 inside: a bit bigger than its 32 x 32
		-- strike square, 9 studs from the square to each wall (its front wall,
		-- doorway, threshold and lintel never moved). Its door is on its +x
		-- face (`doorFace`: the room lies west of the tower wall, the landing
		-- east of it). Measured by raycasts from the floor's centre: x 4894.43
		-- (the back wall, "Mur du fond") to 4945.73 (its doorway: the middle of
		-- its threshold, the Seuil), z -150.75 to -100.72 (the side walls'
		-- inner faces at the box's middle x, 4920.08: the room is turned 1.86
		-- degrees with the tower, so over its depth they run 1.5 studs askew,
		-- z -150.1 to -151.5 and -100.0 to -101.5 from the front to the back),
		-- floor top y 213.08, ceiling y 231.08 (the Plafond). Its back half lies
		-- west of the tower's measured box: its doorway face is in it. Entered
		-- on foot, no grey geometry.
		den = {
			center = { x = 4920.08, y = 222.08, z = -125.735 },
			size = { x = 51.3, y = 18.0, z = 50.03 },
			entryInset = 4,
			doorFace = { x = 1, y = 0, z = 0 },
		},
	},

	-- The strike square of a room: a floor zone where the character's hammer
	-- loop strikes the chest. `center` is the middle of the zone, 4 studs over
	-- its floor marking, which lies on the floor top at the centre of the
	-- room's floor (the Sol: x 4919.19, z -125.76); `size` its width x (height
	-- of the zone above the floor, a jump included) x depth: 32 x 32 studs (the
	-- user's, 2026-12-04; the room is built around it), clear of the room's
	-- fixtures (measured: nothing stands in its volume; the fresco and the boat
	-- stand against the +z side wall between its ribs, the two hanging lamps
	-- over it 15.5 studs up, and it is 8.5 to 10.5 studs from every wall)
	strikeSquares = {
		den = {
			center = { x = 4919.19, y = 217.08, z = -125.76 },
			size = { x = 32, y = 8, z = 32 },
		},
	},

	-- The floating chest: `center` is its middle, 4 studs above the square's
	-- floor (hammer reach), over the square's centre.
	chests = {
		den = { center = { x = 4919.19, y = 217.08, z = -125.76 } },
	},

	-- The den's two pages, upright invisible parts that carry a SurfaceGui
	-- (the loot page, "Smuggler's Loot", BoardSupport_den; the bonus page,
	-- "Bonuses", BonusSupport_den): portrait, 9 wide x 13 tall studs, perfectly
	-- vertical, 13 studs from the chest to each side along z, both facing the
	-- square's centre (`facing`), their bottom edge 1 stud over the floor (the
	-- middle 7.5 over it: y = floor 213.08 + 7.5). A player who comes in by the
	-- door (+x face) and looks at the chest (towards -x) has +z on the left and
	-- -z on the right: the loot page is on the left (z + 13), the bonus page on
	-- the right (z - 13). Both in the open, on no wall.
	boards = {
		den = {
			center = { x = 4919.19, y = 220.58, z = -112.76 },
			facing = { x = 0, y = 0, z = -1 },
			size = { x = 9, y = 13, z = 0.5 },
		},
		denBonus = {
			center = { x = 4919.19, y = 220.58, z = -138.76 },
			facing = { x = 0, y = 0, z = 1 },
			size = { x = 9, y = 13, z = 0.5 },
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
		den = { x = 4954.08, y = 213.08, z = -123.32 }, -- step 22 (E02's door)
		caisses = { x = 4951.81, y = 435.83, z = -53.36 }, -- step 121
		arbre = { x = 5021.76, y = 460.58, z = -51.10 }, -- step 132
		titres = { x = 4951.81, y = 534.83, z = -53.36 }, -- step 165
		boss = { x = 5024.04, y = 584.33, z = -121.05 }, -- step 187
	},
	landingSize = 14, -- a landing block is this wide, square (a step is as wide)

	-- a character's root part stands this far above the surface it is on
	standHeight = 3,

	-- The door of each room, at the corner of its landing, on the tower wall
	-- (the client draws it, QuaisDoorController; the server puts an invisible
	-- touch part in front of it, QuaisWorldService). `center` is the middle of
	-- the width x height doorway on the wall's outer face, `facing` the
	-- horizontal unit vector from the wall to the landing (the tower is turned
	-- 1.86 degrees). Measured in the Studio place: the front edge of the Seuil
	-- for the rooms with a real opening (E01 under the registre, E02 under the
	-- den, its door on the tower's west wall), the plaster (Enduit) of the
	-- wall for the others (`solid`: no
	-- opening, a dark passage is drawn behind the leaves). y = landing top + 8.
	-- Where the wall is solid, an indigo pillar of the place (Piliers_bois,
	-- Pilier_12_E12, Pilier_03_E13, Pilier_12_E16, Pilier_05_E18) fills the
	-- corner: 2 x 2, its inner face 5.34 studs from the landing's middle along the wall. The
	-- door stops against it (`width` 12.3, its middle 0.85 studs off the
	-- landing's, away from the corner): its other edge stays on the landing's.
	doors = {
		width = 14, -- as wide as a step and a landing, unless a room says less
		height = 16,
		rooms = {
			registre = {
				center = { x = 5024.268, y = 196.333, z = -128.048 },
				facing = { x = -0.03242, y = 0, z = 0.99947 },
				solid = false,
			},
			den = {
				center = { x = 4947.083, y = 221.083, z = -123.546 },
				facing = { x = 0.99947, y = 0, z = 0.03242 },
				solid = false,
			},
			caisses = {
				center = { x = 4952.446, y = 443.833, z = -46.634 },
				facing = { x = 0.03242, y = 0, z = -0.99947 },
				solid = true,
				width = 12.3,
			},
			arbre = {
				center = { x = 5028.498, y = 468.583, z = -51.732 },
				facing = { x = -0.99947, y = 0, z = -0.03242 },
				solid = true,
				width = 12.3,
			},
			titres = {
				center = { x = 4952.446, y = 542.833, z = -46.634 },
				facing = { x = 0.03242, y = 0, z = -0.99947 },
				solid = true,
				width = 12.3,
			},
			boss = {
				center = { x = 5023.408, y = 592.333, z = -127.776 },
				facing = { x = -0.03242, y = 0, z = 0.99947 },
				solid = true,
				width = 12.3,
			},
		},
		-- the touch part in front of a door: as wide as it, `touchDepth` deep
		-- from the wall's face towards the landing (the leaves stand in the
		-- first stud), `touchHeight` high from the landing's top
		touchDepth = 2.5,
		touchHeight = 6,
		-- seconds before the same door answers the same player's touch again
		touchCooldown = 1,
		-- seconds between two refusal messages of the doors to one player
		refusalGap = 2,
	},

	-- the "Sortir" prompt inside each grey room (none for a real room)
	door = {
		partSize = 2, -- the invisible, non-colliding prompt part, a cube
		promptDistance = 8, -- studs, ProximityPrompt.MaxActivationDistance
		-- studs from the root part to a door's touch part or the exit part's
		-- centre for the server to accept them: a bit more than promptDistance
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
	-- ahead of the player coming in through the door), centred on the room's
	-- x, facing +z (the entry), measured in the Studio place; its top at
	-- y 201.6 stays under the roof beams. Every sign is 20 x 10 studs. The grey rooms have no walls: each sign stands free 4
	-- studs inside the room's +z edge (the side away from the exit and the
	-- entry spot, which are near the -z edge), centred on the room's x, its
	-- middle 10 studs above the floor, facing -z (towards the entry). Grey
	-- room centres: x 12000 (caisses, titres) or 12090 (arbre, boss),
	-- z 0, floor y 20 (caisses), 30, 40, 50 (boss); see QuaisWorld.
	signs = {
		registre = {
			center = { x = 5026.05, y = 196.6, z = -160.55 },
			size = { x = 20, y = 10, z = 0.5 },
			facing = { x = 0, y = 0, z = 1 },
		},
		-- the den's stands on its -z side wall (inner face z -150.75, on the
		-- right of a player coming in), 1.5 studs off it facing +z, at the x of
		-- the floor's centre: the back wall carries the room's emblem, which a
		-- 20 stud sign would hide (no amber lamp on that wall behind it). Its
		-- middle 8.3 studs above the floor.
		den = {
			center = { x = 4919.19, y = 221.38, z = -149.25 },
			size = { x = 20, y = 10, z = 0.5 },
			facing = { x = 0, y = 0, z = 1 },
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

	-- the names shown on the floors and the prompts, by room id
	names = {
		registre = "Le Registre",
		den = "Smugglers' Den",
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
		-- the walk-on plates of the arbre room (ArbreLayout.slot gives the cell):
		-- `rowSpacing` and `columnSpacing` centre to centre, row 0 at
		-- `firstRowZ` from the room's centre (the entry side, -z), columns
		-- -1, 0, 1 across x
		plateSize = 8,
		plateHeight = 0.4,
		rimOutset = 0.5, -- the coloured rim shows this far outside the plate
		rimHeight = 0.25,
		rowSpacing = 10.5,
		columnSpacing = 20,
		firstRowZ = -17,
		walkWidth = 2, -- the flat strip between two linked plates
		walkHeight = 0.2,
		-- studs from the root part to a plate's centre to buy its node: a plate
		-- is bought by standing on it (its corner is about 6.4 away, a
		-- neighbouring plate's centre at least 6.5 across the gap)
		buyRange = 7,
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
		plateColor = { 30, 34, 42 },
		walkColor = { 52, 58, 70 },
		rimOwned = { 70, 200, 110 }, -- the rim of an owned plate
		rimBuyable = { 255, 200, 60 }, -- buyable now
		rimLocked = { 110, 116, 128 }, -- locked or too expensive
		tileColor = { 120, 144, 130 },
		-- the den's strike square placeholder: a floor marking and its border
		squareColor = { 60, 120, 200 },
		squareBorderColor = { 255, 200, 60 },
		squareBorder = 0.6, -- studs wide
		squareThickness = 0.2, -- studs high, on the floor
		chestAnchorSize = 1, -- the invisible chest anchor, a cube
		bossColor = { 160, 50, 50 },
		labelHeight = 8, -- studs above the part's top
		labelWidth = 260,
		labelTextHeight = 50,
		labelMaxDistance = 150, -- studs
		promptDistance = 10, -- studs, tree tiles
	},
}

return QuaisWorldLayout
