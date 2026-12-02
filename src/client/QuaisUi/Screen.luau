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

return Screen
