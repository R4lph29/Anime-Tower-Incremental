--!strict
-- Studio script, Edit mode (command bar, or the Studio MCP's execute_luau):
-- the zone stops at step 88 (QuaisTuning.Stairs.total), so the tower's shaft
-- no longer rises an empty 260 studs above the boss landing. A ceiling closes
-- it, in the look of the rooms' ceilings (E06's Structure.Plafond and Décor):
--
--   * a Limestone slab, 88 x 1 x 88 (the shell's outer size, its edges in the
--     walls), in the frame of the tower's roof (Piece carree.Plafond_salle,
--     turned 178.14 degrees), its underside at y 385.0: the top of the E09
--     wall band (384.8) and of the E09 pillars (385.0), 23.4 studs above the
--     boss landing (step 88, top 361.61), about the boss room's own headroom;
--   * seven tie beams (Entrait de charpente) 12 studs apart, as in the rooms,
--     each with its two 45-degree braces (Aisselier) near the walls;
--   * nine amber lamps (Verre ambré, a PointLight like the rooms' sconces)
--     hanging from the beams on a short cord.
--
-- What lies above the slab and would show above it from below is hidden,
-- nothing deleted: the wall bands E10..E18 (Murs_etages), the pillars
-- _E10.._E18 (Piliers_bois) and the drawn doors whose bottom is above the
-- slab (Concept salle.Portes_pleines: Porte pleine 10, 13, 14, 16) move,
-- unchanged, into ServerStorage.Zone1_Parked_Shaft (one folder per source,
-- each item's ParkedFrom attribute naming its old parent). The shell
-- (Enceinte_fermee), the corridor walls and the old roof stay: the zone's box
-- (QuaisWorldLayout.tower) is unchanged.
--
-- Nothing in code reads the shaft's height: StepsClient clones StairParts
-- (88 steps, the highest top 361.61), QuaisFall is relative to each step's
-- top, QuaisService.buildSupports reads the step parts, QuaisWorld.inZone
-- uses the constant box. Replayable: a second run rebuilds the ceiling model
-- and moves nothing more. One undo step.

local ServerStorage = game:GetService("ServerStorage")
local ChangeHistoryService = game:GetService("ChangeHistoryService")

local UNDERSIDE = 385.0 -- top of the E09 band (384.8) and pillars (385.0)
local FIRST_HIDDEN_FLOOR = 10 -- wall bands and pillars E10..E18 are above it
local LIMESTONE = Color3.fromRGB(191, 168, 135) -- E06's Plafond
local BEAM_WOOD = Color3.fromRGB(103, 85, 69) -- E06's Entrait de charpente
local BRACE_WOOD = Color3.fromRGB(120, 103, 77) -- E06's Aisselier
local AMBER = Color3.fromRGB(255, 207, 130) -- E06's Verre ambré
local CORD = Color3.fromRGB(54, 89, 106) -- E06's Nervure du quai

local tower = workspace:FindFirstChild("Piece carree")
assert(tower, "workspace.Piece carree is missing")
local roof = tower:FindFirstChild("Plafond_salle") :: BasePart
assert(roof, "Piece carree.Plafond_salle is missing")

local recording = ChangeHistoryService:TryBeginRecording("Tower ceiling above step 88")

-- the tower's frame at the slab's height (its roof's turn, its centre)
local frame = CFrame.new(roof.Position.X, UNDERSIDE + 0.5, roof.Position.Z) * roof.CFrame.Rotation

local old = tower:FindFirstChild("Plafond_cage_88")
if old then
	old:Destroy()
end
local model = Instance.new("Model")
model.Name = "Plafond_cage_88"

local function part(
	name: string,
	size: Vector3,
	cf: CFrame,
	material: Enum.Material,
	color: Color3
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Material = material
	p.Color = color
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = model
	return p
end

part("Plafond", Vector3.new(88, 1, 88), frame, Enum.Material.Limestone, LIMESTONE)

-- beams across the shaft (the frame's x), 84 long (wall to wall), their top
-- 0.255 under the slab as in E06 (1.18 under the slab's middle)
local BEAM_DROP = 1.18
local braceTilt = math.rad(45)
for i = -3, 3 do
	local z = i * 12
	local beamCf = frame * CFrame.new(0, -BEAM_DROP, z)
	local beam = part(
		"Entrait de charpente",
		Vector3.new(84, 0.85, 1.05),
		beamCf,
		Enum.Material.WoodPlanks,
		BEAM_WOOD
	)
	beam.CanCollide = false
	for _, side in { 1, -1 } do
		-- E06: 1.95 in from the end of the beam (18.55 off the middle of a
		-- 41-long one), 1.35 under it, at 45 degrees as there
		local braceCf = beamCf
			* CFrame.new(side * (42 - 1.95), -1.35, 0)
			* CFrame.Angles(0, 0, side * braceTilt)
		local brace =
			part("Aisselier", Vector3.new(4.2, 0.53, 0.74), braceCf, Enum.Material.Wood, BRACE_WOOD)
		brace.CanCollide = false
	end
end

-- nine lamps on a cord under the beams at z -24, 0, 24
for _, z in { -24, 0, 24 } do
	for _, x in { -24, 0, 24 } do
		local beamBottom = -BEAM_DROP - 0.425
		local cord = part(
			"Corde de lanterne",
			Vector3.new(0.2, 2, 0.2),
			frame * CFrame.new(x, beamBottom - 1, z),
			Enum.Material.SmoothPlastic,
			CORD
		)
		cord.CanCollide = false
		local glass = part(
			"Verre ambré",
			Vector3.new(0.6, 1.35, 0.67),
			frame * CFrame.new(x, beamBottom - 2 - 0.675, z),
			Enum.Material.Neon,
			AMBER
		)
		glass.CanCollide = false
		local light = Instance.new("PointLight")
		light.Color = AMBER
		light.Range = 25
		light.Brightness = 1.6
		light.Shadows = false
		light.Parent = glass
	end
end

for _, p in model:GetDescendants() do
	if p:IsA("BasePart") then
		p.CanQuery = p.Name == "Plafond"
		p.CanTouch = false
	end
end
model.Parent = tower

-- hide what is above, unchanged, in ServerStorage
local park = ServerStorage:FindFirstChild("Zone1_Parked_Shaft")
if park == nil then
	park = Instance.new("Folder")
	park.Name = "Zone1_Parked_Shaft"
	park.Parent = ServerStorage
end
local function bin(name: string): Folder
	local f = (park :: Folder):FindFirstChild(name)
	if f == nil then
		f = Instance.new("Folder")
		f.Name = name
		f.Parent = park
	end
	return f :: Folder
end
local function stash(item: Instance, into: string)
	item:SetAttribute("ParkedFrom", (item.Parent :: Instance):GetFullName())
	item.Parent = bin(into)
end

local moved = 0
local function floorOf(name: string): number?
	local n = string.match(name, "^E(%d%d)_") or string.match(name, "_E(%d%d)$")
	return if n then tonumber(n) else nil
end
for _, folderName in { "Murs_etages", "Piliers_bois" } do
	local folder = tower:FindFirstChild(folderName)
	if folder then
		for _, item in folder:GetChildren() do
			local floor = floorOf(item.Name)
			if floor and floor >= FIRST_HIDDEN_FLOOR then
				stash(item, folderName)
				moved += 1
			end
		end
	end
end
local doors = tower:FindFirstChild("Concept salle")
doors = doors and doors:FindFirstChild("Portes_pleines")
if doors then
	for _, item in doors:GetChildren() do
		local cf, size
		if item:IsA("Model") then
			cf, size = item:GetBoundingBox()
		elseif item:IsA("BasePart") then
			cf, size = item.CFrame, item.Size
		end
		if cf and cf.Y - size.Y / 2 >= UNDERSIDE then
			stash(item, "Portes_pleines")
			moved += 1
		end
	end
end

if recording then
	ChangeHistoryService:FinishRecording(recording, Enum.FinishRecordingOperation.Commit)
end
print(
	`[tower_ceiling_88] ceiling underside y {UNDERSIDE}; moved {moved} into ServerStorage.Zone1_Parked_Shaft`
)
