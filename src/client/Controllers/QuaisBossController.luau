--!strict
-- Les Quais, client: the boss HUD (rule 66), in the Stud UI Clean style
-- (stud-ui-clean-roblox: heavy outlined text extruded 2 px, the kit's progress
-- bar with its gloss strip, sticker icons tilted -8 degrees, the bouncy open
-- and fast close, the Shake of a lost heart). It shows only while a fight
-- runs (QuaisView.boss().active), top centre under the depth bar:
--
-- - the boss's name over a red health bar, "hp left / max hp" in it; a pale
--   trail shows the last hit's bite, then catches up;
-- - three hearts, one per life: a lost one greys out with a shake;
-- - each hit's number pops over Ronce (a `boss_hit` notice: Motion.float in
--   a BillboardGui on QuaisWorldController.BossAnchor).
-- The name and the bar are about 65 % of their first size (rule 76).
--
-- The Fight button (rule 76): a green stud button at the bottom centre while
-- the player stands in the arena (QuaisWorld.inArena with the layout's
-- startInset, the server's own test) and QuaisView.boss().canStart (no fight
-- on, the boss not beaten). It sends StartBoss; nothing starts a fight by
-- itself, and after a loss the player may come back and press it again.
--
-- Zone 2's boss, the Dune Sovereign (landing 176), uses the same HUD, button
-- and hit numbers: Zone2View.boss2 while the player is in the Sun Palace or
-- his fight runs; the button then shows inside his round arena
-- (QuaisWorld.inPalaisArena, 3 studs in), and his hit numbers (notice id
-- "souverain") pop over QuaisSouverainController.Anchor.
--
-- And, out of a fight, the rebirth key (rule 67): a gold key sticker under
-- the money HUD while the boss of the run is beaten, popped in once the
-- dropped key has flown to the player (QuaisWorldController).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Knit = require(ReplicatedStorage.Packages.Knit)
local QuaisView = require(ReplicatedStorage.Shared.Core.QuaisView)
local QuaisWorld = require(ReplicatedStorage.Shared.Core.QuaisWorld)
local QuaisText = require(ReplicatedStorage.Shared.Config.QuaisText)
local QuaisWorldLayout = require(ReplicatedStorage.Shared.Config.QuaisWorldLayout)
local Zone2View = require(ReplicatedStorage.Shared.Core.Zone2View)
local Gui = require(script.Parent.Parent.QuaisUi.Gui)
local Motion = require(script.Parent.Parent.QuaisUi.Motion)
local Sfx = require(script.Parent.Parent.QuaisUi.Sfx)

-- the kit's CheckUIIcons stickers (public kit images, "1st Outline" variants)
local HEART = "rbxassetid://123551223225225" -- Heart 1st Outline
local KEY = "rbxassetid://129307069570851" -- Golden Key 1st Outline

-- px at the kit's 1050 x 620 reference screen, about 65 % of the first HUD
-- (480 wide, a 34 px bar, a 28 px name; rule 76)
local WIDTH = 312
local BAR_HEIGHT = 22
local HEART_SIZE = 21
local NAME_SIZE = 18
local NAME_HEIGHT = 21
local GAP = 4
local TOP = 52 -- px from the top: under the depth bar
local FIGHT_SIZE = Vector2.new(190, 62) -- the Fight button, px at the reference screen
local OUTLINE_RED = Color3.fromRGB(38, 2, 10) -- #26020A, the kit's tint on red
local OUTLINE_GOLD = Color3.fromRGB(60, 34, 0)
local LOST_HEART = Color3.fromRGB(96, 100, 112)
local HIT_COLOR = Color3.fromRGB(255, 214, 64)
local PALAIS_INSET = 3 -- studs inside the Sovereign's arena wall to start
local KEY_DELAY = 1.7 -- seconds: the dropped key's hover and flight
local FILL = TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local TRAIL = TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut)

local QuaisBossController = Knit.CreateController({
	Name = "QuaisBossController",
})

-- the kit's WindowScale: clamp(min(vx / 1050, vy / 620), 0.52, 1.18)
local function bindScale(trove: any, scale: UIScale, onChange: ((number) -> ())?)
	local function update()
		local camera = Workspace.CurrentCamera
		local view = if camera then camera.ViewportSize else Vector2.new(1050, 620)
		scale.Scale = math.clamp(math.min(view.X / 1050, view.Y / 620), 0.52, 1.18)
		if onChange then
			onChange(scale.Scale)
		end
	end
	update()
	local camera = Workspace.CurrentCamera
	if camera then
		trove:Connect(camera:GetPropertyChangedSignal("ViewportSize"), update)
	end
