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
		-- (the user's room 3), sized from its game on 2026-12-03 (round 10,
		-- tools/studio/rooms_by_level_design.luau): a collecting floor for 80
		-- crates 7 studs apart (a rebirth brings 3x, two bring 9x more of them,
		-- Caisses.crowd), room to run around them and 7.7 studs of floor along
		-- every wall, about 68 wide x 82 deep inside, 44 high (was 42 x 45, 18;
		-- then 22 high; taller on 2026-12-03, round 10c, rule 33:
		-- tools/studio/rooms_taller.luau; 98 studs stay clear over its floor, up
		-- to the boss arena's floor; its front wall, doorway, threshold and
		-- lintel never moved). Its door is
		-- on its -x face (the room lies east of its landing). Measured by
		-- raycasts from the floor's centre: x 5030.12 (its doorway: the middle
		-- of its threshold, the Seuil) to 5111.93 (the back wall, "Mur du
		-- fond"), z -82.17 to -14.14 (the side walls' inner faces at the floor's
		-- middle x, 5071.9: the room is turned 1.86 degrees, so over its depth
		-- they run 2.6 studs askew), floor top y 262.58, ceiling y 306.58 (the
		-- Plafond). Twelve amber lamps; the boat and the winch in the back
		-- corners. Entered on foot. Since round 13 (rule 35) the crates lie on
		-- the pick-up pier in front of the entry (crateAreas.caisses), no
		-- longer over the whole floor.
		caisses = {
			center = { x = 5071.023, y = 284.58, z = -48.154 },
			size = { x = 81.806, y = 44.0, z = 68.036 },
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
		-- 77 (the user's room 5), sized from its game on 2026-12-03 (round 10,
		-- references 38 to 42): the roll circle in the middle, the titles index
		-- (30 x 16.9) flat on the back wall, the upgrades panel on the right
		-- wall (-x, for a player coming in), the guide by the entry, a spot for
		-- a Robux stand. About 68 x 59 inside, 44 high (was 38 x 41, 22 high;
		-- taller in round 10c, rule 33: nothing stands over it): it grew
		-- west and back; its +x side wall stays where it was, clear of the
		-- tower's entrance corridor (Couloir gauche, x 4970.4), and its front
		-- wall, doorway, threshold and lintel never moved. Its door is on its -z
		-- face (the room lies at +z of its landing). Measured by raycasts from
		-- the floor's centre: x 4899.23 to 4967.27 (the side walls, at z
		-- -15.0), z -45.01 (its doorway: the middle of its threshold) to 13.78
		-- (the back wall), floor top y 336.83, ceiling y 380.83. Six amber
		-- lamps; the ship by the west wall, the fresco by the east wall, the
		-- emblem on the back wall's east part. Entered on foot.
		titres = {
			center = { x = 4933.248, y = 358.83, z = -15.6165 },
			size = { x = 68.036, y = 44.0, z = 58.787 },
			entryInset = 4,
			-- the entry spot in line with the doorway (x 4951.58), not in the
			-- room's middle: the room grew west
			entryAcross = 4951.58,
			doorFace = { x = 0, y = 0, z = -1 },
		},
		-- The boss: the room "E06 - Arène de Ronce" behind the door of step 88
		-- (the user's room 6), an arena since 2026-12-03 (round 10): about 89 x
		-- 88 inside, 80 high (was 41 x 40, 22 high, then 40; taller in round
		-- 10c, rule 33: nothing stands over it), the boss at its far side
		-- (`boss.spot`), the duel circle in its middle, no room panel. Its front
		-- wall, doorway, threshold and lintel never moved; the rebirth room
		-- moved back with its back wall. Its door is on its -x face. Measured
		-- by raycasts from the floor's centre: x 5030.12 (its doorway: the
		-- middle of its threshold) to 5119.43 (the back wall), z -92.06 to
		-- -4.01, floor top y 361.58, ceiling y 441.58. Twenty-eight amber
		-- lamps in two rows, 30 studs apart. Entered on foot.
		boss = {
			center = { x = 5074.773, y = 401.58, z = -48.033 },
			size = { x = 89.306, y = 80.0, z = 88.046 },
			entryInset = 4,
			doorFace = { x = -1, y = 0, z = 0 },
		},
	},

	-- Where the crates of a real room lie: the box their centres are drawn
	-- in (a crate is `crate.size` wide around its centre), `lift` studs over
	-- the floor. The caisses' (rule 35, round 13, 2026-12-03,
	-- tools/studio/crate_pier.luau): the pick-up pier, a raised wooden deck
	-- (`deck`) in line with the doorway, edged with a turquoise trim, border
	-- posts and a rope, open on the side of the entry; the crates spawn on it
	-- only, so the player picks them up without running across the room. The
	-- crates' centres: 36 deep (x) x 28 wide (z) around the deck's middle,
	-- 10 x 8 slots 4 studs apart (Caisses.groundGrid), every crate 1.9 studs
	-- or more inside the deck's edge (clear of its posts).
	crateAreas = {
		caisses = {
			center = { x = 5078.683, z = -49.235 },
			size = { x = 36, z = 28 },
			lift = 0.5, -- the deck's top over the floor
			-- the deck, in the room's frame (turned 1.86 degrees with the
			-- tower): `depth` along `along` (the way in, from the doorway to
			-- the back wall), `width` across it, around `center`; its top
			-- `lift` over the floor. Its near edge 25.5 studs inside the front
			-- wall (the notice stand stands between), its far edge 11.3 studs
			-- from the back wall (the strip of water and the moored boat).
			deck = {
				center = { x = 5078.683, z = -49.235 },
				along = { x = 0.9994743, y = 0, z = 0.0324216 },
				depth = 44,
				width = 36,
			},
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
		-- The titles index (reference 38, the part BoardSupport_titresIndex):
		-- flat on the titres' back wall (its face 0.05 off it, facing the
		-- room, square to the wall: the room is turned 1.86 degrees), 30 x
		-- 16.875 (16:9), centred on the room's middle x, its bottom 1.5 studs
		-- over the floor; the emblem hangs east of it.
		titresIndex = {
			center = { x = 4932.32, y = 346.771, z = 13.597 },
			facing = { x = 0.0324216, y = 0, z = -0.9994743 },
			size = { x = 30, y = 16.875, z = 0.2 },
		},
		-- The title upgrades (reference 40, BoardSupport_titresUpgrades): flat
		-- on the right wall (-x) for a player coming in, 16 x 10.4 (800:520),
		-- its middle 6.5 studs over the floor, across from the roll circle,
		-- between that wall's lamps.
		titresUpgrades = {
			center = { x = 4899.424, y = 343.333, z = -16.335 },
			facing = { x = 0.9994743, y = 0, z = 0.0324216 },
			size = { x = 16, y = 10.4, z = 0.2 },
		},
	},

	-- The GUIDE sign of each room (reference 42, the part GuideSupport_<room>):
	-- a standing board on two posts near the entry, 10 x 5.625 (16:9), its
	-- middle 5.3 studs over the floor, 1.5 studs off a side wall, the first 2
	-- to 12 studs inside the front wall, facing across the room (the player
	-- sees it on coming in). On the right of a player coming in, but the
	-- titres' on the left (its right wall carries the upgrades) and the
	-- registre's on the inside of its front wall, left of the doorway, 9 wide
	-- and higher, over the mooring post (its side walls are full: fresco,
	-- barrels, ship, crates). The caisses' (rule 36, rounds 13 and 13b) hangs
	-- beside its room panel under one gantry over the way in, 16 studs inside
	-- the doorway's plane, both facing the doorway square: the guide left of
	-- the doorway's axis, the panel right of it, 0.75 studs apart, each
	-- 26 degrees off straight ahead for a player coming in; their tops level
	-- 18 studs over the floor (the panel's bottom at 8, over the heads). It
	-- has no posts of its own (`hungGuides`): the gantry's posts and beam are
	-- place parts (tools/studio/crate_pier.luau). Placed and checked clear of
	-- every fixture in the Studio place.
	guides = {
		registre = {
			center = { x = 5036.014, y = 197.333, z = -130.669 },
			facing = { x = 0.0324216, y = 0, z = -0.9994743 },
			size = { x = 9, y = 5.0625, z = 0.3 },
		},
		den = {
			center = { x = 4938.193, y = 218.383, z = -148.657 },
			facing = { x = -0.0324216, y = 0, z = 0.9994743 },
			size = { x = 10, y = 5.625, z = 0.3 },
		},
		caisses = {
			center = { x = 5045.017, y = 277.771, z = -58.216 },
			facing = { x = -0.9994743, y = 0, z = -0.0324216 },
			size = { x = 10, y = 5.625, z = 0.3 },
		},
		arbre = {
			center = { x = 5049.379, y = 292.633, z = -136.939 },
			facing = { x = -0.9994743, y = 0, z = -0.0324216 },
			size = { x = 10, y = 5.625, z = 0.3 },
		},
		titres = {
			center = { x = 4966.452, y = 342.133, z = -36.173 },
			facing = { x = -0.9994743, y = 0, z = -0.0324216 },
			size = { x = 10, y = 5.625, z = 0.3 },
		},
		boss = {
			center = { x = 5036.785, y = 366.883, z = -6.771 },
			facing = { x = 0.0324216, y = 0, z = -0.9994743 },
			size = { x = 10, y = 5.625, z = 0.3 },
		},
	},
	guideColor = { 44, 30, 24 }, -- the board and its posts, dark wood
	guidePost = 0.5, -- a post's side, studs
	-- the guides that hang from a place gantry instead of standing on their
	-- own two posts (the server makes no posts for them)
	hungGuides = { caisses = true } :: { [string]: boolean },

	-- The titres' roll circle (Cercle des titres, 16 across): standing in it
	-- rolls titles. `center` on the floor top.
	rollCircle = {
		center = { x = 4933.256, y = 336.833, z = -15.238 },
		radius = 8,
	},

	-- Where a room's Robux stand will stand (rule 26, later): a spot on the
	-- floor and the way its face looks. The titres': by the right wall, behind
	-- the upgrades panel's lamp, facing into the room.
	robuxStands = {
		titres = {
			center = { x = 4903.664, y = 336.833, z = 2.552 },
			facing = { x = 0.9994743, y = 0, z = 0.0324216 },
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
				facing = { x = -0.0324216, y = 0, z = 0.9994743 },
				solid = false,
			},
			den = {
				center = { x = 4947.083, y = 221.083, z = -123.546 },
				facing = { x = 0.9994743, y = 0, z = 0.0324216 },
				solid = false,
			},
			caisses = {
				center = { x = 5028.770, y = 270.583, z = -50.864 },
				facing = { x = -0.9994743, y = 0, z = -0.0324216 },
				solid = false,
			},
			arbre = {
				center = { x = 5024.268, y = 295.333, z = -128.048 },
				facing = { x = -0.0324216, y = 0, z = 0.9994743 },
				solid = false,
			},
			titres = {
				center = { x = 4951.584, y = 344.833, z = -46.36 },
				facing = { x = 0.0324216, y = 0, z = -0.9994743 },
				solid = false,
			},
			boss = {
				center = { x = 5028.771, y = 369.583, z = -50.864 },
				facing = { x = -0.9994743, y = 0, z = -0.0324216 },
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
		-- the caisses' hangs under the gantry over the way in (rule 36, rounds
		-- 13 and 13b), right of the doorway's axis, beside the guide (0.75 studs
		-- between them), 16 studs inside the doorway's plane, facing the doorway
		-- square, its middle 13 studs over the floor (its bottom at 8); the
		-- gantry's posts and beam are place parts (tools/studio/crate_pier.luau)
		caisses = {
			center = { x = 5044.506, y = 275.583, z = -42.474 },
			size = { x = 20, y = 10, z = 0.5 },
			facing = { x = -0.9994743, y = 0, z = -0.0324216 },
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
		-- the titres' stands 1.5 studs off its +x side wall (on the left of a
		-- player coming in), facing into the room, between the guide and the
		-- fresco, its middle 7.3 studs above the floor. The boss room has no
		-- room panel (rule 22): its fight window is on screen.
		titres = {
			center = { x = 4965.731, y = 344.133, z = -13.944 },
			size = { x = 20, y = 10, z = 0.5 },
			facing = { x = -0.9994743, y = 0, z = -0.0324216 },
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
	-- as it needs: 20 x 24 inside, 44 high (22 before round 10c). Its doorway is cut 14 x 16 in
	-- E06's back wall, off the wall's middle (the emblem and medallions keep
	-- theirs). It moved 48.5 studs back with that wall on 2026-12-03 (round
	-- 10). It is no room of the session (no steps, no door to buy): its door
	-- opens once the boss of the run is beaten, and stays open after a first
	-- rebirth (QuaisSession.rebirthDoorOpen; the client draws it). Measured by
	-- raycasts from its floor's centre: x 5119.99 (its side of E06's back
	-- wall, the doorway) to 5139.99 (its back wall), z -46.25 to -22.24,
	-- floor top y 361.58, ceiling y 405.58.
	rebirthRoom = {
		center = { x = 5129.99, y = 383.58, z = -34.2475 },
		size = { x = 20.0, y = 44.0, z = 24.013 },
		doorFace = { x = -1, y = 0, z = 0 },
		-- the doorway's middle on the arena side of E06's back wall, 8 studs
		-- over the arena's floor, facing into the arena; 14 wide, 16 high
		door = {
			center = { x = 5118.991, y = 369.583, z = -34.621 },
			facing = { x = -0.9994743, y = 0, z = -0.0324216 },
			width = 14,
		},
		-- the middle of its floor circle (Cercle du rebirth), where the player
		-- stands to rebirth
		spot = { x = 5129.484, z = -34.278 },
		-- the panel the client draws the rebirth button on: off the back wall
		-- by 1.5 studs, facing the doorway, its middle 7.3 over the floor
		sign = {
			center = { x = 5138.244, y = 368.88, z = -33.998 },
			size = { x = 20, y = 10, z = 0.5 },
			facing = { x = -1, y = 0, z = 0 },
		},
	},

	boss = {
		name = "Captain Bramble",
		size = { x = 8, y = 12, z = 8 }, -- the dummy
		-- where it stands on the arena's floor: at the far side, in line with
		-- the doorway, 19 studs from the back wall (the duel circle and the
		-- arena's middle lie between it and the entry)
		spot = { x = 5100.13, z = -47.239 },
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
