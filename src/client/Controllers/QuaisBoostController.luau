--!strict
-- Les Quais, client: the server boost (rules 107 and 108).
--
-- - The button at the BOTTOM RIGHT: a rounded Stud UI kit tile (Chunky style,
--   the kit's yellow "premium" theme), the boost sticker overflowing, "x2" on
--   its edge and the kit's Robux badge with the price (QuaisTuning). Pressing
--   it prompts the Developer Product; while its id is 0 (the owner has not
--   created it yet) it only says "Coming soon" and prompts nothing. On a touch
--   screen it rises above the jump button (measured, like the friends badge
--   rises above the thumbstick).
-- - The timer "x2 BOOST mm:ss" next to the button while a boost runs, from the
--   server's end time (the Workspace attribute ServerBoostEnds, replicated, so a
--   player who joins during a boost sees it) and workspace:GetServerTimeNow().
-- - On each purchase (ServerBoostService.Boosted): the buyer's name BIG and red
--   in the screen's centre, "<name> just boosted the whole server x2!", with
--   the power up sound, then it fades; a burst of gold glitter from the buyer.
-- - While a boost runs: a light gold sparkle on every character, removed at
--   the end (client side, a few particles each: light for phones).
--
-- The icon is a kit sticker standing in for ui/icons/raw/server_boost.png
-- until the owner uploads it: swap BOOST_ICON for its rbxassetid.
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Knit = require(ReplicatedStorage.Packages.Knit)
local QuaisText = require(ReplicatedStorage.Shared.Config.QuaisText)
local QuaisTuning = require(ReplicatedStorage.Shared.Config.QuaisTuning)
local ServerBoost = require(ReplicatedStorage.Shared.Core.ServerBoost)
local Sfx = require(script.Parent.Parent.QuaisUi.Sfx)
local Stud = require(script.Parent.Parent.QuaisUi.Stud)

local UI = Stud.UI
local Motion = Stud.Motion
local T = QuaisText.boost
local Tuning = QuaisTuning.ServerBoost

-- the button's icon: ONE constant to swap for the uploaded server_boost.png
local BOOST_ICON = "rbxassetid://125333250648238" -- ui/icons/raw/server_boost.png

local BUTTON = Vector2.new(84, 84) -- pixels, before the kit's WindowScale
local MARGIN = 14 -- pixels from the right and bottom edges
local TOUCH_LIFT = 230 -- pixels when the jump button cannot be measured
local TIMER_WIDTH = 178
local TIMER_HEIGHT = 34
local BANNER_HOLD = 3.6 -- seconds the name stays
local BANNER_FADE = 0.7
local RED = Color3.fromRGB(255, 52, 52)
local RED_DARK = Color3.fromRGB(58, 0, 6)
local GOLD = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 236, 140)),
	ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255, 200, 40)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(240, 160, 20)),
})
local SPARKLE_TEXTURE = "rbxasset://textures/particles/sparkles_main.dds"
local SPARKLE_NAME = "BoostSparkle"

local QuaisBoostController = Knit.CreateController({
	Name = "QuaisBoostController",
})

local function touchFirst(): boolean
	local ok, preferred = pcall(function()
		return (UserInputService :: any).PreferredInput
	end)
	if ok and preferred ~= nil then
		return preferred == (Enum :: any).PreferredInput.Touch
	end
	return UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
end

-- The top of the touch jump button, in pixels from the screen's bottom, when
-- it shows; nil when it does not.
local function jumpButtonTop(root: ScreenGui): number?
	local playerGui = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
	local touchGui = playerGui and playerGui:FindFirstChild("TouchGui")
	local jump = touchGui and touchGui:FindFirstChild("JumpButton", true)
	if jump == nil or not jump:IsA("GuiObject") or not jump.Visible then
		return nil
	end
	local bottom = root.AbsolutePosition.Y + root.AbsoluteSize.Y
	local top = bottom - jump.AbsolutePosition.Y
	return if top > 0 then top else nil
end

-- The gold sparkle of a boosted character (a few particles on its root).
local function sparkleOn(character: Model)
	local root = character:FindFirstChild("HumanoidRootPart")
	if root == nil or not root:IsA("BasePart") or root:FindFirstChild(SPARKLE_NAME) then
		return
	end
	local attachment = Instance.new("Attachment")
	attachment.Name = SPARKLE_NAME
	local emitter = Instance.new("ParticleEmitter")
	emitter.Texture = SPARKLE_TEXTURE
	emitter.Color = GOLD
	-- little light emission: an additive glint vanishes on the white plaza
	emitter.LightEmission = 0.25
	emitter.Brightness = 1.6
	emitter.Rate = Tuning.vfx.sparkleRate
	emitter.Lifetime = NumberRange.new(0.9, 1.5)
	-- fast enough to leave the body (the root is inside the torso)
	emitter.Speed = NumberRange.new(3, 5)
	emitter.Drag = 2
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Acceleration = Vector3.new(0, 1.5, 0)
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.3, 0.7),
		NumberSequenceKeypoint.new(1, 0),
	})
	emitter.Transparency = NumberSequence.new(0.15, 1)
	emitter.Rotation = NumberRange.new(0, 360)
	emitter.RotSpeed = NumberRange.new(-90, 90)
	emitter.Parent = attachment
	attachment.Position = Vector3.new(0, 0.3, 0)
	attachment.Parent = root
