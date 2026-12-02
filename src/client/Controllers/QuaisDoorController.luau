--!strict
-- Les Quais, client: the price of the registre's door, stuck ON the door: a
-- dark plate against the outer face of the grille (QuaisWorldLayout.doorPlate,
-- a local part of this client, nothing of the tower is touched) carrying the
-- room's name, the price and "Verrouillé". The price is green when the money
-- pays it, red when not; the plate is hidden once the door is open or its
-- steps are not owned yet (QuaisView.doorLook decides, nothing is computed
-- here). Standing in front of the grille buys it (QuaisWorldService).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Knit = require(ReplicatedStorage.Packages.Knit)
local QuaisView = require(ReplicatedStorage.Shared.Core.QuaisView)
local QuaisText = require(ReplicatedStorage.Shared.Config.QuaisText)
local QuaisWorldLayout = require(ReplicatedStorage.Shared.Config.QuaisWorldLayout)
local Gui = require(script.Parent.Parent.QuaisUi.Gui)

local ROOM = "registre"
local GREEN = Color3.fromRGB(120, 255, 70)
local RED = Color3.fromRGB(255, 80, 80)
local PIXELS_PER_STUD = 100
-- the plate's frame, generated with ForgeGUI and uploaded (16:9)
local PLATE_ASSET = 135773023413493

local QuaisDoorController = Knit.CreateController({
	Name = "QuaisDoorController",
})

function QuaisDoorController:KnitStart()
	local quais = Knit.GetController("QuaisController")
	local trove = quais.Trove
	local plate = (QuaisWorldLayout.doorPlate :: any)[ROOM]
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")

	local c, size, f = plate.center, plate.size, plate.facing
	local center = Vector3.new(c.x, c.y, c.z)
	local part: Part = trove:Add(Gui.make("Part", {
		Name = `QuaisDoorPlate_{ROOM}`,
		Anchored = true,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
		Material = Enum.Material.SmoothPlastic,
		Color = Gui.colors.body,
		Size = Vector3.new(size.x, size.y, size.z),
		CFrame = CFrame.lookAt(center, center + Vector3.new(f.x, f.y, f.z)),
		Transparency = 1,
	}, Workspace))

	local canvas = Vector2.new(size.x * PIXELS_PER_STUD, size.y * PIXELS_PER_STUD)
	local surface: SurfaceGui = trove:Add(Gui.make("SurfaceGui", {
		Name = "QuaisDoorPrice",
		Adornee = part,
		Enabled = false,
		Face = Enum.NormalId.Front,
		SizingMode = Enum.SurfaceGuiSizingMode.FixedSize,
		CanvasSize = canvas,
		LightInfluence = 0,
		AlwaysOnTop = false,
		MaxDistance = 90,
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	}, playerGui))

	local board: ImageLabel = Gui.make("ImageLabel", {
		Name = "Board",
		BackgroundTransparency = 1,
		Image = `rbxassetid://{PLATE_ASSET}`,
		ScaleType = Enum.ScaleType.Stretch,
		Size = UDim2.fromScale(1, 1),
	}, surface)
	local inner: Frame = Gui.make("Frame", {
		Name = "Frame",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.56),
		Size = UDim2.fromScale(0.8, 0.6),
	}, board)

	local function line(name: string, y: number, height: number, max: number): TextLabel
		local label = Gui.label(inner, {
			Name = name,
			TextXAlignment = Enum.TextXAlignment.Center,
			TextWrapped = false,
			Position = UDim2.new(0, 12, y, 0),
			Size = UDim2.new(1, -24, height, 0),
		})
		Gui.scaleText(label, max, 14)
		return label
	end
	local title = line("Room", 0, 0.28, 64)
	title.Text = (QuaisWorldLayout.names :: any)[ROOM]
	local price = line("Price", 0.3, 0.32, 72)
	price.FontFace = Gui.fontBold
	Gui.textStroke(price, 3, Gui.themes.gray.textOutline)

	-- "Verrouillé": a red tag, the look of a button without being one
	local tag: Frame = Gui.make("Frame", {
		Name = "Locked",
		BackgroundColor3 = Color3.new(1, 1, 1),
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0.64),
		Size = UDim2.fromScale(0.55, 0.26),
	}, inner)
	Gui.corner(tag, 10)
	Gui.gradient(tag, Gui.themes.red.face, 90)
	Gui.stroke(tag, Gui.themes.red.border, 3)
	local locked = Gui.label(tag, {
		Text = QuaisText.ui.locked,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextWrapped = false,
		Position = UDim2.new(0, 8, 0, 0),
		Size = UDim2.new(1, -16, 1, 0),
	})
	Gui.scaleText(locked, 44, 14)
	Gui.textStroke(locked, 3, Gui.themes.red.textOutline)

	local function render(snap: any)
		local look = QuaisView.doorLook(snap, ROOM)
		local shown = look ~= nil
		if surface.Enabled ~= shown then
			surface.Enabled = shown
		end
		if look then
			Gui.setText(price, look.text)
			price.TextColor3 = if look.enabled then GREEN else RED
		end
	end

	render(quais:GetSnapshot())
	trove:Connect(quais.Changed, render)
end

return QuaisDoorController
