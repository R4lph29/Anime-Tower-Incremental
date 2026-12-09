--!strict
-- Studio script, Edit mode (command bar, or the Studio MCP's execute_luau):
-- turns the tower's staircase, ReplicatedStorage.StairParts (170 steps + 17
-- landing blocks, 11.4 studs wide), into 187 steps 14 studs wide, sand and
-- turquoise. Every landing block becomes a step of its own (a Model
-- "Marche_###" with an Idx, so the place's StepsClient draws it, prices it and
-- sells it like any step).
--
-- Replayable: the first run keeps the original folder as
-- ServerStorage.StairParts_170 (never edited); every run rebuilds StairParts
-- from that copy, so running it twice gives the same result. One undo step.
--
-- Numbering: old step i -> i + floor((i - 1) / 10); landing Need n -> step
-- n + n / 10 (11, 22, ... 187). Decor (supports, posts, lanterns, ropes): a Need
-- that is a multiple of 10 is a landing's, any other a step's.
-- Geometry: the tower wall side of every step and landing stays where it was;
-- they grow inwards. A landing is WIDTH x WIDTH, its wall corner fixed; the 10
-- steps of a flight share what is left of the side between two landings
-- (about 5.6 studs deep each, 6.12 before). Heights do not change. The decor
-- standing on a landing's inner corner moves with that corner.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local ChangeHistoryService = game:GetService("ChangeHistoryService")

local WIDTH = 14
local OLD_FLIGHT = 10 -- steps between two landings before
local BACKUP = "StairParts_170"
local LAYOUT = "187 steps, 14 wide, sand + turquoise"

local SAND_TOP = Color3.fromRGB(238, 219, 170)
local SAND_BODY = Color3.fromRGB(209, 178, 122)
local TURQUOISE = Color3.fromRGB(32, 178, 170)

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function newIndexOfStep(i: number): number
	return i + (i - 1) // OLD_FLIGHT
end

local function newIndexOfLanding(n: number): number
	return n + n // OLD_FLIGHT
end

local function newNeed(n: number): number
	return if n % OLD_FLIGHT == 0 then newIndexOfLanding(n) else newIndexOfStep(n)
end

local function trim(name: string, size: Vector3, cf: CFrame, parent: Instance)
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CastShadow = false
	part.Material = Enum.Material.SmoothPlastic
	part.Color = TURQUOISE
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Size = size
	part.CFrame = cf
	part.Parent = parent
end

local current = ReplicatedStorage:FindFirstChild("StairParts")
local backup = ServerStorage:FindFirstChild(BACKUP)
if backup == nil then
	assert(current, "no ReplicatedStorage.StairParts")
	assert(
		current:GetAttribute("Layout") == nil,
		"StairParts is already rebuilt but its backup is gone"
	)
	backup = current:Clone()
	backup.Name = BACKUP
	backup.Parent = ServerStorage
end
local source = backup :: Instance

-- the original parts, sorted out ---------------------------------------------------
local steps: { [number]: Model } = {}
local landings: { [number]: BasePart } = {}
local supports: { BasePart } = {}
local decor: { BasePart } = {}
local built = source:Clone()
for _, item in built:GetChildren() do
	local idx = item:GetAttribute("Idx")
	if type(idx) == "number" and item:IsA("Model") then
		steps[idx] = item
	elseif item.Name == "Bloc palier" and item:IsA("BasePart") then
		landings[item:GetAttribute("Need") :: number] = item
	elseif item.Name == "Support palier" and item:IsA("BasePart") then
		table.insert(supports, item)
	elseif item:IsA("BasePart") and type(item:GetAttribute("Need")) == "number" then
		table.insert(decor, item)
	end