end

local function sparkleOff(character: Model)
	local root = character:FindFirstChild("HumanoidRootPart")
	local attachment = root and root:FindFirstChild(SPARKLE_NAME)
	if attachment then
		attachment:Destroy()
	end
end

-- The buyer's burst: ~40 gold glitter bits thrown up, falling back.
local function burstFrom(userId: number)
	local buyer = Players:GetPlayerByUserId(userId)
	local character = buyer and buyer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root == nil or not root:IsA("BasePart") then
		return
	end
	local attachment = Instance.new("Attachment")
	attachment.Name = "BoostBurst"
	attachment.Position = Vector3.new(0, 1, 0)
	local emitter = Instance.new("ParticleEmitter")
	emitter.Texture = SPARKLE_TEXTURE
	emitter.Color = GOLD
	emitter.LightEmission = 0.25
	emitter.Brightness = 1.6
	emitter.Rate = 0
	emitter.Lifetime = NumberRange.new(1.6, 2.4)
	emitter.Speed = NumberRange.new(14, 24)
	emitter.SpreadAngle = Vector2.new(55, 55)
	emitter.EmissionDirection = Enum.NormalId.Top
	emitter.Acceleration = Vector3.new(0, -26, 0)
	emitter.Drag = 1.5
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.6),
		NumberSequenceKeypoint.new(0.7, 0.45),
		NumberSequenceKeypoint.new(1, 0),
	})
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.75, 0.1),
		NumberSequenceKeypoint.new(1, 1),
	})
	emitter.Rotation = NumberRange.new(0, 360)
	emitter.RotSpeed = NumberRange.new(-300, 300)
	emitter.Parent = attachment
	attachment.Parent = root
	emitter:Emit(Tuning.vfx.burst)
	task.delay(3, function()
		attachment:Destroy()
	end)
end

