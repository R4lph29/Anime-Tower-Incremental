--!strict
-- The screens built by the roblox-ui skill (ui/<Name>.json ->
-- QuaisUi/Screens/<Name>.model.json, see ui/README.md). Each is a ScreenGui
-- holding a CanvasFrame drawn at a reference resolution (its RefWidth and
-- RefHeight attributes) with one UIScale. Screen.mount puts a copy in
-- PlayerGui and keeps it fitted: scale = min(width / RefWidth,
-- height / RefHeight), at most SCALE_MAX (the skill's own bounds, no floor),
-- and the CanvasFrame sized so that, once scaled, it covers the screen. It
-- also gives every icon its image: the skill writes the icon's name in an
-- IconName attribute and Rojo carries no image id.
-- Not a controller (it lives outside Controllers).
local Players = game:GetService("Players")

local Gui = require(script.Parent.Gui)

local Screen = {}

-- the skill's cap on the scale (verify_ui.py SCALE_MAX): a big screen's UI
-- does not grow without end
Screen.SCALE_MAX = 1.25

-- image of each icon name used by the specs (ui/*.json)
Screen.ICONS = {
	money = if Gui.MONEY_ASSET then `rbxassetid://{Gui.MONEY_ASSET}` else nil,
	jeton = "rbxassetid://140297205611728",
	-- generated with Codex from ui/icons/requests.md, uploaded 2026-12-03
	clover = "rbxassetid://122269732124682", -- the Luck upgrade
	dice = "rbxassetid://71236602727224", -- the Roll Speed upgrade
	-- pending (ui/icons/raw/crate_value.png, crate_spawn.png; not uploaded): the
	-- Caisses buttons' own icons, crateValue and crateSpawn. Add them here when
	-- the ids exist: crateValue = "rbxassetid://<id>", crateSpawn = ...
} :: { [string]: string? }

--- The scale of a screen of `size` pixels drawn at `ref`.
function Screen.scaleFor(size: Vector2, ref: Vector2): number
	return math.min(Screen.SCALE_MAX, size.X / ref.X, size.Y / ref.Y)
end

--- A copy of the built screen `name` in PlayerGui (one of that name: an older
--- one goes), added to `trove`, fitted to the screen and kept fitted. An
--- icon whose name has no image is hidden. Nil when the screen is missing.
function Screen.mount(name: string, trove: any): ScreenGui?
	local folder = script.Parent:FindFirstChild("Screens")
	local source = if folder then folder:FindFirstChild(name) else nil
	local playerGui = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
	if source == nil or not source:IsA("ScreenGui") or playerGui == nil then
		warn(`[Quais] the screen {name} could not be mounted`)
		return nil
	end
	local old = playerGui:FindFirstChild(name)
	if old then
		old:Destroy()
	end
	local screen: ScreenGui = trove:Add((source :: ScreenGui):Clone())

	for _, item in screen:GetDescendants() do
		local iconName = item:GetAttribute("IconName")
		if item:IsA("ImageLabel") and type(iconName) == "string" then
			local image = Screen.ICONS[iconName]
			if image then
				item.Image = image
			else
				item.Visible = false
			end
		end
	end

	local canvas = screen:FindFirstChild("CanvasFrame")
	local scale = if canvas then canvas:FindFirstChildOfClass("UIScale") else nil
	local refWidth = if canvas then canvas:GetAttribute("RefWidth") else nil
	local refHeight = if canvas then canvas:GetAttribute("RefHeight") else nil
	screen.Parent = playerGui
	if
		canvas
		and canvas:IsA("Frame")
		and scale
		and type(refWidth) == "number"
		and type(refHeight) == "number"
	then
		local frame = canvas :: Frame
		local uiScale = scale :: UIScale
		local ref = Vector2.new(refWidth, refHeight)
		local function fit()
			local size = screen.AbsoluteSize
			if size.X <= 0 or size.Y <= 0 then
				return
			end
			local s = Screen.scaleFor(size, ref)
			uiScale.Scale = s
			frame.Size = UDim2.fromOffset(size.X / s, size.Y / s)
		end
		trove:Connect(screen:GetPropertyChangedSignal("AbsoluteSize"), fit)
		fit()
	end
	return screen
end

--- The built screen `name` drawn on a SurfaceGui of `part` (its `face`)
--- instead of the screen: a SurfaceGui in PlayerGui, Adornee `part`, whose
--- canvas is the screen's reference size, holding a copy of the screen's
--- first frame (what the CanvasFrame holds, without its UIScale: a part's
--- face is not rescaled by the window). Added to `trove`. Nil when the screen
--- is missing. `instanceName` (default: `name`) names the SurfaceGui, so one
--- screen can be drawn on several parts.
function Screen.mountSurface(
	name: string,
	trove: any,
	part: BasePart,
	face: Enum.NormalId,
	instanceName: string?
): SurfaceGui?
	local folder = script.Parent:FindFirstChild("Screens")
	local source = if folder then folder:FindFirstChild(name) else nil
	local canvas = if source then source:FindFirstChild("CanvasFrame") else nil
	local playerGui = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
	local refWidth = if canvas then canvas:GetAttribute("RefWidth") else nil
	local refHeight = if canvas then canvas:GetAttribute("RefHeight") else nil
	if
		canvas == nil
		or playerGui == nil
		or type(refWidth) ~= "number"
		or type(refHeight) ~= "number"
	then
		warn(`[Quais] the screen {name} could not be mounted on a surface`)
		return nil
	end
	-- a screen drawn on several parts (the guide signs) gives each its own name
	local own = instanceName or name
	local old = playerGui:FindFirstChild(own)
	if old then
		old:Destroy()
	end
	local surface = Instance.new("SurfaceGui")
	surface.Name = own
	surface.Adornee = part
	surface.Face = face
	surface.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	surface.CanvasSize = Vector2.new(refWidth, refHeight)
	surface.LightInfluence = 0
	surface.AlwaysOnTop = false
	surface.MaxDistance = 140
	surface.ResetOnSpawn = false
	surface.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	for _, child in canvas:GetChildren() do
		if not child:IsA("UIScale") then
			child:Clone().Parent = surface
		end
	end
	surface.Parent = playerGui
	trove:Add(surface)
	return surface
end

--- The built screen `name` drawn on a BillboardGui over `part`, a page that
--- always faces the camera (and stays upright): a BillboardGui in PlayerGui,
--- Adornee `part`, sized `studs` (scale units are studs, so the page keeps its
--- world size and shrinks with distance), holding a copy of the screen's first
--- frame (what the CanvasFrame holds, without its UIScale) at the reference
--- size, scaled to fill the billboard whatever its size on screen. Nothing
--- moves it. Added to `trove`. Nil when the screen is missing.
function Screen.mountBillboard(
	name: string,
	trove: any,
	part: BasePart,
	studs: Vector2,
	maxDistance: number
): BillboardGui?
	local folder = script.Parent:FindFirstChild("Screens")
	local source = if folder then folder:FindFirstChild(name) else nil
	local canvas = if source then source:FindFirstChild("CanvasFrame") else nil
	local playerGui = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
	local refWidth = if canvas then canvas:GetAttribute("RefWidth") else nil
	local refHeight = if canvas then canvas:GetAttribute("RefHeight") else nil
	if
		canvas == nil
		or playerGui == nil
		or type(refWidth) ~= "number"
		or type(refHeight) ~= "number"
	then
		warn(`[Quais] the screen {name} could not be mounted on a billboard`)
		return nil
	end
	local old = playerGui:FindFirstChild(name)
	if old then
		old:Destroy()
	end
	local billboard = Instance.new("BillboardGui")
	billboard.Name = name
	billboard.Adornee = part
	billboard.Size = UDim2.fromScale(studs.X, studs.Y)
	billboard.LightInfluence = 0
	billboard.AlwaysOnTop = false
	billboard.MaxDistance = maxDistance
	billboard.ResetOnSpawn = false
	billboard.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	local holder = Instance.new("Frame")
	holder.Name = "Page"
	holder.BackgroundTransparency = 1
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.Position = UDim2.fromScale(0.5, 0.5)
	holder.Size = UDim2.fromOffset(refWidth, refHeight)
	holder.Parent = billboard
	local uiScale = Instance.new("UIScale")
	uiScale.Parent = holder
	for _, child in canvas:GetChildren() do
		if not child:IsA("UIScale") then
			child:Clone().Parent = holder
		end
	end
	-- the page is drawn at its reference size and scaled to the billboard
	local function fit()
		local size = billboard.AbsoluteSize
		if size.X > 0 then
			uiScale.Scale = size.X / refWidth
		end
	end
	trove:Connect(billboard:GetPropertyChangedSignal("AbsoluteSize"), fit)
	billboard.Parent = playerGui
	trove:Add(billboard)
	fit()
	return billboard
end

return Screen
