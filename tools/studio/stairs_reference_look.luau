--!strict
-- Studio script, Edit mode (command bar, or the Studio MCP's execute_luau):
-- round 11, rule 31. The tower's stairs and shaft in the reference look
-- (docs/reference/stairs/01..05): indigo steps in built-in pattern materials
-- (Cobblestone steps, a Basalt landing; the step's mesh body and its tread
-- slab alike, as the slab sits 0.05 under the body's top), a turquoise edge
-- strip on every nose, neon turquoise trim along the shaft side (seen from
-- above, the nested squares of the references), limestone supports, a
-- limestone pillar at the shaft corner of every landing with a neon ring and
-- an amber lantern at the landing's height.
--
-- Works on ReplicatedStorage.StairParts, the templates the place's StepsClient
-- clones for the steps a player owns (Marche_### with Idx; the other children
-- are decor shown once their Need is owned). Keeps every Marche_###, its Idx and
-- its parts: only materials and colours change, plus three trims pushed off the
-- surface they cover (rule 40: the nose, the shaft-side line, the landing
-- borders). The pillars and lanterns are NEW children of StairParts with a Need
-- (never inside a Marche model: QuaisService reads each model's bounding box as
-- the fall rule's support).
--
-- FROM..TO: the steps restyled. 1..11 is the test flight (its landing, 11, gets
-- its pillar and lantern); 1..88 the whole zone. MODE "restore" puts back every
-- part it changed (attributes R11Orig*) and removes the parts it added (R11Gen)
-- within FROM..TO. Replayable: a second "apply" gives the same result.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ChangeHistoryService = game:GetService("ChangeHistoryService")

local FROM, TO = 1, 11
local MODE: "apply" | "restore" = "apply"

local INDIGO = Color3.fromRGB(61, 56, 128) -- #3D3880: a step (its body and its tread slab)
local INDIGO_LANDING = Color3.fromRGB(52, 48, 110) -- #34306E: landing block
local TURQUOISE = Color3.fromRGB(46, 214, 200) -- #2ED6C8: edge strips
local NEON_TURQUOISE = Color3.fromRGB(57, 255, 232) -- #39FFE8: neon trim
local LIMESTONE = Color3.fromRGB(216, 201, 163) -- #D8C9A3: supports, pillars
local AMBER = Color3.fromRGB(255, 179, 71) -- #FFB347: lanterns
local LAMP_LIGHT = Color3.fromRGB(255, 207, 130) -- the zone's lamp light (rule 41)

local GAP = 0.06 -- a trim's face off the surface it covers (rule 40: >= 0.05)
local TRIM = 0.12 -- thickness of the neon trim, 0.02 of it inside the block
local FLIGHT = 44 -- steps of one turn of the spiral: same corner 44 steps up
local PILLAR = 1.6 -- pillar side
local PILLAR_OFF = 1.0 -- clear space between a landing's faces and its pillar
local LANTERN_TOP = 4 -- a pillar segment ends this far above its landing's top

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

-- the nose strip: GAP proud of the body's front face, of both its sides and of
-- its top
local function nose(trim: BasePart, body: BasePart)
	keep(trim)
	local look = flat(body.CFrame.LookVector).Unit
	local front = if (trim.Position - body.Position):Dot(look) < 0 then -look else look
	local depthAxis = axisOf(trim, front)
	local outer = (trim.Position - body.Position):Dot(front) + sizeOn(trim.Size, depthAxis) / 2
	local face = halfAlong(body.CFrame, body.Size, front)
	local grow = GAP - (outer - face)
	if grow > 0 then
		trim.Size = withAxis(trim.Size, depthAxis, sizeOn(trim.Size, depthAxis) + grow)
		trim.CFrame = trim.CFrame + front * (grow / 2)
	end
	local right = flat(body.CFrame.RightVector).Unit
	local lengthAxis = axisOf(trim, right)
	local width = halfAlong(body.CFrame, body.Size, right) * 2 + 2 * GAP
	trim.Size = withAxis(trim.Size, lengthAxis, width)
	trim.CFrame = trim.CFrame + right * (body.Position - trim.Position):Dot(right)
	-- and its top GAP above the body's top
	local up = body.CFrame.UpVector
	local heightAxis = axisOf(trim, up)
	local topNow = (trim.Position - body.Position):Dot(up) + sizeOn(trim.Size, heightAxis) / 2
	local raise = GAP - (topNow - halfAlong(body.CFrame, body.Size, up))
	if raise > 0 then
		trim.Size = withAxis(trim.Size, heightAxis, sizeOn(trim.Size, heightAxis) + raise)
		trim.CFrame = trim.CFrame + up * (raise / 2)
	end
	trim.Material = Enum.Material.SmoothPlastic
	trim.Color = TURQUOISE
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

-- the pillar segment, its neon ring and its lantern at landing `idx`
local function landingDecor(idx: number, block: BasePart, centre: Vector3): number
	for _, old in generated(idx) do
		old:Destroy()
	end
	local right = flat(block.CFrame.RightVector).Unit
	local look = flat(block.CFrame.LookVector).Unit
	local toC = flat(centre - block.Position)
	local sx = if toC:Dot(right) >= 0 then 1 else -1
	local sz = if toC:Dot(look) >= 0 then 1 else -1
	local reach = block.Size.X / 2 + PILLAR_OFF + PILLAR / 2
	local spot = flat(block.Position)
		+ right * sx * reach
		+ look * sz * (block.Size.Z / 2 + PILLAR_OFF + PILLAR / 2)
	local top = block.Position.Y + block.Size.Y / 2
	-- the segment starts where the one below ends (the landing a turn lower),
	-- else at the foot of the tower (step 1's underside)
	local below = marche(idx - FLIGHT)
	local belowBlock = below and landingBlock(below)
	local first = marche(1)
	local foot = if belowBlock
		then belowBlock.Position.Y + belowBlock.Size.Y / 2 + LANTERN_TOP
		else (first and first:GetBoundingBox().Y or top) - 1.25
	local height = top + LANTERN_TOP - foot
	local axes = CFrame.fromMatrix(Vector3.zero, right, Vector3.yAxis, -look)
	local function at(p: Vector3): CFrame
		return axes + p
	end
	newPart(
		"Pilier puits",
		idx,
		Vector3.new(PILLAR, height, PILLAR),
		at(Vector3.new(spot.X, foot + height / 2, spot.Z)),
		Enum.Material.Limestone,
		LIMESTONE
	)
	newPart(
		"Anneau néon",
		idx,
		Vector3.new(PILLAR + 0.2, 0.25, PILLAR + 0.2),
		at(Vector3.new(spot.X, top + 0.125, spot.Z)),
		Enum.Material.Neon,
		NEON_TURQUOISE
	)
	-- the lantern against the pillar's face toward the landing, outside the
	-- landing's footprint (in the clear space beside it)
	local lanternAt = spot - right * sx * (PILLAR / 2 + 0.4)
	local lantern = newPart(
		"Lanterne palier",
		idx,
		Vector3.new(0.8, 1.2, 0.8),
		at(Vector3.new(lanternAt.X, top + 3, lanternAt.Z)),
		Enum.Material.Neon,
		AMBER
	)
	newPart(
		"Chapeau lanterne",
		idx,
		Vector3.new(1, 0.2, 1),
		at(Vector3.new(lanternAt.X, top + 3.7, lanternAt.Z)),
		Enum.Material.Limestone,
		LIMESTONE
	)
	local light = Instance.new("PointLight")
	light.Range = 16
	light.Brightness = 1
	light.Color = LAMP_LIGHT
	light.Shadows = false
	light.Parent = lantern
	return 4
end

local recording = ChangeHistoryService:TryBeginRecording("stairs_reference_look")
local painted, trims, added = 0, 0, 0

if MODE == "restore" then
	for i = FROM, TO do
		local m = marche(i)
		if m then
			for _, d in m:GetDescendants() do
				if d:IsA("BasePart") then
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
		for _, d in m:GetDescendants() do
			if not d:IsA("BasePart") then
				continue
			end
			if d.Name == "Corps calcaire" then
				paint(d, Enum.Material.Cobblestone, INDIGO)
				painted += 1
			elseif d.Name == "Corps calcaire2" then
				paint(d, Enum.Material.Cobblestone, INDIGO)
				painted += 1
			elseif d.Name == "Bloc palier" then
				paint(d, Enum.Material.Basalt, INDIGO_LANDING)
				painted += 1
			elseif d.Name == "Nez turquoise" then
				nose(d, body)
				trims += 1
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
			paint(c, Enum.Material.Limestone, LIMESTONE)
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
