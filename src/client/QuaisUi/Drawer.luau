--!strict
-- Les Quais, client: a HUD block that slides off the screen edge and back
-- (rule 97). A small white triangle sits beside the block, inside the same
-- dock; a click slides the dock so that only the triangle stays on screen,
-- a second click brings it back. The triangle points the way the next click
-- moves the block. It is drawn, not a font glyph (a glyph came out hollow):
-- a white square turned 45 degrees inside a CanvasGroup half its width, which
-- clips it to one half of the diamond (a CanvasGroup clips rotated children,
-- a plain ClipsDescendants frame does not). Kit timings: out Quad In 0.22 s, back Back Out 0.32 s
-- (StudMotion's close / open curves). The dock only moves: what is inside
-- (the money bounce, the gain pops) keeps playing.
local TweenService = game:GetService("TweenService")

local Gui = require(script.Parent.Gui)

local Drawer = {}

Drawer.TRIANGLE = Vector2.new(22, 34) -- pixels, the triangle button (its hit box)
local SIDE = 15 -- pixels, the side of the square whose half is the triangle
local INK = Color3.fromRGB(20, 24, 36) -- the triangle's outline

export type Direction = "left" | "right"

local OUT = TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
local BACK = TweenInfo.new(0.32, Enum.EasingStyle.Back, Enum.EasingDirection.Out)

export type Drawer = {
	button: TextButton,
	set: (open: boolean) -> (),
	isOpen: () -> boolean,
}

--- The white triangle button (pointing left), in `parent`.
function Drawer.triangle(parent: Instance, props: { [string]: any }): TextButton
	local button: TextButton = Gui.make("TextButton", {
		Name = "Tiroir",
		AutoButtonColor = false,
		BackgroundTransparency = 1,
		Size = UDim2.fromOffset(Drawer.TRIANGLE.X, Drawer.TRIANGLE.Y),
		Text = "",
		ZIndex = 30,
	}, parent)
	local diagonal = math.floor(SIDE * math.sqrt(2) + 0.5)
	local arrow: CanvasGroup = Gui.make("CanvasGroup", {
		Name = "Fleche",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(diagonal // 2 + 1, diagonal + 2),
		ZIndex = 30,
	}, button)
	local square: Frame = Gui.make("Frame", {
		Name = "Carre",
		BorderSizePixel = 0,
		BackgroundColor3 = Color3.new(1, 1, 1),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(1, 0.5),
		Size = UDim2.fromOffset(SIDE, SIDE),
		Rotation = 45,
		ZIndex = 30,
	}, arrow)
	Gui.stroke(square, INK, 2)
	for key, value in props do
		(button :: any)[key] = value
	end
	return button
end

local function point(button: TextButton, direction: Direction)
	local arrow = button:FindFirstChild("Fleche")
	if arrow and arrow:IsA("GuiObject") then
		arrow.Rotation = if direction == "left" then 0 else 180
	end
end

--- Wires `button` to slide `dock` between `openAt` and `closedAt`; while
--- open the triangle points `hidesTo` (the way the block leaves), while
--- closed the other way.
function Drawer.attach(
	dock: GuiObject,
	button: TextButton,
	openAt: UDim2,
	closedAt: UDim2,
	hidesTo: Direction
): Drawer
	local back: Direction = if hidesTo == "left" then "right" else "left"
	local open = true
	local tween: Tween? = nil
	dock.Position = openAt
	point(button, hidesTo)
	local function set(state: boolean)
		if state == open then
			return
		end
		open = state
		if tween then
			tween:Cancel()
		end
		local t = TweenService:Create(
			dock,
			if open then BACK else OUT,
			{ Position = if open then openAt else closedAt }
		)
		tween = t
		t:Play()
		point(button, if open then hidesTo else back)
		Gui.proc(button, 1.25)
	end
	button.Activated:Connect(function()
		set(not open)
	end)
	return {
		button = button,
		set = set,
		isOpen = function(): boolean
			return open
		end,
	}
end

return Drawer
