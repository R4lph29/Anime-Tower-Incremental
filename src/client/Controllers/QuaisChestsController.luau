--!strict
-- Les Quais, client: the dressing of the Smugglers' Den's chest floor, all
-- of it local to this player (nothing is replicated, nothing is uploaded).
--
--  * The loot board: the screen LootBoard (built by roblox-ui, ui/LootBoard.json)
--    on a SurfaceGui of Workspace.Quais.Den.BoardSupport_den, written from
--    QuaisView.lootBoard: title, "chests broken", ten item rows, money per hit.
--    No progress bar anywhere.
--  * The Smuggler's Chest: built from simple Parts, floating and slowly turning
--    over Workspace.Quais.Den.ChestAnchor. At each impact it shakes and
--    throws sparks.
--  * The hammer: while `snap.smugglersDen.striking` the character swings a
--    hammer prop (two Parts welded to the right hand) in a loop of one strike
--    period, in three beats, wind-up, strike, recover, by turning the right
--    shoulder and elbow. The timing is Core/QuaisStrike: the loop runs free
--    and is nudged by the server's strike counter so that its impact is the
--    moment a strike counts. `Hammer` below is the placeholder a real
--    animation can replace: it is the only code that touches the arm.
--  * The find: at each new `lastFinds.seq` the item pops out of the chest and
--    flies up to the board, its name in the colour of its rarity.
-- The server decides everything: this reads the snapshot and never sends.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Knit = require(ReplicatedStorage.Packages.Knit)
local QuaisStrike = require(ReplicatedStorage.Shared.Core.QuaisStrike)
local QuaisView = require(ReplicatedStorage.Shared.Core.QuaisView)
local QuaisText = require(ReplicatedStorage.Shared.Config.QuaisText)
local Gui = require(script.Parent.Parent.QuaisUi.Gui)
local Screen = require(script.Parent.Parent.QuaisUi.Screen)

local T = QuaisText.ui

local WAIT = 30 -- seconds to wait for the den's parts to replicate
local FACE_SPEED = 10 -- how fast the character turns to the chest

local QuaisChestsController = Knit.CreateController({
	Name = "QuaisChestsController",
})

local function part(
	parent: Instance,
	name: string,
	size: Vector3,
	color: Color3,
	material: Enum.Material
): Part
	return Gui.make("Part", {
		Name = name,
		Size = size,
		Color = color,
		Material = material,
		Anchored = true,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
		TopSurface = Enum.SurfaceType.Smooth,
		BottomSurface = Enum.SurfaceType.Smooth,
	}, parent)
end

-- The hammer -----------------------------------------------------------------------

