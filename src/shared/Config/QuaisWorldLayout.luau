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
-- the upgrade tree (E05, step 55), the titles (E07, step 77) and the boss (E06,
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
		-- crates 7 studs apart (a rebirth no longer adds crates, rule 88), room to run around them and 7.7 studs of floor along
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
		-- The upgrade tree: the room "E05 - Chambre des cartes" behind the door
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
	-- its floor marking, which lies on the floor top near the centre of the
	-- room's floor (the Sol: x 4919.19, z -125.76; see `along` below); `size` its width x (height
	-- of the zone above the floor, a jump included) x depth: 32 x 32 studs (the
	-- user's, 2026-12-04; the room is built around it), clear of the room's
	-- fixtures (measured: nothing stands in its volume; the fresco and the boat
	-- stand against the +z side wall between its ribs, the two hanging lamps
	-- over it 15.5 studs up, and it is 8.5 to 10.5 studs from every wall)
	-- `along`: the horizontal unit vector its `size.x` side runs along, square
	-- with the floor tiles (rules 86 and 101, 2026-12-04). The Sol is turned
	-- with the tower (yaw -91.858 degrees in Studio: its LookVector is
	-- (0.9994743, 0, 0.0324216)), so a square built on the world axes sat 1.86
	-- degrees askew of its 4-stud tiles. Its edges lie on tile joints: the
	-- Sol's tiles start at its corner (measured in Studio with
	-- tools/studio/chest_room_square.luau: joints at 2 mod 4 across, 2.75 mod
	-- 4 along, from the Sol's centre in its own frame), so the square's centre
	-- sits 2 studs right of the Sol's centre (towards -z) and 1.25 towards the
	-- doorway: a 32-stud side is 8 whole tiles.
	strikeSquares = {
		den = {
			center = { x = 4920.5051, y = 217.08, z = -127.7197 },
			size = { x = 32, y = 8, z = 32 },
			along = { x = 0.9994743, y = 0, z = 0.0324216 },
		},
	},

	-- The floating chest: `center` is its middle, 4 studs above the square's
	-- floor (hammer reach), over the square's centre.
	chests = {
		den = { center = { x = 4920.5051, y = 217.08, z = -127.7197 } },
	},

	-- The den's two pages, upright invisible parts that carry a SurfaceGui
	-- (the loot page, "Smuggler's Loot", BoardSupport_den; the bonus page,
	-- "Bonuses", BonusSupport_den), floating in the open over the two BACK
	-- corners of the strike square (rules 86 and 101, reference 01): portrait,
	-- 7 wide x 10.11 tall (the pages' 630 x 910 canvas), perfectly vertical,
	-- each over its corner (16 studs behind the square's centre along the way
	-- in, its middle 14.5 to the side: the corner, 16 to the side, lies under
	-- its outer part and 4 studs of floor or more stay between it and the
	-- side wall, clear of the boat), their bottom edge 1.5 studs over the floor
	-- (y = floor 213.08 + 1.5 + 5.055). They are square with the floor tiles:
	-- both face the doorway along the room's way in (`facing` = the square's
	-- `along`), so every spot of the square is in front of them and the chest
	-- shows between them. A player who comes in by the door (+x face) and looks
	-- at the chest (towards -x) has +z on the left: the loot page is over the
	-- back-left corner, the bonus page over the back-right one.
	boards = {
		den = {
			center = { x = 4904.0434, y = 219.635, z = -113.7461 },
			facing = { x = 0.9994743, y = 0, z = 0.0324216 },
			size = { x = 7, y = 10.11, z = 0.2 },
		},
		denBonus = {
			center = { x = 4904.9836, y = 219.635, z = -142.7309 },
			facing = { x = 0.9994743, y = 0, z = 0.0324216 },
			size = { x = 7, y = 10.11, z = 0.2 },
		},
		-- The titles index (reference 38, the part BoardSupport_titresIndex):
		-- flat on the titres' back wall, facing the room, square to the wall
		-- (the room is turned 1.86 degrees), 28 x 15.75 (16:9), centred on the
		-- room's middle x between the bay's two pilasters. Raised (rule 73,
		-- 2026-12-04): the wainscot's cap line (CapLine_B1, top y 341.13, 0.4
		-- to 0.65 in front of the wall) ran across the old board (bottom 1.5
		-- over the floor) and read as the board sunk in the wall; now its
		-- bottom is 4.74 over the floor (y 341.58), 0.44 over the cap line,
		-- its top 0.45 under the bay's hanging banner (Banner_Wall, bottom y
		-- 357.78). Its back face 0.08 off the wall's face (81 Studio raycasts
		-- in Edit: 0.077 to 0.083), the drawn front face 0.28 off; no wall
		-- decor part inside it or 2 studs in front of it. The emblem hangs
		-- east of it.
		titresIndex = {
			center = { x = 4932.321, y = 349.45, z = 13.567 },
			facing = { x = 0.0324216, y = 0, z = -0.9994743 },
			size = { x = 28, y = 15.75, z = 0.2 },
		},
		-- No title upgrades board on the right wall (rule 65, 2026-12-04): the
		-- two upgrades are on the room panel.
	},

	-- The GUIDE sign of each room (reference 42, the part GuideSupport_<room>):
	-- a standing board on two posts near the entry, 10 x 5.625 (16:9), its
	-- middle 5.3 studs over the floor, 1.5 studs off a side wall, the first 2
	-- to 12 studs inside the front wall, facing across the room (the player
	-- sees it on coming in). On the right of a player coming in, but the
	-- titres' on the left (its right wall carries the upgrades) and the
	-- registre's on the inside of its front wall, left of the doorway, 9 wide
	-- and higher, over the mooring post (its side walls are full: fresco,
	-- barrels, ship, crates), flat on that wall 0.05 off it with no posts
	-- (its posts went 0.35 into the wall, rule 61). The caisses' (rule 62) lies flat on the left wall
	-- (-z) beside its room panel, the guide nearer the doorway, 0.35 studs off
	-- the wall (0.05 clear plus half the board's thickness), their middles 9.4
	-- studs over the floor, 8 to 18 studs inside the doorway's plane. It has no
	-- posts of its own (`hungGuides`: it is a wall board). Placed and checked
	-- clear of every fixture in the Studio place.
	-- The arbre has no guide (rule 64: its plates on the floor say enough).
	guides = {
		registre = {
			center = { x = 5036.01, y = 197.333, z = -130.549 },
			facing = { x = 0.0324216, y = 0, z = -0.9994743 },
			size = { x = 9, y = 5.0625, z = 0.3 },
		},
		den = {
			center = { x = 4938.193, y = 218.383, z = -148.657 },
			facing = { x = -0.0324216, y = 0, z = 0.9994743 },
			size = { x = 10, y = 5.625, z = 0.3 },
		},
		caisses = {
			center = { x = 5043.007, y = 272.0, z = -82.857 },
			facing = { x = -0.0324216, y = 0, z = 0.9994743 },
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
	-- the guides that lie on a wall or hang from a place gantry instead of
	-- standing on their own two posts (the server makes no posts for them)
	hungGuides = { caisses = true, registre = true } :: { [string]: boolean },

	-- The titres' roll circle: standing in it shows the roll HUD (the roll and
	-- the automatic roll). `center` on the floor top. 24 across since rule 74
	-- (2026-12-04, 1.5 times the place's disc of 16): the server sizes the
	-- place's disc `part` to it at run time (QuaisWorldService). Measured in
	-- Studio: nothing stands within 18 studs of its centre (floor to 10 up),
	-- the walls 29 to 34 studs away, the titles index 17 studs past its edge.
	rollCircle = {
		center = { x = 4933.256, y = 336.833, z = -15.238 },
		radius = 12,
		part = "Cercle des titres",
		-- the last title rolled, over the circle's centre (rule 81): a sign
		-- `width` studs wide (0.3 as tall), its middle `height` studs over the
		-- floor, seen up to `maxDistance` studs (checked in Play). Its foot
		-- clears the worn title over the head of a character standing on the
		-- centre (rule 84, TitleRarities.head: head centre about 5.7 over the
		-- floor + 3.0, 0.55 tall since rule 92, so its top is near 9.0; it was
		-- 10.2): 7.6 before the head title, raised to 12.3 so the two signs
		-- never overlap (fix 3, Play).
		lastTitle = { height = 12.3, width = 11, maxDistance = 140 },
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
		-- the den's: the chest room's upgrades board (rules 87 and 101,
		-- reference 99: More Loot, Faster Hits, Chest Luck), flat on its -z
		-- side wall (on the right of a player coming in), left of the GUIDE
		-- sign (rule 36: the two side by side near the entry, 4 studs between
		-- them), at the floor centre's x: the back wall carries the room's
		-- emblem. The wall turns 1.86 degrees with the tower, so the board
		-- faces (-0.0324, 0, 0.9995), its back 0.05 off the wall's inner face
		-- (Studio raycasts, tools/studio/chest_room_square.luau). Its middle
		-- 8.3 studs above the floor.
		den = {
			center = { x = 4919.1807, y = 221.38, z = -150.469 },
			size = { x = 20, y = 10, z = 0.5 },
			facing = { x = -0.0324216, y = 0, z = 0.9994743 },
		},
		-- the caisses' lies flat on the LEFT wall (-z) for a player coming in
		-- (rule 62, 2026-12-04), right of the guide (1 stud between them), both in
		-- the wall's plane 0.35 studs off its inner face (0.05 clear plus half
		-- the board), 13 to 33 studs inside the doorway's plane, their middles 9.4
		-- studs over the floor; the wall turns 1.86 degrees with the tower, so
		-- they face (-0.0324, 0, 0.9995). The lamps on that wall are place parts.
		caisses = {
			center = { x = 5058.995, y = 272.0, z = -82.238 },
			size = { x = 20, y = 10, z = 0.5 },
			facing = { x = -0.0324216, y = 0, z = 0.9994743 },
		},
		-- the arbre has none (rule 72, 2026-12-04): its list board on the wall
		-- went, the plates on the floor say everything (each plate shows its
		-- name, effect and price)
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
		den = "The Smuggler's Chest",
		caisses = "The Crates",
		arbre = "Upgrade Tree",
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
		-- the front wall, row 3 9.4 studs from the back wall), the columns
		-- across it, -1, 0, 1 (column 1 on the left of a player coming in,
		-- column 0 in line with the doorway); 5 studs of floor between two
		-- columns, 2.5 between two rows
		plateSize = 8,
		plateHeight = 0.4,
		rimOutset = 0.5, -- the coloured rim shows this far outside the plate
		rimHeight = 0.25,
		rowSpacing = 13.5, -- 4 rows (rule 64), spread over the room as 5 were at 10.5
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
		-- the recap board (rule 67, 2026-12-04; QuaisView.rebirthRecap, drawn by
		-- the client): flush on the back wall over the panel, between its two
		-- pilasters, its middle 18 over the floor (the wall's face measured in
		-- Studio at x 5139.98)
		recap = {
			center = { x = 5139.87, y = 379.58, z = -33.94 },
			size = { x = 16, y = 9, z = 0.2 },
			facing = { x = -0.9994743, y = 0, z = -0.0324216 },
		},
		-- the shut doorway to the zone 2 stairs in the south wall (rule 67,
		-- tools/studio/rebirth_zone2_door.luau: 5 x 8.5, bars, four steps
		-- behind): the client hangs the "Zone 2" sign (QuaisView.nextZone) on
		-- its bars, on the room's side
		nextZone = {
			center = { x = 5125.996, y = 366.783, z = -46.049 },
			size = { x = 4.6, y = 2.8, z = 0.1 },
			facing = { x = -0.0324216, y = 0, z = 0.9994743 },
		},
	},

	-- The round arena inside the boss room (rule 66, 2026-12-04; Studio
	-- `E06 > Décor > Arena_Round`, tools/studio/boss_arena_round.luau): a low
	-- round wall in the room's limestone with a ring of pillars, its inner
	-- face `radius` studs from `center` (the room's middle), as big as the
	-- room allows with the way in kept clear. Two gates, `gateWidth` wide: the
	-- front one where the axis of the room's door meets the circle, the back
	-- one where the rebirth door's axis does (`gates`: degrees, atan2(dz, dx)
	-- from the centre). Ronce keeps Boss.ronce.wallMargin off the inner face,
	-- a character `playerMargin`. A fight starts once a character stands
	-- `startInset` inside it; while it runs the gates are shut (the client
	-- draws them) and a character outside the circle is put back in
	-- (QuaisServerLogic.step). After a lost fight the character is put on
	-- `exit`, the floor between the room's door and the front gate.
	arena = {
		center = { x = 5074.773, z = -48.033 },
		radius = 38,
		wallHeight = 4.5, -- the low wall, from the floor
		wallThickness = 1.6,
		gates = { front = -176.06, back = 20.22 },
		gateWidth = 12,
		-- the limestone posts either side of a gate (tangent side, height) and
		-- the dark timber lintel on them; the client's bars drop from under it
		gatePost = 2.4,
		gateHeight = 9,
		lintelHeight = 1.2,
		lintelDepth = 2,
		playerMargin = 2,
		startInset = 3,
		exit = { x = 5032.6, z = -50.77 },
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
		rimOwned = { 60, 170, 94 }, -- the rim of an owned plate (15 % dimmer, rule 64)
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

	-- Every lantern of the zone is lit (rule 116). The place's decor pass
	-- (tools/studio/wall_decor_rule93.luau) switched off every other wall
	-- lantern's PointLight for a phone light budget, so half the lanterns
	-- read as dead. QuaisWorldService lights them all at start under
	-- Workspace["Piece carree"], by the lantern part's name: its own
	-- PointLight on (made if missing, inside our Workspace.Quais.Lanterns),
	-- no shadow, the kind's brightness and range (smaller than the decor
	-- pass's 1.2 / 16 on the wall ones, so twice the lamps do not double the
	-- light on the walls, rule 41), and a cheap Neon glow over the glass
	-- (`glow`: the box as a share of the lantern's size, at its LightPoint),
	-- translucent so the panes still show. `at` is the attachment the light
	-- and glow sit on; `light` false keeps the part's own light untouched
	-- but on. The kit gallery's lantern (Kit_quais) counts too.
	lanterns = {
		color = { 255, 190, 120 }, -- the warm amber of the decor pass
		glowColor = { 255, 190, 110 },
		glowTransparency = 0.72,
		kinds = {
			WallLantern = {
				at = "LightPoint",
				brightness = 0.9,
				range = 14,
				glow = { x = 0.64, y = 0.31, z = 0.6 },
			},
			HangingLantern = {
				at = "LightPoint",
				brightness = 0.5,
				range = 18,
				glow = { x = 0.7, y = 0.3, z = 0.7 },
			},
			-- the pier's lamp posts and the floors' small Neon lanterns: their
			-- own light, switched on, nothing else
			LampPost = { at = "LampSpot" },
			Lanterne = {},
			-- the Quais_Lanterne model's glass piece (E01's two, the kit's)
			Lanterne4 = { brightness = 1, range = 14 },
		},
	},
}

return QuaisWorldLayout
