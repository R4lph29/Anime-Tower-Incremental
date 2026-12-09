--!strict
-- Les Quais, client: the plates of zone 2's upgrade tree, in the annex
-- "E05b - Annexe de l'arbre" behind the cards room. The Plaque_* markers in
-- the annex are invisible, so this client draws a plate on each
-- QuaisWorld.tree2Tile(id): a lapis (#1F7A78) square with a gold (#FFD45A)
-- rim, turned like the annex, and on its top face what it gives ("Money
-- x1.5") and its price in money or relics (Zone2View.tree2). The rim says
-- the state: gold-green owned, bright gold buyable now, dim when too poor or
-- still locked behind another plate. A ProximityPrompt on the plate sends
-- BuyNode2(id); the server wants the player standing on it and the first
-- rebirth done, and says why when it refuses.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Knit = require(ReplicatedStorage.Packages.Knit)
local QuaisWorld = require(ReplicatedStorage.Shared.Core.QuaisWorld)
local Zone2View = require(ReplicatedStorage.Shared.Core.Zone2View)
local Zone2WorldLayout = require(ReplicatedStorage.Shared.Config.Zone2WorldLayout)
local QuaisText = require(ReplicatedStorage.Shared.Config.QuaisText)
local Stud = require(script.Parent.Parent.QuaisUi.Stud)

local UI = Stud.UI
local T = QuaisText.zone2.tree2

local LAPIS = Color3.fromRGB(31, 122, 120)
local LAPIS_DIM = Color3.fromRGB(24, 78, 80)
local GOLD = Color3.fromRGB(255, 212, 90)
local GOLD_DIM = Color3.fromRGB(150, 124, 56)
local GREEN = Color3.fromRGB(150, 240, 72)
local RED = Color3.fromRGB(255, 110, 110)
local MUTED = Color3.fromRGB(200, 205, 210)
local PIXELS_PER_STUD = 60
local RIM = 0.35 -- studs of gold round the plate
local RIM_HEIGHT = 0.3
local FACE_DISTANCE = 70

local QuaisTree2Controller = Knit.CreateController({
	Name = "QuaisTree2Controller",
})

type Plate = {
	top: BasePart,
	rim: BasePart,
	title: TextLabel,
	price: TextLabel,
	prompt: ProximityPrompt,
}

function QuaisTree2Controller:KnitStart()
	local quais = Knit.GetController("QuaisController")
	local trove = quais.Trove

	local annex: any = (Zone2WorldLayout :: any).treeAnnex
	local along = Vector3.new(annex.along.x, 0, annex.along.z)
	local plateSize: number = annex.plateSize
	local plateHeight: number = annex.plateHeight

	local folder = trove:Add(Instance.new("Folder"))
	folder.Name = "QuaisTree2"
	folder.Parent = Workspace

	local plates: { [string]: Plate } = {}

	local function build(id: string): Plate?
		local box = QuaisWorld.tree2Tile(id)
		if box == nil then
			return nil
		end
		-- the plate's top is at the floor + plateHeight; box.center is mid-height
		local turn = CFrame.lookAlong(Vector3.zero, along)
		local center = Vector3.new(box.center.x, box.center.y, box.center.z)

		local rim = Instance.new("Part")
		rim.Name = `Plaque_{id}_Liseret`
		rim.Anchored = true
		rim.CanCollide = false
		rim.CanQuery = false
		rim.CanTouch = false
		rim.Material = Enum.Material.SmoothPlastic
		rim.Size = Vector3.new(plateSize + 2 * RIM, RIM_HEIGHT, plateSize + 2 * RIM)
		rim.CFrame = CFrame.new(center.X, center.Y - plateHeight / 2 + RIM_HEIGHT / 2, center.Z)
			* turn.Rotation
		rim.Parent = folder

		local top = Instance.new("Part")
		top.Name = `Plaque_{id}`
		top.Anchored = true
		top.CanCollide = false
		top.CanQuery = true
		top.CanTouch = false
		top.Material = Enum.Material.SmoothPlastic
		top.Size = Vector3.new(plateSize, plateHeight, plateSize)
		top.CFrame = CFrame.new(center) * turn.Rotation
		top.Parent = folder

		local surface = Instance.new("SurfaceGui")
		surface.Name = "Face"
		surface.Face = Enum.NormalId.Top
		surface.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		surface.PixelsPerStud = PIXELS_PER_STUD
		surface.LightInfluence = 0
		surface.MaxDistance = FACE_DISTANCE
		surface.Parent = top
		-- the text reads from the annex's door, along the annex's depth
		local holder = UI.new("Frame", {
			Name = "Texte",
			BackgroundTransparency = 1,
			Size = UDim2.fromScale(1, 1),
			Rotation = 180,
		}, surface)
		local title = UI.Text(holder, "", {
			Name = "Titre",
			Size = UDim2.new(1, -30, 0, 110),
			Position = UDim2.new(0.5, 0, 0.36, 0),
			Max = 64,
			Thickness = 4,
		})
		local price = UI.Text(holder, "", {
			Name = "Prix",
			Size = UDim2.new(1, -30, 0, 84),
			Position = UDim2.new(0.5, 0, 0.68, 0),
			Max = 52,
			Thickness = 3,
			Color = GOLD,
		})

		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "Acheter"
		prompt.ObjectText = T.prompt
		prompt.ActionText = T.buy
		prompt.HoldDuration = 0
		prompt.MaxActivationDistance = plateSize
		prompt.RequiresLineOfSight = false
		prompt.Enabled = false
		prompt.Parent = top
		trove:Connect(prompt.Triggered, function()
			quais:Request(`BuyNode2:{id}`, nil, "BuyNode2", id)
		end)
		return { top = top, rim = rim, title = title, price = price, prompt = prompt }
	end

	local function render(snap: any)
		for _, node in Zone2View.tree2(snap) do
			local plate = plates[node.id]
			if plate == nil then
				plate = build(node.id)
				if plate == nil then
					continue
				end
				plates[node.id] = plate
			end
			local p = plate :: Plate
			p.title.Text = node.title
			p.price.Text = node.price
			local live = node.state == "buy" or node.state == "poor"
			p.top.Color = if live or node.state == "owned" then LAPIS else LAPIS_DIM
			p.rim.Color = if node.state == "buy" or node.state == "owned" then GOLD else GOLD_DIM
			p.price.TextColor3 = if node.state == "owned"
				then GREEN
				elseif node.state == "buy" then GOLD
				elseif node.state == "poor" then RED
				else MUTED
			p.prompt.Enabled = live
		end
	end

	render(quais:GetSnapshot())
	trove:Connect(quais.Changed, render)
end

return QuaisTree2Controller