-- What the character carries while it strikes: the two Parts of the prop and
-- the two joints that swing it, with the C0 they had.
-- Two joint systems exist. A Motor6D is posed through its C0 (saved, restored).
-- An AnimationConstraint's C0 is read only from scripts: it is posed through
-- Transform, a rotation applied on top of C0/C1 (Studio's R15 uses these).
type Joint = Motor6D | AnimationConstraint

local function isJoint(inst: Instance): boolean
	return inst:IsA("Motor6D") or inst:IsA("AnimationConstraint")
end

local function savedC0(joint: Joint): CFrame
	if joint:IsA("Motor6D") then
		return joint.C0
	end
	return CFrame.new()
end

-- `angle` radians about the joint's X axis; `base` is the saved C0 (Motor6D).
local function setAngle(joint: Joint, base: CFrame, angle: number)
	if joint:IsA("Motor6D") then
		joint.C0 = base * CFrame.Angles(angle, 0, 0)
	else
		joint.Transform = CFrame.Angles(angle, 0, 0)
	end
end

local function resetJoint(joint: Joint, base: CFrame)
	if joint:IsA("Motor6D") then
		joint.C0 = base
	else
		joint.Transform = CFrame.new()
	end
end

type Rig = {
	character: Model,
	humanoid: Humanoid?,
	root: BasePart?,
	autoRotate: boolean,
	shoulder: Joint,
	elbow: Joint?,
	shoulderC0: CFrame,
	elbowC0: CFrame,
	props: Folder,
}

local Hammer = {}

local HANDLE_LENGTH = 2.4
local HEAD_SIZE = Vector3.new(1.7, 0.95, 0.95)

local function weldProp(hand: BasePart, prop: Part, offset: CFrame)
	prop.Anchored = false
	prop.Massless = true
	local weld = Instance.new("Weld")
	weld.Part0 = hand
	weld.Part1 = prop
	weld.C0 = offset
	weld.Parent = prop
end

--- The hammer prop on the right hand of `character`, or nil when the character
--- is not an R15 rig that can swing it.
function Hammer.attach(character: Model): Rig?
	local hand = character:FindFirstChild("RightHand")
	local upper = character:FindFirstChild("RightUpperArm")
	local lower = character:FindFirstChild("RightLowerArm")
	local shoulder = if upper then upper:FindFirstChild("RightShoulder") else nil
	local elbow = if lower then lower:FindFirstChild("RightElbow") else nil
	if hand == nil or not hand:IsA("BasePart") or shoulder == nil or not isJoint(shoulder) then
		return nil
	end
	local props = Instance.new("Folder")
	props.Name = "QuaisHammer"
	-- the handle goes on along the arm, from the fist; the head is a block
	-- across its end
	local handle = part(
		props,
		"Handle",
		Vector3.new(0.34, HANDLE_LENGTH, 0.34),
		Color3.fromRGB(122, 78, 42),
		Enum.Material.Wood
	)
	local head = part(props, "Head", HEAD_SIZE, Color3.fromRGB(120, 126, 138), Enum.Material.Metal)
	local band = part(
		props,
		"Band",
		Vector3.new(0.4, 0.5, 0.4),
		Color3.fromRGB(70, 74, 84),
		Enum.Material.Metal
	)
	weldProp(hand, handle, CFrame.new(0, -0.5 * HANDLE_LENGTH + 0.2, 0))
	weldProp(hand, head, CFrame.new(0, -HANDLE_LENGTH + 0.1, 0))
	weldProp(hand, band, CFrame.new(0, -HANDLE_LENGTH + 0.9, 0))
	props.Parent = character

	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local rootPart = character:FindFirstChild("HumanoidRootPart")
	local rig: Rig = {
		character = character,
		humanoid = humanoid,
		root = if rootPart and rootPart:IsA("BasePart") then rootPart else nil,
		autoRotate = if humanoid then humanoid.AutoRotate else true,
		shoulder = shoulder :: Joint,
		elbow = if elbow and isJoint(elbow) then elbow :: Joint else nil,
		shoulderC0 = savedC0(shoulder :: Joint),
		elbowC0 = if elbow and isJoint(elbow) then savedC0(elbow :: Joint) else CFrame.new(),
		props = props,
	}
	if humanoid then
		humanoid.AutoRotate = false
	end
	return rig
end

--- Puts the right arm in `pose` (radians about the joints' X axis).
function Hammer.pose(rig: Rig, pose: QuaisStrike.Pose)
	setAngle(rig.shoulder, rig.shoulderC0, pose.shoulder)
	if rig.elbow then
		setAngle(rig.elbow, rig.elbowC0, pose.elbow)
	end
end

--- Turns the character to face `target` (a world position), at `dt`.
function Hammer.face(rig: Rig, target: Vector3, dt: number)
	local root = rig.root
	if root == nil or root.Parent == nil then
		return
	end
	local from = root.Position
	local flat = Vector3.new(target.X, from.Y, target.Z)
	if (flat - from).Magnitude < 0.5 then
		return
	end
	root.CFrame = root.CFrame:Lerp(CFrame.lookAt(from, flat), math.min(1, dt * FACE_SPEED))
end

--- Gives the arm back and removes the prop.
function Hammer.detach(rig: Rig)
	if rig.shoulder.Parent then
		resetJoint(rig.shoulder, rig.shoulderC0)
	end
	if rig.elbow and rig.elbow.Parent then
		resetJoint(rig.elbow, rig.elbowC0)
	end
	if rig.humanoid and rig.humanoid.Parent then
		rig.humanoid.AutoRotate = rig.autoRotate
	end
	rig.props:Destroy()
end

-- The chest ------------------------------------------------------------------------

type Chest = {
	model: Model,
	sparks: ParticleEmitter,
	base: Vector3,
}

local function buildChest(parent: Instance, base: Vector3): Chest
	local model = Instance.new("Model")
	model.Name = "SmugglersChest"
	local wood = Color3.fromRGB(128, 82, 44)
	local woodLight = Color3.fromRGB(150, 98, 54)
	local iron = Color3.fromRGB(58, 62, 74)
	local body = part(model, "Body", Vector3.new(3.2, 1.5, 2.2), wood, Enum.Material.WoodPlanks)
	local lid = part(model, "Lid", Vector3.new(3.4, 0.85, 2.4), woodLight, Enum.Material.WoodPlanks)
	local bandA = part(model, "BandA", Vector3.new(0.42, 2.5, 2.5), iron, Enum.Material.Metal)
	local bandB = part(model, "BandB", Vector3.new(0.42, 2.5, 2.5), iron, Enum.Material.Metal)
	local lock = part(
		model,
		"Lock",
		Vector3.new(0.6, 0.75, 0.3),
		Color3.fromRGB(255, 200, 70),
		Enum.Material.Metal
	)
	local keyhole = part(
		model,
		"Keyhole",
		Vector3.new(0.14, 0.28, 0.32),
		Color3.fromRGB(30, 26, 20),
		Enum.Material.SmoothPlastic
	)
	local sparks = part(
		model,
		"Sparks",
		Vector3.new(0.4, 0.4, 0.4),
		Color3.new(1, 1, 1),
		Enum.Material.SmoothPlastic
	)
	sparks.Transparency = 1
	-- the whole turns about the anchor (the chest's centre), not the body's
	model.WorldPivot = CFrame.new(base)

	-- everything is placed once, relative to the body; the whole is moved by
	-- PivotTo at each frame
	local origin = CFrame.new(base)
	body.CFrame = origin * CFrame.new(0, -0.45, 0)
	lid.CFrame = origin * CFrame.new(0, 0.7, 0)
	bandA.CFrame = origin * CFrame.new(-1.0, 0.1, 0)
	bandB.CFrame = origin * CFrame.new(1.0, 0.1, 0)
	lock.CFrame = origin * CFrame.new(0, 0.3, -1.2)
	keyhole.CFrame = origin * CFrame.new(0, 0.25, -1.36)
	sparks.CFrame = origin * CFrame.new(0, 0.3, -1.1)

	local emitter = Gui.make("ParticleEmitter", {
		Name = "Sparks",
		Texture = "rbxasset://textures/particles/sparkles_main.dds",
		Rate = 0,
		Lifetime = NumberRange.new(0.35, 0.7),
		Speed = NumberRange.new(12, 24),
		SpreadAngle = Vector2.new(180, 180),
		Acceleration = Vector3.new(0, -28, 0),
		Drag = 2,
		LightEmission = 1,
		Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.5),
			NumberSequenceKeypoint.new(1, 0),
		}),
		Color = ColorSequence.new(Color3.fromRGB(255, 232, 120), Color3.fromRGB(255, 130, 30)),
	}, sparks)
	Gui.make("PointLight", {
		Color = Color3.fromRGB(255, 190, 90),
		Brightness = 1.2,
		Range = 14,
	}, body)

	-- the name over it
	local tag = Gui.make("BillboardGui", {
		Name = "Name",
		Adornee = body,
		Size = UDim2.fromOffset(240, 36),
		StudsOffsetWorldSpace = Vector3.new(0, 2.4, 0),
		AlwaysOnTop = false,
		MaxDistance = 70,
		LightInfluence = 0,
	}, model)
	Gui.label(tag, {
		Size = UDim2.fromScale(1, 1),
		Text = T.chests.chest,
		TextSize = 22,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextColor3 = Gui.colors.gold,
	})

	model.Parent = parent
	return { model = model, sparks = emitter, base = base }
