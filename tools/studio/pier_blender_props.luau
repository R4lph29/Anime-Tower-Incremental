--!strict
-- Studio script, Edit mode (command bar, or the Studio MCP's execute_luau):
-- round 14, rules 35 to 41. The crates room's pier dressed with the Blender
-- props of assets/models/quais_props (uploaded with the user's OK; imported in
-- ServerStorage.Quais_PropImports, base centre on the floor, front -z):
--   * the pickup crates' look: ReplicatedStorage.QuaisProps.QuaisCrate and
--     QuaisCrateGolden are rebuilt from Crate_Wood and Crate_Gold. What reads
--     them is kept: the names, the attribute CrateSize (3), the PrimaryPart
--     `Body` (now an invisible 3 x 3 x 3 box, the crate's hitbox size and the
--     only part with CanQuery), the pivot at the crate's centre. The mesh
--     `Look` is scaled to 3 across, its base on the box's bottom. Nothing
--     collides or touches. The client (QuaisWorldController) draws a clone of
--     it on each crate's hitbox part; the hitbox, its size, its touch and its
--     click are unchanged;
--   * CratePier.PropSlots: the round 13 placeholders and the pier's 16 ropes
--     are parked (rule 13, ServerStorage.Zone1_Parked_Decor.R14_Pier), then:
--       - the pick-up zone's border: one run of PierBorderPost every 8 studs
--         (each carries the rope span to the next post), 40 x 48 around the
--         deck on the floor, open in front between two posts in line with the
--         doorway (the way in), the run ending on a PierBorderPost_End. The
--         crates reach 32.3 x 40.0 (QuaisWorld.crateSlots, turned 1.86 deg in
--         the room), so a ring of 8-stud spans on the 36 x 44 deck could not
--         clear them; 40 x 48 leaves 3.9 studs on the sides, 4.5 in front and
--         3.5 at the back, the back posts 0.3 off the water. A closed run with
--         one opening has exactly one post without a span: the post on the
--         other side of the way in is a PierBorderPost whose rope leaves the
--         opening (it reads the same). The meshes do not collide (their span
--         would make a hull wall); an invisible box on each post does;
--       - a row of three LampPosts on each side of the zone, 4 studs outside
--         the border, in line with its posts (z 10, 26, 42), lights warm, low
--         and alike (rule 41);
--       - by the water at the back left (a player's left coming in): the
--         cargo, a CrateStack and two Barrels; at the back right: the
--         mooring, a Bollard with a RopeCoil next to it, the winch (moved
--         there from the zone's corner) and the boat moored in front of it.
--     Nothing stands in the way in, under the notice gantry or in the zone.
-- Props stand 0.02 into the floor (rule 40: no face on the floor's plane).
--
-- Replayable: what it makes carries R14Gen and is made again; place parts it
-- moves keep their first pivot in R14Orig, lights their first values in
-- R14LightOrig. tools/studio/crate_pier.luau leaves PropSlots, the ropes and
-- the winch alone once real props sit in PropSlots.

local ServerStorage = game:GetService("ServerStorage")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ChangeHistoryService = game:GetService("ChangeHistoryService")

local imports = ServerStorage:WaitForChild("Quais_PropImports")
local room = workspace
	:WaitForChild("Piece carree")
	:WaitForChild("Zone_01_Arlong")
	:WaitForChild("Salles")
	:WaitForChild("E04 - Quai de pêche") :: Model
local decor = room:WaitForChild("Décor") :: Model
local pier = decor:WaitForChild("CratePier") :: Model
local slots = pier:WaitForChild("PropSlots") :: Model

local parkedRoot = ServerStorage:FindFirstChild("Zone1_Parked_Decor") or Instance.new("Folder")
parkedRoot.Name = "Zone1_Parked_Decor"
parkedRoot.Parent = ServerStorage
local parked = parkedRoot:FindFirstChild("R14_Pier") or Instance.new("Folder")
parked.Name = "R14_Pier"
parked.Parent = parkedRoot

-- the room's frame (crate_pier.luau's BASE): local -z faces the doorway, the
-- floor's top at local y -9, local +x on a player's left coming in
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
local FLOOR = -9
local SINK = 0.02 -- a prop's base under the floor's top

-- the border: corners (local x, z), 8-stud spans, the way in between the
-- front posts at x AXIS_X - 4 and AXIS_X + 4 (the doorway's axis)
local AXIS_X = 1.30981
local SPAN = 8
local RING = { x0 = AXIS_X - 20, x1 = AXIS_X + 20, z0 = 2, z1 = 50 }
local LAMP_X = 24 -- the lamp rows, either side of the doorway's axis
-- review fix 2026-12-04 (rule 62): the room panel lies on the player's left
-- wall (local x +34, z -4.2..15.8 here), so the first lamps (z 10) stood in
-- front of it; the rows start at the next post line, z 18
local LAMP_Z = { 18, 26, 42 }

-- light (rule 41): the pier lamps and the room's wall lamps. The rows stand
-- 9 studs from the wall lamps, so the sides would add up: summed over the
-- floor ((1 - d / range)^2 per light, a 2-stud grid), the round 13 setting
-- (walls 1 / 22, four corner lamps 1 / 22) peaked at 0.74 by the walls with a
-- side-strip mean of 0.41; this one peaks at 0.26, side strip 0.21, with the
-- smallest spread of the settings tried (the room's Ambient lights the rest)
local LAMP_COLOR = Color3.fromRGB(255, 207, 130)
local LAMP_BRIGHTNESS = 0.4
local LAMP_RANGE = 24
local WALL_BRIGHTNESS = 0.4
local WALL_RANGE = 18

local CRATE = 3 -- QuaisWorldLayout.crate.size

local function stripPackages(inst: Instance)
	for _, d in inst:GetDescendants() do
		if d:IsA("PackageLink") then
			d:Destroy()
		end
	end
end

local function park(inst: Instance)
	inst:SetAttribute("ParkedFrom", inst.Parent and inst.Parent:GetFullName() or "")
	inst.Parent = parked
end

-- world box of a model, from its parts' corners
local function worldBox(m: Instance): (Vector3, Vector3)
	local lo, hi = Vector3.one * math.huge, -Vector3.one * math.huge
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency < 1 then
			for _, sx in { -0.5, 0.5 } do
				for _, sy in { -0.5, 0.5 } do
					for _, sz in { -0.5, 0.5 } do
						local w = d.CFrame:PointToWorldSpace(
							Vector3.new(d.Size.X * sx, d.Size.Y * sy, d.Size.Z * sz)
						)
						lo = lo:Min(w)
						hi = hi:Max(w)
					end
				end
			end
		end
	end
	return lo, hi
end

ChangeHistoryService:SetWaypoint("Before pier Blender props")

-- 1. the pickup crates' templates ----------------------------------------------
local propsFolder = ReplicatedStorage:FindFirstChild("QuaisProps") or Instance.new("Folder")
propsFolder.Name = "QuaisProps"
propsFolder.Parent = ReplicatedStorage

local function crateTemplate(name: string, src: Model)
	local old = propsFolder:FindFirstChild(name)
	if old then
		if old:GetAttribute("R14Gen") then
			old:Destroy()
		else
			park(old) -- the round 10 part-built crate
		end
	end
	local model = Instance.new("Model")
	model.Name = name
	local body = Instance.new("Part")
	body.Name = "Body"
	body.Size = Vector3.one * CRATE
	body.CFrame = CFrame.new()
	body.Transparency = 1
	body.Anchored = true
	body.CanCollide = false
	body.CanTouch = false
	body.CanQuery = true
	body.CastShadow = false
	body.Parent = model
	local mesh = (src.PrimaryPart or src:FindFirstChildWhichIsA("MeshPart", true)) :: MeshPart
	local look = mesh:Clone()
	for _, c in look:GetChildren() do
		c:Destroy()
	end
	look.Name = "Look"
	local k = CRATE / math.max(look.Size.X, look.Size.Z)
	look.Size = look.Size * k
	look.PivotOffset = CFrame.new()
	look.CFrame = CFrame.new(0, -CRATE / 2 + look.Size.Y / 2, 0)
	look.Anchored = true
	look.CanCollide = false
	look.CanTouch = false
	look.CanQuery = false
	look.CastShadow = false
	look.Parent = model
	model.PrimaryPart = body
	model:SetAttribute("CrateSize", CRATE)
	model:SetAttribute("Look", src.Name)
	model:SetAttribute("AssetId", src:GetAttribute("AssetId"))
	model:SetAttribute("R14Gen", true)
	model.Parent = propsFolder
end
crateTemplate("QuaisCrate", imports:WaitForChild("Crate_Wood") :: Model)
crateTemplate("QuaisCrateGolden", imports:WaitForChild("Crate_Gold") :: Model)

-- 2. the old placeholders out ---------------------------------------------------
local parkedCount = 0
for _, c in slots:GetChildren() do
	if c:GetAttribute("R14Gen") then
		c:Destroy()
	else
		park(c)
		parkedCount += 1
	end
end
for _, c in pier:GetChildren() do
	if c.Name == "Corde" and c:GetAttribute("R13Gen") then
		park(c)
		parkedCount += 1
	end
end

-- 3. the props ----------------------------------------------------------------
local counts: { [string]: number } = {}

-- a clone of an imported prop, anchored, its base SINK into the floor:
-- `at` (local x, z) is its pivot (the base centre of its model origin) when
-- `byPivot`, else the middle of its footprint
local function place(name: string, at: Vector3, frame: CFrame, byPivot: boolean): Model
	local src = imports:WaitForChild(name) :: Model
	local m = src:Clone()
	stripPackages(m)
	m:PivotTo(BASE * CFrame.new(at.X, FLOOR - SINK, at.Z) * frame)
	local lo, hi = worldBox(m)
	local floorY = (BASE * Vector3.new(0, FLOOR - SINK, 0)).Y
	local shift = Vector3.new(0, floorY - lo.Y, 0)
	if not byPivot then
		local want = BASE * Vector3.new(at.X, 0, at.Z)
		local mid = (lo + hi) / 2
		shift += Vector3.new(want.X - mid.X, 0, want.Z - mid.Z)
	end
	m:PivotTo(m:GetPivot() + shift)
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanTouch = false
			d.CanQuery = d.CanCollide
		end
	end
	counts[name] = (counts[name] or 0) + 1
	m:SetAttribute("Prop", name)
	m:SetAttribute("Slot", string.format("%s_%02d", name, counts[name]))
	m:SetAttribute("R14Gen", true)
	m.Parent = slots
	return m
end

local function yaw(deg: number): CFrame
	return CFrame.Angles(0, math.rad(deg), 0)
end

-- the border's posts in order: the front from the way in's left post to the
-- left corner, round the back, to the way in's right post
local ring: { Vector3 } = {}
local function run(x0: number, z0: number, x1: number, z1: number)
	local n = math.floor((Vector3.new(x1 - x0, 0, z1 - z0)).Magnitude / SPAN + 0.5)
	for i = 0, n - 1 do
		local t = i / n
		table.insert(ring, Vector3.new(x0 + (x1 - x0) * t, 0, z0 + (z1 - z0) * t))
	end
end
run(AXIS_X + SPAN / 2, RING.z0, RING.x1, RING.z0)
run(RING.x1, RING.z0, RING.x1, RING.z1)
run(RING.x1, RING.z1, RING.x0, RING.z1)
run(RING.x0, RING.z1, RING.x0, RING.z0)
run(RING.x0, RING.z0, AXIS_X - SPAN / 2, RING.z0)
table.insert(ring, Vector3.new(AXIS_X - SPAN / 2, 0, RING.z0))

for i, v in ring do
	local nextV = ring[i + 1]
	if nextV then
		-- the post's +x (its rope) toward the next post
		local d = (nextV - v).Unit
		local post =
			place("PierBorderPost", v, CFrame.fromMatrix(Vector3.zero, d, Vector3.yAxis), true)
		local mesh = post.PrimaryPart :: BasePart
		-- the imported mesh has its post at the FAR end of its rope (seen in
		-- Studio: a doubled post at the way in and a rope hanging in the air on
		-- its other side), so it is turned half a turn about its own middle:
		-- its post on `v`, its rope toward the next post
		local mid = mesh.Position
		mesh.CFrame = CFrame.new(mid) * CFrame.Angles(0, math.pi, 0) * (mesh.CFrame - mid)
		post:SetAttribute("PostFlipped", true)
		mesh.CanCollide = false
		mesh.CanQuery = false
		-- the post's own collision: an invisible box on the post
		local box = Instance.new("Part")
		box.Name = "Collider"
		box.Size = Vector3.new(1.384, 3.9, 1.384)
		box.CFrame = BASE
			* CFrame.new(v.X, FLOOR - SINK + 1.95, v.Z)
			* CFrame.fromMatrix(Vector3.zero, d, Vector3.yAxis)
		box.Transparency = 1
		box.Anchored = true
		box.CanCollide = true
		box.CanTouch = false
		box.CanQuery = true
		box.CastShadow = false
		box.Parent = post
	else
		place("PierBorderPost_End", v, CFrame.new(), true)
	end
end

-- the lamp rows
for _, side in { -1, 1 } do
	for _, z in LAMP_Z do
		local lamp =
			place("LampPost", Vector3.new(AXIS_X + side * LAMP_X, 0, z), CFrame.new(), false)
		for _, d in lamp:GetDescendants() do
			if d:IsA("PointLight") then
				d.Color = LAMP_COLOR
				d.Brightness = LAMP_BRIGHTNESS
				d.Range = LAMP_RANGE
				d.Shadows = false
			end
		end
	end
end

-- the way in (review fix 2026-12-04, rule 62): the empty floor left and right
-- of the doorway gets a CrateStack and two Barrels on each side, clear of the
-- way in, of the guide on the left wall (the stack's top 6.2 is under the
-- guide's foot 6.6) and of the corner pilasters
for _, side in { 1, -1 } do
	place(
		"CrateStack",
		Vector3.new(AXIS_X + side * 21.2, 0, -14.5),
		yaw(side > 0 and 0 or 180),
		false
	)
	place("Barrel", Vector3.new(AXIS_X + side * 15.5, 0, -16.5), yaw(15), false)
	place("Barrel", Vector3.new(AXIS_X + side * 26.3, 0, -16.8), yaw(-25), false)
end

-- the cargo by the water, back left (local +x)
place("CrateStack", Vector3.new(28.4, 0, 47.2), yaw(0), false)
place("Barrel", Vector3.new(23.4, 0, 48.4), CFrame.new(), false)
place("Barrel", Vector3.new(31.6, 0, 41.9), yaw(20), false)
-- the mooring, back right (local -x): a bollard, its rope coil
place("Bollard", Vector3.new(-22.6, 0, 49.5), yaw(180), false)
local coil = place("RopeCoil", Vector3.new(-24.6, 0, 46.4), yaw(-15), false)
for _, d in coil:GetDescendants() do
	if d:IsA("BasePart") then
		d.CanCollide = false -- flat on the floor: no step to trip on
		d.CanQuery = false
	end
end

-- the winch and the boat (place models), by the mooring
local function moveModel(m: Model, cf: CFrame)
	if m:GetAttribute("R14Orig") == nil then
		m:SetAttribute("R14Orig", m:GetPivot())
	end
	m:PivotTo(cf)
end
-- fwjelaa-ignore: findfirstchild-chain (a type cast, checked just below)
local winch = decor:FindFirstChild("Quais_Treuil") :: Model?
if winch then
	-- crate_pier.luau put it at local (DECK.x1 + 4.2, -7.41, 49.2): same
	-- height and turn, at the back right by the water
	local now = BASE:ToObjectSpace(winch:GetPivot())
	local first = winch:GetAttribute("R14Orig")
	local base = if typeof(first) == "CFrame" then BASE:ToObjectSpace(first) else now
	moveModel(winch, BASE * CFrame.new(-29.6, base.Y, 49.2) * base.Rotation)
end
-- fwjelaa-ignore: findfirstchild-chain (a type cast, checked just below)
local boat = decor:FindFirstChild("Quais_Barque") :: Model?
if boat then
	local first = boat:GetAttribute("R14Orig")
	local base = if typeof(first) == "CFrame"
		then BASE:ToObjectSpace(first)
		else BASE:ToObjectSpace(boat:GetPivot())
	moveModel(boat, BASE * CFrame.new(base.X - 16, base.Y, base.Z) * base.Rotation)
end

-- 4. light (rule 41) --------------------------------------------------------------
for _, p in decor:GetChildren() do
	if p.Name == "Verre ambré" then
		for _, l in p:GetDescendants() do
			if l:IsA("PointLight") then
				if l:GetAttribute("R14LightOrig") == nil then
					l:SetAttribute("R14LightOrig", Vector3.new(l.Brightness, l.Range, 0))
				end
				l.Brightness = WALL_BRIGHTNESS
				l.Range = WALL_RANGE
				l.Color = LAMP_COLOR
				l.Shadows = false
			end
		end
	end
end

ChangeHistoryService:SetWaypoint("Pier Blender props")
local summary = {}
for k, n in counts do
	table.insert(summary, `{k} {n}`)
end
table.sort(summary)
local report =
	`[pier_blender_props] templates QuaisCrate, QuaisCrateGolden; {parkedCount} placeholders parked; props: {table.concat(
		summary,
		", "
	)}`
print(report)
return report
