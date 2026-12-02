--!strict
-- Les Quais, server: the shared greybox of the zone, built once at start under
-- Workspace.Quais from QuaisWorld (geometry) and QuaisWorldLayout (look):
-- the five grey room floors with their names (far from the user's map), the
-- ground under them, the boss dummy, one tile per tree node with an "Acheter"
-- prompt, and the door prompts of the grey rooms (QuaisWorld.doorRooms):
-- "Entrer" on their tower landing, "Sortir" inside; and the room panel's
-- signs, `Workspace.Quais.Signs.Sign_<room>` (QuaisWorld.sign), one per room,
-- the client draws the panel on. Glue only.
--
-- The registre is played in the real first-floor room of the tower (the
-- workshop behind the grille that the place's AccesAtelierArlong opens once
-- the tower's BuyDoor is paid): no floor and no prompt are made for it, the
-- player walks in through the grille; only its sign stands inside, 1.5 studs
-- off the back wall (a part of Workspace.Quais.Signs, not of the tower).
--
-- No staircase and no SpawnLocation: the stairs are the tower's own (170
-- steps, drawn by the place's scripts) and the place keeps its spawn. Every
-- instance made here lives under Workspace.Quais, the door prompt parts on the
-- landings included: nothing is edited in, or parented to, the user's models.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Knit = require(ReplicatedStorage.Packages.Knit)
local QuaisWorld = require(ReplicatedStorage.Shared.Core.QuaisWorld)
local QuaisWorldLayout = require(ReplicatedStorage.Shared.Config.QuaisWorldLayout)
local ArbreLayout = require(ReplicatedStorage.Shared.Config.ArbreLayout)
local QuaisText = require(ReplicatedStorage.Shared.Config.QuaisText)

type Box = QuaisWorld.Box
type Pos = QuaisWorld.Pos

local Look = QuaisWorldLayout.look
-- the UI kit's font (Montserrat Heavy), as on the client (QuaisUi/Gui)
local LABEL_FONT = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Heavy)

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
	textLabel.FontFace = LABEL_FONT
	textLabel.TextColor3 = Color3.new(1, 1, 1)
	textLabel.TextStrokeTransparency = 0
	textLabel.Text = text
	textLabel.Parent = gui
	gui.Parent = part
end

-- An anchored, invisible part that nothing touches or collides with: it only
-- carries a prompt.
local function doorPart(parent: Instance, name: string, b: Box): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.Transparency = 1
	part.Size = Vector3.new(b.size.x, b.size.y, b.size.z)
	part.CFrame = CFrame.new(b.center.x, b.center.y, b.center.z)
	part.Parent = parent
	return part
end

-- The room panel's sign of `room`: a dark board nothing touches or collides
-- with, its Front face (local -Z, where the client's SurfaceGui draws,
-- QuaisPanelController) looking along the layout's `facing`. CanQuery stays
-- TRUE: the mouse reaches a SurfaceGui's buttons through a ray against its
-- part (measured in Studio: with CanQuery false no click ever arrives).
local function signPart(parent: Instance, room: string, sign: QuaisWorld.Sign): Part
	local part = Instance.new("Part")
	part.Name = `Sign_{room}`
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = true
	part.CastShadow = false
	part.Material = Enum.Material.SmoothPlastic
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Color = color(QuaisWorldLayout.signColor)
	part.Size = Vector3.new(sign.size.x, sign.size.y, sign.size.z)
	local c, f = sign.center, sign.facing
	local at = Vector3.new(c.x, c.y, c.z)
	part.CFrame = CFrame.lookAt(at, at + Vector3.new(f.x, f.y, f.z))
	part.Parent = parent
	return part
end

local function addPrompt(part: BasePart, action: string, object: string): ProximityPrompt
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = action
	prompt.ObjectText = object
	prompt.HoldDuration = 0
	prompt.RequiresLineOfSight = false
	prompt.MaxActivationDistance = QuaisWorldLayout.door.promptDistance
	prompt.Parent = part
	return prompt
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
		-- a real room (the registre) is the tower's own: nothing built for it
		local slab = QuaisWorld.floorPart(room.id)
		if slab then
			local floor = makePart(folder, room.id, slab, Look.floorColor)
			addLabel(floor, room.name)
		end
	end

	local doors = Instance.new("Folder")
	doors.Name = "Portes"
	doors.Parent = folder
	for _, id in QuaisWorld.doorRooms() do
		local room = QuaisWorld.room(id) :: QuaisWorld.Room
		local enter = doorPart(doors, `Entrer_{id}`, QuaisWorld.landingPart(id) :: Box)
		addPrompt(enter, "Entrer", room.name).Triggered:Connect(function(player: Player)
			Knit.GetService("QuaisService"):EnterFor(player, id)
		end)
		local exit = doorPart(doors, `Sortir_{id}`, QuaisWorld.exitPart(id) :: Box)
		addPrompt(exit, "Sortir", room.name).Triggered:Connect(function(player: Player)
			Knit.GetService("QuaisService"):ExitFor(player, id)
		end)
	end

	-- a real room's door: standing in front of it buys the door (BuyDoor, paid
	-- once; the place's own script then opens the grille)
	local buy = QuaisWorld.buyPart("registre")
	if buy then
		local id = "registre"
		local part = doorPart(doors, `Achat_{id}`, buy)
		addPrompt(part, "Acheter", (QuaisWorld.room(id) :: QuaisWorld.Room).name).Triggered:Connect(
			function(player: Player)
				Knit.GetService("QuaisService"):BuyDoorFor(player, id)
			end
		)
	end

	-- the room panel's signs, one per room (the registre's in the real room,
	-- standing off its wall: nothing is parented to the tower)
	local signs = Instance.new("Folder")
	signs.Name = "Signs"
	signs.Parent = folder
	for _, room in QuaisWorld.rooms() do
		local sign = QuaisWorld.sign(room.id)
		if sign then
			signPart(signs, room.id, sign)
		end
	end

	local boss = makePart(folder, "CapitaineRonce", QuaisWorld.bossPart(), Look.bossColor)
	addLabel(boss, QuaisWorldLayout.boss.name)

	local tree = Instance.new("Folder")
	tree.Name = "Arbre"
	tree.Parent = folder
	for _, node in ArbreLayout do
		local tile = makePart(tree, node.id, QuaisWorld.treeTile(node.id) :: Box, Look.tileColor)
		local text = (QuaisText.nodes :: any)[node.id]
		local name: string = if text then text.name else node.id
		addLabel(tile, name)
		local prompt = Instance.new("ProximityPrompt")
		prompt.ActionText = "Acheter"
		prompt.ObjectText = name
		-- the id the client relabels by (QuaisWorldController); the server's
		-- own handler below is bound to the node and reads neither
		prompt:SetAttribute("NodeId", node.id)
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