end

-- the loop ---------------------------------------------------------------------------

function QuaisChestsController:KnitStart()
	local quais = Knit.GetController("QuaisController")
	local trove = quais.Trove
	local player = Players.LocalPlayer

	local clock = QuaisStrike.newClock()
	local striking = false
	local period = 1
	local lastStrikes: number? = nil
	local lastSeq: number? = nil
	local rig: Rig? = nil
	local failed: { character: Model, retryAt: number }? = nil
	local stopped = false -- the trove was cleaned: nothing may be added any more
	local chest: Chest? = nil
	local boardPart: BasePart? = nil
	local sinceImpact = math.huge
	local elapsed = 0

	-- the loot board ---------------------------------------------------------------

	local boardUi: { [string]: TextLabel } = {}
	local rowUi: { { frame: GuiObject, name: TextLabel, state: TextLabel, odds: TextLabel } } = {}
	local strikesPill: GuiObject? = nil
	local lastStrikesText = ""

	local function mountBoard(support: BasePart)
		local surface = Screen.mountSurface("LootBoard", trove, support, Enum.NormalId.Front)
		if surface == nil then
			return
		end
		local function find(name: string): Instance
			local found = surface:FindFirstChild(name, true)
			assert(found, `LootBoard has no {name}`)
			return found
		end
		for _, name in { "LootTitle", "Strikes", "MoneyPerHit" } do
			boardUi[name] = find(name) :: TextLabel
		end
		strikesPill = find("StrikesPill") :: GuiObject
		for i = 1, 10 do
			table.insert(rowUi, {
				frame = find(`Row{i}`) :: GuiObject,
				name = find(`Name{i}`) :: TextLabel,
				state = find(`State{i}`) :: TextLabel,
				odds = find(`Odds{i}`) :: TextLabel,
			})
		end
	end

	local function renderBoard(snap: any)
		local board = QuaisView.lootBoard(snap)
		if board == nil or boardUi.LootTitle == nil then
			return
		end
		Gui.setText(boardUi.LootTitle, board.title)
		Gui.setText(boardUi.Strikes, board.strikes)
		Gui.setText(boardUi.MoneyPerHit, board.moneyPerStrike)
		if board.strikes ~= lastStrikesText then
			if lastStrikesText ~= "" and strikesPill then
				Gui.proc(strikesPill)
			end
			lastStrikesText = board.strikes
		end
		for i, ui in rowUi do
			local row = board.rows[i]
			ui.frame.Visible = row ~= nil
			if row then
				Gui.setText(ui.name, row.name)
				Gui.setText(ui.state, row.state)
				Gui.setText(ui.odds, row.odds)
				ui.name.TextColor3 = Color3.fromRGB(row.color.r, row.color.g, row.color.b)
				ui.state.TextColor3 = if row.maxed
					then Color3.fromRGB(150, 240, 72)
					else Gui.colors.gold
			end
		end
	end

	-- the finds that pop out -----------------------------------------------------

	type Pop = { part: Part, label: TextLabel, age: number, from: Vector3, to: Vector3 }
	local pops: { Pop } = {}

	local function startPop(snap: any, find: any)
		local current = chest
		local support = boardPart
		if current == nil or support == nil then
			return
		end
		local board = QuaisView.lootBoard(snap)
		local color = Color3.new(1, 1, 1)
		local name = tostring(find.id)
		if board then
			for _, row in board.rows do
				if row.id == find.id then
					color = Color3.fromRGB(row.color.r, row.color.g, row.color.b)
					name = row.name
				end
			end
		end
		local shiny = find.shiny == true
		if shiny then
			name = string.format(T.chests.shinyFind, name)
			color = Gui.colors.gold
		end
		local orb = part(
			current.model.Parent :: Instance,
			"Find",
			Vector3.new(0.9, 0.9, 0.9) * (if shiny then 1.5 else 1),
			color,
			Enum.Material.Neon
		)
		orb.Shape = Enum.PartType.Ball
		orb.CFrame = CFrame.new(current.base)
		local tag = Gui.make("BillboardGui", {
			Adornee = orb,
			Size = UDim2.fromOffset(300, 40),
			StudsOffsetWorldSpace = Vector3.new(0, 1.7, 0),
			AlwaysOnTop = true,
			LightInfluence = 0,
		}, orb)
		local label = Gui.label(tag, {
			Size = UDim2.fromScale(1, 1),
			Text = name,
			TextSize = 26,
			TextXAlignment = Enum.TextXAlignment.Center,
			TextColor3 = color,
		})
		table.insert(pops, {
			part = orb,
			label = label,
			age = 0,
			from = current.base,
			to = support.Position + support.CFrame.LookVector * 0.8,
		})
	end

	local function stepPops(dt: number)
		for i = #pops, 1, -1 do
			local pop = pops[i]
			pop.age += dt
			local state = QuaisStrike.pop(pop.age)
			if state.done then
				pop.part:Destroy()
				table.remove(pops, i)
			else
				local up = pop.from + Vector3.new(0, 3.2 * state.rise, 0)
				pop.part.Position = up:Lerp(pop.to, state.travel)
				pop.part.Transparency = 1 - state.alpha
				pop.label.TextTransparency = 1 - state.alpha
			end
		end
	end

	-- the impact and the chest's motion ------------------------------------------

	local function impact()
		sinceImpact = 0
		if chest then
			chest.sparks:Emit(18)
		end
	end

	local function moveChest()
		local current = chest
		if current == nil then
			return
		end
		local motion = QuaisStrike.chestMotion(elapsed, sinceImpact)
		-- PivotTo is absolute: the model's pivot is the anchor, so the chest
		-- stays on it and turns about its own centre
		current.model:PivotTo(
			CFrame.new(current.base + Vector3.new(motion.x, motion.y, motion.z))
				* CFrame.Angles(0, motion.yaw, motion.roll)
		)
	end

	-- the hammer, once a frame -------------------------------------------------

	local function releaseRig()
		if rig then
			Hammer.detach(rig)
			rig = nil
		end
	end

	local function stepHammer(dt: number)
		local crossed = QuaisStrike.step(clock, dt, period, striking)
		if not clock.active then
			releaseRig()
			return
		end
		local character = player.Character
		if rig and rig.character ~= character then
			rig = nil -- the old character is gone with its prop
		end
		if rig == nil and character then
			-- a character that cannot swing is not tried again at every frame:
			-- an R6 never, an R15 that is still loading once a second
			local now = os.clock()
			if failed == nil or failed.character ~= character or now >= failed.retryAt then
				rig = Hammer.attach(character)
				if rig == nil then
					local humanoid = character:FindFirstChildOfClass("Humanoid")
					local r6 = humanoid ~= nil and humanoid.RigType == Enum.HumanoidRigType.R6
					if failed == nil or failed.character ~= character then
						warn("[Quais] this character has no R15 right arm: no hammer swing")
					end
					failed = { character = character, retryAt = if r6 then math.huge else now + 1 }
				else
					failed = nil
				end
			end
		end
		local current = rig
		if current then
			Hammer.pose(current, QuaisStrike.pose(clock.phase))
			if chest then
				Hammer.face(current, chest.base, dt)
			end
		end
		if crossed then
			impact()
		end
	end

	trove:Connect(RunService.RenderStepped, function(dt: number)
		elapsed += dt
		sinceImpact += dt
		stepHammer(dt)
		moveChest()
		stepPops(dt)
	end)
	trove:Add(releaseRig)
	trove:Add(function()
		stopped = true
		for _, pop in pops do
			pop.part:Destroy()
		end
		table.clear(pops)
		if chest then
			chest.model:Destroy()
		end
	end)

	-- the snapshot ---------------------------------------------------------------

	local function onSnapshot(snap: any)
		if type(snap) ~= "table" or type(snap.smugglersDen) ~= "table" then
			return
		end
		local den = snap.smugglersDen
		striking = den.striking == true
		period = QuaisStrike.period(snap)
		local strikes = if type(den.strikes) == "number" then den.strikes else 0
		if lastStrikes ~= nil and strikes > lastStrikes then
			QuaisStrike.serverStrike(clock)
		end
		lastStrikes = strikes
		local find = den.lastFinds
		if type(find) == "table" and type(find.seq) == "number" then
			-- the first snapshot only learns the sequence: no effect for a find of before
			if lastSeq ~= nil and find.seq ~= lastSeq then
				startPop(snap, find)
			end
			lastSeq = find.seq
		elseif lastSeq == nil then
			lastSeq = 0
		end
		renderBoard(snap)
	end

	-- the den's parts, waited for off the main path ------------------------------

	task.spawn(function()
		local quaisFolder = Workspace:WaitForChild("Quais", WAIT)
		local den = if quaisFolder then quaisFolder:WaitForChild("Den", WAIT) else nil
		if den == nil then
			warn("[Quais] Workspace.Quais.Den is missing: no chest, no loot board")
			return
		end
		local anchor = den:WaitForChild("ChestAnchor", WAIT)
		if stopped then
			return
		end
		if anchor and anchor:IsA("BasePart") then
			chest = buildChest(den, anchor.Position)
		else
			warn("[Quais] the chest anchor is missing")
		end
		local support = den:WaitForChild("BoardSupport_den", WAIT)
		if stopped then
			return
		end
		if support and support:IsA("BasePart") then
			boardPart = support
			mountBoard(support)
		else
			warn("[Quais] the loot board's support is missing")
		end
		renderBoard(quais:GetSnapshot())
	end)

	onSnapshot(quais:GetSnapshot())
	trove:Connect(quais.Changed, onSnapshot)
end

return QuaisChestsController
