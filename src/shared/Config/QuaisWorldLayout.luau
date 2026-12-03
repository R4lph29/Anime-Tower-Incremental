--!strict
-- Les Quais in the world: every number of the tower of the Studio place, of
-- its rooms and of the doors between them, in studs. Pure data; QuaisWorld
-- turns it into rooms, tiles, landings and doors.
--
-- The real staircase is the tower of the Studio place (every 11th step a
-- landing, drawn and sold by its own scripts); the zone uses its first 88
-- steps. Each room has a door on the tower wall at the corner of its landing
-- (`doors`), bought by walking into it, and is played in a real room of the
-- tower behind it (`realRooms`), entered on foot once the door is open: the
-- registre (E01, step 11), the den (E02, step 22), the crates (E04, step 44),
-- the skill tree (E05, step 55), the titles (E07, step 77) and the boss (E06,
-- step 88). The landings of steps 33 and 66 have no room. Nothing is built
-- away from the tower any more: no grey room, no exit prompt, no teleport
-- into a room.

local QuaisWorldLayout = {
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
		-- The crates: the room "E04 - Quai de pêche" behind the door of step 44
		-- (the user's room 3, 2026-12-05), grown from 32 x 32 to about 44 x 44
		-- inside around its crate area (its front wall, doorway, threshold and
		-- lintel never moved; the back wall went 12 studs further, each side
		-- wall 6; the boat and the winch stand in the two back corners, the
		-- flat basin and the pontoon's planks stay on the floor). Its door is
		-- on its -x face (the room lies east of its landing). Measured by raycasts from
		-- the floor's centre: x 5030.12 (its doorway: the middle of its
		-- threshold, the Seuil) to 5074.93 (the back wall, "Mur du fond"),
		-- z -69.77 to -27.74 (the side walls' inner faces at the floor's
		-- middle x, 5053.42), floor top y 262.58, ceiling y 280.58 (the
		-- Plafond). Six amber lamps (PointLights). Entered on foot.
		caisses = {
			center = { x = 5052.52, y = 271.58, z = -48.755 },
			size = { x = 44.81, y = 18.0, z = 42.02 },
			entryInset = 4,
			doorFace = { x = -1, y = 0, z = 0 },
		},
		-- The skill tree: the room "E05 - Chambre des cartes" behind the door
		-- of step 55 (the user's room 4, 2026-12-05), shrunk from 96 x 96 to
		-- the plates plus 8 studs on every side, about 50 x 67 inside (its
		-- front wall, doorway, threshold and lintel never moved; the back wall
		-- came 29.5 studs nearer, each side wall 22). Its door is on its +z
		-- face, like the registre's under it. Measured by raycasts from the
		-- floor's centre: x 5001.73 to 5051.76 (the side walls), z -196.70
		-- (the back wall) to -129.40 (its doorway: the middle of its
		-- threshold), floor top y 287.33, ceiling y 305.33. Eight amber lamps
		-- (PointLights). Entered on foot.
		arbre = {
			center = { x = 5026.745, y = 296.33, z = -163.05 },
			size = { x = 50.03, y = 18.0, z = 67.3 },
			-- the entry spot stands on the start plate (row 0, in line with the
			-- doorway, 8 studs inside the front wall)
			entryInset = 13.45,
			doorFace = { x = 0, y = 0, z = 1 },
		},
		-- The titles: the room "E07 - Salle des titres" behind the door of step
		-- 77 (the user's room 5, 2026-12-05), built for it from a copy of E06
		-- (same structure, materials and kit): 40 x 40 outside, 38 x 40.8
		-- inside, 22 high; its +x side wall stands 2 studs in from E06's so
		-- that it clears the tower's entrance corridor (Couloir gauche, x
		-- 4970.8). The tower wall (E08_entree_v2, Enceinte_entree_D) was opened
		-- 14 x 16 for its doorway, the drawn door "Porte pleine 7" and the
		-- corner pillar Pilier_12_E08 hidden. Its door is on its -z face (the
		-- room lies at +z of its landing). Measured by raycasts
		-- from the floor's centre: x 4929.53 to 4967.55 (the side walls),
		-- z -45.01 (its doorway: the middle of its threshold) to -4.24 (the
		-- back wall), floor top y 336.83, ceiling y 358.83. The roll circle
		-- (Cercle des titres) lies in the middle of the floor; the ship and the
		-- fresco stand against the side walls; six amber lamps. Entered on foot.
		titres = {
			center = { x = 4948.54, y = 347.83, z = -24.623 },
			size = { x = 38.02, y = 22.0, z = 40.774 },
			entryInset = 4,
			doorFace = { x = 0, y = 0, z = -1 },
		},
		-- The boss: the room "E06 - Arène de Ronce" moved from step 66 (where
		-- no room is meant to be: its doorway in the tower wall is closed
		-- again) to the door of step 88 (the user's room 6, 2026-12-05), turned
		-- half a turn, laid out like E04 at step 44 (the same corner, 99 studs
		-- higher): 42 x 40 outside, 40.8 x 40.0 inside, 22 high, the fight's
		-- reference. The tower wall (E09_gauche_v2, Enceinte_gauche) was opened
		-- 14 x 16 for its doorway, the drawn door "Porte pleine 8" and the
		-- corner pillar Pilier_03_E09 hidden. Its door is on its -x face.
		-- Measured by raycasts from the floor's centre: x 5030.12 (its
		-- doorway: the middle of its threshold) to 5070.93 (the back wall),
		-- z -68.83 to -28.81, floor top y 361.58, ceiling y 383.58. Six amber
		-- lamps. Entered on foot.
		boss = {
			center = { x = 5050.523, y = 372.58, z = -48.8185 },
			size = { x = 40.806, y = 22.0, z = 40.021 },
			entryInset = 4,
			doorFace = { x = -1, y = 0, z = 0 },
		},
	},

	-- Where the crates of a real room lie: the box their centres are drawn
	-- in (a crate is `crate.size` wide around its centre), on the floor. The
	-- caisses': 32 deep (x, from 7.3 studs inside the doorway) x 26 wide (z),
	-- centred across the room; clear of the boat (z > -32.1, x > 5063.4) and
	-- of the winch (z < -65.5, x > 5068.3) in the back corners, every crate at
	-- least 3.8 studs from every wall. The flat basin and the planks (0.2 high)
	-- lie under part of it.
	crateAreas = {
		caisses = {
			center = { x = 5053.6, z = -48.75 },
			size = { x = 32, z = 26 },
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
		caisses = { x = 5021.76, y = 262.58, z = -51.10 }, -- step 44 (E04's door)
		arbre = { x = 5024.03, y = 287.33, z = -121.04 }, -- step 55 (E05's door)
		titres = { x = 4951.82, y = 336.83, z = -53.37 }, -- step 77 (E07's door)
		boss = { x = 5021.76, y = 361.58, z = -51.10 }, -- step 88 (E06's door)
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
	-- den, its door on the tower's west wall, E04 under the caisses, E05
	-- under the arbre), the plaster (Enduit) of the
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
				center = { x = 5028.770, y = 270.583, z = -50.864 },
				facing = { x = -0.99947, y = 0, z = -0.03242 },
				solid = false,
			},
			arbre = {
				center = { x = 5024.268, y = 295.333, z = -128.048 },
				facing = { x = -0.03242, y = 0, z = 0.99947 },
				solid = false,
			},
			titres = {
				center = { x = 4951.584, y = 344.833, z = -46.36 },
				facing = { x = 0.03242, y = 0, z = -0.99947 },
				solid = false,
			},
			boss = {
				center = { x = 5028.771, y = 369.583, z = -50.864 },
				facing = { x = -0.99947, y = 0, z = -0.03242 },
				solid = false,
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

	door = {
		-- studs from the root part to a door's touch part's centre for the
		-- server to accept a touch
		reach = 12,
	},

	-- the room panel's sign standing in each room (a dark board the client
	-- draws the panel on, QuaisPanelController): `center` in world studs,
	-- `size` in the sign's own frame (x across, y up, z its thickness),
	-- `facing` the world unit vector the readable face (the Front face of the
	-- part, CFrame.lookAt(center, center + facing)) looks to.
	-- The registre's stands 1.5 studs off the back wall (z = -162.3, straight
	-- ahead of the player coming in through the door), centred on the room's
	-- x, facing +z (the entry), measured in the Studio place; its top at
	-- y 201.6 stays under the roof beams. Every sign is 20 x 10 studs.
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
		-- the caisses' stands 1.9 studs off its -z side wall (on the right of
		-- a player coming in), facing +z, between the doorway and the winch,
		-- its middle 5.8 studs above the floor: its top stays under the amber
		-- lamps of that wall, which light over it (measured in the place)
		caisses = {
			center = { x = 5051.70, y = 268.38, z = -68.42 },
			size = { x = 20, y = 10, z = 0.5 },
			facing = { x = 0, y = 0, z = 1 },
		},
		-- the arbre's stands 1.8 studs off its -x side wall (on the right of a
		-- player coming in), facing +x, beside the first two rows of plates
		-- (6 studs from their edge), its middle 8.3 studs above the floor;
		-- no lamp of that wall behind it
		arbre = {
			center = { x = 5003.06, y = 295.63, z = -149.45 },
			size = { x = 20, y = 10, z = 0.5 },
			facing = { x = 1, y = 0, z = 0 },
		},
		-- the titres' stands 1.5 studs off its back wall (z -4.1 there), facing
		-- -z (the entry), its middle 7.3 studs above the floor, 4.2 studs right
		-- of the room's middle: the titles page (the client's TitlesBoard, 9
		-- wide, mounted on this sign 15 studs towards -x and a stud towards
		-- the entry) stands on its left on the same wall, half a stud apart,
		-- x 4933.2 to 4942.2, the sign x 4942.7 to 4962.7 (the side walls'
		-- inner faces 4929.5 and 4967.6). The emblem hangs over them.
		titres = {
			center = { x = 4952.71, y = 344.13, z = -5.85 },
			size = { x = 20, y = 10, z = 0.5 },
			facing = { x = 0, y = 0, z = -1 },
		},
		-- the boss's stands about 1.5 studs off its -z side wall (on the right
		-- of a player coming in), facing +z, in the front half of the arena,
		-- its middle 8.3 studs above the floor, under that wall's lamps
		boss = {
			center = { x = 5045.01, y = 369.88, z = -67.29 },
			size = { x = 20, y = 10, z = 0.5 },
			facing = { x = 0, y = 0, z = 1 },
		},
	},
	signColor = { 14, 22, 48 },

	-- the names shown on the floors and the prompts, by room id: the player's
	-- names of the rooms, exactly QuaisText.rooms (tests/QuaisView.spec)
	names = {
		registre = "The Ledger",
		den = "Smugglers' Den",
		caisses = "The Crates",
		arbre = "Skill Tree",
		titres = "Titles",
		boss = "The Boss",
	},

	crate = {
		size = 3, -- a crate is a cube; its position is its centre (crateAreas)
	},

	tree = {
		-- the walk-on plates of the arbre room (ArbreLayout.slot gives the cell):
		-- `rowSpacing` and `columnSpacing` centre to centre, row 0 at
		-- `firstRowOffset` from the room's centre along the way in (from its
		-- door, `doorFace`, towards the back: -20.2 puts row 0 8 studs inside
		-- the front wall, row 4 7.9 studs from the back wall), the columns
		-- across it, -1, 0, 1 (column 1 on the left of a player coming in,
		-- column 0 in line with the doorway); 5 studs of floor between two
		-- columns, 2.5 between two rows
		plateSize = 8,
		plateHeight = 0.4,
		rimOutset = 0.5, -- the coloured rim shows this far outside the plate
		rimHeight = 0.25,
		rowSpacing = 10.5,
		columnSpacing = 13,
		firstRowOffset = -20.2,
		walkWidth = 2, -- the flat strip between two linked plates
		walkHeight = 0.2,
		-- studs from the root part to a plate's centre to buy its node: a plate
		-- is bought by standing on it (its corner is about 6.4 away, a
		-- neighbouring plate's centre at least 6.5 across the gap)
		buyRange = 7,
	},

	-- The rebirth room: "E06b - Rebirth Room" of the Studio place, built
	-- behind the boss room (spec docs/superpowers/specs/2026-12-02-rebirth-design.md)
	-- in E06's construction (limestone shell, threshold, ribs, four amber
	-- lamps, a "Rebirth" sign over its doorway on the arena side), only as big
	-- as it needs: 24 x 20 inside, 22 high. Its doorway is cut 14 x 16 in
	-- E06's back wall, off the wall's middle (the emblem and medallions keep
	-- theirs; the four foam inlays that crossed it wait in
	-- ServerStorage.Zone1_Parked_Decor). It is no room of the session (no
	-- steps, no door to buy): its door opens once the boss of the run is
	-- beaten, and stays open after a first rebirth (QuaisSession.rebirthDoorOpen;
	-- the client draws it). Measured by raycasts from its floor's centre:
	-- x 5071.52 (its side of E06's back wall, the doorway) to 5091.52 (its back
	-- wall), z -47.83 to -23.81, floor top y 361.58, ceiling y 383.58.
	rebirthRoom = {
		center = { x = 5081.52, y = 372.58, z = -35.82 },
		size = { x = 20.0, y = 22.0, z = 24.02 },
		doorFace = { x = -1, y = 0, z = 0 },
		-- the doorway's middle on the arena side of E06's back wall, 8 studs
		-- over the arena's floor, facing into the arena; 14 wide, 16 high
		door = {
			center = { x = 5070.517, y = 369.583, z = -36.193 },
			facing = { x = -0.99947, y = 0, z = -0.03242 },
			width = 14,
		},
		-- the middle of its floor circle (Cercle du rebirth), where the player
		-- stands to rebirth
		spot = { x = 5081.01, z = -35.85 },
		-- the panel the client draws the rebirth button on: off the back wall
		-- by 1.5 studs, facing the doorway, its middle 7.3 over the floor
		sign = {
			center = { x = 5089.77, y = 368.88, z = -35.57 },
			size = { x = 20, y = 10, z = 0.5 },
			facing = { x = -1, y = 0, z = 0 },
		},
	},

	boss = {
		name = "Captain Bramble",
		size = { x = 8, y = 12, z = 8 }, -- the dummy, standing on the room centre
	},

	-- How the server's greybox looks (RGB 0-255; label sizes in pixels).
	look = {
		plateColor = { 30, 34, 42 },
		walkColor = { 52, 58, 70 },
		rimOwned = { 70, 200, 110 }, -- the rim of an owned plate
		rimBuyable = { 255, 200, 60 }, -- buyable now
		rimLocked = { 110, 116, 128 }, -- locked or too expensive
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
	},
}

return QuaisWorldLayout
