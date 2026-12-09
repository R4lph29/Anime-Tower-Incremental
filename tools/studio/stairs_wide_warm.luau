--!strict
-- Studio script, Edit mode (command bar, or the Studio MCP's execute_luau):
-- the owner's stairs of 2026-12-08 (docs/design/stairs-rooms-spec.md, 2.1 and
-- 2.4; references jungle-sim 103-105).
--   * every step and landing of ReplicatedStorage.StairParts grows from 14 to
--     16.8 studs wide (+20 %). The tower wall side and the wall corner of
--     each landing stay where they are: they grow towards the shaft. A
--     flight's 10 steps share what is left between two landings (about 5.04
--     deep, 5.6 before). Heights and the 2.25 rise do not change.
--   * every part keeps its distance to the body edge it sits on: trims stay
--     on their edge (rule 40 gaps kept), full-width parts grow by 2.8.
--   * the shaft pillars, their caps, rings, bases and the decor on a landing's
--     inner corner follow that corner (2.8 on both axes); the support slab
--     under each landing follows its centre and grows the same.
--   * COLOUR_FROM..COLOUR_TO get the warm quay look: deck wood top, limestone
--     sides, coral landing, turquoise noses and neon kept. 1..11 is the test
--     flight (owner's OK first), 1..88 the zone.
-- Replayable: the first run keeps the current folder as
-- ServerStorage.StairParts_14 (never edited); every run rebuilds StairParts
-- from that copy. One undo step.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local ChangeHistoryService = game:GetService("ChangeHistoryService")

local WIDTH = 16.8
local FLIGHT = 11 -- a landing every 11 steps (11, 22 ... 88)
local BACKUP = "StairParts_14"
local LAYOUT = "88 steps, 16.8 wide, warm quay test"
local COLOUR_FROM, COLOUR_TO = 1, 11

-- the owner's concept (ui/concepts/stairs, spec 2.5): plain colours, no texture
-- variant, a contrasting outline on the lip. VARIANT picks A..D.
local VARIANT = "A"
local LOOKS = {
	-- A, owner's correction (spec 2.6): indigo top, beige risers, light blue outline.
	-- Lit values, graded for the place (rule 49): top #322D70, riser #C0AA86, outline #6CBFF0
	A = { top = "#322D70", riser = "#C0AA86", outline = "#6CBFF0" },
	B = { top = "#F0D9A8", riser = "#E8694A", outline = "#1E2A6B" },
	C = { top = "#2E9A88", riser = "#C9AD7E", outline = "#F2D01C" },
	D = { top = "#E8A52E", riser = "#7A4A2C", outline = "#2FBF71" },
}
local function hex(h: string): Color3
	return Color3.fromHex(h)
end
local DECK = hex(LOOKS[VARIANT].top)
local STONE = hex(LOOKS[VARIANT].riser)
local STONE_DARK = hex(LOOKS[VARIANT].riser):Lerp(Color3.new(0, 0, 0), 0.12)
local OUTLINE = hex(LOOKS[VARIANT].outline)

local STALE = { "R11OrigCFrame", "R11OrigSize", "R79_CF", "R79_Size" }

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local current = ReplicatedStorage:FindFirstChild("StairParts")
local backup = ServerStorage:FindFirstChild(BACKUP)
if backup == nil then
	assert(current, "no ReplicatedStorage.StairParts")
	assert(
		current:GetAttribute("Layout") ~= LAYOUT,
		"StairParts is already rebuilt but its backup is gone"
	)
	backup = current:Clone()
	backup.Name = BACKUP
	backup.Parent = ServerStorage
end
local built = (backup :: Instance):Clone()

-- the four columns of landings and the middle of the shaft -----------------------
local landingOf: { [number]: BasePart } = {}
for _, model in built:GetChildren() do
	local idx = model:GetAttribute("Idx")
	if type(idx) == "number" and idx % FLIGHT == 0 then
		local block = model:FindFirstChild("Bloc palier", true)
		assert(block and block:IsA("BasePart"), `landing {idx} has no Bloc palier`)
		landingOf[idx] = block
	end
end
local center = Vector3.zero
for c = 1, 4 do
	center += flat((landingOf[c * FLIGHT] :: BasePart).Position) / 4
end

local function inward(cf: CFrame): (Vector3, Vector3)
	local to = center - flat(cf.Position)
	local ix = flat(cf.RightVector).Unit
	local iz = flat(cf.LookVector).Unit
	if ix:Dot(to) < 0 then
		ix = -ix
	end
	if iz:Dot(to) < 0 then
		iz = -iz
	end
	return ix, iz
end

local oldWidth = (landingOf[FLIGHT] :: BasePart).Size.X
local GROW = WIDTH - oldWidth
-- column c (0..3) = landings 44, 11, 22, 33 (and 88, 55, 66, 77): its old and new centre
local columnOld: { [number]: Vector3 } = {}
local columnNew: { [number]: Vector3 } = {}
local columnShift: { [number]: Vector3 } = {}
for c = 0, 3 do
	local block = landingOf[(if c == 0 then 4 else c) * FLIGHT] :: BasePart
	local ix, iz = inward(block.CFrame)
	columnOld[c] = flat(block.Position)
	columnNew[c] = flat(block.Position) + (ix + iz) * (GROW / 2)
	columnShift[c] = (ix + iz) * GROW
end
local function columnOfLanding(idx: number): number
	return (idx // FLIGHT) % 4
end
local function nearestColumn(p: Vector3): number
	local best, bestD = 0, math.huge
	for c = 0, 3 do
		local d = (flat(p) - columnOld[c]).Magnitude
		if d < bestD then
			best, bestD = c, d
		end
	end
	return best
end

-- one body axis: a part keeps its distance to the body edge it sits on ----------
local function along(c: number, e: number, dH: number): (number, number)
	if e < 1 then
		local s = if c > 1e-3 then 1 elseif c < -1e-3 then -1 else 0
		return c + s * dH, e
	end
	local lo, hi = c - e / 2, c + e / 2
	lo += (if lo < 0 then -dH else dH)
	hi += (if hi < 0 then -dH else dH)
	return (lo + hi) / 2, hi - lo
end

-- the part's local axis lying along a body axis (1 x, 2 y, 3 z)
local function axisAlong(rot: CFrame, bodyAxis: Vector3): number
	local d = {
		math.abs(rot.RightVector:Dot(bodyAxis)),
		math.abs(rot.UpVector:Dot(bodyAxis)),
		math.abs(rot.LookVector:Dot(bodyAxis)),
	}
	local best = 1
	for i = 2, 3 do
		if d[i] > d[best] then
			best = i
		end
	end
	return best
end

local function comp(v: Vector3, i: number): number
	return if i == 1 then v.X elseif i == 2 then v.Y else v.Z
end

local function setComp(v: Vector3, i: number, value: number): Vector3
	return Vector3.new(
		if i == 1 then value else v.X,
		if i == 2 then value else v.Y,
		if i == 3 then value else v.Z
	)
end

-- resize a model around its body: old body box -> new body centre and half sizes
local function reshape(
	model: Model,
	body: BasePart,
	newCenter: Vector3,
	newHalfX: number,
	newHalfZ: number
)
	local oldCF = body.CFrame
	local dX, dZ = newHalfX - body.Size.X / 2, newHalfZ - body.Size.Z / 2
	local newCF = CFrame.new(newCenter.X, oldCF.Y, newCenter.Z) * oldCF.Rotation
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			local rel = oldCF:ToObjectSpace(part.CFrame)
			local ax = axisAlong(rel.Rotation, Vector3.xAxis)
			local az = axisAlong(rel.Rotation, Vector3.zAxis)
			local x, sx = along(rel.X, comp(part.Size, ax), dX)
			local z, sz = along(rel.Z, comp(part.Size, az), dZ)
			local size = setComp(setComp(part.Size, ax, sx), az, sz)
			part.Size = size
			part.CFrame = newCF * CFrame.new(x, rel.Y, z) * rel.Rotation
			for _, key in STALE do
				part:SetAttribute(key, nil)
			end
		end
	end
	local pivot = oldCF:ToObjectSpace(model.WorldPivot)
	model.WorldPivot = newCF * CFrame.new(pivot.X, pivot.Y, pivot.Z) * pivot.Rotation
end

local function look(part: BasePart, material: Enum.Material, variant: string, color: Color3)
	part.Material = material
	part.MaterialVariant = variant
	part.Color = color
end

local function warm(model: Model)
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			local n = part.Name
			if n == "Bloc palier" or n == "Dessus marche" then
				look(part, Enum.Material.SmoothPlastic, "", DECK)
			elseif n == "Corps calcaire" or n == "Assise marche" then
				look(
					part,
					Enum.Material.SmoothPlastic,
					"",
					if n == "Assise marche" then STONE_DARK else STONE
				)
			elseif n:match("^Corps calcaire%d") then
				part.Color = STONE_DARK
			elseif
				n == "Nez turquoise"
				or n == "Nez latéral turquoise"
				or n == "Nez coin turquoise"
				or n == "Bordure turquoise"
			then
				part.Color = OUTLINE
			end
		end
	end
end

-- steps and landings --------------------------------------------------------------
local depths: { [number]: number } = {}
local count = 0
for _, model in built:GetChildren() do
	local idx = model:GetAttribute("Idx")
	if type(idx) == "number" and model:IsA("Model") then
		count += 1
		if idx % FLIGHT == 0 then
			local block = landingOf[idx] :: BasePart
			local c = columnOfLanding(idx)
			reshape(model, block, columnNew[c], WIDTH / 2, WIDTH / 2)
		else
			local flight = (idx - 1) // FLIGHT -- 0..7
			local p = (idx - 1) % FLIGHT + 1 -- 1..10
			local from, to = columnNew[flight % 4], columnNew[(flight + 1) % 4]
			local dir = (to - from).Unit
			local depth = ((to - from).Magnitude - WIDTH) / (FLIGHT - 1)
			depths[flight + 1] = depth
			local at = from + dir * (WIDTH / 2 + depth * (p - 0.5))
			local found = model:FindFirstChild("Corps calcaire", true)
			assert(found and found:IsA("BasePart"), `step {idx} has no Corps calcaire`)
			reshape(model, found, at, WIDTH / 2, depth / 2)
		end
		if idx >= COLOUR_FROM and idx <= COLOUR_TO then
			warm(model)
		end
	end
end
assert(count == 88, `expected 88 steps, found {count}`)

-- supports under the landings, pillars and corner decor ---------------------------
for _, part in built:GetChildren() do
	if part:IsA("BasePart") then
		local c = nearestColumn(part.Position)
		if part.Name == "Support palier" then
			local at = columnNew[c]
			part.Size = Vector3.new(part.Size.X + GROW, part.Size.Y, part.Size.Z + GROW)
			part.CFrame = CFrame.new(at.X, part.Position.Y, at.Z) * part.CFrame.Rotation
		else
			part.CFrame += columnShift[c]
		end
		for _, key in STALE do
			part:SetAttribute(key, nil)
		end
	end
end

-- swap the folder in, as one undo step --------------------------------------------
built.Name = "StairParts"
built:SetAttribute("Layout", LAYOUT)
local recording = ChangeHistoryService:TryBeginRecording("Escalier 16.8 chaud")
if current then
	current.Parent = nil
end
built.Parent = ReplicatedStorage
if recording then
	ChangeHistoryService:FinishRecording(recording, Enum.FinishRecordingOperation.Commit)
end

-- report ---------------------------------------------------------------------------
local inner = math.huge
for c = 0, 3 do
	local nxt = columnNew[(c + 1) % 4]
	inner = math.min(inner, (nxt - columnNew[c]).Magnitude - WIDTH)
end
return string.format(
	"%d steps; depth per flight %.3f .. %.3f; shaft void between landings %.2f; centre (%.1f, %.1f)",
	count,
	depths[1],
	depths[8],
	inner,
	center.X,
	center.Z
)
