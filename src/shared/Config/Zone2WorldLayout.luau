--!strict
-- Where the rooms of zone 2 (Helion Sands) stand. Rooms 99 and 110 follow the
-- Game design spec docs/design/zone2-rooms-99-110-spec.md (2026-12-09); every
-- room was then built in Studio (Workspace['Piece carree'].Zone_02_Helion.
-- Salles) and measured in work/zone2_studio/rooms_layout.json (2026-12-09):
-- the numbers below are those measures.
--
-- Each room has its own frame (spec section 0): the origin is the middle of
-- the door's sill, on top of the room's floor; `along` runs into the room
-- (minus the door's `facing`), `across` to the right of a player walking in,
-- `y` straight up. Every place inside a room is { along, across, y } in that
-- frame; Core/QuaisWorld turns it into the world.
--
-- A room's box is along 0 .. depth, across -width/2 .. width/2 and y 0 ..
-- height, unless `acrossMin`/`acrossMax` (a room off the door's axis) or
-- `floor` (a room that goes down below its door) say otherwise.
--
-- `board`: the support the client draws a room's page on (a SurfaceGui on its
-- Front face), `center` in the frame, `size` { w, h } and `faces` the way
-- its Front face looks, { along, across } in the frame. `chest`: where the
-- client hangs a chest room's floating chest. Both from the Studio markers
-- ("Registre", "Tableau", "Coffre flottant").

export type Local = { along: number, across: number, y: number }

local Zone2WorldLayout = {
	-- the doorway: 14 wide, 16 high (rule 33), as zone 1's
	door = { width = 14, height = 16 },
	rooms = {
		-- landing 99, the sables chest room (Sand Vault): an octagon 68 across
		-- its flats, 26 high, a dig in the middle 2.25 below the terrace
		sables = {
			name = "Sand Vault",
			-- the middle of the doorway on the wall's outer face (world)
			doorCenter = { x = 5024.268, y = 394.333, z = -128.048 },
			facing = { x = -0.0324, y = 0, z = 0.9995 },
			depth = 68, -- along 0 .. 68
			width = 68, -- across -34 .. 34
			height = 26,
			entryInset = 4,
			-- the strike square: 32 x 8 x 32 over the dig's floor, its bottom 4
			-- below its centre (spec section 2)
			strikeSquare = {
				center = { along = 34, across = 0, y = -2.25 + 4 },
				size = { along = 32, y = 8, across = 32 },
			},
			-- 8 over the dig's floor, over the player's head (HUD, Play 2026-12-09:
			-- at 4, the player stood inside it)
			chest = { along = 34, across = 0, y = 5.75 },
			-- the finds' register, on the stele by the edge, facing the dig
			board = {
				center = { along = 6, across = 12, y = 4.1 },
				size = { w = 8, h = 5 },
				faces = { along = 0, across = -1 },
			},
		},
		-- landing 110, the incubators (Sandstorm Incubators): 56 x 84, 26 high
		incubateurs = {
			-- the three upgrades' board at the back, facing the door
			board = {
				center = { along = 83.5, across = 0, y = 7.45 },
				size = { w = 16, h = 7 },
				faces = { along = -1, across = 0 },
			},
			name = "Sandstorm Incubators",
			doorCenter = { x = 4947.083, y = 419.083, z = -123.546 },
			facing = { x = 0.9995, y = 0, z = 0.0324 },
			depth = 84, -- along 0 .. 84
			width = 56, -- across -28 .. 28
			height = 26,
			entryInset = 4,
			-- the round red plates, one per machine (1 to 6): radius 3, their
			-- touch volume a cylinder 4 high above the plate (spec section 3)
			plateRadius = 3,
			plateHeight = 4,
			plates = {
				{ along = 22, across = -10, y = 0 },
				{ along = 22, across = 10, y = 0 },
				{ along = 42, across = -10, y = 0 },
				{ along = 42, across = 10, y = 0 },
				{ along = 62, across = -10, y = 0 },
				{ along = 62, across = 10, y = 0 },
			} :: { Local },
			-- the machines, behind their plates
			machines = {
				{ along = 22, across = -17, y = 0 },
				{ along = 22, across = 17, y = 0 },
				{ along = 42, across = -17, y = 0 },
				{ along = 42, across = 17, y = 0 },
				{ along = 62, across = -17, y = 0 },
				{ along = 62, across = 17, y = 0 },
			} :: { Local },
		},
		-- landing 132, the merchant (Caravan Bazaar): a court 52 wide (along
		-- 3 .. 60) and the merchant's alcove (along 60 .. 70), cloth at 22.
		-- The merchant is not placed yet: the spots wait for him.
		marchand = {
			name = "Caravan Bazaar",
			doorCenter = { x = 5028.77, y = 468.583, z = -50.864 },
			facing = { x = -0.9995, y = 0, z = -0.0324 },
			depth = 70,
			width = 52,
			height = 22,
			entryInset = 4,
			merchantSpot = { along = 59.5, across = 0, y = 0.1 },
			-- the Desert Merchant's model on Roblox (Game design 2026-12-09)
			merchantModel = 117767353272694,
			countdownSpot = { along = 69.2, across = 0, y = 15.6 },
			-- each merchant item on its own spot (Game design 2026-12-09): the
			-- four stalls, then the two stands of the alcove's front; a "Trade"
			-- prompt on each opens the merchant's window
			stalls = {
				fortune = { along = 16, across = -20.5, y = 3 },
				poussiere = { along = 34, across = -20.5, y = 3 },
				flair = { along = 16, across = 20.5, y = 3 },
				vent = { along = 34, across = 20.5, y = 3 },
				mirage = { along = 53.5, across = -10.5, y = 3.3 },
				oasis = { along = 53.5, across = 10.5, y = 3.3 },
			},
		},
		-- landing 154, the deep chest room (Sunken Tomb): 8 steps down a
		-- corridor (along 9.5 .. 21.5) to a vault 40 wide at y -8, its pit 24 x
		-- 24 sunk to -9.6, an elliptic vault up to +18
		profonds = {
			name = "Sunken Tomb",
			doorCenter = { x = 4947.083, y = 518.083, z = -123.546 },
			facing = { x = 0.9995, y = 0, z = 0.0324 },
			depth = 74,
			width = 40,
			floor = -10,
			height = 18,
			entryInset = 5,
			-- the strike square: 24 x 8 x 24 over the pit's floor, its bottom 4
			-- below its centre
			strikeSquare = {
				center = { along = 48, across = 0, y = -9.6 + 4 },
				size = { along = 24, y = 8, across = 24 },
			},
			-- 8 over the pit's floor, over the player's head
			chest = { along = 48, across = 0, y = -1.6 },
			board = {
				center = { along = 26, across = 14, y = -3.9 },
				size = { w = 8, h = 5 },
				faces = { along = 0, across = -1 },
			},
		},
		-- landing 165, the special upgrades (Sun Observatory): a strip along 3
		-- .. 10 and a half disk of radius 24 around (along 10, across 6), open
		-- on the desert, across -18 .. 30, ceiling 16
		speciales = {
			name = "Sun Observatory",
			doorCenter = { x = 4951.584, y = 542.833, z = -46.36 },
			facing = { x = 0.0324, y = 0, z = -0.9995 },
			depth = 34,
			width = 48,
			acrossMin = -18,
			acrossMax = 30,
			height = 16,
			entryInset = 4,
			-- the three buttons on the map table (attribute Speciale on the
			-- part in Studio): what each one buys (Zone2Tuning.Speciales)
			buttons = {
				garderZone1 = { along = 10.25, across = 2.6, y = 2.6 },
				ramassage = { along = 10.25, across = 6, y = 2.6 },
				grandBoost = { along = 10.25, across = 9.4, y = 2.6 },
			},
		},
		-- landing 176, the boss and the rebirth (Sun Palace): a vestibule, a
		-- round arena of radius 32 around along 40, the throne's apse (along
		-- 68 .. 86, a platform at +2.4) and the portal of light behind it
		palais = {
			name = "Sun Palace",
			doorCenter = { x = 5028.77, y = 567.583, z = -50.864 },
			facing = { x = -0.9995, y = 0, z = -0.0324 },
			depth = 86,
			width = 64,
			height = 30,
			entryInset = 4,
			bossSpot = { along = 52, across = 0, y = 0.1 },
			-- the round arena (a 16-gon of radius 32 around along 40): the
			-- Sovereign keeps SouverainTuning.wallMargin off its wall, a
			-- character `playerMargin`; a fight starts `startInset` inside it;
			-- after a lost one the character goes to `exit` (the vestibule)
			arena = {
				center = { along = 40, across = 0 },
				radius = 32,
				playerMargin = 2,
				startInset = 3,
				exit = { along = 6, across = 0 },
			},
			rebirthSpot = { along = 82, across = 0, y = 2.95 },
			-- the throne's apse, from here to the back wall: rebirth 2 is asked
			-- standing in it (behind the veil the Sovereign's defeat opens)
			apseFrom = 68,
			portalCenter = { along = 85.2, across = 0, y = 11.4 },
		},
	},
	-- where a teleport lands outside a door: this far from the doorway, on
	-- the landing
	landingOffset = 4,

	-- The tree of zone 2's annex, "E05b - Annexe de l'arbre", built in Studio
	-- on 2026-12-09 behind E05's back wall and measured
	-- (work/zone2_studio/tree_annex_layout.json): 50 wide, 78 deep, 18 high,
	-- turned as E05. Its 6-wide door is cut in E05's back wall (across 15.5
	-- to 21.5, the left of a player facing that wall), shut by a veil until
	-- the first rebirth (the client hides it, per player). It counts as the
	-- tree room. `origin`: the middle of E05's back wall at floor top;
	-- `along` into the annex; across = (along.z, 0, -along.x), + on the left
	-- of a player walking in. `measured`: a plate is bought standing on it
	-- (buyRange, as in zone 1); false would let it be bought from anywhere in
	-- the tree room.
	treeAnnex = {
		measured = true,
		origin = { x = 5027.8208, y = 287.3333, z = -197.1694 },
		along = { x = 0.0324216, y = 0, z = -0.9994743 },
		alongRange = { 0.5, 78.5 },
		acrossRange = { -25, 25 },
		height = 18,
		plateSize = 8,
		plateHeight = 0.4,
		buyRange = 7,
		-- each plate's centre on the floor (the Plaque_<id> markers)
		centres = {
			depart = { x = 5028.21, y = 287.333, z = -209.163 },
			r1 = { x = 5015.654, y = 287.333, z = -223.078 },
			r2 = { x = 5016.092, y = 287.333, z = -236.57 },
			r3 = { x = 5016.53, y = 287.333, z = -250.063 },
			m1 = { x = 5028.647, y = 287.333, z = -222.656 },
			m2 = { x = 5029.085, y = 287.333, z = -236.149 },
			m3 = { x = 5029.523, y = 287.333, z = -249.642 },
			c1 = { x = 5041.641, y = 287.333, z = -222.235 },
			c2 = { x = 5042.079, y = 287.333, z = -235.727 },
			c3 = { x = 5042.516, y = 287.333, z = -249.22 },
			c4 = { x = 5042.954, y = 287.333, z = -262.713 },
		} :: { [string]: { x: number, y: number, z: number } },
		-- the veil over E05's back wall (Porte_arbre_zone2.Voile)
		veil = { x = 5027.699, y = 292.833, z = -193.421 },
	},
}

return Zone2WorldLayout
