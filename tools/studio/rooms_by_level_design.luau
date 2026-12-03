--!strict
-- Studio script, Edit mode (command bar, or the Studio MCP's execute_luau):
-- sizes three rooms of Zone_01_Arlong from their level design (plan:
-- docs/superpowers/specs/2026-12-03-rooms-level-design.md, round 10):
--   E04 - Quai de pêche (the crates): 68 x 80 inside, 22 high (was 42 x 44, 18)
--   E07 - Salle des titres: 68 x 58 inside, 22 high (was 38 x 40.8), grown
--         west and back: its east wall stays clear of the tower's corridor
--   E06 - Arène de Ronce (the boss): 88 x 88 inside, 40 high (was 40 x 40, 22);
--         E06b - Rebirth Room moves back with its back wall (48.5 studs)
-- Every room keeps its front wall plane, doorway, threshold and lintel: the
-- front wall pieces only grow sideways and up. Everything is set from the
-- room's own frame (its pivot: local -z faces the doorway).
--
-- Replayable: the first run stores each part's original local CFrame and
-- size in the attributes R10Orig / R10OrigSize, and every later run sets the
-- same targets from them. Extra ribs, lamps, beams and braces are clones
-- (attribute R10Set); parts no longer wanted go to
-- ServerStorage.Zone1_Parked_Decor with ParkedFrom (rule 13: park, never delete).

local ServerStorage = game:GetService("ServerStorage")
local ChangeHistoryService = game:GetService("ChangeHistoryService")

local rooms =
	workspace:WaitForChild("Piece carree"):WaitForChild("Zone_01_Arlong"):WaitForChild("Salles")
local parked = ServerStorage:FindFirstChild("Zone1_Parked_Decor") or Instance.new("Folder")
parked.Name = "Zone1_Parked_Decor"
parked.Parent = ServerStorage

-- the rooms' frames as they were measured (their pivots never move)
local BASE = {
	E04 = CFrame.new(
		5052.15478515625,
		271.5833435058594,
		-48.79493713378906,
		0.03242161124944687,
		0,
		0.999474287033081,
		0,
		1,
		0,
		-0.999474287033081,
		0,
		0.03242161124944687
	),
	E07 = CFrame.new(
		4949.580078125,
		347.8333435058594,
		-24.9736328125,
		0.999474287033081,
		0,
		-0.03242165595293045,
		0,
		1,
		0,
		0.03242165595293045,
		0,
		0.999474287033081
	),
	E06 = CFrame.new(
		5050.15625,
		372.5833435058594,
		-48.859779357910156,
		0.03242161124944687,
		0,
		0.999474287033081,
		0,
		1,
		0,
		-0.999474287033081,
		0,
		0.03242161124944687
	),
}
local E06B_ORIGINAL = CFrame.new(
	5081.32080078125,
	372.5833435058594,
	-35.842498779296875,
	0.03242161124944687,
	0,
	0.999474287033081,
	0,
	1,
	0,
	-0.999474287033081,
	0,
	0.03242161124944687
)
local REBIRTH_SHIFT = 48.5 -- studs E06's back wall moves back (local +z)

-- the original local CFrame of a part in its room's frame (stored once)
local function orig(base: CFrame, part: BasePart): (CFrame, Vector3)
	local cf = part:GetAttribute("R10Orig")
	if typeof(cf) ~= "CFrame" then
		cf = base:ToObjectSpace(part.CFrame)
		part:SetAttribute("R10Orig", cf)
		part:SetAttribute("R10OrigSize", part.Size)
	end
	return cf :: CFrame, part:GetAttribute("R10OrigSize") :: Vector3
end

local function place(base: CFrame, part: BasePart, at: Vector3, size: Vector3?)
	local o = orig(base, part)
	part.CFrame = base * CFrame.new(at) * o.Rotation
	if size then
		part.Size = size
	end
end

-- the parts named `name` in `folder` (originals and this script's clones)
local function named(folder: Instance, name: string): { BasePart }
	local list = {}
	for _, c in folder:GetChildren() do
		if c:IsA("BasePart") and c.Name == name then
			table.insert(list, c)
		end
	end
	return list
end

local function park(part: Instance)
	part:SetAttribute("ParkedFrom", part.Parent and part.Parent:GetFullName() or "")
	part.Parent = parked
end

-- Sets every part named `name` on one side of the room (sign of its original
-- local x: 1, -1, or 0 for any) to the targets, cloning or parking parts so
-- there are exactly as many. Targets: local positions (the original rotation
-- is kept); `size` for all of them if given.
local function array(
	base: CFrame,
	folder: Instance,
	name: string,
	side: number,
	targets: { Vector3 },
	size: Vector3?
)
	local set = `{name}|{side}`
	local list = {}
	for _, p in named(folder, name) do
		local o = orig(base, p)
		local s = if o.X > 0.01 then 1 elseif o.X < -0.01 then -1 else 0
		if side == 0 or s == side then
			table.insert(list, p)
		end
	end
	table.sort(list, function(a, b)
		local ca, cb = a:GetAttribute("R10Set") ~= nil, b:GetAttribute("R10Set") ~= nil
		if ca ~= cb then
			return not ca
		end
		local oa, ob = orig(base, a), orig(base, b)
		if math.abs(oa.Z - ob.Z) > 1e-3 then
			return oa.Z < ob.Z
		end
		return a:GetFullName() < b:GetFullName()
	end)
	assert(#list > 0, `no {name} on side {side}`)
	while #list < #targets do
		local copy = list[1]:Clone()
		copy:SetAttribute("R10Set", set)
		copy.Parent = folder
		table.insert(list, copy)
	end
	for i = #targets + 1, #list do
		park(list[i])
	end
	for i, at in targets do
		place(base, list[i], at, size)
	end
end

local function one(
	base: CFrame,
	folder: Instance,
	name: string,
	side: number,
	at: Vector3,
	size: Vector3?
)
	array(base, folder, name, side, { at }, size)
end

local function zs(list: { number }, x: number, y: number): { Vector3 }
	local out = {}
	for _, z in list do
		table.insert(out, Vector3.new(x, y, z))
	end
	return out
end

-- a model moved to a local position, its original rotation kept (the model's
-- original pivot is kept in R10Orig on the model)
local function placeModel(base: CFrame, model: Model, at: Vector3, turn: number?)
	local o = model:GetAttribute("R10Orig")
	if typeof(o) ~= "CFrame" then
		o = base:ToObjectSpace(model:GetPivot())
		model:SetAttribute("R10Orig", o)
	end
	model:PivotTo(
		base * CFrame.new(at) * CFrame.Angles(0, math.rad(turn or 0), 0) * (o :: CFrame).Rotation
	)
end

-- moves the parts of `names` by `delta` from their original place
local function shift(base: CFrame, folder: Instance, names: { string }, delta: Vector3)
	for _, name in names do
		for _, p in named(folder, name) do
			local o = orig(base, p)
			p.CFrame = base * CFrame.new(o.Position + delta) * o.Rotation
		end
	end
end

local function lampRange(folder: Instance, range: number)
	for _, p in named(folder, "Verre ambré") do
		for _, l in p:GetDescendants() do
			if l:IsA("PointLight") then
				l.Range = math.max(l.Range, range)
			end
		end
	end
end

ChangeHistoryService:SetWaypoint("Before rooms by level design")

-- E04, the crates ------------------------------------------------------------
do
	local base = BASE.E04
	local room = rooms["E04 - Quai de pêche"]
	local st, de, re = room.Structure, room["Décor"], room["Repères"]
	local W, BACK, TOP = 34.5, 60.26, 13 -- side walls' middle, back wall's middle, top of the walls
	local depth = BACK + 20.74 -- the floor from the front wall's inner face to the back wall's middle
	local mid = (BACK - 20.74) / 2
	one(base, st, "Sol", 0, Vector3.new(0, -9.5, mid), Vector3.new(2 * W + 1, 1, depth))
	one(base, st, "Plafond", 0, Vector3.new(0, TOP + 0.5, mid), Vector3.new(2 * W + 1, 1, depth))
	one(base, st, "Mur latéral", 1, Vector3.new(W, 2, mid), Vector3.new(1, 22, depth))
	one(base, st, "Mur latéral", -1, Vector3.new(-W, 2, mid), Vector3.new(1, 22, depth))
	one(base, st, "Mur du fond", 0, Vector3.new(0, 2, BACK), Vector3.new(2 * W + 1, 22, 1))
	-- the front wall: its two returns grow out to the new side walls and up
	one(
		base,
		st,
		"Retour du seuil",
		1,
		Vector3.new((8.31 + W + 0.5) / 2, 2, -20.99),
		Vector3.new(W + 0.5 - 8.31, 22, 0.5)
	)
	one(
		base,
		st,
		"Retour du seuil",
		-1,
		Vector3.new((-5.69 - W - 0.5) / 2, 2, -20.99),
		Vector3.new(W + 0.5 - 5.69, 22, 0.5)
	)
	one(base, st, "Dessus du passage", 0, Vector3.new(1.31, 10, -20.99), Vector3.new(14, 6, 0.5))
	-- ribs and amber lamps every 12.8 studs along both side walls, a beam and
	-- two braces over each pair
	local ribZ = { -7.49, 5.34, 18.17, 31.0, 43.83, 56.66 }
	for _, s in { 1, -1 } do
		array(
			base,
			de,
			"Nervure du quai",
			s,
			zs(ribZ, s * (W - 0.55), 2),
			Vector3.new(0.38, 22, 0.75)
		)
		array(base, de, "Verre ambré", s, zs(ribZ, s * (W - 0.98), 2.34))
		array(base, de, "Aisselier", s, zs(ribZ, s * (W - 1.95), 10.97))
	end
	array(
		base,
		de,
		"Entrait de charpente",
		0,
		zs(ribZ, 0, 12.32),
		Vector3.new(2 * W - 1, 0.85, 1.05)
	)
	lampRange(de, 26)
	-- the back wall's emblem, medallions and foam inlays follow it
	shift(
		base,
		de,
		{ "Emblème", "Médaillon du quai", "Écume incrustée" },
		Vector3.new(0, 2, BACK - 23.26)
	)
	-- the winch and the boat in the two back corners, along the back wall
	placeModel(base, de.Quais_Treuil :: Model, Vector3.new(29, -7.41, BACK - 4.5))
	placeModel(base, de.Quais_Barque :: Model, Vector3.new(-27, -7.64, BACK - 3.5), 90)
	one(base, re, "Centre activité", 0, Vector3.new(0, -8.95, 18.86))
end

-- E07, the titles ------------------------------------------------------------
do
	local base = BASE.E07
	local room = rooms["E07 - Salle des titres"]
	local st, de, re = room.Structure, room["Décor"], room["Repères"]
	local EAST, WEST, BACK = 18.5, -50.5, 39.76
	local depth = BACK + 18.74
	local mid = (BACK - 18.74) / 2
	local cx = (EAST + WEST) / 2
	local width = EAST - WEST + 1
	one(base, st, "Sol", 0, Vector3.new(cx, -11.5, mid), Vector3.new(width, 1, depth))
	one(base, st, "Plafond", 0, Vector3.new(cx, 11.5, mid), Vector3.new(width, 1, depth))
	one(base, st, "Mur latéral", 1, Vector3.new(EAST, 0, mid), Vector3.new(1, 22, depth))
	one(base, st, "Mur latéral", -1, Vector3.new(WEST, 0, mid), Vector3.new(1, 22, depth))
	one(base, st, "Mur du fond", 0, Vector3.new(cx, 0, BACK), Vector3.new(width, 22, 1))
	one(
		base,
		st,
		"Retour du seuil",
		-1,
		Vector3.new((-5.685 + WEST - 0.5) / 2, 0, -18.99),
		Vector3.new(-5.685 - WEST + 0.5, 22, 0.5)
	)
	-- ribs, lamps, beams and braces at z -2, 23 and 35: clear of the guide
	-- (east wall, z -14 to -4), the room panel (east, 0.5 to 20.5), the
	-- fresco (east, 24 to 34) and the upgrades panel (west, 2 to 18)
	local ribZ = { -2, 23, 35 }
	array(base, de, "Nervure du quai", 1, zs(ribZ, EAST - 0.55, 0))
	array(base, de, "Nervure du quai", -1, zs(ribZ, WEST + 0.55, 0))
	array(base, de, "Verre ambré", 1, zs(ribZ, EAST - 0.98, 2.86))
	array(base, de, "Verre ambré", -1, zs(ribZ, WEST + 0.98, 2.86))
	array(base, de, "Aisselier", 1, zs(ribZ, EAST - 1.95, 8.97))
	array(base, de, "Aisselier", -1, zs(ribZ, WEST + 1.95, 8.97))
	array(
		base,
		de,
		"Entrait de charpente",
		0,
		zs(ribZ, cx, 10.32),
		Vector3.new(width - 3, 0.85, 1.05)
	)
	lampRange(de, 26)
	-- the emblem goes to the back wall's east part (the index board takes its
	-- middle); its foam inlays would cross the board: parked
	shift(base, de, { "Emblème", "Médaillon du quai" }, Vector3.new(9.5, 0, BACK - 21.26))
	for _, p in named(de, "Écume incrustée") do
		park(p)
	end
	one(base, de, "Cercle des titres", 0, Vector3.new(cx, -10.95, 10.26))
	placeModel(base, de.Quais_Navire_saisi :: Model, Vector3.new(WEST + 3.19, -8.52, -10))
	placeModel(base, de.Quais_Fresque :: Model, Vector3.new(16.95, -6.07, 29))
	one(base, re, "Centre activité", 0, Vector3.new(cx, -10.95, 10.26))
end

-- E06, the boss arena, and the rebirth room behind it ------------------------------
do
	local base = BASE.E06
	local room = rooms["E06 - Arène de Ronce"]
	local st, de, re = room.Structure, room["Décor"], room["Repères"]
	local W, BACK = 44.5, 21.26 + REBIRTH_SHIFT -- 69.76
	local depth = BACK + 18.74
	local mid = (BACK - 18.74) / 2
	local H, Y = 40, 9 -- walls 40 high from the floor (local -11) to the ceiling (29)
	one(base, st, "Sol", 0, Vector3.new(0, -11.5, mid), Vector3.new(2 * W + 1, 1, depth))
	one(base, st, "Plafond", 0, Vector3.new(0, 29.5, mid), Vector3.new(2 * W + 1, 1, depth))
	one(base, st, "Mur latéral", 1, Vector3.new(W, Y, mid), Vector3.new(1, H, depth))
	one(base, st, "Mur latéral", -1, Vector3.new(-W, Y, mid), Vector3.new(1, H, depth))
	-- the back wall: the rebirth doorway (local x -19 to -5, 16 high) kept
	one(
		base,
		st,
		"Mur du fond",
		-1,
		Vector3.new((-19 - W - 0.5) / 2, Y, BACK),
		Vector3.new(W + 0.5 - 19, H, 1)
	)
	one(
		base,
		st,
		"Mur du fond",
		1,
		Vector3.new((-5 + W + 0.5) / 2, Y, BACK),
		Vector3.new(W + 0.5 + 5, H, 1)
	)
	one(
		base,
		st,
		"Dessus du passage arrière",
		0,
		Vector3.new(-12, 17, BACK),
		Vector3.new(14, 24, 1)
	)
	one(
		base,
		st,
		"Retour du seuil",
		1,
		Vector3.new((8.31 + W + 0.5) / 2, Y, -18.99),
		Vector3.new(W + 0.5 - 8.31, H, 0.5)
	)
	one(
		base,
		st,
		"Retour du seuil",
		-1,
		Vector3.new((-5.69 - W - 0.5) / 2, Y, -18.99),
		Vector3.new(W + 0.5 - 5.69, H, 0.5)
	)
	one(base, st, "Dessus du passage", 0, Vector3.new(1.31, 17, -18.99), Vector3.new(14, 24, 0.5))
	local ribZ = { -6.44, 5.56, 17.56, 29.56, 41.56, 53.56, 65.56 }
	for _, s in { 1, -1 } do
		array(
			base,
			de,
			"Nervure du quai",
			s,
			zs(ribZ, s * (W - 0.55), Y),
			Vector3.new(0.38, H, 0.75)
		)
		array(base, de, "Verre ambré", s, zs(ribZ, s * (W - 0.98), 4.86))
		array(base, de, "Aisselier", s, zs(ribZ, s * (W - 1.95), 26.97))
	end
	array(
		base,
		de,
		"Entrait de charpente",
		0,
		zs(ribZ, 0, 28.32),
		Vector3.new(2 * W - 1, 0.85, 1.05)
	)
	lampRange(de, 30)
	shift(
		base,
		de,
		{ "Emblème", "Médaillon du quai", "Écume incrustée" },
		Vector3.new(0, 10, REBIRTH_SHIFT)
	)
	-- the duel circle in the middle of the arena; the ship and the fresco
	-- against the back wall, beside the rebirth doorway and the boss
	one(base, de, "Cercle du duel", 0, Vector3.new(0, -10.95, mid))
	placeModel(base, de.Quais_Navire_saisi :: Model, Vector3.new(-33, -8.52, BACK - 3.5))
	placeModel(base, de.Quais_Fresque :: Model, Vector3.new(24, -6.07, BACK - 1.6))
	one(base, re, "Centre activité", 0, Vector3.new(0, -10.95, mid))

	local rebirth = rooms["E06b - Rebirth Room"] :: Model
	rebirth:PivotTo(E06B_ORIGINAL * CFrame.new(0, 0, REBIRTH_SHIFT))
end

ChangeHistoryService:SetWaypoint("Rooms by level design")
print("[rooms_by_level_design] done")
