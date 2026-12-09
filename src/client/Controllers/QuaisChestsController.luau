--!strict
-- Les Quais, client: the dressing of the Smugglers' Den's chest floor, all
-- of it local to this player (nothing is replicated, nothing is uploaded).
--
--  * The loot board: the screen LootBoard (built by roblox-ui, ui/LootBoard.json)
--    on a SurfaceGui on the Front face of Workspace.Quais.Den.BoardSupport_den,
--    a small portrait page floating over the strike square's back-left corner,
--    square with the floor tiles and facing the doorway (rules 86 and 101:
--    QuaisWorldLayout.boards.den), written from QuaisView.lootBoard: title,
--    "chests broken", ten item rows, money per hit. No progress bar anywhere.
--  * The bonus page: the screen BonusBoard on a SurfaceGui on BonusSupport_den,
--    over the back-right corner, facing the doorway too, written from
--    QuaisView.denBonuses (the multipliers of the finds and of the upgrade
--    tree). The pages no longer turn to the camera: a billboard cannot stay
--    square with the tiles. The square lies in front of both, so a player
--    anywhere on it reads them. The room's three upgrades are on its wall
--    board (QuaisPanelController, Sign_den).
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
--
-- Zone 2 (Helion Sands) has two more chest rooms, the same way: the sables
-- (landing 99) and the profonds (landing 154), each with its LootBoard page on
-- Workspace.Quais.Zone2.BoardSupport_<room> (Zone2View.lootBoard: the finds'
-- bonuses in place of the money per hit), its floating chest over
-- ChestAnchor_<room>, its finds in the same feed. The snapshot has no
-- "striking" flag there: a rise of the room's strike counter while the
-- player stands in that room is a strike (the hammer swings for a moment).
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
local QuaisTuning = require(ReplicatedStorage.Shared.Config.QuaisTuning)
local Zone2Tuning = require(ReplicatedStorage.Shared.Config.Zone2Tuning)
local Zone2View = require(ReplicatedStorage.Shared.Core.Zone2View)
local Gui = require(script.Parent.Parent.QuaisUi.Gui)
local Screen = require(script.Parent.Parent.QuaisUi.Screen)
local Sfx = require(script.Parent.Parent.QuaisUi.Sfx)

local T = QuaisText.ui

local WAIT = 30 -- seconds to wait for the den's parts to replicate
local PAGE_DISTANCE = 140 -- studs beyond which a page is not drawn
local FACE_SPEED = 10 -- how fast the character turns to the chest
local TOAST_WIDTH = 560
local TOAST_HEIGHT = 36
local TOAST_GAP = 0
local TOAST_MARGIN = 24 -- px from the bottom and right edges
local TOAST_TOUCH_LIFT = 90 -- px more on touch devices (the jump button)
local BOOST_CLEARANCE = QuaisTuning.ServerBoost.hudClearance -- px kept for the boost button
-- a zone 2 room strikes for this many strike periods after its counter last rose
local ZONE2_STRIKE_HOLD = 2.5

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

local function buildChest(parent: Instance, base: Vector3, title: string?, glow: Color3?): Chest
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
		Color = if glow
			then ColorSequence.new(glow:Lerp(Color3.new(1, 1, 1), 0.5), glow)
			else ColorSequence.new(Color3.fromRGB(255, 232, 120), Color3.fromRGB(255, 130, 30)),
	}, sparks)
	Gui.make("PointLight", {
		Color = glow or Color3.fromRGB(255, 190, 90),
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
		Text = title or T.chests.chest,
		TextSize = 22,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextColor3 = Gui.colors.gold,
	})

	model.Parent = parent
	return { model = model, sparks = emitter, base = base }
end

-- the loop ---------------------------------------------------------------------------

local showLine: ((id: string, text: string, color: Color3) -> ())? = nil

--- A line in the finds feed at the bottom right that is not a chest item (the
--- title an auto roll won): `id` merges repeats, `text` is shown as it is.
function QuaisChestsController:ShowLine(id: string, text: string, color: Color3)
	if showLine then
		showLine(id, text, color)
	end
