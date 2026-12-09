--!strict
-- Les Quais, client: the door of every room on its tower landing, drawn by
-- this client alone (local parts under Workspace.QuaisDoors, nothing of the
-- tower is touched): a sand stone frame as wide as the landing, two turquoise
-- leaves (ForgeGUI art), the room's name on a banner above them and, while
-- the door is shut, a price plate stuck on the leaves. The plate always shows
-- the price: green when the money pays it, red when not, and a red
-- "Verrouillé" tag with the steps still missing while the room's steps (its
-- landing included) are not all owned (QuaisView.doorLook decides, nothing is
-- computed here). A shut door's leaves collide; once it is bought they swing
-- in and stop colliding. Where the wall has no opening (QuaisWorld.door
-- `solid`), a dark passage stands behind the leaves.
--
-- The rebirth door (QuaisWorld.rebirthDoor, the boss room's back wall) is drawn
-- the same way, shut and colliding until the boss of the run is beaten
-- (QuaisView.rebirthDoorLook), its banner "Rebirth" and its plate showing the
-- price; nothing buys it, it just opens.
--
-- Walking into the door buys it: the server's touch part in front of it
-- (QuaisWorldService, Workspace.Quais.Portes.Porte_<room>).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Knit = require(ReplicatedStorage.Packages.Knit)
local QuaisView = require(ReplicatedStorage.Shared.Core.QuaisView)
local QuaisWorld = require(ReplicatedStorage.Shared.Core.QuaisWorld)
local Zone2View = require(ReplicatedStorage.Shared.Core.Zone2View)
local QuaisText = require(ReplicatedStorage.Shared.Config.QuaisText)
local Gui = require(script.Parent.Parent.QuaisUi.Gui)

-- art generated with ForgeGUI and uploaded: the two leaves (the left one as
-- seen from the landing, then the right one), the name banner (1024 x 284)
-- and the price plate's frame (16:9)
local LEAF_LEFT_ASSET = 125137097454232
local LEAF_RIGHT_ASSET = 131039925743937
local BANNER_ASSET = 122664784035396
local PLATE_ASSET = 135773023413493

local FRAME = 0.8 -- studs, the width of a jamb and the height of the lintel
local DEPTH = 1 -- studs the frame stands out of the wall
local LEAF_THICKNESS = 0.3
local LEAF_Z = 0.5 -- studs from the wall to the middle of the leaves
local OPEN_ANGLE = math.rad(84)
local OPEN_TIME = 0.8
local BANNER_WIDTH = 10
local BANNER_HEIGHT = BANNER_WIDTH * 284 / 1024
local PLATE_SIZE = Vector2.new(8, 4.5)
local PIXELS_PER_STUD = 100
local MAX_DISTANCE = 160 -- studs: the price is read from the stairs below

local SAND = Color3.fromRGB(209, 178, 122)
local TURQUOISE = Color3.fromRGB(32, 178, 170)
local LEAF_COLOR = Color3.fromRGB(26, 170, 150)
local PASSAGE = Color3.fromRGB(18, 14, 12)
local GREEN = Color3.fromRGB(120, 255, 70)
local RED = Color3.fromRGB(255, 80, 80)
local LOCKED_PRICE = Color3.fromRGB(226, 230, 236)

type Leaf = { part: Part, hinge: CFrame, offset: CFrame, sign: number }
type DoorView = {
	leaves: { Leaf },
	opening: NumberValue,
	plate: SurfaceGui,
	price: TextLabel,
	hint: TextLabel,
	tag: Frame,
	open: boolean?,
}

local QuaisDoorController = Knit.CreateController({
	Name = "QuaisDoorController",
})

local function block(parent: Instance, name: string, props: { [string]: any }): Part
	local base: { [string]: any } = {
		Name = name,
		Anchored = true,
		CanCollide = true,
		CanQuery = false,
		CanTouch = false,
		CastShadow = true,
		Material = Enum.Material.SmoothPlastic,
		TopSurface = Enum.SurfaceType.Smooth,
		BottomSurface = Enum.SurfaceType.Smooth,
	}
	for key, value in props do
		base[key] = value
	end
	return Gui.make("Part", base, parent)
end

local function surface(part: Part, playerGui: Instance, name: string, size: Vector2): SurfaceGui
	return Gui.make("SurfaceGui", {
		Name = name,
		Adornee = part,
		Face = Enum.NormalId.Front,
		SizingMode = Enum.SurfaceGuiSizingMode.FixedSize,
		CanvasSize = size * PIXELS_PER_STUD,
		LightInfluence = 0,
		AlwaysOnTop = false,
		MaxDistance = MAX_DISTANCE,
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	}, playerGui)
end

-- One room's door, closed. `cf` looks from the wall to the landing: its -Z
-- side is the landing, its +X the left of a player facing the door.
local function buildDoor(
	trove: any,
	folder: Instance,
	playerGui: Instance,
	id: string,
	door: QuaisWorld.Door,
	title: string
): DoorView
	local W, H = door.width, door.height
	local c = Vector3.new(door.center.x, door.center.y, door.center.z)
	local f = Vector3.new(door.facing.x, 0, door.facing.z).Unit
	local cf = CFrame.lookAt(c, c + f)
	local model = Gui.make("Model", { Name = `QuaisDoor_{id}` }, folder)
	local innerW, innerH = W - 2 * FRAME, H - FRAME
	local innerY = -FRAME / 2

	-- the frame: two jambs and a lintel of sand stone, a turquoise edge inside
	for _, side in { 1, -1 } do
		block(model, "Montant", {
			Material = Enum.Material.Sandstone,
			Color = SAND,
			Size = Vector3.new(FRAME, H, DEPTH),
			CFrame = cf * CFrame.new(side * (W - FRAME) / 2, 0, -DEPTH / 2),
		})
		block(model, "Liseré", {
			CanCollide = false,
			Color = TURQUOISE,
			Size = Vector3.new(0.16, innerH, 0.06),
			CFrame = cf * CFrame.new(side * (innerW / 2 + 0.08), innerY, -DEPTH - 0.03),
		})
	end
	block(model, "Linteau", {
		Material = Enum.Material.Sandstone,
		Color = SAND,
		Size = Vector3.new(innerW, FRAME, DEPTH),
		CFrame = cf * CFrame.new(0, (H - FRAME) / 2, -DEPTH / 2),
	})
	block(model, "Liseré", {
		CanCollide = false,
		Color = TURQUOISE,
		Size = Vector3.new(innerW + 0.32, 0.16, 0.06),
		CFrame = cf * CFrame.new(0, H / 2 - FRAME - 0.08, -DEPTH - 0.03),
	})
	if door.solid then
		-- no opening in the wall: darkness behind the leaves once they swing in
		block(model, "Passage", {
			CanCollide = false,
			CastShadow = false,
			Color = PASSAGE,
			Size = Vector3.new(innerW, innerH, 0.1),
			CFrame = cf * CFrame.new(0, innerY, -0.05),
		})
	end

	-- the leaves, hinged on the jambs: a positive angle swings them in
	local leaves: { Leaf } = {}
	local leafW = innerW / 2
	for _, side in { 1, -1 } do
		local hinge = cf * CFrame.new(side * innerW / 2, innerY, -LEAF_Z)
		local offset = CFrame.new(-side * leafW / 2, 0, 0)
		local part = block(model, if side == 1 then "Vantail gauche" else "Vantail droit", {
			Color = LEAF_COLOR,
			Size = Vector3.new(leafW, innerH, LEAF_THICKNESS),
			CFrame = hinge * offset,
		})
		-- the landing sees this leaf's half of the door; the room sees the other
		local front = if side == 1 then LEAF_LEFT_ASSET else LEAF_RIGHT_ASSET
		local back = if side == 1 then LEAF_RIGHT_ASSET else LEAF_LEFT_ASSET
		Gui.make("Decal", { Face = Enum.NormalId.Front, Texture = `rbxassetid://{front}` }, part)
		Gui.make("Decal", { Face = Enum.NormalId.Back, Texture = `rbxassetid://{back}` }, part)
		table.insert(leaves, { part = part, hinge = hinge, offset = offset, sign = side })
	end
	local opening: NumberValue = trove:Add(Gui.make("NumberValue", { Name = "Opening", Value = 0 }))
	trove:Connect(opening:GetPropertyChangedSignal("Value"), function()
		for _, leaf in leaves do
			local angle = leaf.sign * OPEN_ANGLE * opening.Value
			leaf.part.CFrame = leaf.hinge * CFrame.Angles(0, angle, 0) * leaf.offset
		end
	end)

	-- the room's name on its banner, in front of the lintel
	local bannerPart = block(model, "Banderole", {
		CanCollide = false,
		CastShadow = false,
		Transparency = 1,
		Size = Vector3.new(BANNER_WIDTH, BANNER_HEIGHT, 0.1),
		CFrame = cf * CFrame.new(0, H / 2 - FRAME / 2 - BANNER_HEIGHT / 2 + 0.4, -DEPTH - 0.12),
	})
	local banner = trove:Add(
		surface(
			bannerPart,
			playerGui,
			`QuaisDoorName_{id}`,
			Vector2.new(BANNER_WIDTH, BANNER_HEIGHT)
		)
	)
	local bannerImage: ImageLabel = Gui.make("ImageLabel", {
		Name = "Board",
		BackgroundTransparency = 1,
		Image = `rbxassetid://{BANNER_ASSET}`,
		ScaleType = Enum.ScaleType.Stretch,
		Size = UDim2.fromScale(1, 1),
	}, banner)
	local name = Gui.label(bannerImage, {
		Name = "Room",
		Text = title,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextWrapped = false,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.62, 0.56),
	})
	Gui.scaleText(name, 140, 14)
	Gui.textStroke(name, 5, Gui.colors.textOutline)

	-- the price plate, stuck on the leaves while they are shut
	local platePart = block(model, "Plaque", {
		CanCollide = false,
		CastShadow = false,
		Transparency = 1,
		Size = Vector3.new(PLATE_SIZE.X, PLATE_SIZE.Y, 0.1),
		CFrame = cf * CFrame.new(0, -0.3, -LEAF_Z - LEAF_THICKNESS / 2 - 0.07),
	})
	local plate = trove:Add(surface(platePart, playerGui, `QuaisDoorPrice_{id}`, PLATE_SIZE))
	local board: ImageLabel = Gui.make("ImageLabel", {
		Name = "Board",
		BackgroundTransparency = 1,
		Image = `rbxassetid://{PLATE_ASSET}`,
		ScaleType = Enum.ScaleType.Stretch,
		Size = UDim2.fromScale(1, 1),
	}, plate)
	local inner: Frame = Gui.make("Frame", {
		Name = "Frame",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.56),
		Size = UDim2.fromScale(0.8, 0.62),
	}, board)
	local function line(lineName: string, y: number, height: number, max: number): TextLabel
		local label = Gui.label(inner, {
			Name = lineName,
			TextXAlignment = Enum.TextXAlignment.Center,
			TextWrapped = false,
			Position = UDim2.new(0, 12, y, 0),
			Size = UDim2.new(1, -24, height, 0),
		})
		Gui.scaleText(label, max, 14)
		return label
	end
	local price = line("Price", 0, 0.42, 110)
	Gui.textStroke(price, 4, Gui.themes.gray.textOutline)
	local hint = line("Hint", 0.44, 0.24, 52)
	hint.TextColor3 = Gui.colors.muted
	Gui.textStroke(hint, 3, Gui.colors.textOutline)

	-- "Verrouillé": a red tag, the look of a button without being one
	local tag: Frame = Gui.make("Frame", {
		Name = "Locked",
		BackgroundColor3 = Color3.new(1, 1, 1),
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0.72),
		Size = UDim2.fromScale(0.55, 0.28),
		Visible = false,
	}, inner)
	Gui.corner(tag, 12)
	Gui.gradient(tag, Gui.themes.red.face, 90)
	Gui.stroke(tag, Gui.themes.red.border, 3)
	local locked = Gui.label(tag, {
		Text = QuaisText.ui.locked,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextWrapped = false,
		Position = UDim2.new(0, 8, 0, 0),
		Size = UDim2.new(1, -16, 1, 0),
	})
	Gui.scaleText(locked, 52, 14)
	Gui.textStroke(locked, 3, Gui.themes.red.textOutline)

	return {
		leaves = leaves,
		opening = opening,
		plate = plate,
		price = price,
		hint = hint,
		tag = tag,
		open = nil,
	}
