-- The start of the zone 2 climb (rule 67, 2026-12-04), Edit mode only: a
-- doorway 5 x 9 in the rebirth room's south wall (the bay between the
-- doorway's pilaster and the mid post, under the crossed oars), shut by iron
-- bars, and behind it a short stairwell in the room's limestone: a landing
-- and four steps in the zone 1 stair colours (tools/studio/review_fix_stairs
-- .luau) rising away from the room to a blank wall, where zone 2 will go on.
-- The client hangs the "Zone 2" sign with its price on the bars
-- (QuaisRebirthController, QuaisWorldLayout.rebirthRoom.nextZone).
--
-- The wall, its base course and its cap line are cut around the doorway:
-- the originals are parked in ServerStorage.Zone1_Parked_Decor
-- .Rebirth_Zone2_replaced (attribute ParkedFrom), copies cut to size take
-- their place. MODE "restore" puts the originals back and removes what this
-- script built. Prints the doorway's numbers for the layout and every clip
-- (rule 61: must be none). Never saves.
local MODE = "build" -- "build" or "restore"

local DOOR_ALONG = -4.9 -- studs from the wall's middle, along it (toward the room's doorway)
local DOOR_WIDTH = 5
local DOOR_HEIGHT = 8.5 -- the lintel stays under the crossed oars
local JAMB = 0.8 -- the stone jambs' width: the base course and cap line stop at them
local STEPS = 4
local RISE, RUN = 1.2, 2.2 -- each step
local LANDING = 3 -- studs deep behind the wall
local WELL_HEIGHT = 16 -- the stairwell's inside, above the landing
local SIDE = Color3.fromRGB(76, 94, 176) -- the zone's step bodies
local TOP = Color3.fromRGB(98, 120, 212) -- the zone's step treads
local CYAN = Color3.new(0.180392, 0.839216, 0.784314) -- the rooms' cap line
local IRON = Color3.fromRGB(46, 42, 40)

local ServerStorage = game:GetService("ServerStorage")
local room = workspace["Piece carree"].Zone_01_Arlong.Salles["E06b - Rebirth Room"]
local decor = room["Décor"]
local parkedRoot = ServerStorage:FindFirstChild("Zone1_Parked_Decor")
if parkedRoot == nil then
	parkedRoot = Instance.new("Folder")
	parkedRoot.Name = "Zone1_Parked_Decor"
	parkedRoot.Parent = ServerStorage
end
local parked = parkedRoot:FindFirstChild("Rebirth_Zone2_replaced")

-- restore: the originals back, the cut copies and the build gone
local built = decor:FindFirstChild("Zone2_Door")
if built then
	built:Destroy()
end
for _, d in room:GetDescendants() do
	if d:GetAttribute("Zone2Cut") then
		d:Destroy()
	end
end
if parked then
	for _, p in parked:GetChildren() do
		local from = p:GetAttribute("ParkedFrom")
		local parent = from and room:FindFirstChild(from, true)
		if from == "Structure" then
			parent = room.Structure
		end
		if parent then
			p.Parent = parent
		end
	end
end
if MODE == "restore" then
	return "zone 2 doorway removed, originals back"
end
if parked == nil then
	parked = Instance.new("Folder")
	parked.Name = "Rebirth_Zone2_replaced"
	parked.Parent = parkedRoot
end

-- the south wall and the room's frame along it
local wall
for _, p in room.Structure:GetChildren() do
	if p.Name == "Mur latéral" and p:IsA("BasePart") and (wall == nil or p.Position.Z < wall.Position.Z) then
		wall = p
	end
end
assert(wall, "no south wall")
local along = wall.CFrame.ZVector -- about +x
local out = wall.CFrame.XVector -- about -z: out of the room
local up = Vector3.yAxis
local floorY = wall.Position.Y - wall.Size.Y / 2
local half = wall.Size.X / 2 -- half its thickness
local doorMid = wall.Position + along * DOOR_ALONG
doorMid = Vector3.new(doorMid.X, floorY, doorMid.Z)
local lo, hi = DOOR_ALONG - DOOR_WIDTH / 2, DOOR_ALONG + DOOR_WIDTH / 2