end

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

	-- one LootBoard page per chest room: "den", "sables", "profonds"
	type BoardUi = {
		labels: { [string]: TextLabel },
		rows: { { frame: GuiObject, name: TextLabel, state: TextLabel, odds: TextLabel } },
		pill: GuiObject?,
		lastStrikes: string,
	}
	local boards: { [string]: BoardUi } = {}
	-- zone 2's floating chests, by room
	local zone2Chests: { [string]: Chest } = {}
	local currentRoom: string? = nil

	-- the support is only what the page is drawn on: never seen, never in the way
	local function hideSupport(support: BasePart)
		support.Transparency = 1
		support.CanCollide = false
		support.CanQuery = false
		support.CanTouch = false
	end

	local function mountBoard(support: BasePart, key: string)
		hideSupport(support)
		-- one SurfaceGui per room: the den keeps its old name
		local own = if key == "den" then "LootBoard" else `LootBoard_{key}`
		local page = Screen.mountSurface("LootBoard", trove, support, Enum.NormalId.Front, own)
		if page == nil then
			return
		end
		page.MaxDistance = PAGE_DISTANCE
		local function find(name: string): Instance
			local found = page:FindFirstChild(name, true)
			assert(found, `LootBoard has no {name}`)
			return found
		end
		local ui: BoardUi = { labels = {}, rows = {}, pill = nil, lastStrikes = "" }
		boards[key] = ui
		for _, name in { "LootTitle", "Strikes", "MoneyPerHit" } do
			ui.labels[name] = find(name) :: TextLabel
		end
		ui.pill = find("StrikesPill") :: GuiObject
		for i = 1, 10 do
			table.insert(ui.rows, {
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
		local page = Screen.mountSurface("BonusBoard", trove, support, Enum.NormalId.Front)
		if page == nil then
			return
		end
		page.MaxDistance = PAGE_DISTANCE
		local function find(name: string): TextLabel
			local found = page:FindFirstChild(name, true)
			assert(found, `BonusBoard has no {name}`)
			return found :: TextLabel
		end
		for _, name in { "BonusTitle", "FindsHead", "TreeHead", "BFooter" } do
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
		Gui.setText(bonusUi.BFooter, view.footer)
		bonusUi.BFooter.TextColor3 = Gui.colors.muted
		local rows = {}
		for _, row in view.finds do
			table.insert(rows, row)
		end
		for _, row in view.tree do
			table.insert(rows, row)
		end
		for i, ui in bonusRows do
			local row = rows[i]
			ui.name.Visible = row ~= nil
			ui.value.Visible = row ~= nil
			if row then
				Gui.setText(ui.name, row.name)
				Gui.setText(ui.value, row.value)
				ui.value.TextColor3 = if row.active then Gui.colors.gold else Gui.colors.muted
			end
		end
	end

	-- one page: its title, strikes, rows and footer (the den's money per hit,
	-- a zone 2 room's bonuses)
	local function drawBoard(
		key: string,
		board: { title: string, strikes: string, rows: { any } },
		footer: string,
		footerColor: Color3
	)
		local page = boards[key]
		if page == nil then
			return
		end
		Gui.setText(page.labels.LootTitle, board.title)
		Gui.setText(page.labels.Strikes, board.strikes)
		Gui.setText(page.labels.MoneyPerHit, footer)
		page.labels.MoneyPerHit.TextColor3 = footerColor
		if board.strikes ~= page.lastStrikes then
			if page.lastStrikes ~= "" and page.pill then
				Gui.proc(page.pill)
			end
			page.lastStrikes = board.strikes
		end
		for i, ui in page.rows do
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

	local function renderBoard(snap: any)
		local board = QuaisView.lootBoard(snap)
		if board then
			drawBoard("den", board, board.moneyPerStrike, Gui.colors.pill) -- the big green footer
		end
		for _, room in Zone2View.CHEST_ROOMS do
			local view = Zone2View.lootBoard(snap, room)
			if view then
				drawBoard(
					room,
					view,
					view.footer,
					if view.footerActive then Gui.colors.pill else Gui.colors.muted
				)
			end
		end
	end

	-- the finds, at the bottom right ----------------------------------------------

	type ToastUi = { line: TextLabel }
	local stack = QuaisFinds.newStack()
	-- feed lines that are not chest items (a title won by auto roll), by id
	local extraLines: { [string]: { text: string, color: Color3 } } = {}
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
			-- above the server boost button of the bottom right corner (rule 107)
			Position = UDim2.new(1, -TOAST_MARGIN, 1, -(TOAST_MARGIN + lift + BOOST_CLEARANCE)),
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

	-- one line of the feed: "Name x1.55K", big, heavy, outlined, no box, in the
	-- colour of its rarity; a small gold "+N" follows while a burst merges
	local function buildToast(list: Frame): ToastUi
		local line = Gui.label(list, {
			Name = "FindLine",
			Size = UDim2.new(1, 0, 0, TOAST_HEIGHT),
			TextSize = 30,
			TextWrapped = false,
			RichText = true,
			TextXAlignment = Enum.TextXAlignment.Right,
		})
		Gui.textStroke(line, 3.5)
		return { line = line }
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
			local extra = extraLines[toast.id]
			local name = if row then row.name else toast.id
			local color = if row
				then Color3.fromRGB(row.color.r, row.color.g, row.color.b)
				else Gui.colors.text
			if toast.shiny then
				name = string.format(T.chests.shinyFind, name)
				color = Gui.colors.gold
			end
			local text = string.format(
				"%s %s",
				name,
				string.format(T.chests.findTotal, QuaisView.shortCount(toast.count))
			)
			if toast.n >= 2 then
				text ..= ` <font size="22" color="#FFD23F">{string.format(
					T.chests.findCount,
					toast.n
				)}</font>`
			end
			if extra then
				text = extra.text
				color = extra.color
			end
			ui.line.LayoutOrder = index
			ui.line.Text = text
			ui.line.TextColor3 = color
			local fade = 1 - QuaisFinds.alpha(toast, now)
			ui.line.TextTransparency = fade
			local stroke = ui.line:FindFirstChild("TextStroke")
			if stroke and stroke:IsA("UIStroke") then
				stroke.Transparency = fade
			end
		end
		for toast, ui in toastUi do
			if not live[toast] then
				ui.line:Destroy()
				toastUi[toast] = nil
			end
		end
	end

	local function stepToasts()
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
				Gui.proc(ui.line)
			end
		end
	end

	showLine = function(id: string, text: string, color: Color3)
		extraLines[id] = { text = text, color = color }
		showFinds({ { id = id, n = 1, count = 1, shiny = false } })
	end

	-- the impact and the chest's motion ------------------------------------------

	-- the chest the hammer hits: the one of the room the player stands in
	local function activeChest(): Chest?
		if currentRoom and zone2Chests[currentRoom] then
			return zone2Chests[currentRoom]
		end
		return chest
	end

	local function impact()
		sinceImpact = 0
		local target = activeChest()
		if target then
			target.sparks:Emit(18)
		end
	end

	local function moveOne(current: Chest, since: number)
		local motion = QuaisStrike.chestMotion(elapsed, since)
		-- PivotTo is absolute: the model's pivot is the anchor, so the chest
		-- stays on it and turns about its own centre
		current.model:PivotTo(
			CFrame.new(current.base + Vector3.new(motion.x, motion.y, motion.z))
				* CFrame.Angles(0, motion.yaw, motion.roll)
		)
	end

	local function moveChest()
		local target = activeChest()
		if chest then
			moveOne(chest, if target == chest then sinceImpact else math.huge)
		end
		for _, current in zone2Chests do
			moveOne(current, if target == current then sinceImpact else math.huge)
		end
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
			local target = activeChest()
			if target then
				Hammer.face(current, target.base, dt)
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
		for _, current in zone2Chests do
			current.model:Destroy()
		end
	end)

	-- the snapshot ---------------------------------------------------------------

	-- zone 2: each chest room's strike counter and finds, and when its counter
	-- last rose while the player stood in it
	local zone2Strikes: { [string]: number } = {}
	local zone2Seen: { [string]: { [string]: QuaisFinds.Seen }? } = {}
	local zone2StrikeAt: { [string]: number } = {}

	local function onFinds(finds: { QuaisFinds.Find })
		if #finds > 0 then
			-- rule 113: the loot sound only for an item found for the first time
			for _, find in finds do
				if QuaisFinds.isNew(find) then
					Sfx.newItem()
					break
				end
			end
			showFinds(finds)
		end
	end

	local function onSnapshot(snap: any)
		if type(snap) ~= "table" then
			return
		end
		currentRoom = if type(snap.room) == "string" then snap.room else nil
		table.clear(rowsById)
		local den = snap.smugglersDen
		local denStriking = false
		if type(den) == "table" then
			denStriking = den.striking == true
			period = QuaisStrike.period(snap)
			local strikes = if type(den.strikes) == "number" then den.strikes else 0
			if lastStrikes ~= nil and strikes > lastStrikes then
				QuaisStrike.serverStrike(clock)
			end
			lastStrikes = strikes
			-- every rise of an item's count is a find; the first snapshot only learns
			local board = QuaisView.lootBoard(snap)
			if board then
				for _, row in board.rows do
					rowsById[row.id] = row
				end
			end
			local finds, nextSeen = QuaisFinds.diff(seen, den.items)
			seen = nextSeen
			onFinds(finds)
		end
		-- zone 2's chest rooms
		local zone2Striking = false
		local now = os.clock()
		for _, room in Zone2View.CHEST_ROOMS do
			local items = Zone2View.items(snap, room)
			if items == nil then
				continue
			end
			local view = Zone2View.lootBoard(snap, room)
			if view then
				for _, row in view.rows do
					rowsById[row.id] = row
				end
			end
			local count = Zone2View.strikes(snap, room)
			local before = zone2Strikes[room]
			zone2Strikes[room] = count
			local def = if room == "sables" then Zone2Tuning.Sables else Zone2Tuning.Profonds
			local interval = def.strikeInterval
			if before ~= nil and count > before and currentRoom == room then
				zone2StrikeAt[room] = now
				period = interval
				QuaisStrike.serverStrike(clock)
			end
			local at = zone2StrikeAt[room]
			if currentRoom == room and at and now - at < ZONE2_STRIKE_HOLD * interval then
				zone2Striking = true
				period = interval
			end
			local finds, nextSeen = QuaisFinds.diff(zone2Seen[room], items)
			zone2Seen[room] = nextSeen
			onFinds(finds)
		end
		striking = denStriking or zone2Striking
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
			mountBoard(support, "den")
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

	-- zone 2's chest rooms (Workspace.Quais.Zone2, built by the server at start)
	task.spawn(function()
		local quaisFolder = Workspace:WaitForChild("Quais", WAIT)
		local zone2 = if quaisFolder then quaisFolder:WaitForChild("Zone2", WAIT) else nil
		if zone2 == nil or stopped then
			return
		end
		for _, room in Zone2View.CHEST_ROOMS do
			local anchor = zone2:WaitForChild(`ChestAnchor_{room}`, WAIT)
			if stopped then
				return
			end
			if anchor and anchor:IsA("BasePart") then
				local title = (QuaisText.zone2.chests :: any)[room]
				-- the tomb's chest (landing 154) glows violet
				local glow = if room == "profonds" then Color3.fromRGB(176, 96, 255) else nil
				zone2Chests[room] = buildChest(zone2, anchor.Position, title, glow)
			end
			local support = zone2:WaitForChild(`BoardSupport_{room}`, WAIT)
			if stopped then
				return
			end
			if support and support:IsA("BasePart") then
				mountBoard(support, room)
			end
		end
		renderBoard(quais:GetSnapshot())
	end)

	onSnapshot(quais:GetSnapshot())
	trove:Connect(quais.Changed, onSnapshot)
end

return QuaisChestsController
