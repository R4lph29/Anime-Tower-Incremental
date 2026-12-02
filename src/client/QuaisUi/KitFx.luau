--!strict
-- Les Quais, client: the animations of the kit's menu buttons, put back on the
-- clones QuaisMenuController makes (the kit's own script, UIPackClient's
-- fxTile, is not run on a clone, and Kit.clone removes the clone's scripts, so
-- none of these moves on its own). Taken from that script, same numbers:
--   the inner stroke's gradient turns (70 degrees a second),
--   little icons fall inside the face, faded,
--   a light band sweeps across the face on hover, the icon leans on hover,
--   a click throws copies of the icon out, which spin, shrink and fade.
-- Hover and press scale come from Motion.bindButton (1.06 and 0.92).
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Kit = require(script.Parent.Kit)
local Motion = require(script.Parent.Motion)

local KitFx = {}

local SPIN_SPEED = 70 -- degrees a second
local FALL_SPEED = 24 -- pixels a second, times the falling icon's own speed
local HOVER_INFO = TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local SWEEP_INFO = TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut)
local LEAN = -10 -- degrees the icon tilts on hover
local BURST = 10 -- icons thrown on a click

type Faller = {
	icon: GuiObject,
	layer: GuiObject,
	x: number,
	phase: number,
	speed: number,
	size: number,
}

local spinning: { UIGradient } = {}
local falling: { Faller } = {}

-- one loop for every menu button; a destroyed piece leaves it
RunService.RenderStepped:Connect(function(dt: number)
	local i = 1
	while i <= #spinning do
		local gradient = spinning[i]
		if gradient:IsDescendantOf(game) then
			gradient.Rotation = (gradient.Rotation + dt * SPIN_SPEED) % 360
			i += 1
		else
			table.remove(spinning, i)
		end
	end
	i = 1
	while i <= #falling do
		local item = falling[i]
		if item.icon:IsDescendantOf(game) then
			local height = item.layer.AbsoluteSize.Y
			if height > 0 then
				local travel = height + item.size
				item.phase = (item.phase + dt * FALL_SPEED * item.speed / travel) % 1
				item.icon.Position = UDim2.new(item.x, 0, 0, item.phase * travel - item.size / 2)
			end
			i += 1
		else
			table.remove(falling, i)
		end
	end
end)

--- Registers the moving parts of a cloned button: its inner strokes and its
--- falling icons.
local function scan(button: GuiButton)
	for _, d in button:GetDescendants() do
		if d.Name == "InnerRing" then
			local gradient = d:FindFirstChildWhichIsA("UIGradient", true)
			if gradient then
				table.insert(spinning, gradient)
			end
		elseif d.Name == "Falling" and d:IsA("GuiObject") then
			for _, child in d:GetChildren() do
				if child:IsA("ImageLabel") then
					table.insert(falling, {
						icon = child,
						layer = d,
						x = child.Position.X.Scale,
						phase = math.random(),
						speed = math.random(80, 120) / 100,
						size = child.Size.X.Offset,
					})
				end
			end
		end
	end
end

--- The light band of a face sweeps once across it (the kit's sweepPass).
local function sweepPass(sweep: Instance?)
	if sweep == nil or not sweep:IsA("GuiObject") or sweep.Visible then
		return
	end
	sweep.Visible = true
	sweep.Position = UDim2.new(-0.25, 0, -0.5, 0)
	local tween = TweenService:Create(sweep, SWEEP_INFO, { Position = UDim2.new(1.15, 0, -0.5, 0) })
	tween:Play()
	tween.Completed:Once(function()
		sweep.Visible = false
	end)
end

--- Copies of the button's icon fly out of it on a click, spin, shrink and fade.
--- `layer` is a full-screen frame drawn above the menu.
local function burst(button: GuiButton, layer: GuiObject)
	local icon = Kit.buttonIcon(button)
	if icon == nil then
		return
	end
	local centre = button.AbsolutePosition + button.AbsoluteSize / 2 - layer.AbsolutePosition
	for i = 1, BURST do
		local size = math.random(22, 30)
		local angle = math.rad(-90 + ((i - 0.5) / BURST - 0.5) * 360 + math.random(-12, 12))
		local distance = math.random(70, 125)
		local life = math.random(55, 80) / 100
		local copy = icon:Clone()
		copy.AnchorPoint = Vector2.new(0.5, 0.5)
		copy.Position = UDim2.fromOffset(centre.X, centre.Y)
		copy.Size = UDim2.fromOffset(size, size)
		copy.ZIndex = 250
		copy.Parent = layer
		TweenService
			:Create(copy, TweenInfo.new(life, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				Position = UDim2.fromOffset(
					centre.X + math.cos(angle) * distance,
					centre.Y + math.sin(angle) * distance
				),
				Rotation = math.random(-200, 200),
				Size = UDim2.fromOffset(size * 0.45, size * 0.45),
				ImageTransparency = 1,
			})
			:Play()
		task.delay(life, function()
			copy:Destroy()
		end)
	end
end

--- Makes the kit clone `button` alive: hover, press, the moving parts and the
--- click burst into `layer`.
function KitFx.attach(button: GuiButton, layer: GuiObject)
	Motion.bindButton(button, 1.06)
	scan(button)
	local sweep = button:FindFirstChild("Sweep", true)
	local icon = Kit.buttonIcon(button)
	button.MouseEnter:Connect(function()
		sweepPass(sweep)
		if icon then
			TweenService:Create(icon, HOVER_INFO, { Rotation = LEAN }):Play()
		end
	end)
	button.MouseLeave:Connect(function()
		if icon then
			TweenService:Create(icon, HOVER_INFO, { Rotation = 0 }):Play()
		end
	end)
	button.MouseButton1Click:Connect(function()
		burst(button, layer)
	end)
end

return KitFx