end
assert(#steps == 170, `expected 170 steps, found {#steps}`)

-- the square of the staircase: its centre and the four corners, new size ----------
local oldSize = (landings[10] :: BasePart).Size.X
local center = Vector3.zero
for n = 10, 40, 10 do
	center += flat((landings[n] :: BasePart).Position) / 4
end

-- the two inward axes of a landing (towards the middle of the tower)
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

local GROW = WIDTH - oldSize
local function grownCenter(landing: BasePart): Vector3
	local ix, iz = inward(landing.CFrame)
	return landing.Position + (ix + iz) * (GROW / 2)
end

-- new centre (x, z) of each corner: 0 = the landing of Need 10, 50, 90...
local corners: { [number]: Vector3 } = {}
for c = 0, 3 do
	corners[c] = flat(grownCenter(landings[(c + 1) * 10] :: BasePart))
end
for n, landing in landings do
	local corner = corners[(n // 10 - 1) % 4]
	assert((flat(grownCenter(landing)) - corner).Magnitude < 0.1, `landing {n} is off its corner`)
end

-- steps --------------------------------------------------------------------------
local depths: { number } = {}
for i, model in steps do
	local flight = (i - 1) // OLD_FLIGHT -- 0..16
	local p = (i - 1) % OLD_FLIGHT + 1 -- 1..10 in the flight
	local from, to = corners[(flight + 3) % 4], corners[flight % 4]
	local dir = (to - from).Unit
	local depth = ((to - from).Magnitude - WIDTH) / OLD_FLIGHT
	depths[flight + 1] = depth
	local at = from + dir * (WIDTH / 2 + depth * (p - 0.5))

	local pivot = model:GetPivot()
	local found = model:FindFirstChild("Corps calcaire", true)
	assert(found and found:IsA("BasePart"), `step {i} has no Corps calcaire`)
	local body = found :: BasePart
	local sx, sz = WIDTH / body.Size.X, depth / body.Size.Z
	local newPivot = CFrame.new(at.X, pivot.Y, at.Z) * pivot.Rotation
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			local rel = pivot:ToObjectSpace(part.CFrame)
			local pos = Vector3.new(rel.X * sx, rel.Y, rel.Z * sz)
			part.Size = Vector3.new(part.Size.X * sx, part.Size.Y, part.Size.Z * sz)
			part.CFrame = newPivot * CFrame.new(pos) * rel.Rotation
			if part:IsA("MeshPart") then
				part.TextureID = ""
			end
			part.MaterialVariant = ""
			if part.Name == "Corps calcaire" then
				part.Material = Enum.Material.Sandstone
				part.Color = SAND_BODY
			elseif part.Name == "Corps calcaire2" then
				part.Material = Enum.Material.Limestone
				part.Color = SAND_TOP
			else
				part.Material = Enum.Material.SmoothPlastic
				part.Color = TURQUOISE
			end
		end
	end
	model.WorldPivot = newPivot
	-- turquoise nosing on the edge the player climbs onto (local +Z: the
	-- step's LookVector points up the flight), and a band on the side that
	-- looks into the tower
	local holder = model:FindFirstChildWhichIsA("Model") or model
	trim(
		"Nez turquoise",
		Vector3.new(WIDTH + 0.02, 0.3, 0.32),
		newPivot * CFrame.new(0, 2.36, depth / 2 - 0.15),
		holder
	)
	local side = if newPivot.RightVector:Dot(center - flat(newPivot.Position)) > 0 then 1 else -1
	trim(
		"Liseré turquoise",
		Vector3.new(0.04, 0.36, depth + 0.02),
		newPivot * CFrame.new(side * (WIDTH / 2 + 0.01), 1.67, 0),
		holder
	)
	local j = newIndexOfStep(i)
	model.Name = string.format("Marche_%03d", j)
	model:SetAttribute("Idx", j)
end

-- landings: each one a step of its own --------------------------------------------
local landingTops: { [number]: Vector3 } = {}
for n, landing in landings do
	local j = newIndexOfLanding(n)
	local grown = grownCenter(landing)
	local rotation = landing.CFrame.Rotation
	local cf = CFrame.new(grown) * rotation
	landing.Size = Vector3.new(WIDTH, landing.Size.Y, WIDTH)
	landing.CFrame = cf
	landing.MaterialVariant = ""
	landing.Material = Enum.Material.Limestone
	landing.Color = SAND_TOP
	landing:SetAttribute("Need", nil)
	local model = Instance.new("Model")
	model.Name = string.format("Marche_%03d", j)
	model:SetAttribute("Idx", j)
	landing.Parent = model
	-- a turquoise frame on the slab, and a band on its two sides facing the tower
	local h = landing.Size.Y / 2
	trim(
		"Bordure turquoise",
		Vector3.new(WIDTH, 0.06, 0.6),
		cf * CFrame.new(0, h, WIDTH / 2 - 0.3),
		model
	)
	trim(
		"Bordure turquoise",
		Vector3.new(WIDTH, 0.06, 0.6),
		cf * CFrame.new(0, h, -WIDTH / 2 + 0.3),
		model
	)
	trim(
		"Bordure turquoise",
		Vector3.new(0.6, 0.06, WIDTH - 1.2),
		cf * CFrame.new(WIDTH / 2 - 0.3, h, 0),
		model
	)
	trim(
		"Bordure turquoise",
		Vector3.new(0.6, 0.06, WIDTH - 1.2),
		cf * CFrame.new(-WIDTH / 2 + 0.3, h, 0),
		model
	)
	local ix, iz = inward(cf)
	local lx = if cf.RightVector:Dot(ix) > 0 then 1 else -1
	local lz = if cf.LookVector:Dot(iz) > 0 then -1 else 1 -- local +Z is -LookVector
	trim(
		"Liseré turquoise",
		Vector3.new(0.04, 0.36, WIDTH + 0.02),
		cf * CFrame.new(lx * (WIDTH / 2 + 0.01), 0.42, 0),
		model
	)
	trim(
		"Liseré turquoise",
		Vector3.new(WIDTH + 0.02, 0.36, 0.04),
		cf * CFrame.new(0, 0.42, lz * (WIDTH / 2 + 0.01)),
		model
	)
	model.WorldPivot = cf * CFrame.new(0, -h, 0)
	model.Parent = built
	landingTops[j] = grown + Vector3.new(0, h, 0)
end

-- the wooden support under each landing ------------------------------------------
for _, support in supports do
	local n = support:GetAttribute("Need") :: number
	local landing = landings[n] :: BasePart
	local grown = landing.Position
	support.Size = Vector3.new(WIDTH - 3, support.Size.Y, WIDTH - 3)
	support.CFrame = CFrame.new(grown.X, support.Position.Y, grown.Z) * support.CFrame.Rotation
	support:SetAttribute("Need", newIndexOfLanding(n))
end

-- posts, lanterns, ropes: on a landing's inner corner, they follow it ------------
local originals: { [number]: BasePart } = {}
for _, item in source:GetChildren() do
	if item.Name == "Bloc palier" and item:IsA("BasePart") then
		originals[item:GetAttribute("Need") :: number] = item
	end
end
for _, part in decor do
	local best, bestDistance = nil, math.huge
	for _, landing in originals do
		local distance = (landing.Position - part.Position).Magnitude
		if distance < bestDistance then
			best, bestDistance = landing, distance
		end
	end
	local ix, iz = inward((best :: BasePart).CFrame)
	part.CFrame = part.CFrame + (ix + iz) * GROW
	part:SetAttribute("Need", newNeed(part:GetAttribute("Need") :: number))
end

-- swap the folder in, as one undo step ----------------------------------------------
built.Name = "StairParts"
built:SetAttribute("Layout", LAYOUT)
local recording = ChangeHistoryService:TryBeginRecording("Escalier 187 marches")
if current then
	current.Parent = nil
end
built.Parent = ReplicatedStorage
if recording then
	ChangeHistoryService:FinishRecording(recording, Enum.FinishRecordingOperation.Commit)
end

-- report: what the code's QuaisWorldLayout needs --------------------------------
local count = 0
for _, item in built:GetChildren() do
	if type(item:GetAttribute("Idx")) == "number" then
		count += 1
	end
end
local lines = {
	`{count} steps; step depth per flight {string.format("%.3f", depths[1])} .. {string.format(
		"%.3f",
		depths[17]
	)}`,
}
for _, j in { 11, 55, 121, 132, 165, 187 } do
	local top = landingTops[j]
	table.insert(
		lines,
		string.format("landing step %d top (%.2f, %.2f, %.2f)", j, top.X, top.Y, top.Z)
	)
end
return table.concat(lines, "\n")
