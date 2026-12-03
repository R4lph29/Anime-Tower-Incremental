--!strict
-- Studio script, Edit mode (command bar, or the Studio MCP's execute_luau):
-- makes four rooms of Zone_01_Arlong taller (rule 33, round 10c), after
-- tools/studio/rooms_by_level_design.luau:
--   E04 - Quai de pêche (the crates):  22 -> 44 high inside
--   E07 - Salle des titres:            22 -> 44
--   E06 - Arène de Ronce (the boss):   40 -> 80
--   E06b - Rebirth Room:               22 -> 44
-- The floors, doorways, thresholds and landings do not move: only the
-- ceiling goes up, and the walls, the lintels over the doorways and the ribs
-- grow up to it; the roof beams and their braces go up with the ceiling.
-- The boss arena, 80 high, gets a second row of amber lamps 30 studs over
-- the first (its upper half was dark).
--
-- Measured before (Edit mode, GetPartBoundsInBox over each room's floor, up
-- to 120 studs over its ceiling, the room itself excluded): nothing over E07,
-- E06 and E06b; over E04 the first thing is E06's floor, 98 studs over E04's
-- floor. Every new height stays well under that.
--
-- Replayable: the first run stores each part's local CFrame and size (in the
-- room's frame, kept on the model as R10cBase) in R10cOrig / R10cOrigSize,
-- and every run sets the targets from them. Nothing is deleted.

local ChangeHistoryService = game:GetService("ChangeHistoryService")

local rooms =
	workspace:WaitForChild("Piece carree"):WaitForChild("Zone_01_Arlong"):WaitForChild("Salles")

-- room -> its new inside height (floor's top to ceiling's bottom)
local HEIGHTS: { [string]: number } = {
	["E04 - Quai de pêche"] = 44,
	["E07 - Salle des titres"] = 44,
	["E06 - Arène de Ronce"] = 80,
	["E06b - Rebirth Room"] = 44,
}

-- parts that go up with the ceiling (roof beams and their braces)
local RISE = { ["Entrait de charpente"] = true, ["Aisselier"] = true }
-- decor that runs from the floor to the ceiling and grows with the walls
local STRETCH = { ["Nervure du quai"] = true }

-- rooms whose new height leaves their upper half dark: a second row of amber
-- lamps (clones named "Verre ambré haut", one over each lamp) this many studs
-- over the first, same range and brightness (rule 41: even light)
local UPPER_LAMPS: { [string]: number } = {
	["E06 - Arène de Ronce"] = 30,
}

local EPS = 0.05

local function frameOf(model: Model): CFrame
	local base = model:GetAttribute("R10cBase")
	if typeof(base) ~= "CFrame" then
		base = model:GetPivot()
		model:SetAttribute("R10cBase", base)
	end
	return base :: CFrame
end

local function orig(base: CFrame, part: BasePart): (CFrame, Vector3)
	local cf = part:GetAttribute("R10cOrig")
	if typeof(cf) ~= "CFrame" then
		cf = base:ToObjectSpace(part.CFrame)
		part:SetAttribute("R10cOrig", cf)
		part:SetAttribute("R10cOrigSize", part.Size)
	end
	return cf :: CFrame, part:GetAttribute("R10cOrigSize") :: Vector3
end

-- the half height of a part along the room's up axis
local function halfY(rel: CFrame, size: Vector3): number
	return 0.5
		* (
			math.abs(rel.RightVector.Y) * size.X
			+ math.abs(rel.UpVector.Y) * size.Y
			+ math.abs(rel.LookVector.Y) * size.Z
		)
end

-- Grows an upright part (its own Y along the room's up) so its top goes from
-- `top` to `top + dh`, its bottom kept.
local function growUp(base: CFrame, part: BasePart, dh: number)
	local rel, size = orig(base, part)
	assert(math.abs(rel.UpVector.Y) > 0.999, `{part:GetFullName()} is not upright`)
	part.Size = Vector3.new(size.X, size.Y + dh, size.Z)
	part.CFrame = base * CFrame.new(rel.Position + Vector3.new(0, dh / 2, 0)) * rel.Rotation
end

local function moveUp(base: CFrame, part: BasePart, dh: number)
	local rel = orig(base, part)
	part.CFrame = base * CFrame.new(rel.Position + Vector3.new(0, dh, 0)) * rel.Rotation
end

ChangeHistoryService:SetWaypoint("Before rooms taller")

local report = {}
for name, height in HEIGHTS do
	local room = rooms:FindFirstChild(name) :: Model
	assert(room, `no room {name}`)
	local base = frameOf(room)
	local st = room:FindFirstChild("Structure") :: Model
	local sol = st:FindFirstChild("Sol") :: BasePart
	local plafond = st:FindFirstChild("Plafond") :: BasePart
	local solRel, solSize = orig(base, sol)
	local plRel, plSize = orig(base, plafond)
	local floorTop = solRel.Y + halfY(solRel, solSize)
	local ceiling = plRel.Y - halfY(plRel, plSize) -- the ceiling's bottom, before
	local dh = height - (ceiling - floorTop)
	assert(dh >= 0, `{name}: {height} is lower than now`)
	moveUp(base, plafond, dh)
	local grown, raised = 0, 0
	for _, part in st:GetChildren() do
		if part:IsA("BasePart") and part ~= sol and part ~= plafond then
			local rel, size = orig(base, part)
			local top = rel.Y + halfY(rel, size)
			if math.abs(top - ceiling) < EPS then
				growUp(base, part, dh)
				grown += 1
			end
		end
	end
	local decor = room:FindFirstChild("Décor")
	if decor then
		for _, part in decor:GetChildren() do
			if part:IsA("BasePart") then
				if STRETCH[part.Name] then
					local rel, size = orig(base, part)
					if math.abs(rel.Y + halfY(rel, size) - ceiling) < EPS then
						growUp(base, part, dh)
						grown += 1
					end
				elseif RISE[part.Name] then
					moveUp(base, part, dh)
					raised += 1
				end
			end
		end
	end
	local upper = UPPER_LAMPS[name]
	local lamps = 0
	if upper and decor then
		for _, lamp in decor:GetChildren() do
			if lamp:IsA("BasePart") and lamp.Name == "Verre ambré" then
				local rel = orig(base, lamp)
				local id = lamp:GetAttribute("R10cId")
				if type(id) ~= "string" then
					id = `{lamp.Name}@{math.round(rel.X * 100)},{math.round(rel.Z * 100)}`
					lamp:SetAttribute("R10cId", id)
				end
				local copy: BasePart? = nil
				for _, c in decor:GetChildren() do
					if c:GetAttribute("R10cUpperOf") == id then
						copy = c :: BasePart
					end
				end
				if copy == nil then
					local made = lamp:Clone()
					made.Name = "Verre ambré haut"
					made:SetAttribute("R10cUpperOf", id)
					made:SetAttribute("R10cOrig", nil)
					made:SetAttribute("R10cOrigSize", nil)
					made:SetAttribute("R10Orig", nil)
					made:SetAttribute("R10OrigSize", nil)
					made:SetAttribute("R10Set", nil)
					made.Parent = decor
					copy = made
				end
				local placed = copy :: BasePart
				placed.CFrame = base
					* CFrame.new(rel.Position + Vector3.new(0, upper, 0))
					* rel.Rotation
				lamps += 1
			end
		end
	end
	table.insert(
		report,
		string.format(
			"%s: floor %.2f, ceiling %.2f -> %.2f (inside %d high), %d grown, %d raised, %d upper lamps",
			name,
			(base * CFrame.new(0, floorTop, 0)).Y,
			(base * CFrame.new(0, ceiling, 0)).Y,
			(base * CFrame.new(0, ceiling + dh, 0)).Y,
			height,
			grown,
			raised,
			lamps
		)
	)
end

ChangeHistoryService:SetWaypoint("Rooms taller")
table.sort(report)
print("[rooms_taller]\n" .. table.concat(report, "\n"))
return table.concat(report, "\n")
