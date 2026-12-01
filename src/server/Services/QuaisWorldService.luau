--!strict
-- Les Quais, server: the shared greybox of the zone, built once at start under
-- Workspace.Quais from QuaisWorld (geometry) and QuaisWorldLayout (look):
-- the six room floors with their names, the ground, the spawn, the boss dummy
-- and one tile per tree node with an "Acheter" prompt. Glue only.
--
-- The 25 steps are NOT built here: they are per player, and the client draws
-- the ones it has bought (snapshot.stairs.count, QuaisWorld.step).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Knit = require(ReplicatedStorage.Packages.Knit)
local QuaisWorld = require(ReplicatedStorage.Shared.Core.QuaisWorld)
local QuaisWorldLayout = require(ReplicatedStorage.Shared.Config.QuaisWorldLayout)
local ArbreLayout = require(ReplicatedStorage.Shared.Config.ArbreLayout)

type Box = QuaisWorld.Box
type Pos = QuaisWorld.Pos

local Look = QuaisWorldLayout.look

local QuaisWorldService = Knit.CreateService({
	Name = "QuaisWorldService",
	Client = {},
})

local function color(rgb: { number }): Color3
	return Color3.fromRGB(rgb[1], rgb[2], rgb[3])
end

local function makePart(parent: Instance, name: string, b: Box, rgb: { number }): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = true
	part.Material = Enum.Material.SmoothPlastic
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Size = Vector3.new(b.size.x, b.size.y, b.size.z)
	part.CFrame = CFrame.new(b.center.x, b.center.y, b.center.z)
	part.Color = color(rgb)
	part.Parent = parent
	return part
end

local function addLabel(part: BasePart, text: string)
	local gui = Instance.new("BillboardGui")
	gui.Name = "Label"
	gui.Size = UDim2.fromOffset(Look.labelWidth, Look.labelTextHeight)
	gui.StudsOffsetWorldSpace = Vector3.new(0, part.Size.Y / 2 + Look.labelHeight, 0)
	gui.MaxDistance = Look.labelMaxDistance
	gui.Adornee = part
	local textLabel = Instance.new("TextLabel")
	textLabel.Size = UDim2.fromScale(1, 1)
	textLabel.BackgroundTransparency = 1
	textLabel.TextScaled = true
	textLabel.Font = Enum.Font.GothamBold
	textLabel.TextColor3 = Color3.new(1, 1, 1)
	textLabel.TextStrokeTransparency = 0
	textLabel.Text = text
	textLabel.Parent = gui
	gui.Parent = part
end

local function build(): Folder
	local old = Workspace:FindFirstChild("Quais")
	if old then
		old:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "Quais"

	makePart(folder, "Ground", QuaisWorld.groundPart(), Look.groundColor)

	for _, room in QuaisWorld.rooms() do
		local floor =
			makePart(folder, room.id, QuaisWorld.floorPart(room.id) :: Box, Look.floorColor)
		addLabel(floor, room.name)
	end

	local spawnBox = QuaisWorld.spawnPart()
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "QuaisSpawn"
	spawn.Anchored = true
	spawn.Neutral = true
	spawn.Duration = 0 -- no force field: the greybox has no damage
	spawn.Size = Vector3.new(spawnBox.size.x, spawnBox.size.y, spawnBox.size.z)
	spawn.CFrame = CFrame.new(spawnBox.center.x, spawnBox.center.y, spawnBox.center.z)
	spawn.Color = color(Look.spawnColor)
	spawn.Parent = folder

	local boss = makePart(folder, "CapitaineRonce", QuaisWorld.bossPart(), Look.bossColor)
	addLabel(boss, QuaisWorldLayout.boss.name)

	local tree = Instance.new("Folder")
	tree.Name = "Arbre"
	tree.Parent = folder
	for _, node in ArbreLayout do
		local tile = makePart(tree, node.id, QuaisWorld.treeTile(node.id) :: Box, Look.tileColor)
		addLabel(tile, node.id)
		local prompt = Instance.new("ProximityPrompt")
		prompt.ActionText = "Acheter"
		prompt.ObjectText = node.id
		prompt.HoldDuration = 0
		prompt.RequiresLineOfSight = false
		prompt.MaxActivationDistance = Look.promptDistance
		prompt.Parent = tile
		local nodeId = node.id
		prompt.Triggered:Connect(function(player: Player)
			-- same path as the BuyNode remote: rate limit, checks, session
			Knit.GetService("QuaisService"):BuyNodeFor(player, nodeId)
		end)
	end

	folder.Parent = Workspace
	return folder
end

function QuaisWorldService:KnitStart()
	build()
end

--- Where the character's root part is, as a plain { x, y, z }; nil without a
--- living character.
function QuaisWorldService:CharacterPosition(player: Player): Pos?
	local character = player.Character
	if character == nil then
		return nil
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart")
	if humanoid == nil or humanoid.Health <= 0 or root == nil or not root:IsA("BasePart") then
		return nil
	end
	local p = root.Position
	return { x = p.X, y = p.Y, z = p.Z }
end

return QuaisWorldService
