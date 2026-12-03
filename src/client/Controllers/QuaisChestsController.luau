--!strict
-- Les Quais, client: the dressing of the Smugglers' Den's chest floor, all
-- of it local to this player (nothing is replicated, nothing is uploaded).
--
--  * The loot board: the screen LootBoard (built by roblox-ui, ui/LootBoard.json)
--    on a BillboardGui over Workspace.Quais.Den.BoardSupport_den, a portrait
--    page that always faces the camera, fixed left of the chest, written from
--    QuaisView.lootBoard: title, "chests broken", ten item rows, money per hit.
--    No progress bar anywhere.
--  * The bonus page: the screen BonusBoard on a BillboardGui over BonusSupport_den,
--    fixed right of the chest, facing the camera too, written from QuaisView.denBonuses (the multipliers of the finds and
--    of the skill tree).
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
--  * The finds: a stack of toasts at the bottom right of the screen, one per
--    item received (name in its rarity colour, +N, xTotal). They come from the
--    rise of each item's count between two snapshots (Core/QuaisFinds), so no
--    find is missed when the chest is broken fast.
-- The server decides everything: this reads the snapshot and never sends.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Knit = require(ReplicatedStorage.Packages.Knit)
local QuaisFinds = require(ReplicatedStorage.Shared.Core.QuaisFinds)
local QuaisStrike = require(ReplicatedStorage.Shared.Core.QuaisStrike)
local QuaisView = require(ReplicatedStorage.Shared.Core.QuaisView)
local QuaisText = require(ReplicatedStorage.Shared.Config.QuaisText)
local Gui = require(script.Parent.Parent.QuaisUi.Gui)
local Screen = require(script.Parent.Parent.QuaisUi.Screen)

local T = QuaisText.ui

