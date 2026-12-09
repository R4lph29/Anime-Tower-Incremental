--!strict
-- Studio script, Edit mode (command bar, or the Studio MCP's execute_luau):
-- rounds 11 and 11b, rule 31. The tower's stairs and shaft in the reference
-- look (docs/reference/stairs/01..05): solid, chunky indigo steps in built-in
-- pattern materials, as the references' (and the older beige flights'):
--   * every step a solid block: its mesh body filled down one more rise (the
--     part "Assise marche", so a step reaches the bottom of the step below:
--     no gap, a flight reads as one staircase from the side and from above),
--     its sides Cobblestone a shade darker than its top (the part "Dessus
--     marche", lying on the body, GAP inside its sides);
--   * a turquoise nose strip on the top front edge only (GAP proud of the
--     front and of the top, GAP inside the sides);
--   * every landing a solid block too (filled down one rise, Basalt), its
--     limestone support slab moved under it;
--   * neon turquoise trim along the shaft side (seen from above, the nested
--     squares of the references);
--   * a 3 x 3 limestone pillar at the shaft corner of every landing, just off
--     it, its cap tucked under the landing's corner, a neon ring under the
--     cap, a base on the floor; the pillars of a turn stand on those of the
--     turn below (one shaft pillar per corner, a cap under every landing).
--
-- Works on ReplicatedStorage.StairParts, the templates the place's StepsClient
-- clones for the steps a player owns (Marche_### with Idx; the other children
-- are decor shown once their Need is owned). Keeps every Marche_###, its Idx and
-- its parts, and every tread's walking top: materials and colours change, the
-- trims move off the surface they cover (rule 40: the nose, the shaft-side
-- line, the landing borders), a landing block grows down one rise. The fill and
-- the top of a step are NEW parts of its Marche model (non-colliding: the
-- step's collision is still its body), next to its body; they only lower the
-- model's bounding box, whose top and footprint are the fall rule's support
-- (QuaisService), top +0.11 at most (the nose strip; measured on the rollout,
-- against the fall rule's 1.5 / 7 tolerances). The pillars are NEW children of
-- StairParts with a Need (never inside a Marche model). A cap tucked under its
-- landing's corner reaches 0.3 into the side of the step arriving there (and
-- landing 44's floor base 0.3 into step 1): crossing volumes, no shared face
-- (rule 40).
--
-- FROM..TO: the steps restyled. 1..11 is the test flight (its landing, 11, gets
-- its pillar); 1..88 the whole zone. MODE "restore" puts back every part it
-- changed (attributes R11Orig*) and removes the parts it added (R11Gen) within
-- FROM..TO. Replayable: a second "apply" gives the same result. A pillar
-- standing on the turn below is built with its landing; restyle a turn's
-- landings before those of the turn above (any FROM..TO in one run does).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ChangeHistoryService = game:GetService("ChangeHistoryService")

local FROM, TO = 1, 88
local MODE: "apply" | "restore" = "apply"

local INDIGO = Color3.fromRGB(61, 56, 128) -- #3D3880: a step's top
local INDIGO_SIDE = Color3.fromRGB(47, 43, 100) -- #2F2B64: a step's sides, a shade darker
local INDIGO_LANDING = Color3.fromRGB(52, 48, 110) -- #34306E: landing block
local TURQUOISE = Color3.fromRGB(46, 214, 200) -- #2ED6C8: edge strips
local NEON_TURQUOISE = Color3.fromRGB(57, 255, 232) -- #39FFE8: neon trim
local LIMESTONE = Color3.fromRGB(216, 201, 163) -- #D8C9A3: supports, pillars

local GAP = 0.06 -- a trim's face off the surface it covers (rule 40: >= 0.05)
local TRIM = 0.12 -- thickness of the neon trim, 0.02 of it inside the block
local FLIGHT = 44 -- steps of one turn of the spiral: same corner 44 steps up
local RISE = 2.25 -- from a step's top to the next one's (a landing's too)
local TOP = 0.1 -- a step's top part: 0.04 inside the body, GAP over it
local NOSE_DEPTH = 0.37 -- the nose strip along the step, GAP of it proud
local NOSE_DROP = 0.29 -- the nose strip's bottom under the body's top
local PILLAR = 3 -- pillar side
local PILLAR_GAP = 0.3 -- clear space between a landing's (and a flight's) faces and its pillar
local PILLAR_CAP = 4.2 -- the cap and the base, square

local folder = ReplicatedStorage:WaitForChild("StairParts")

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function keep(part: BasePart)
	if part:GetAttribute("R11OrigCFrame") == nil then
		part:SetAttribute("R11OrigCFrame", part.CFrame)
		part:SetAttribute("R11OrigSize", part.Size)
		part:SetAttribute("R11OrigColor", part.Color)
		part:SetAttribute("R11OrigMaterial", part.Material.Name)
	end
end

local function restore(part: BasePart)
	local cf = part:GetAttribute("R11OrigCFrame")
	if typeof(cf) == "CFrame" then
		part.Size = part:GetAttribute("R11OrigSize") :: Vector3
		part.CFrame = cf
		part.Color = part:GetAttribute("R11OrigColor") :: Color3
		part.Material = (Enum.Material :: any)[part:GetAttribute("R11OrigMaterial") :: string]
		for _, key in { "R11OrigCFrame", "R11OrigSize", "R11OrigColor", "R11OrigMaterial" } do
			part:SetAttribute(key, nil)
		end
	end
end

local function paint(part: BasePart, material: Enum.Material, color: Color3)
	keep(part)
	part.Material = material
	part.Color = color
end

-- half extent of a box along a world direction
local function halfAlong(cf: CFrame, size: Vector3, n: Vector3): number
	return math.abs(cf.RightVector:Dot(n)) * size.X / 2
		+ math.abs(cf.UpVector:Dot(n)) * size.Y / 2
		+ math.abs(cf.LookVector:Dot(n)) * size.Z / 2
end

-- the part's local axis (1 x, 2 y, 3 z) closest to a world direction
local function axisOf(part: BasePart, n: Vector3): number
	local d = {
		math.abs(part.CFrame.RightVector:Dot(n)),
		math.abs(part.CFrame.UpVector:Dot(n)),
		math.abs(part.CFrame.LookVector:Dot(n)),
	}
	local best = 1
	for i = 2, 3 do
		if d[i] > d[best] then
			best = i
		end
	end
	return best
end

local function withAxis(size: Vector3, axis: number, value: number): Vector3
	return Vector3.new(
		if axis == 1 then value else size.X,
		if axis == 2 then value else size.Y,
		if axis == 3 then value else size.Z
	)
end

local function sizeOn(size: Vector3, axis: number): number
	return if axis == 1 then size.X elseif axis == 2 then size.Y else size.Z
end

-- outward world direction of the block face a trim lies on: the trim's axis
-- `axisOfTrim` (or its thinnest axis), signed away from the block
local function faceNormal(trim: BasePart, block: BasePart, axisOfTrim: number?): Vector3
	local axis = axisOfTrim
	if axis == nil then
		local s = trim.Size
		axis = if s.X <= s.Y and s.X <= s.Z then 1 elseif s.Y <= s.Z then 2 else 3
	end
	local n = if axis == 1
		then trim.CFrame.RightVector
		elseif axis == 2 then trim.CFrame.UpVector
		else trim.CFrame.LookVector
	if (trim.Position - block.Position):Dot(n) < 0 then
		n = -n
	end
	return n
end

-- a neon line on a block's side: TRIM thick, 0.02 inside the block, its ends
-- GAP beyond the block's faces
local function neonLine(trim: BasePart, block: BasePart)
	keep(trim)
	local s = trim.Size
	local axis = if s.X <= s.Y and s.X <= s.Z then 1 elseif s.Y <= s.Z then 2 else 3
	local n = faceNormal(trim, block, axis)
	local face = halfAlong(block.CFrame, block.Size, n)
	local now = (trim.Position - block.Position):Dot(n)
	local want = face - 0.02 + TRIM / 2
	trim.Size = withAxis(trim.Size, axis, TRIM)
	trim.CFrame = trim.CFrame + n * (want - now)
	-- its ends GAP beyond the block's faces, centred on the block
	local sz = trim.Size
	local long = if sz.X >= sz.Y and sz.X >= sz.Z then 1 elseif sz.Y >= sz.Z then 2 else 3
	local along = if long == 1
		then trim.CFrame.RightVector
		elseif long == 2 then trim.CFrame.UpVector
		else trim.CFrame.LookVector
	trim.Size = withAxis(trim.Size, long, halfAlong(block.CFrame, block.Size, along) * 2 + 2 * GAP)
	trim.CFrame = trim.CFrame + along * (block.Position - trim.Position):Dot(along)
	trim.Material = Enum.Material.Neon
	trim.Color = NEON_TURQUOISE
end

-- a landing border: lying ON the top face (no band shared with the side face)
local function border(trim: BasePart, block: BasePart)
	keep(trim)
	local up = block.CFrame.UpVector
	local axis = axisOf(trim, up)
	local thick = 0.1
	trim.Size = withAxis(trim.Size, axis, thick)
	local now = (trim.Position - block.Position):Dot(up)
	local want = halfAlong(block.CFrame, block.Size, up) + thick / 2
	trim.CFrame = trim.CFrame + up * (want - now)
	trim.Material = Enum.Material.SmoothPlastic
	trim.Color = TURQUOISE
end

local function marche(i: number): Model?
	return folder:FindFirstChild(string.format("Marche_%03d", i)) :: Model?
end

local function landingBlock(m: Model): BasePart?
	return m:FindFirstChild("Bloc palier", true) :: BasePart?
end

-- a landing block's bottom once solid: its top less its first height and a rise
local function solidBottom(block: BasePart): number
	local size0 = block:GetAttribute("R11OrigSize")
	local h = if typeof(size0) == "Vector3" then size0.Y else block.Size.Y
	return block.Position.Y + block.Size.Y / 2 - (h + RISE)
end

-- a landing: a solid block, filled down one rise from its first bottom (its
-- top stays); its support slab moved down under it
local function solidLanding(block: BasePart)
	keep(block)
	local size0 = block:GetAttribute("R11OrigSize") :: Vector3
	local cf0 = block:GetAttribute("R11OrigCFrame") :: CFrame
	block.Size = Vector3.new(size0.X, size0.Y + RISE, size0.Z)
	block.CFrame = cf0 - Vector3.yAxis * (RISE / 2)
	block.Material = Enum.Material.Basalt
	block.Color = INDIGO_LANDING
end

local function stepPart(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	material: Enum.Material,
	color: Color3
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = material
	p.Color = color
	p.Size = size
	p.CFrame = cf
	p:SetAttribute("R11Gen", true)
	p.Parent = parent
	return p
end

-- a step: its body (and the tread slab inside it) a shade darker, filled down
-- one rise, a lighter top lying on it, the nose strip on the top front edge
-- only. In the body's frame (x across, y up, z along the flight, the nose on
-- the `front` side).
local function solidStep(m: Model, body: BasePart, nose: BasePart?)
	for _, d in m:GetDescendants() do
		if d:GetAttribute("R11Gen") then
			d:Destroy()
		end
	end
	local s = body.Size
	local hx, hy, hz = s.X / 2, s.Y / 2, s.Z / 2
	local front = if nose and body.CFrame:PointToObjectSpace(nose.Position).Z < 0 then -1 else 1
	local parent = body.Parent :: Instance
	-- the fill: the body's footprint, from its bottom down one rise (its top
	-- on the body's bottom: no face shared, none overlapping)
	stepPart(
		parent,
		"Assise marche",
		Vector3.new(s.X, RISE, s.Z),
		body.CFrame * CFrame.new(0, -hy - RISE / 2, 0),
		Enum.Material.Cobblestone,
		INDIGO_SIDE
	)
	-- the top: GAP inside the sides, from GAP past the back face (inside the
	-- step above, or clear of the body's back face) to the nose strip
	local noseBack = hz + GAP - NOSE_DEPTH
	local length = noseBack + hz + GAP
	stepPart(
		parent,
		"Dessus marche",
		Vector3.new(s.X - 2 * GAP, TOP, length),
		body.CFrame * CFrame.new(0, hy + GAP - TOP / 2, front * (noseBack - length / 2)),
		Enum.Material.Cobblestone,
		INDIGO
	)
	if nose then
		keep(nose)
		local top, bottom = hy + 2 * GAP, hy - NOSE_DROP
		nose.Size = Vector3.new(s.X - 2 * GAP, top - bottom, NOSE_DEPTH)
		nose.CFrame = body.CFrame
			* CFrame.new(0, (top + bottom) / 2, front * (hz + GAP - NOSE_DEPTH / 2))
		nose.Material = Enum.Material.SmoothPlastic
		nose.Color = TURQUOISE
	end
end

-- the centre of the shaft: the middle of the landings of one turn
local function shaftCentre(): Vector3
	local sum, n = Vector3.zero, 0
	for i = 1, FLIGHT do
		local m = marche(i)
		local block = m and landingBlock(m)
		if block then
			sum += block.Position
			n += 1
		end
	end
	assert(n > 0, "no landing in StairParts")
	return sum / n
end

local function generated(need: number): { Instance }
	local out = {}
	for _, c in folder:GetChildren() do
		if c:GetAttribute("R11Gen") and c:GetAttribute("Need") == need then
			table.insert(out, c)
		end
	end
	return out
end

local function newPart(
	name: string,
	need: number,
	size: Vector3,
	cf: CFrame,
	material: Enum.Material,
	color: Color3
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = material
	p.Color = color
	p.Size = size
	p.CFrame = cf
	p:SetAttribute("Need", need)
	p:SetAttribute("R11Gen", true)
	p.Parent = folder
	return p
end

-- the floor under a point of the tower's shaft (the place's parts, not the
-- clones of the stairs a capture or a player puts in the Workspace)
local function floorUnder(p: Vector3): number
	local params = RaycastParams.new()
	local skip = {}
	for _, name in { "LocalStairs", "_StairsCapture" } do
		local f = workspace:FindFirstChild(name)
		if f then
			table.insert(skip, f)
		end
	end
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = skip
	local hit = workspace:Raycast(p, Vector3.new(0, -400, 0), params)
	assert(hit, `no floor under {p}`)
	return hit.Position.Y
end

-- the pillar of landing `idx`: 3 x 3, PILLAR_GAP off the landing's shaft
-- corner (diagonally, into the shaft: clear of the landing and of both
-- flights), its cap tucked under that corner, a neon ring under the cap. It
-- stands on a base on the floor (the first turn) or on the cap of the pillar
-- a turn lower (the same corner 44 steps down).
local function landingDecor(idx: number, block: BasePart, centre: Vector3): number
	for _, old in generated(idx) do
		old:Destroy()
	end
	local right = flat(block.CFrame.RightVector).Unit
	local look = flat(block.CFrame.LookVector).Unit
	local toC = flat(centre - block.Position)
	local sx = if toC:Dot(right) >= 0 then 1 else -1
	local sz = if toC:Dot(look) >= 0 then 1 else -1
	local corner = flat(block.Position)
		+ right * sx * (block.Size.X / 2)
		+ look * sz * (block.Size.Z / 2)
	local spot = corner + (right * sx + look * sz) * (PILLAR / 2 + PILLAR_GAP)
	local axes = CFrame.fromMatrix(Vector3.zero, right, Vector3.yAxis, -look)
	local made = 0
	local function add(
		name: string,
		size: Vector3,
		y: number,
		material: Enum.Material,
		color: Color3
	)
		newPart(name, idx, size, axes + Vector3.new(spot.X, y, spot.Z), material, color)
		made += 1
	end
	-- the cap: 0.05 into the landing's bottom
	local capH = 0.7
	local capTop = solidBottom(block) + 0.05
	add(
		"Chapiteau pilier",
		Vector3.new(PILLAR_CAP, capH, PILLAR_CAP),
		capTop - capH / 2,
		Enum.Material.Limestone,
		LIMESTONE
	)
	-- the foot: 0.05 into the cap of the pillar a turn lower, else into a base
	-- sunk 0.05 into the floor
	local below = marche(idx - FLIGHT)
	local belowBlock = below and landingBlock(below)
	local foot
	if belowBlock then
		-- that cap's top is 0.05 over the lower landing's bottom
		foot = solidBottom(belowBlock)
	else
		local floor = floorUnder(Vector3.new(spot.X, solidBottom(block) - 1, spot.Z))
		local baseH = 1
		add(
			"Socle pilier",
			Vector3.new(PILLAR_CAP, baseH, PILLAR_CAP),
			floor - 0.05 + baseH / 2,
			Enum.Material.Limestone,
			LIMESTONE
		)
		foot = floor - 0.05 + baseH - 0.05
	end
	local shaftTop = capTop - capH + 0.05
	add(
		"Pilier puits",
		Vector3.new(PILLAR, shaftTop - foot, PILLAR),
		(foot + shaftTop) / 2,
		Enum.Material.Limestone,
		LIMESTONE
	)
	add(
		"Anneau néon",
		Vector3.new(PILLAR + 0.3, 0.3, PILLAR + 0.3),
		capTop - capH - 1.2,
		Enum.Material.Neon,
		NEON_TURQUOISE
	)
	return made
end

local recording = ChangeHistoryService:TryBeginRecording("stairs_reference_look")
local painted, trims, added = 0, 0, 0

if MODE == "restore" then
	for i = FROM, TO do
		local m = marche(i)
		if m then
			for _, d in m:GetDescendants() do
				if d:GetAttribute("R11Gen") then
					d:Destroy()
					added += 1
				elseif d:IsA("BasePart") then
					restore(d)
				end
			end
		end
		for _, g in generated(i) do
			g:Destroy()
			added += 1
		end
	end
	for _, c in folder:GetChildren() do
		local need = c:GetAttribute("Need")
		if c:IsA("BasePart") and type(need) == "number" and need >= FROM and need <= TO then
			restore(c)
		end
	end
else
	local centre = shaftCentre()
	for i = FROM, TO do
		local m = marche(i)
		if m == nil then
			continue
		end
		local block = landingBlock(m)
		local body = block or m:FindFirstChild("Corps calcaire", true) :: BasePart?
		assert(body, `{m.Name}: no body`)
		if block then
			solidLanding(block)
			painted += 1
		else
			local nose = m:FindFirstChild("Nez turquoise", true) :: BasePart?
			solidStep(m, body, nose)
			added += 2
			if nose then
				trims += 1
			end
		end
		for _, d in m:GetDescendants() do
			if not d:IsA("BasePart") then
				continue
			end
			if d.Name == "Corps calcaire" or d.Name == "Corps calcaire2" then
				paint(d, Enum.Material.Cobblestone, INDIGO_SIDE)
				painted += 1
			elseif d.Name == "Liseré turquoise" then
				neonLine(d, body)
				trims += 1
			elseif d.Name == "Bordure turquoise" then
				border(d, body)
				trims += 1
			end
		end
		if block then
			added += landingDecor(i, block, centre)
		end
	end
	for _, c in folder:GetChildren() do
		local need = c:GetAttribute("Need")
		if
			c:IsA("BasePart")
			and c.Name == "Support palier"
			and type(need) == "number"
			and need >= FROM
			and need <= TO
		then
			-- under its landing, which grew down one rise
			paint(c, Enum.Material.Limestone, LIMESTONE)
			c.CFrame = (c:GetAttribute("R11OrigCFrame") :: CFrame) - Vector3.yAxis * RISE
			painted += 1
		end
	end
end

if recording then
	ChangeHistoryService:FinishRecording(recording, Enum.FinishRecordingOperation.Commit)
end
local report =
	`[stairs_reference_look] {MODE} steps {FROM}..{TO}: {painted} painted, {trims} trims, {added} parts {if MODE
			== "restore"
		then "removed"
		else "added"}`
print(report)
return report
