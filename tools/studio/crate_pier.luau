--!strict
-- Studio script, Edit mode (command bar, or the Studio MCP's execute_luau):
-- round 13, rules 35 to 37 and 41. Builds the crates room's pick-up pier in
-- "E04 - Quai de pêche" (Zone_01_Arlong), from the room's frame (local -z
-- faces the doorway, the floor's top at local y -9):
--   * CratePier.Deck: a raised wooden deck (36 wide x 44 deep, 0.5 over the
--     floor) in front of the entry, in line with the doorway; the crates spawn
--     only on it (QuaisWorldLayout.crateAreas.caisses: 36 x 28 of crate
--     centres, lifted 0.5);
--   * a turquoise trim on the deck's edges, border posts and a rope around
--     it, open in front (the way in from the door);
--   * the notice gantry over the way in, 16 studs inside the doorway's
--     plane: two posts and a beam with a turquoise trim; the server hangs the
--     guide (GuideSupport_caisses, left of the doorway's axis) and the room
--     panel (Sign_caisses, right of it) side by side under the beam, both
--     facing the doorway, each 26 degrees off straight ahead for a player
--     coming in (rule 36, round 13b; QuaisWorldLayout guides.caisses /
--     signs.caisses use the same numbers);
--   * CratePier.PropSlots: one placeholder per prop slot, named after the
--     prop the Blender kit (assets/models/quais_props/) will put there:
--     Crate_Wood, Crate_Gold, Bollard, RopeCoil, CrateStack, Barrel,
--     PierBorderPost, LampPost. Each has the attributes Prop and Slot. The
--     crates' slots show clones of ReplicatedStorage.QuaisProps crates; the
--     others are simple shapes in the prop's size. The four LampPosts carry
--     the pier's lights.
--   * the dressing frames the pier: a strip of water along the back wall
--     (the old "Bassin de marée"), the boat moored in it, the winch at the
--     water's edge, crate stacks by the deck's sides, barrels by the left
--     wall near the entry. The old plank strip ("Platelage du ponton", in
--     the middle of the room) is parked (rule 13).
-- Light (rule 41): the room's wall lamps and the pier's lamps, warm, all at
-- the same brightness and range.
--
-- Replayable: everything it makes carries R13Gen and is made again; parts of
-- the place it moves keep their first CFrame and size in R13Orig /
-- R13OrigSize. Once a real prop sits in PropSlots (any child without
-- R13Gen), the slots are left alone, and so are what round 14
-- (pier_blender_props.luau) took over: the ropes (the PierBorderPosts carry
-- their own), the boat's and the winch's spots and the wall lamps' light.

local ServerStorage = game:GetService("ServerStorage")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ChangeHistoryService = game:GetService("ChangeHistoryService")

local room = workspace
	:WaitForChild("Piece carree")
	:WaitForChild("Zone_01_Arlong")
	:WaitForChild("Salles")
	:WaitForChild("E04 - Quai de pêche") :: Model
local decor = room:WaitForChild("Décor") :: Model
local marks = room:WaitForChild("Repères") :: Model
local parked = ServerStorage:FindFirstChild("Zone1_Parked_Decor") or Instance.new("Folder")
parked.Name = "Zone1_Parked_Decor"
parked.Parent = ServerStorage

-- the room's frame (rooms_by_level_design.luau's BASE.E04)
local BASE = CFrame.new(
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
)
local FLOOR = -9 -- the floor's top, local y

-- the deck (local x across, z in depth): in line with the doorway (x 1.3)
local DECK = { x0 = -16.7, x1 = 19.3, z0 = 4.5, z1 = 48.5, top = FLOOR + 0.5 }
local DECK_MID = Vector3.new((DECK.x0 + DECK.x1) / 2, 0, (DECK.z0 + DECK.z1) / 2)
-- the notice gantry: its boards face F (the doorway, square), side by side
-- across the doorway's axis (local x 1.30981; the doorway's plane at local z
-- -23.43958), 16 studs inside it; their tops level at BOARD_TOP
local F = Vector3.new(0, 0, -1)
local AXIS_X = 1.30981
local STAND_Z = -23.43958 + 16
local GUIDE_AT = Vector3.new(AXIS_X + 7.875, 0, STAND_Z) -- the guide's middle (10 wide)
local SIGN_AT = Vector3.new(AXIS_X - 7.875, 0, STAND_Z) -- the room panel's middle (20 wide)
local BOARD_TOP = FLOOR + 18
local POST_L = AXIS_X + 13.475 -- 0.3 past the guide's outer edge (local +x)
local POST_R = AXIS_X - 18.475 -- 0.3 past the panel's outer edge (local -x)