-- a frame at `p` with x along the wall, y up, z out of the room
local function frame(p: Vector3): CFrame
	return CFrame.fromMatrix(p, along, up, -out) -- -out: its LookVector looks out
end

-- cuts `part` (lying along the wall) around the doorway widened by
-- `margin` on both sides: copies on both sides, and one over it when `top`
-- (the wall)
local function cut(part: BasePart, top: boolean, margin: number)
	local axisName, axisSign
	for _, name in { "XVector", "YVector", "ZVector" } do
		local d = (part.CFrame :: any)[name]:Dot(along)
		if math.abs(d) > 0.99 then
			axisName, axisSign = name, if d > 0 then 1 else -1
		end
	end
	assert(axisName, part.Name .. " does not lie along the wall")
	local sizeIndex = ({ XVector = "X", YVector = "Y", ZVector = "Z" })[axisName]
	local length = (part.Size :: any)[sizeIndex]
	local mid = (part.Position - wall.Position):Dot(along)
	local a0, a1 = mid - length / 2, mid + length / 2
	local function piece(from: number, to: number, bottom: number?)
		if to - from < 0.05 then
			return
		end
		local copy = part:Clone()
		copy:SetAttribute("Zone2Cut", true)
		local size = part.Size
		local s = { X = size.X, Y = size.Y, Z = size.Z }
		s[sizeIndex] = to - from
		local centre = part.Position + along * ((from + to) / 2 - mid)
		if bottom then
			local top_ = part.Position.Y + part.Size.Y / 2
			s.Y = top_ - bottom
			centre = Vector3.new(centre.X, (top_ + bottom) / 2, centre.Z)
		end
		copy.Size = Vector3.new(s.X, s.Y, s.Z)
		copy.CFrame = part.CFrame.Rotation + centre
		copy.Parent = part.Parent
	end
	piece(a0, math.max(a0, lo - margin))
	piece(math.min(a1, hi + margin), a1)
	if top then
		piece(lo, hi, floorY + DOOR_HEIGHT)
	end
	part:SetAttribute("ParkedFrom", part.Parent.Name)
	part.Parent = parked
end

local walls = room:FindFirstChild("Walls", true)
local base, cap
for _, p in walls:GetChildren() do
	if p:IsA("BasePart") and (p.Position - wall.Position):Dot(out) > -1.5 then
		if p.Name:find("BaseCourse") then
			base = p
		elseif p.Name:find("CapLine") then
			cap = p
		end
	end
end
cut(wall, true, 0)
if base then
	cut(base, false, JAMB)
end
if cap then
	cut(cap, false, JAMB)
end

local model = Instance.new("Model")
model.Name = "Zone2_Door"
model:SetAttribute("Source", "tools/studio/rebirth_zone2_door.luau (rule 67)")