function QuaisBoostController:KnitStart()
	local quais = Knit.GetController("QuaisController")
	local trove = quais.Trove
	local root: ScreenGui = quais.Root
	local service = Knit.GetService("ServerBoostService")

	-- The button and its timer ----------------------------------------------------
	-- a holder at the bottom right, the kit chrome inside it in offset pixels,
	-- scaled as a whole by the kit's WindowScale
	local holder = UI.new("Frame", {
		Name = "ServerBoost",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(1, 1),
		Size = UDim2.fromOffset(BUTTON.X + 12, BUTTON.Y + 16),
		ZIndex = 20,
	}, root)
	trove:Add(holder)
	local scale = UI.new("UIScale", { Name = "WindowScale" }, holder)
	Motion.BindResponsive(scale, 0.9)

	local button = UI.Button(holder, {
		Name = "Boost",
		Style = "Chunky", -- the kit's rounded style (corner 6)
		Theme = "yellow", -- the kit's premium colour
		Size = BUTTON,
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, 0, 1, 0),
		IconLayout = "Big",
		Icon = BOOST_ICON,
		IconSize = 0.78,
		IconRotation = -10,
		Text = string.format("x%d", Tuning.multiplier),
		TextSize = 30,
		ZIndex = 21,
	})
	-- the kit's Robux badge, moved from the button's top right corner (off
	-- screen at the screen's edge) to its top centre
	local badge = UI.RobuxBadge(button, Tuning.priceRobux)
	badge.Position = UDim2.new(0.5, 0, 0, -6)

	local timer = UI.Pill(holder, "", {
		Name = "Minuteur",
		Width = TIMER_WIDTH,
		Height = TIMER_HEIGHT,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -(BUTTON.X + 10), 1, -BUTTON.Y / 2),
		TextSize = 19,
		ZIndex = 22,
	})
	timer.Visible = false
	-- the kit's fixed-width pill always has its "Texte" label
	local timerText =
		assert(timer:FindFirstChild("Texte"), "the timer pill has no Texte") :: TextLabel

	local sounds = Instance.new("Folder")
	sounds.Name = "Sons"
	sounds.Parent = holder
	Motion.CreateSounds(sounds)
	Motion.BindButton(button, 1.06, sounds, function()
		local productId = Tuning.productId
		if productId == 0 then
			Motion.Shake(button)
			Motion.Float(button, T.soon, UI.Colors.FloatWarn)
			quais:ShowToast(T.soon)
			return
		end
		local ok, err = pcall(function()
			MarketplaceService:PromptProductPurchase(Players.LocalPlayer, productId)
		end)
		if not ok then
			warn(`[Boost] purchase prompt failed: {err}`)
		end
	end)

	local function place()
		local lift = 0
		if touchFirst() then
			local top = jumpButtonTop(root)
			lift = if top then top + 8 else TOUCH_LIFT
		end
		holder.Position = UDim2.new(1, -MARGIN, 1, -(MARGIN + lift))
	end
	place()
	trove:Add(UserInputService.LastInputTypeChanged:Connect(place))
	trove:Add(root:GetPropertyChangedSignal("AbsoluteSize"):Connect(place))
	-- the touch controls are built after the HUD: measure again once they show
	trove:Add(task.delay(3, place))

	-- The banner ------------------------------------------------------------------
	local bannerGui = Instance.new("ScreenGui")
	bannerGui.Name = "QuaisBoostBanner"
	bannerGui.ResetOnSpawn = false
	bannerGui.IgnoreGuiInset = true
	bannerGui.DisplayOrder = 40
	bannerGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	bannerGui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	trove:Add(bannerGui)
	local banner = UI.new("Frame", {
		Name = "Banniere",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.42),
		Size = UDim2.fromOffset(900, 150),
		Visible = false,
	}, bannerGui)
	local bannerScale = UI.new("UIScale", { Name = "WindowScale" }, banner)
	local label: TextLabel, shadow: TextLabel = UI.ShadowText(banner, "", {
		Font = "Heavy",
		Max = 62,
		Color = RED,
		Stroke = RED_DARK,
		Thickness = 4,
		Offset = 3,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 5,
	})
	label.TextWrapped = true
	shadow.TextWrapped = true
	local strokes =
		{ label:FindFirstChildOfClass("UIStroke"), shadow:FindFirstChildOfClass("UIStroke") }

	local shown = 0
	local function showBanner(name: string)
		shown += 1
		local mine = shown
		local text = string.format(T.banner, name, tostring(Tuning.multiplier))
		label.Text = text
		shadow.Text = text
		label.TextTransparency = 0
		shadow.TextTransparency = 0
		for _, stroke in strokes do
			if stroke then
				stroke.Transparency = 0
			end
		end
		local base = Motion.ScreenScale()
		bannerScale.Scale = base * 0.4
		banner.Visible = true
		TweenService:Create(
			bannerScale,
			TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
			{ Scale = base }
		):Play()
		task.delay(BANNER_HOLD, function()
			if shown ~= mine then
				return
			end
			local fade = TweenInfo.new(BANNER_FADE, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
			TweenService:Create(label, fade, { TextTransparency = 1 }):Play()
			TweenService:Create(shadow, fade, { TextTransparency = 1 }):Play()
			for _, stroke in strokes do
				if stroke then
					TweenService:Create(stroke, fade, { Transparency = 1 }):Play()
				end
			end
			TweenService:Create(bannerScale, fade, { Scale = base * 1.08 }):Play()
			task.delay(BANNER_FADE, function()
				if shown == mine then
					banner.Visible = false
				end
			end)
		end)
	end

	trove:Add(service.Boosted:Connect(function(info: any)
		if type(info) ~= "table" then
			return
		end
		local name = if type(info.name) == "string" then info.name else "Someone"
		showBanner(name)
		Sfx.play("Boost", 0.7)
		if type(info.userId) == "number" then
			local ok, err = pcall(burstFrom, info.userId)
			if not ok then
				warn(`[Boost] burst failed: {err}`)
			end
		end
	end))

	-- The timer and the sparkles, from the server's end time -----------------------
	local wasActive = false
	local function update()
		local endsAt = workspace:GetAttribute(Tuning.endsAttribute)
		local now = workspace:GetServerTimeNow()
		local active = ServerBoost.isActive(endsAt, now)
		timer.Visible = active
		if active then
			timerText.Text = string.format(
				T.timer,
				tostring(Tuning.multiplier),
				ServerBoost.clock(ServerBoost.remaining(endsAt, now))
			)
		end
		-- cosmetics never break the rest: each character on its own
		for _, player in Players:GetPlayers() do
			local character = player.Character
			if character then
				pcall(if active then sparkleOn else sparkleOff, character)
			end
		end
		wasActive = active
	end
	local clock = 0
	trove:Add(RunService.Heartbeat:Connect(function(dt: number)
		clock += dt
		if clock < 0.25 then
			return
		end
		clock = 0
		local ok, err = pcall(update)
		if not ok and wasActive then
			warn(`[Boost] timer failed: {err}`)
		end
	end))
	update()
end

return QuaisBoostController