local WAIT = 30 -- seconds to wait for the den's parts to replicate
local PAGE_STUDS = Vector2.new(9, 13) -- the two pages' size in the world (boards.den.size)
local PAGE_DISTANCE = 200 -- studs beyond which a page is not drawn
local FACE_SPEED = 10 -- how fast the character turns to the chest
local TOAST_WIDTH = 280
local TOAST_HEIGHT = 36
local TOAST_GAP = 6
local TOAST_MARGIN = 24 -- px from the bottom and right edges
local TOAST_TOUCH_LIFT = 90 -- px more on touch devices (the jump button)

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
	local seen: { [string]: QuaisFinds.Seen }? = nil
	local rig: Rig? = nil
	local failed: { character: Model, retryAt: number }? = nil
	local stopped = false -- the trove was cleaned: nothing may be added any more
	local chest: Chest? = nil
	local sinceImpact = math.huge
	local elapsed = 0

	-- the loot board ---------------------------------------------------------------

	local boardUi: { [string]: TextLabel } = {}
	local rowUi: { { frame: GuiObject, name: TextLabel, state: TextLabel, odds: TextLabel } } = {}
	local strikesPill: GuiObject? = nil
	local lastStrikesText = ""

	-- the support is only what the page is drawn on: never seen, never in the way
	local function hideSupport(support: BasePart)
		support.Transparency = 1
		support.CanCollide = false
		support.CanQuery = false
		support.CanTouch = false
	end

	local function mountBoard(support: BasePart)
		hideSupport(support)
		local page = Screen.mountBillboard("LootBoard", trove, support, PAGE_STUDS, PAGE_DISTANCE)
		if page == nil then
			return
		end
		local function find(name: string): Instance
			local found = page:FindFirstChild(name, true)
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

	-- the bonus page ----------------------------------------------------------

	local bonusUi: { [string]: TextLabel } = {}
	local bonusRows: { { name: TextLabel, value: TextLabel } } = {}

	local function mountBonus(support: BasePart)
		hideSupport(support)
		local page = Screen.mountBillboard("BonusBoard", trove, support, PAGE_STUDS, PAGE_DISTANCE)
		if page == nil then
			return
		end
		local function find(name: string): TextLabel
			local found = page:FindFirstChild(name, true)
			assert(found, `BonusBoard has no {name}`)
			return found :: TextLabel
		end
		for _, name in { "BonusTitle", "FindsHead", "TreeHead" } do
			bonusUi[name] = find(name)
		end
		for i = 1, 7 do
			table.insert(bonusRows, { name = find(`BName{i}`), value = find(`BValue{i}`) })
		end
	end

	local function renderBonus(snap: any)
		local view = QuaisView.denBonuses(snap)
		if view == nil or bonusUi.BonusTitle == nil then
			return
		end
		Gui.setText(bonusUi.BonusTitle, view.title)
		Gui.setText(bonusUi.FindsHead, view.findsTitle)
		Gui.setText(bonusUi.TreeHead, view.treeTitle)
		local rows = {}
		for _, row in view.finds do
			table.insert(rows, row)
		end
		for _, row in view.tree do
			table.insert(rows, row)
		end
		for i, ui in bonusRows do
			local row = rows[i]
			if row then
				Gui.setText(ui.name, row.name)
				Gui.setText(ui.value, row.value)
				ui.value.TextColor3 = if row.active then Gui.colors.gold else Gui.colors.muted
			end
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

	-- the finds, at the bottom right ----------------------------------------------

	type ToastUi = {
		frame: Frame,
		border: UIStroke,
		name: TextLabel,
		count: TextLabel,
		total: TextLabel,
	}
	local stack = QuaisFinds.newStack()
	local toastUi: { [QuaisFinds.Toast]: ToastUi } = {}
	local toastList: Frame? = nil
	local toastScreen: ScreenGui? = nil
	local rowsById: { [string]: any } = {}

	local function ensureToastList(): Frame?
		if toastList then
			return toastList
		end
		local playerGui = player:FindFirstChildOfClass("PlayerGui")
		if playerGui == nil then
			return nil
		end
		local lift = if UserInputService.TouchEnabled then TOAST_TOUCH_LIFT else 0
		local screen = Gui.make("ScreenGui", {
			Name = "QuaisFinds",
			ResetOnSpawn = false,
			IgnoreGuiInset = true,
			DisplayOrder = 6,
			ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		}, playerGui)
		trove:Add(screen)
		toastScreen = screen
		-- the stack grows upward: the newest at the bottom, the oldest above
		local list = Gui.make("Frame", {
			Name = "Finds",
			BackgroundTransparency = 1,
			AnchorPoint = Vector2.new(1, 1),
			Position = UDim2.new(1, -TOAST_MARGIN, 1, -(TOAST_MARGIN + lift)),
			Size = UDim2.fromOffset(
				TOAST_WIDTH,
				QuaisFinds.MAX_TOASTS * (TOAST_HEIGHT + TOAST_GAP)
			),
		}, screen)
		local layout = Gui.listLayout(list, TOAST_GAP)
		layout.VerticalAlignment = Enum.VerticalAlignment.Bottom
		layout.HorizontalAlignment = Enum.HorizontalAlignment.Right
		layout.SortOrder = Enum.SortOrder.LayoutOrder
		toastList = list
		return list
	end

	local function buildToast(list: Frame): ToastUi
		local frame: Frame = Gui.make("Frame", {
			Name = "FindToast",
			BackgroundColor3 = Gui.colors.body,
			BackgroundTransparency = Gui.GLASS,
			BorderSizePixel = 0,
			Size = UDim2.fromOffset(TOAST_WIDTH, TOAST_HEIGHT),
		}, list)
		Gui.corner(frame, 8)
		local border = Gui.stroke(frame, Gui.colors.edge, 2)
		local name = Gui.label(frame, {
			Name = "Name",
			Position = UDim2.fromOffset(10, 0),
			Size = UDim2.new(1, -136, 1, 0),
			TextSize = 20,
			TextWrapped = false,
			TextTruncate = Enum.TextTruncate.AtEnd,
		})
		local count = Gui.label(frame, {
			Name = "Count",
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -64, 0.5, 0),
			Size = UDim2.fromOffset(56, TOAST_HEIGHT),
			TextSize = 22,
			TextWrapped = false,
			TextXAlignment = Enum.TextXAlignment.Right,
			TextColor3 = Gui.colors.gold,
		})
		local total = Gui.label(frame, {
			Name = "Total",
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -10, 0.5, 0),
			Size = UDim2.fromOffset(52, TOAST_HEIGHT),
			TextSize = 18,
			TextWrapped = false,
			TextXAlignment = Enum.TextXAlignment.Right,
			TextColor3 = Gui.colors.muted,
		})
		return { frame = frame, border = border, name = name, count = count, total = total }
	end

	-- every toast of the stack on screen, in order, with its fade
	local function renderToasts(now: number)
		local list = ensureToastList()
		if list == nil then
			return
		end
		local live: { [QuaisFinds.Toast]: boolean } = {}
		for index, toast in stack.toasts do
			live[toast] = true
			local ui = toastUi[toast]
			if ui == nil then
				ui = buildToast(list)
				toastUi[toast] = ui
			end
			local row = rowsById[toast.id]
			local name = if row then row.name else toast.id
			local color = if row
				then Color3.fromRGB(row.color.r, row.color.g, row.color.b)
				else Gui.colors.text
			if toast.shiny then
				name = string.format(T.chests.shinyFind, name)
				color = Gui.colors.gold
			end
			ui.frame.LayoutOrder = index
			ui.name.Text = name
			ui.name.TextColor3 = color
			ui.border.Color = color
			ui.count.Text = if toast.n >= 1 then string.format(T.chests.findCount, toast.n) else ""
			ui.total.Text = string.format(T.chests.findTotal, toast.count)
			local fade = 1 - QuaisFinds.alpha(toast, now)
			ui.frame.BackgroundTransparency = Gui.GLASS + (1 - Gui.GLASS) * fade
			ui.border.Transparency = fade
			for _, label in { ui.name, ui.count, ui.total } do
				label.TextTransparency = fade
				local stroke = label:FindFirstChild("TextStroke")
				if stroke and stroke:IsA("UIStroke") then
					stroke.Transparency = fade
				end
			end
		end
		for toast, ui in toastUi do
			if not live[toast] then
				ui.frame:Destroy()
				toastUi[toast] = nil
			end
		end
	end

	local function stepToasts()
		-- the tree window covers the same corner: the toasts wait behind it
		local screen = toastScreen
		if screen then
			screen.Enabled = not Knit.GetController("QuaisTreeController"):IsOpen()
		end
		if #stack.toasts == 0 then
			return
		end
		local now = os.clock()
		QuaisFinds.step(stack, now)
		renderToasts(now)
	end

	local function showFinds(finds: { QuaisFinds.Find })
		local now = os.clock()
		for _, find in finds do
			local before = #stack.toasts
			local toast = QuaisFinds.push(stack, find, now)
			local merged = #stack.toasts == before and toastUi[toast] ~= nil
			renderToasts(now)
			local ui = toastUi[toast]
			if merged and ui then
				Gui.proc(ui.frame)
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
		moveChest()
		stepToasts()
	end)
	-- The arm is posed after the engine's animation step, which writes the
	-- joints' Transform at every frame (the Animate script), and before the
	-- physics step, which is what moves the arm: PreSimulation is that moment.
	-- RenderStepped is before the animation (the pose is overwritten) and
	-- Heartbeat after the physics (measured in Play: the Transform is written
	-- but the hand never moves).
	trove:Connect(RunService.PreSimulation, function(dt: number)
		stepHammer(dt)
	end)
	trove:Add(releaseRig)
	trove:Add(function()
		stopped = true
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
		-- every rise of an item's count is a find; the first snapshot only learns
		local board = QuaisView.lootBoard(snap)
		if board then
			table.clear(rowsById)
			for _, row in board.rows do
				rowsById[row.id] = row
			end
		end
		local finds, nextSeen = QuaisFinds.diff(seen, den.items)
		seen = nextSeen
		if #finds > 0 then
			showFinds(finds)
		end
		renderBoard(snap)
		renderBonus(snap)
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
			mountBoard(support)
		else
			warn("[Quais] the loot board's support is missing")
		end
		local bonusSupport = den:WaitForChild("BonusSupport_den", WAIT)
		if stopped then
			return
		end
		if bonusSupport and bonusSupport:IsA("BasePart") then
			mountBonus(bonusSupport)
		else
			warn("[Quais] the bonus page's support is missing")
		end
		local current = quais:GetSnapshot()
		renderBoard(current)
		renderBonus(current)
	end)

	onSnapshot(quais:GetSnapshot())
	trove:Connect(quais.Changed, onSnapshot)
end

return QuaisChestsController