end

-- Opens or shuts the leaves: swung with a tween once the game runs (`animate`),
-- at once on the first snapshot.
local function setOpen(view: DoorView, open: boolean, animate: boolean)
	if view.open == open then
		return
	end
	view.open = open
	for _, leaf in view.leaves do
		leaf.part.CanCollide = not open
	end
	local target = if open then 1 else 0
	if animate then
		TweenService:Create(
			view.opening,
			TweenInfo.new(OPEN_TIME, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{
				Value = target,
			}
		):Play()
	else
		view.opening.Value = target
	end
end

function QuaisDoorController:KnitStart()
	local quais = Knit.GetController("QuaisController")
	local trove = quais.Trove
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	local folder = trove:Add(Gui.make("Folder", { Name = "QuaisDoors" }, Workspace))

	local views: { [string]: DoorView } = {}
	-- zone 2's doors (landings 99 to 176) are drawn too: shut, with no
	-- plate, until its stairs open (the zone 1 rebirth)
	local zone2: { [string]: boolean } = {}
	local all: { QuaisWorld.Room } = table.clone(QuaisWorld.rooms())
	for _, room in QuaisWorld.zone2Rooms() do
		zone2[room.id] = true
		table.insert(all, room)
	end
	for _, room in all do
		if QuaisWorld.door(room.id) then
			views[room.id] = buildDoor(
				trove,
				folder,
				playerGui,
				room.id,
				QuaisWorld.door(room.id) :: QuaisWorld.Door,
				room.name
			)
		end
	end
	local REBIRTH = "rebirth"
	views[REBIRTH] = buildDoor(
		trove,
		folder,
		playerGui,
		REBIRTH,
		QuaisWorld.rebirthDoor(),
		QuaisText.rebirth.title
	)

	-- the leaves swing only after the first snapshot: a door found open at the
	-- start is drawn open at once
	local seen = false
	local function render(snap: any)
		if snap == nil then
			for _, view in views do
				view.plate.Enabled = false -- no price before the server's
			end
			return
		end
		local animate = seen
		seen = true
		for id, view in views do
			local look: { state: string, price: string, hint: string }? = if id == REBIRTH
				then QuaisView.rebirthDoorLook(snap)
				else QuaisView.doorLook(snap, id)
			if look == nil then
				continue
			end
			if zone2[id] and not Zone2View.open(snap) then
				setOpen(view, false, false)
				view.plate.Enabled = false
				continue
			end
			local open = look.state == "open"
			setOpen(view, open, animate)
			view.plate.Enabled = not open
			if not open then
				Gui.setText(view.price, look.price)
				Gui.setText(view.hint, look.hint)
				view.price.TextColor3 = if look.state == "buyable"
					then GREEN
					elseif look.state == "poor" then RED
					else LOCKED_PRICE
				view.tag.Visible = look.state == "locked"
			end
		end
	end

	render(quais:GetSnapshot())
	trove:Connect(quais.Changed, render)
end

return QuaisDoorController