local function part(name: string, cf: CFrame, size: Vector3, look: string, parent: Instance?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CFrame = cf
	p.Size = size
	if look == "stone" then
		p.Material = Enum.Material.Limestone
		p.MaterialVariant = "LimestoneBlockQuai"
		p.Color = Color3.new(1, 1, 1)
	elseif look == "wall" then
		p.Material = wall.Material
		p.MaterialVariant = wall.MaterialVariant
		p.Color = wall.Color
	elseif look == "iron" then
		p.Material = Enum.Material.Metal
		p.Color = IRON
	elseif look == "cyan" then
		p.Material = Enum.Material.SmoothPlastic
		p.Color = CYAN
		p.CanCollide = false
		p.CastShadow = false
	else
		p.Material = Enum.Material.SmoothPlastic
		p.Color = if look == "top" then TOP else SIDE
	end
	p.Parent = parent or model
	return p
end

-- the doorway: stone jambs and lintel on the room's face, bars in the wall
local face = doorMid - out * half -- the room's face of the wall, at the floor
local frontDepth = 0.5
for side, sign in { L = -1, R = 1 } do
	part(
		"Jamb_" .. side,
		frame(face + along * sign * (DOOR_WIDTH / 2 + JAMB / 2) + up * (DOOR_HEIGHT + 0.8) / 2 - out * frontDepth / 2),
		Vector3.new(JAMB, DOOR_HEIGHT + 0.8, frontDepth),
		"stone"
	)
end
part("Lintel", frame(face + up * (DOOR_HEIGHT + 0.4) - out * frontDepth / 2), Vector3.new(DOOR_WIDTH + 2 * JAMB, 0.8, frontDepth), "stone")
part("LintelLine", frame(face + up * (DOOR_HEIGHT + 0.15) - out * (frontDepth + 0.05)), Vector3.new(DOOR_WIDTH, 0.2, 0.1), "cyan")
-- a stone sill through the wall, a little proud of the floor (like E06's Seuil)
part("Sill", frame(doorMid - out * 0.4 + up * (0.08 - 0.4)), Vector3.new(DOOR_WIDTH, 0.8, 2 * half + 0.8), "stone")
local bars = Instance.new("Model")
bars.Name = "Bars"
bars.Parent = model
local n = math.floor(DOOR_WIDTH / 0.8)
for i = 0, n do
	local x = -DOOR_WIDTH / 2 + 0.3 + i * (DOOR_WIDTH - 0.6) / n
	part("Bar", frame(doorMid + along * x + up * DOOR_HEIGHT / 2), Vector3.new(0.25, DOOR_HEIGHT, 0.25), "iron", bars)
end
for _, y in { 2.5, 6.5 } do
	part("Rail", frame(doorMid + up * y), Vector3.new(DOOR_WIDTH, 0.25, 0.3), "iron", bars)
end

-- the stairwell behind the wall
local back = doorMid + out * half -- the wall's outer face at the floor
local depth = LANDING + STEPS * RUN + 1
local inner = DOOR_WIDTH + 1 -- inside width of the well
-- the landing runs under the steps (they sit on it)
part("Landing", frame(back + out * (depth / 2) - up * 0.5), Vector3.new(inner, 1, depth), "top")
for k = 1, STEPS do
	local d = LANDING + (k - 0.5) * RUN
	local h = k * RISE
	part(`Step_{k}`, frame(back + out * d + up * (h - 0.1) / 2 - up * 0.05), Vector3.new(inner, h - 0.1, RUN), "side")
	part(`Tread_{k}`, frame(back + out * d + up * (h - 0.1 + 0.05)), Vector3.new(inner, 0.1, RUN), "top")
	part(`Nosing_{k}`, frame(back + out * (d - RUN / 2 + 0.15) + up * (h - 0.12)), Vector3.new(inner, 0.25, 0.3), "cyan")
end
local wallH = WELL_HEIGHT + STEPS * RISE
for side, sign in { L = -1, R = 1 } do
	part(
		"WellSide_" .. side,
		frame(back + along * sign * (inner / 2 + 0.5) + out * (depth / 2) + up * wallH / 2),
		Vector3.new(1, wallH, depth),
		"wall"
	)
end
part("WellEnd", frame(back + out * (depth + 0.5) + up * wallH / 2), Vector3.new(inner + 2, wallH, 1), "wall")
part("WellRoof", frame(back + out * (depth / 2 + 0.5) + up * (wallH + 0.5)), Vector3.new(inner + 2, 1, depth + 1), "wall")
model.Parent = decor

-- rule 61: nothing clips the new parts (touching is fine: boxes shrunk 0.03 a side)
local params = OverlapParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.FilterDescendantsInstances = { model, room.Structure:FindFirstChild("Sol") }
local clips = {}
for _, p in model:GetDescendants() do
	if p:IsA("BasePart") then
		for _, other in workspace:GetPartBoundsInBox(p.CFrame, p.Size - Vector3.new(0.06, 0.06, 0.06), params) do
			table.insert(clips, p.Name .. " x " .. other:GetFullName():sub(40))
		end
	end
end
local signAt = doorMid - out * (half + 0.35) + up * 5.2
return string.format(
	"zone 2 doorway: centre (%.3f, %.3f, %.3f), sign at (%.3f, %.3f, %.3f), facing (%.4f, 0, %.4f); clips %d\n%s",
	doorMid.X,
	doorMid.Y,
	doorMid.Z,
	signAt.X,
	signAt.Y,
	signAt.Z,
	-out.X,
	-out.Z,
	#clips,
	table.concat(clips, "\n")
)