end

-- a heavy label with its outline tinted `outline` and its 2 px extrusion
-- (the kit's ShadowText): returns the white text
local function shadowText(
	parent: Instance,
	text: string,
	size: number,
	outline: Color3,
	props: { [string]: any }
): TextLabel
	local holder: Frame = Gui.make("Frame", { BackgroundTransparency = 1 }, parent)
	for key, value in props do
		(holder :: any)[key] = value
	end
	local function layer(name: string, color: Color3, dy: number, z: number): TextLabel
		local label = Gui.label(holder, {
			Name = name,
			Text = text,
			TextSize = size,
			TextColor3 = color,
			TextXAlignment = Enum.TextXAlignment.Center,
			TextWrapped = false,
			Size = UDim2.fromScale(1, 1),
			Position = UDim2.fromOffset(0, dy),
			ZIndex = z,
		})
		Gui.textStroke(label, 3, outline)
		return label
	end
	layer("Ombre", outline, 2, 2)
	return layer("Texte", Color3.new(1, 1, 1), 0, 3)
end

local function setShadowText(label: TextLabel, text: string)
	Gui.setText(label, text)
	local parent = label.Parent
	local shadow = parent and parent:FindFirstChild("Ombre")
	if shadow and shadow:IsA("TextLabel") then
		Gui.setText(shadow, text)
	end
end

function QuaisBossController:KnitStart()
	local quais = Knit.GetController("QuaisController")
	local trove = quais.Trove

	-- The fight HUD --------------------------------------------------------------

	local hud: Frame = Gui.make("Frame", {
		Name = "BossHud",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, TOP),
		Size = UDim2.fromOffset(WIDTH, NAME_HEIGHT + GAP + BAR_HEIGHT + GAP + HEART_SIZE),
		Visible = false,
		ZIndex = 20,
	}, quais.Root)
	local windowScale: UIScale = Gui.make("UIScale", { Name = "WindowScale" }, hud)
	bindScale(trove, windowScale)

	local title = shadowText(hud, "", NAME_SIZE, OUTLINE_RED, {
		Name = "Nom",
		Size = UDim2.new(1, 0, 0, NAME_HEIGHT),
	})

	-- the kit's ProgressBar: dark track, 3 px dark border and a light inner
	-- line, the red fill with its gloss strip, the value centred
	local bar: Frame = Gui.make("Frame", {
		Name = "Barre",
		BackgroundColor3 = Color3.fromRGB(20, 6, 10),
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(0, NAME_HEIGHT + GAP),
		Size = UDim2.new(1, 0, 0, BAR_HEIGHT),
		ClipsDescendants = false,
	}, hud)
	Gui.corner(bar, 6)
	Gui.stroke(bar, OUTLINE_RED, 2)
	local inner: Frame = Gui.make("Frame", {
		Name = "Lisere",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, -2, 1, -2),
		Position = UDim2.fromOffset(1, 1),
		ZIndex = 6,
	}, bar)
	Gui.corner(inner, 5)
	Gui.make("UIStroke", { Color = Color3.new(1, 1, 1), Transparency = 0.7, Thickness = 1 }, inner)
	local trail: Frame = Gui.make("Frame", {
		Name = "Trainee",
		BackgroundColor3 = Color3.fromRGB(255, 236, 160),
		BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 2,
	}, bar)
	Gui.corner(trail, 6)
	local fill: Frame = Gui.make("Frame", {
		Name = "Remplissage",
		BackgroundColor3 = Color3.new(1, 1, 1),
		BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 3,
	}, bar)
	Gui.corner(fill, 6)
	Gui.gradient(fill, {
		{ 0, Color3.fromRGB(255, 122, 150) },
		{ 0.45, Color3.fromRGB(245, 15, 34) },
		{ 1, Color3.fromRGB(150, 6, 20) },
	}, 90)
	local gloss: Frame = Gui.make("Frame", {
		Name = "Brillance",
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = 0.72,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(3, 2),
		Size = UDim2.new(1, -6, 0.36, 0),
		ZIndex = 4,
	}, fill)
	Gui.corner(gloss, 4)
	local hpText = Gui.label(bar, {
		Name = "Valeur",
		FontFace = Gui.fontHud,
		TextSize = 13,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextWrapped = false,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 7,
	})
	Gui.textStroke(hpText, 1.8, OUTLINE_RED)

	local heartRow: Frame = Gui.make("Frame", {
		Name = "Vies",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(0, NAME_HEIGHT + GAP + BAR_HEIGHT + GAP),
		Size = UDim2.new(1, 0, 0, HEART_SIZE),
	}, hud)
	local hearts: { ImageLabel } = {}
	local heartAlive: { boolean } = {}

	local function makeHearts(count: number)
		for _, heart in hearts do
			heart:Destroy()
		end
		table.clear(hearts)
		table.clear(heartAlive)
		local gap = 5
		local width = count * HEART_SIZE + (count - 1) * gap
		for i = 1, count do
			hearts[i] = Gui.make("ImageLabel", {
				Name = `Coeur{i}`,
				BackgroundTransparency = 1,
				Image = HEART,
				ScaleType = Enum.ScaleType.Fit,
				Rotation = -8,
				AnchorPoint = Vector2.new(0, 0),
				Position = UDim2.new(0.5, -width / 2 + (i - 1) * (HEART_SIZE + gap), 0, 0),
				Size = UDim2.fromOffset(HEART_SIZE, HEART_SIZE),
			}, heartRow)
			heartAlive[i] = true
		end
	end

	local function setHeart(i: number, alive: boolean, animate: boolean)
		local heart = hearts[i]
		if heart == nil or heartAlive[i] == alive then
			return
		end
		heartAlive[i] = alive
		heart.ImageColor3 = if alive then Color3.new(1, 1, 1) else LOST_HEART
		heart.ImageTransparency = if alive then 0 else 0.25
		if not alive and animate then
			Motion.shake(heart)
		end
	end

	-- The Fight button ---------------------------------------------------------------

	local fightRoot: Frame = Gui.make("Frame", {
		Name = "BossFight",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -96),
		Size = UDim2.fromOffset(FIGHT_SIZE.X, FIGHT_SIZE.Y),
		Visible = false,
		ZIndex = 20,
	}, quais.Root)
	bindScale(trove, Gui.make("UIScale", { Name = "WindowScale" }, fightRoot))
	local fightButton = Gui.button(fightRoot, QuaisText.ui.start, function()
		quais:Request("StartBoss", nil, "StartBoss")
	end, {
		Name = "Combattre",
		Size = UDim2.fromScale(1, 1),
		TextSize = 34,
	}, "cash")
	fightButton.ZIndex = 21
	local fightShown = false
	local canStart = false
	local zone2 = false -- the HUD shows the Sovereign
	local function inArena(): boolean
		local character = Players.LocalPlayer.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if root == nil or not root:IsA("BasePart") then
			return false
		end
		local p = root.Position
		local pos = { x = p.X, y = p.Y, z = p.Z }
		if zone2 then
			return QuaisWorld.inPalaisArena(pos, PALAIS_INSET)
		end
		return QuaisWorld.inArena(pos, QuaisWorldLayout.arena.startInset)
	end
	-- the button follows the character (checked a few times a second) and the
	-- snapshot's canStart
	local function updateFight()
		local show = canStart and inArena()
		if show and not fightShown then
			fightShown = true
			Motion.popOpen(fightRoot)
		elseif not show and fightShown then
			fightShown = false
			fightRoot.Visible = false
		end
	end
	trove:Add(task.spawn(function()
		while true do
			task.wait(0.2)
			updateFight()
		end
	end))

	-- The hit numbers over Ronce -------------------------------------------------

	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	local board: BillboardGui = trove:Add(Gui.make("BillboardGui", {
		Name = "QuaisBossHits",
		ResetOnSpawn = false,
		AlwaysOnTop = true,
		LightInfluence = 0,
		MaxDistance = 220,
		Size = UDim2.fromOffset(320, 200),
		StudsOffsetWorldSpace = Vector3.new(0, 14, 0),
		Enabled = false,
	}, playerGui))
	local hitLayer: Frame = Gui.make("Frame", {
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
	}, board)

	local function showHit(text: string, souverain: boolean)
		local anchor = if souverain
			then Knit.GetController("QuaisSouverainController").Anchor
			else Knit.GetController("QuaisWorldController").BossAnchor
		if anchor == nil or anchor.Parent == nil then
			return
		end
		board.Adornee = anchor
		board.Enabled = true
		local label = Motion.float(
			hitLayer,
			text,
			HIT_COLOR,
			UDim2.new(0.5, math.random(-60, 60), 0.62, math.random(-12, 12)),
			Vector2.new(0.5, 0.5)
		)
		label.TextXAlignment = Enum.TextXAlignment.Center
		label.Size = UDim2.fromOffset(240, 44)
		label.TextSize = 34
		local stroke = label:FindFirstChildOfClass("UIStroke")
		if stroke then
			stroke.Color = Color3.fromRGB(60, 24, 0)
			stroke.Thickness = 3
		end
	end

	trove:Connect(quais.Notices, function(notice: any)
		local text = QuaisView.bossDamage(notice)
		if text then
			showHit(text, notice.id == "souverain")
			Sfx.play("BossHit", 0.6)
		end
	end)

	-- The rebirth key ------------------------------------------------------------

	local keyBadge: Frame = Gui.make("Frame", {
		Name = "CleRebirth",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -12, 0.42, 66),
		Size = UDim2.fromOffset(176, 48),
		Visible = false,
	}, quais.Root)
	local keyScale: UIScale = Gui.make("UIScale", { Name = "WindowScale" }, keyBadge)
	bindScale(trove, keyScale, function(scale: number)
		-- under the money HUD, which scales the same way
		keyBadge.Position = UDim2.new(1, -12, 0.42, math.floor(64 * scale))
	end)
	Gui.make("ImageLabel", {
		Name = "Icone",
		BackgroundTransparency = 1,
		Image = KEY,
		ScaleType = Enum.ScaleType.Fit,
		Rotation = -10,
		Size = UDim2.fromOffset(52, 52),
		Position = UDim2.fromOffset(-4, -4),
		ZIndex = 3,
	}, keyBadge)
	shadowText(keyBadge, QuaisText.boss.key, 20, OUTLINE_GOLD, {
		Name = "Texte",
		Position = UDim2.fromOffset(50, 0),
		Size = UDim2.new(1, -50, 1, 0),
	})

	-- Render ---------------------------------------------------------------------

	local shownActive = false
	local hasKey: boolean? = nil -- nil before the first snapshot
	local keyToken = 0
	local lastFraction = 1

	local function setKey(held: boolean, animate: boolean)
		keyToken += 1
		local token = keyToken
		if not held then
			keyBadge.Visible = false
			return
		end
		if not animate then
			keyBadge.Visible = true
			return
		end
		task.delay(KEY_DELAY, function()
			if token == keyToken then
				Motion.popOpen(keyBadge)
			end
		end)
	end

	local function render(snap: any)
		if snap == nil then
			return
		end
		local zone1 = QuaisView.boss(snap)
		local wasZone2 = zone2
		zone2 = Zone2View.boss2Shown(snap)
		local view: any = if zone2 then Zone2View.boss2(snap) else zone1
		canStart = view.canStart
		updateFight()

		-- the rebirth key is zone 1's (its boss opens the rebirth door)
		if zone1.defeated ~= hasKey then
			setKey(zone1.defeated, hasKey ~= nil)
			hasKey = zone1.defeated
		end
		if wasZone2 ~= zone2 and shownActive then
			setShadowText(title, view.name)
			makeHearts(view.maxLives)
		end

		if view.active and not shownActive then
			shownActive = true
			makeHearts(view.maxLives)
			setShadowText(title, view.name)
			fill.Size = UDim2.fromScale(view.hpFraction, 1)
			trail.Size = fill.Size
			lastFraction = view.hpFraction
			Motion.popOpen(hud)
		elseif not view.active and shownActive then
			shownActive = false
			Motion.popClose(hud)
			task.delay(Motion.CLOSE_TIME, function()
				if not shownActive then
					hud.Visible = false
				end
			end)
		end
		if not view.active then
			return
		end

		Gui.setText(hpText, view.hpText)
		if math.abs(view.hpFraction - lastFraction) > 1e-4 then
			local size = UDim2.fromScale(view.hpFraction, 1)
			TweenService:Create(fill, FILL, { Size = size }):Play()
			if view.hpFraction < lastFraction then
				-- the trail waits, then eats the bite
				task.delay(0.25, function()
					TweenService:Create(trail, TRAIL, { Size = fill.Size }):Play()
				end)
			else
				trail.Size = size
			end
			lastFraction = view.hpFraction
		end
		for i = 1, #hearts do
			setHeart(i, i <= view.lives, true)
		end
	end

	render(quais:GetSnapshot())
	trove:Connect(quais.Changed, render)
end

return QuaisBossController
