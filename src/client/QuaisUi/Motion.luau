--!strict
-- Les Quais, client: the motion of the Stud UI Clean style (MIT, from the
-- stud-ui-clean-roblox skill, references/motion-and-sound.md), reduced to
-- what the Quais interface uses. The timings are the skill's own: an instant
-- press, a springy release, a bouncy open, a fast close.
--   button   hover 1.05 (0.08 s Quad Out), press 0.92 (0.05 s Quad Out),
--            release back to hover/1 in 0.12 s Back Out
--   window   open 0.86 -> 1 in 0.32 s Back Out, close -> 0.88 in 0.16 s Quad In
--   badge    the red "!" pulses: scale = 1 + 0.08 * max(0, sin(4 t))
--   shake    -5, +5, -3, +3, 0 px, 0.04 s a step
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Motion = {}

local HOVER = TweenInfo.new(0.08, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local PRESS = TweenInfo.new(0.05, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local RELEASE = TweenInfo.new(0.12, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
local OPEN = TweenInfo.new(0.32, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
local CLOSE = TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.In)

Motion.OPEN_FROM = 0.86
Motion.CLOSE_TO = 0.88
Motion.CLOSE_TIME = 0.16

--- Hover, press and release on the button's UIScale (the one it already has,
--- the kit's buttons carry one, or a new "ButtonScale"). The scale it has now
--- is the rest scale. Connections die with the button.
function Motion.bindButton(button: GuiButton, hover: number?): UIScale
	local scale = button:FindFirstChildOfClass("UIScale")
	if scale == nil then
		scale = Instance.new("UIScale")
		scale.Name = "ButtonScale"
		scale.Parent = button
	end
	local sc: UIScale = scale :: UIScale
	local rest = sc.Scale
	local over = hover or 1.05
	local inside = false
	button.MouseEnter:Connect(function()
		inside = true
		TweenService:Create(sc, HOVER, { Scale = rest * over }):Play()
	end)
	button.MouseLeave:Connect(function()
		inside = false
		TweenService:Create(sc, HOVER, { Scale = rest }):Play()
	end)
	button.MouseButton1Down:Connect(function()
		TweenService:Create(sc, PRESS, { Scale = rest * 0.92 }):Play()
	end)
	button.MouseButton1Up:Connect(function()
		TweenService:Create(sc, RELEASE, { Scale = if inside then rest * over else rest }):Play()
	end)
	return sc
end

--- The UIScale a window animates ("Pop"), created on first use.
function Motion.popScale(frame: GuiObject): UIScale
	local found = frame:FindFirstChild("Pop")
	if found and found:IsA("UIScale") then
		return found
	end
	local scale = Instance.new("UIScale")
	scale.Name = "Pop"
	scale.Parent = frame
	return scale
end

--- A window that opens: shown at 0.86 and bounced up to 1. `rest` (default 1)
--- is the scale it rests at (a window shown smaller than its drawing): it
--- starts at 0.86 of it.
function Motion.popOpen(frame: GuiObject, rest: number?)
	local scale = Motion.popScale(frame)
	local to = rest or 1
	scale.Scale = Motion.OPEN_FROM * to
	frame.Visible = true
	TweenService:Create(scale, OPEN, { Scale = to }):Play()
end

--- A window that closes: shrinks to 0.88 fast; the caller hides it afterwards.
function Motion.popClose(frame: GuiObject)
	TweenService:Create(Motion.popScale(frame), CLOSE, { Scale = Motion.CLOSE_TO }):Play()
end

--- A floating "+amount" by a counter (the kit's Motion.Float with a scale
--- bounce): a heavy outlined label made at `position` (anchored `anchor`) in
--- `parent`, which pops in (0.6 to 1.15 to 1, Back Out) while it rises 28 px and
--- fades in 0.9 s, then goes. Returns it.
function Motion.float(
	parent: GuiObject,
	text: string,
	color: Color3,
	position: UDim2,
	anchor: Vector2
): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = "GainPop"
	label.BackgroundTransparency = 1
	label.AnchorPoint = anchor
	label.Size = UDim2.fromOffset(200, 30)
	label.Position = position
	label.FontFace = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Heavy)
	label.TextSize = 24
	label.TextXAlignment = Enum.TextXAlignment.Right
	label.Text = text
	label.TextColor3 = color
	label.ZIndex = 60
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(17, 23, 26)
	stroke.Thickness = 2.6
	stroke.Parent = label
	local scale = Instance.new("UIScale")
	scale.Scale = 0.6
	scale.Parent = label
	label.Parent = parent
	local rise = TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(label, rise, {
		Position = position - UDim2.fromOffset(0, 28),
		TextTransparency = 1,
	}):Play()
	TweenService:Create(stroke, rise, { Transparency = 1 }):Play()
	local bounce = TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	TweenService:Create(scale, bounce, { Scale = 1.15 }):Play()
	task.delay(0.18, function()
		TweenService:Create(scale, TweenInfo.new(0.1), { Scale = 1 }):Play()
	end)
	task.delay(0.95, function()
		label:Destroy()
	end)
	return label
end

--- The kit's Shake (a heart lost, a refusal): the object jolts sideways
--- -5, +5, -3, +3 then back, one step every 0.04 s, from where it stands.
function Motion.shake(object: GuiObject)
	local home = object.Position
	local steps = { -5, 5, -3, 3, 0 }
	for i, dx in steps do
		task.delay(0.04 * (i - 1), function()
			if object.Parent ~= nil then
				object.Position = home + UDim2.fromOffset(dx, 0)
			end
		end)
	end
end

-- Idle pulse of the red "!" badges: one loop for all, destroyed badges leave it.
local pulses: { UIScale } = {}
local loop: RBXScriptConnection? = nil

local function ensureLoop()
	if loop then
		return
	end
	loop = RunService.RenderStepped:Connect(function()
		local t = os.clock()
		local kept = 0
		for i = 1, #pulses do
			local scale = pulses[i]
			if scale.Parent ~= nil then
				kept += 1
				pulses[kept] = scale
				scale.Scale = 1 + 0.08 * math.max(0, math.sin(t * 4))
			end
		end
		for i = #pulses, kept + 1, -1 do
			pulses[i] = nil
		end
	end)
end

--- Makes `object` pulse (a UIScale is added to it).
function Motion.pulse(object: GuiObject)
	local scale = Instance.new("UIScale")
	scale.Name = "Pulse"
	scale.Parent = object
	table.insert(pulses, scale)
	ensureLoop()
end

return Motion