local WOOD_DARK = Color3.fromRGB(44, 30, 24) -- QuaisWorldLayout.guideColor
local WOOD_DECK = Color3.fromRGB(92, 62, 40)
local WOOD_POST = Color3.fromRGB(98, 64, 38)
local TURQUOISE = Color3.fromRGB(52, 170, 168)
local ROPE = Color3.fromRGB(196, 164, 112)
local IRON = Color3.fromRGB(40, 44, 52)
local LAMP_COLOR = Color3.fromRGB(255, 207, 130)
local LAMP_BRIGHTNESS = 1
local LAMP_RANGE = 22

local function at(v: Vector3): CFrame
	return BASE * CFrame.new(v)
end

-- a frame at local `v` whose -z (Front) looks along local horizontal `dir`
local function facing(v: Vector3, dir: Vector3): CFrame
	local p = BASE * v
	local d = BASE:VectorToWorldSpace(dir)
	return CFrame.lookAt(p, p + d)
end

local function park(part: Instance)
	part:SetAttribute("ParkedFrom", part.Parent and part.Parent:GetFullName() or "")
	part.Parent = parked
end

local function part(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	material: Enum.Material,
	color: Color3,
	solid: boolean?
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Material = material
	p.Color = color
	p.CanCollide = solid == true
	p.CanTouch = false
	p.CanQuery = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p:SetAttribute("R13Gen", true)
	p.Parent = parent
	return p
end

-- an upright cylinder standing on local height `bottom`
local function upright(
	parent: Instance,
	name: string,
	v: Vector3,
	bottom: number,
	height: number,
	diameter: number,
	material: Enum.Material,
	color: Color3,
	solid: boolean?
): Part
	local p = part(
		parent,
		name,
		Vector3.new(height, diameter, diameter),
		at(Vector3.new(v.X, bottom + height / 2, v.Z)) * CFrame.Angles(0, 0, math.rad(90)),
		material,
		color,
		solid
	)
	p.Shape = Enum.PartType.Cylinder
	return p
end

-- a rope (thin cylinder) between two local points
local function rope(parent: Instance, a: Vector3, b: Vector3)
	local pa, pb = BASE * a, BASE * b
	local p = part(
		parent,
		"Corde",
		Vector3.new((pb - pa).Magnitude, 0.22, 0.22),
		CFrame.lookAt((pa + pb) / 2, pb) * CFrame.Angles(0, math.rad(90), 0),
		Enum.Material.Fabric,
		ROPE
	)
	p.Shape = Enum.PartType.Cylinder
end

local function light(parent: BasePart)
	local l = Instance.new("PointLight")
	l.Color = LAMP_COLOR
	l.Brightness = LAMP_BRIGHTNESS
	l.Range = LAMP_RANGE
	l.Shadows = false
	l.Parent = parent
end

-- keeps a place part's first CFrame and size, then sets them
local function move(p: BasePart, cf: CFrame, size: Vector3?)
	if p:GetAttribute("R13Orig") == nil then
		p:SetAttribute("R13Orig", p.CFrame)
		p:SetAttribute("R13OrigSize", p.Size)
	end
	p.CFrame = cf
	if size then
		p.Size = size
	end
end

local function moveModel(m: Model, cf: CFrame)
	if m:GetAttribute("R13Orig") == nil then
		m:SetAttribute("R13Orig", m:GetPivot())
	end
	m:PivotTo(cf)
end

ChangeHistoryService:SetWaypoint("Before crate pier")

-- the pier's model, made again -------------------------------------------------
local pier = decor:FindFirstChild("CratePier") :: Model?
if pier == nil then
	local m = Instance.new("Model")
	m.Name = "CratePier"
	m.Parent = decor
	pier = m
end
local pierModel = pier :: Model
local slots = pierModel:FindFirstChild("PropSlots") :: Model?
local keepSlots = false
if slots then
	for _, c in slots:GetChildren() do
		if c:GetAttribute("R13Gen") == nil then
			keepSlots = true
		end
	end
end
for _, c in pierModel:GetChildren() do
	if c:GetAttribute("R13Gen") ~= nil and not (keepSlots and c == slots) then
		c:Destroy()
	end
end
if slots == nil or not keepSlots then
	local m = Instance.new("Model")
	m.Name = "PropSlots"
	m:SetAttribute("R13Gen", true)
	m.Parent = pierModel
	slots = m
end
local slotModel = slots :: Model
local counts: { [string]: number } = {}
local function slot(prop: string, p: Instance): Instance
	counts[prop] = (counts[prop] or 0) + 1
	p.Name = prop
	p:SetAttribute("Prop", prop)
	p:SetAttribute("Slot", string.format("%s_%02d", prop, counts[prop]))
	p:SetAttribute("R13Gen", true)
	if not keepSlots then
		p.Parent = slotModel
	else
		p:Destroy()
	end
	return p
end

-- the deck and its trim -------------------------------------------------------
local deckSize = Vector3.new(DECK.x1 - DECK.x0, 0.55, DECK.z1 - DECK.z0)
part(
	pierModel,
	"Deck",
	deckSize,
	at(Vector3.new(DECK_MID.X, DECK.top - 0.275, DECK_MID.Z)),
	Enum.Material.WoodPlanks,
	WOOD_DECK,
	true
)
local TRIM_W, TRIM_H = 0.35, 0.1
for _, side in { -1, 1 } do
	local x = if side < 0 then DECK.x0 + 0.05 + TRIM_W / 2 else DECK.x1 - 0.05 - TRIM_W / 2
	part(
		pierModel,
		"Liseré",
		Vector3.new(TRIM_W, TRIM_H, deckSize.Z - 0.1),
		at(Vector3.new(x, DECK.top + TRIM_H / 2, DECK_MID.Z)),
		Enum.Material.SmoothPlastic,
		TURQUOISE
	)
	local z = if side < 0 then DECK.z0 + 0.05 + TRIM_W / 2 else DECK.z1 - 0.05 - TRIM_W / 2
	part(
		pierModel,
		"Liseré",
		Vector3.new(deckSize.X - 0.1 - 2 * TRIM_W - 0.1, TRIM_H, TRIM_W),
		at(Vector3.new(DECK_MID.X, DECK.top + TRIM_H / 2, z)),
		Enum.Material.SmoothPlastic,
		TURQUOISE
	)
end

-- border posts, lamp posts at the corners, the rope --------------------------------
local IN = 0.6 -- posts' centres from the deck's edge
local px0, px1, pz0, pz1 = DECK.x0 + IN, DECK.x1 - IN, DECK.z0 + IN, DECK.z1 - IN
local ROPE_Y = DECK.top + 2.3
local function lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end
-- the posts around the deck, in order (corners included), and which gaps
-- between two of them have no rope (the way in, in front)
local ring: { Vector3 } = {}
local corners: { [number]: boolean } = {}
local function add(x: number, z: number, corner: boolean?)
	table.insert(ring, Vector3.new(x, 0, z))
	if corner then
		corners[#ring] = true
	end
end
-- front edge (z0), from the right corner to the left one: posts at 1/4 and
-- 3/4, the way in between them
add(px0, pz0, true)
add(lerp(px0, px1, 0.25), pz0)
add(lerp(px0, px1, 0.75), pz0)
add(px1, pz0, true)
for i = 1, 4 do
	add(px1, lerp(pz0, pz1, i / 5))
end
add(px1, pz1, true)
for i = 3, 1, -1 do
	add(lerp(px0, px1, i / 4), pz1)
end
add(px0, pz1, true)
for i = 4, 1, -1 do
	add(px0, lerp(pz0, pz1, i / 5))
end
for i, v in ring do
	if corners[i] then
		local post = upright(
			Instance.new("Folder"),
			"LampPost",
			v,
			DECK.top - 0.05,
			7.6,
			0.7,
			Enum.Material.Wood,
			WOOD_DARK,
			true
		)
		local lantern = part(
			post,
			"Lanterne",
			Vector3.new(1, 1.3, 1),
			at(Vector3.new(v.X, DECK.top + 7.55 + 0.65, v.Z)),
			Enum.Material.Glass,
			Color3.fromRGB(255, 190, 110)
		)
		lantern.Transparency = 0.2
		light(lantern)
		slot("LampPost", post)
	else
		slot(
			"PierBorderPost",
			upright(
				Instance.new("Folder"),
				"PierBorderPost",
				v,
				DECK.top - 0.05,
				3.2,
				0.9,
				Enum.Material.Wood,
				WOOD_POST,
				true
			)
		)
	end
end
for i, v in ring do
	local nextV = ring[i % #ring + 1]
	if not (i == 2) and not keepSlots then -- ring[2] -> ring[3] is the way in
		rope(pierModel, Vector3.new(v.X, ROPE_Y, v.Z), Vector3.new(nextV.X, ROPE_Y, nextV.Z))
	end
end

-- the notice gantry (rule 36, round 13b) ------------------------------------------
-- Review fix 2026-12-04 (rule 62): the guide and the room panel now lie flat
-- on the left wall, so the gantry is not built any more (it stood empty in
-- front of the guide); a gantry from an earlier run is parked in
-- ServerStorage.Zone1_Parked_Decor.E04_notice_gantry.
local BUILD_GANTRY = false
if BUILD_GANTRY then
	-- the beam: from 0.1 past one post to 0.1 past the other, its bottom 0.05
	-- into the boards' tops, 0.1 behind their middle plane
	local beamZ = STAND_Z - F.Z * 0.1
	local beamLen = POST_L - POST_R + 0.6 + 0.2
	local beamMid = Vector3.new((POST_L + POST_R) / 2, BOARD_TOP + 0.25, beamZ)
	-- the two posts, from 0.05 into the floor to the beam's middle
	local postTop = BOARD_TOP + 0.25
	local postH = postTop - (FLOOR - 0.05)
	for _, x in { POST_L, POST_R } do
		part(
			pierModel,
			"Montant du pupitre",
			Vector3.new(0.6, postH, 0.6),
			facing(Vector3.new(x, postTop - postH / 2, beamZ), F),
			Enum.Material.Wood,
			WOOD_DARK,
			true
		)
	end
	local beam = part(
		pierModel,
		"Auvent du pupitre",
		Vector3.new(beamLen, 0.6, 1.2),
		facing(beamMid, F),
		Enum.Material.Wood,
		WOOD_DARK
	)
	-- a turquoise trim on its face (Front of `facing` is -z: the face is 0.6
	-- along F), 0.04 into it and 0.1 short of its ends
	part(
		pierModel,
		"Liseré du pupitre",
		Vector3.new(beamLen - 0.2, 0.2, 0.1),
		beam.CFrame * CFrame.new(0, 0, -0.6 - 0.01),
		Enum.Material.SmoothPlastic,
		TURQUOISE
	)
end

-- props, by intent (rule 37) ---------------------------------------------------
local cratesFolder = ReplicatedStorage:FindFirstChild("QuaisProps")
local function crateLook(holder: BasePart, golden: boolean, offset: CFrame)
	local src = cratesFolder
		and cratesFolder:FindFirstChild(if golden then "QuaisCrateGolden" else "QuaisCrate")
	if src and src:IsA("Model") then
		local c = src:Clone()
		for _, d in c:GetDescendants() do
			if d:IsA("BasePart") then
				d.CanQuery = false
				d.CanTouch = false
			end
		end
		c:PivotTo(holder.CFrame * offset)
		c.Parent = holder
	end
end
-- a crate slot: an invisible box holding a clone of the game's crate
local function crateSlot(
	prop: string,
	v: Vector3,
	size: Vector3,
	turn: number,
	looks: { CFrame },
	golden: boolean
)
	local holder = part(
		Instance.new("Folder"),
		prop,
		size,
		at(Vector3.new(v.X, FLOOR + size.Y / 2, v.Z)) * CFrame.Angles(0, math.rad(turn), 0),
		Enum.Material.SmoothPlastic,
		WOOD_POST,
		true
	)
	holder.Transparency = 1
	for _, o in looks do
		crateLook(holder, golden, o)
	end
	slot(prop, holder)
end
-- crate stacks by the deck's sides (two crates and one on top), a loose
-- crate by each, the golden one by the left stack
crateSlot("CrateStack", Vector3.new(DECK.x1 + 3, 0, 16), Vector3.new(3.1, 6.2, 6.2), 0, {
	CFrame.new(0, -1.55, -1.55),
	CFrame.new(0, -1.55, 1.55),
	CFrame.new(0, 1.55, 0) * CFrame.Angles(0, math.rad(12), 0),
}, false)
crateSlot("CrateStack", Vector3.new(DECK.x0 - 3, 0, 34), Vector3.new(3.1, 6.2, 6.2), 0, {
	CFrame.new(0, -1.55, -1.55),
	CFrame.new(0, -1.55, 1.55),
	CFrame.new(0, 1.55, 0) * CFrame.Angles(0, math.rad(-10), 0),
}, false)
crateSlot(
	"Crate_Wood",
	Vector3.new(DECK.x1 + 3, 0, 21),
	Vector3.new(3.1, 3.1, 3.1),
	18,
	{ CFrame.new() },
	false
)
crateSlot(
	"Crate_Wood",
	Vector3.new(DECK.x0 - 3, 0, 29),
	Vector3.new(3.1, 3.1, 3.1),
	-14,
	{ CFrame.new() },
	false
)
crateSlot(
	"Crate_Gold",
	Vector3.new(DECK.x1 + 3, 0, 11),
	Vector3.new(3.1, 3.1, 3.1),
	8,
	{ CFrame.new() },
	true
)
-- bollards on the quay between the deck and the water, rope coils by the
-- back corner posts, barrels by the left wall near the entry
for _, x in { -10, 12 } do
	slot(
		"Bollard",
		upright(
			Instance.new("Folder"),
			"Bollard",
			Vector3.new(x, 0, 49.75),
			FLOOR - 0.05,
			1.6,
			1,
			Enum.Material.Metal,
			IRON,
			true
		)
	)
end
for _, x in { DECK.x0 - 1.8, DECK.x1 + 1.8 } do
	slot(
		"RopeCoil",
		upright(
			Instance.new("Folder"),
			"RopeCoil",
			Vector3.new(x, 0, DECK.z1 - 1),
			FLOOR - 0.05,
			0.5,
			1.8,
			Enum.Material.Fabric,
			ROPE
		)
	)
end
for _, v in { Vector3.new(30.5, 0, -16.5), Vector3.new(30.5, 0, -13.8), Vector3.new(28, 0, -15.2) } do
	slot(
		"Barrel",
		upright(
			Instance.new("Folder"),
			"Barrel",
			v,
			FLOOR - 0.05,
			2.6,
			2,
			Enum.Material.Wood,
			Color3.fromRGB(120, 80, 48),
			true
		)
	)
end

-- the place's parts: water, boat, winch, the old plank strip, the marker -------------
for _, p in decor:GetChildren() do
	if p.Name == "Platelage du ponton" and p:IsA("BasePart") then
		park(p)
	end
end
local basin = decor:FindFirstChild("Bassin de marée") :: BasePart?
if basin then
	-- the water along the back wall, its bottom 0.02 over the floor, its
	-- top 0.12 (rule 40)
	move(basin, at(Vector3.new(0, FLOOR + 0.07, 55.1)), Vector3.new(66.8, 0.1, 8.2))
end
local boat = decor:FindFirstChild("Quais_Barque") :: Model?
if boat and not keepSlots then
	-- moored in the water, along the deck's back edge (its pivot's height
	-- and turn as rooms_by_level_design.luau set them)
	local o = boat:GetAttribute("R10Orig") :: CFrame
	moveModel(
		boat,
		BASE * CFrame.new(-4, -7.64, 55.2) * CFrame.Angles(0, math.rad(90), 0) * o.Rotation
	)
end
local winch = decor:FindFirstChild("Quais_Treuil") :: Model?
if winch and not keepSlots then
	-- the crane by the water, at the deck's back left corner
	local o = winch:GetAttribute("R10Orig") :: CFrame
	moveModel(winch, BASE * CFrame.new(DECK.x1 + 4.2, -7.41, 49.2) * o.Rotation)
end
local centre = marks:FindFirstChild("Centre activité") :: BasePart?
if centre then
	move(centre, at(Vector3.new(DECK_MID.X, DECK.top + 0.05, DECK_MID.Z)) * centre.CFrame.Rotation)
end

-- light (rule 41): the wall lamps like the pier's -------------------------------------
for _, p in decor:GetChildren() do
	if p.Name == "Verre ambré" and not keepSlots then
		for _, l in p:GetDescendants() do
			if l:IsA("PointLight") then
				l.Brightness = LAMP_BRIGHTNESS
				l.Range = LAMP_RANGE
				l.Color = LAMP_COLOR
			end
		end
	end
end

ChangeHistoryService:SetWaypoint("Crate pier")
local made = 0
for _, d in pierModel:GetDescendants() do
	if d:IsA("BasePart") then
		made += 1
	end
end
local summary = {}
for k, n in counts do
	table.insert(summary, `{k} {n}`)
end
table.sort(summary)
-- where the server hangs the boards (QuaisWorldLayout guides.caisses and
-- signs.caisses must say the same)
local g = BASE * Vector3.new(GUIDE_AT.X, BOARD_TOP - 5.625 / 2, GUIDE_AT.Z)
local sg = BASE * Vector3.new(SIGN_AT.X, BOARD_TOP - 10 / 2, SIGN_AT.Z)
local fw = BASE:VectorToWorldSpace(F)
local boards = string.format(
	"guide (%.3f, %.3f, %.3f), sign (%.3f, %.3f, %.3f), facing (%.7f, 0, %.7f)",
	g.X,
	g.Y,
	g.Z,
	sg.X,
	sg.Y,
	sg.Z,
	fw.X,
	fw.Z
)
print(`[crate_pier] {made} parts; slots: {table.concat(summary, ", ")}; {boards}`)
return `{made} parts; slots: {table.concat(summary, ", ")}; {boards}`
