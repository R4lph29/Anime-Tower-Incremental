--!strict
-- Les Quais, client: what the client draws in the world, locally, under its
-- own folder `Workspace.QuaisClient` (client-made parts never replicate; the
-- user's models and the server's `Workspace.Quais` are never touched, except
-- the tree plates' texts and rims, written locally).
--
-- - crates: one part per `snap.world.crates` entry (QuaisClientLogic.crates),
--   gold when golden, removed when it leaves the list; touching it with the
--   local character or clicking it sends CollectCrate(id), one pending
--   request per crate id, silent on refusal. When the place holds the crate
--   props (`ReplicatedStorage.QuaisProps.QuaisCrate` / `QuaisCrateGolden`,
--   the Blender crates since round 14), the part turns invisible and a clone
--   of the prop, with no collision, touch or query, sits on it as its look:
--   the part stays the hitbox (same size, touch and click as before);
-- - boss attack telegraphs: a red translucent circle or rectangle on the boss
--   floor (QuaisWorld.room("boss").floorY) per `snap.world.attacks` entry,
--   removed when it leaves the list;
-- - Capitaine Ronce in a fight: the server's greybox `Workspace.Quais
--   .CapitaineRonce` is moved LOCALLY (each player has their own fight) to
--   `snap.world.boss`, eased between two snapshots, turned to where he faces,
--   and hidden while he is in the air; out of a fight it goes back to its
--   spot. Its attributes `Clip` and `ClipTime` name the clip of the model to
--   play (work/ronce: marche, arret, marteau_abordage, charge_scie,
--   saut_abyssal) for the day the animated model replaces the greybox;
-- - the tree plates under `Workspace.Quais.Arbre` (attribute NodeId): the
--   texts of their top-face SurfaceGui (Name, Effect, Price) and the colour of
--   their rim (`<id>_Rim`) from QuaisView.plate(snap, id): green owned, gold
--   buyable now, grey locked or too expensive; the price is red when too poor.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Knit = require(ReplicatedStorage.Packages.Knit)
local QuaisClientLogic = require(ReplicatedStorage.Shared.Core.QuaisClientLogic)
local QuaisView = require(ReplicatedStorage.Shared.Core.QuaisView)
local QuaisWorld = require(ReplicatedStorage.Shared.Core.QuaisWorld)
local QuaisWorldLayout = require(ReplicatedStorage.Shared.Config.QuaisWorldLayout)
local QuaisTuning = require(ReplicatedStorage.Shared.Config.QuaisTuning)
local RonceAnim = require(ReplicatedStorage.Shared.Core.RonceAnim)
local RonceClips = require(ReplicatedStorage.Shared.Config.RonceClips)
local Gui = require(script.Parent.Parent.QuaisUi.Gui)
local Sfx = require(script.Parent.Parent.QuaisUi.Sfx)

type Key = QuaisClientLogic.Key

local CRATE_SIZE = QuaisWorldLayout.crate.size
local CRATE_COLOR = Color3.fromRGB(150, 105, 60)
local GOLD_COLOR = Color3.fromRGB(240, 195, 40)
local ATTACK_COLOR = Color3.fromRGB(230, 30, 30)
local ATTACK_THICKNESS = 0.2
local ATTACK_LIFT = 0.15 -- studs above the boss floor (no z-fighting)
local BOSS_EASE = 14 -- per second: how fast the greybox catches up with a snapshot
local BOSS_SNAP = 12 -- studs: farther than this (his landing), no easing
local RONCE_DRAW_DISTANCE = 260 -- studs: farther from the camera, his parts stay still
local KEY_COLOR = Color3.fromRGB(255, 200, 40)
local KEY_HOVER = 0.9 -- seconds the key hangs over his spot
local KEY_FLIGHT = 0.7 -- seconds of its flight to the player
local BAR_COLOR = Color3.fromRGB(46, 42, 40)
local GATE_TWEEN = TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local WALL_HEIGHT = 24 -- studs, the invisible wall on the round wall during a fight

local QuaisWorldController = Knit.CreateController({
	Name = "QuaisWorldController",
})

-- The part the boss HUD hangs the hit numbers over: the client's Ronce's
-- root (at his feet), nil before the model is in.
QuaisWorldController.BossAnchor = nil :: BasePart?

function QuaisWorldController:KnitStart()
	local quais = Knit.GetController("QuaisController")
	local trove = quais.Trove
	local player = Players.LocalPlayer

	local old = Workspace:FindFirstChild("QuaisClient")
	if old then
		old:Destroy()
	end
	local folder: Folder = trove:Add(Gui.make("Folder", { Name = "QuaisClient" }, Workspace))
	local crateFolder: Folder = Gui.make("Folder", { Name = "Crates" }, folder)
	local attackFolder: Folder = Gui.make("Folder", { Name = "Attacks" }, folder)

	local bossRoom = QuaisWorld.room("boss")
	local bossFloorY = if bossRoom then bossRoom.floorY else 0

	-- Crates -----------------------------------------------------------------------

	local crates = Gui.keyedList()
	local collected: { [Key]: boolean } = {} -- answered ok, gone at the next snapshot

	local function collect(id: number)
		if collected[id] then
			return
		end
		quais:RequestQuiet(`crate:{id}`, function(ok: boolean)
			if ok then
				collected[id] = true
				-- the jetons counter plays its own animation (rule 69)
				Knit.GetController("QuaisHudController"):CrateCollected()
				Sfx.play("CratePickup", 0.5)
			end
		end, "CollectCrate", id)
	end

	-- the crate's look: a clone of the place's prop (none in a place without
	-- it: the plain coloured part is the look then)
	local function crateLook(golden: boolean, on: BasePart): Model?
		local props = ReplicatedStorage:FindFirstChild("QuaisProps")
		if props == nil then
			return nil
		end
		local template = props:FindFirstChild(if golden then "QuaisCrateGolden" else "QuaisCrate")
		if template == nil or not template:IsA("Model") then
			return nil
		end
		local look = template:Clone()
		look.Name = "Look"
		for _, d in look:GetDescendants() do
			if d:IsA("BasePart") then
				d.Anchored = true
				d.CanCollide = false
				d.CanTouch = false
				d.CanQuery = false
			end
		end
		look:PivotTo(on.CFrame)
		look.Parent = on
		return look
	end

	local function createCrate(item: QuaisClientLogic.Crate): any
		local id = item.id
		local part: Part = Gui.make("Part", {
			Name = `Crate_{id}`,
			Anchored = true,
			CanCollide = false,
			CanTouch = true,
			CanQuery = true,
			CastShadow = false,
			Material = Enum.Material.WoodPlanks,
			Size = Vector3.new(CRATE_SIZE, CRATE_SIZE, CRATE_SIZE),
			Position = Vector3.new(item.x, item.y, item.z),
		}, crateFolder)
		part.Touched:Connect(function(hit: BasePart)
			local character = player.Character
			if character and hit:IsDescendantOf(character) then
				collect(id)
			end
		end)
		local detector: ClickDetector =
			Gui.make("ClickDetector", { MaxActivationDistance = 64 }, part)
		detector.MouseClick:Connect(function(who: Player)
			if who == player then
				collect(id)
			end
		end)
		local look = crateLook(item.golden, part)
		if look then
			part.Transparency = 1
		end
		return { frame = part, part = part, look = look, golden = item.golden }
	end

	local function updateCrate(row: any, item: QuaisClientLogic.Crate)
		local part: Part = row.part
		local at = Vector3.new(item.x, item.y, item.z)
		if part.Position ~= at then
			part.Position = at
			if row.look then
				row.look:PivotTo(part.CFrame)
			end
		end
		if row.golden ~= item.golden then
			row.golden = item.golden
			if row.look then
				row.look:Destroy()
			end
			row.look = crateLook(item.golden, part)
			part.Transparency = if row.look then 1 else 0
		end
		local color = if item.golden then GOLD_COLOR else CRATE_COLOR
		if part.Color ~= color then
			part.Color = color
			part.Material = if item.golden then Enum.Material.Neon else Enum.Material.WoodPlanks
		end
	end

	-- Attacks ----------------------------------------------------------------------

	local attacks = Gui.keyedList()

	local function createAttack(item: QuaisClientLogic.Attack): any
		local part: Part = Gui.make("Part", {
			Name = `Attack_{item.id}`,
			Anchored = true,
			CanCollide = false,
			CanTouch = false,
			CanQuery = false,
			CastShadow = false,
			Material = Enum.Material.Neon,
			Color = ATTACK_COLOR,
			Transparency = 0.55,
		}, attackFolder)
		if item.shape == "circle" then
			part.Shape = Enum.PartType.Cylinder
			part.Size = Vector3.new(ATTACK_THICKNESS, item.radius * 2, item.radius * 2)
			-- a cylinder's axis is its x: turn it upright
			part.CFrame = CFrame.new(item.x, bossFloorY + ATTACK_LIFT, item.z)
				* CFrame.Angles(0, 0, math.pi / 2)
		else
			part.Size = Vector3.new(item.sizeX, ATTACK_THICKNESS, item.sizeZ)
			part.CFrame = CFrame.new(item.x, bossFloorY + ATTACK_LIFT, item.z)
				* CFrame.Angles(0, item.yaw, 0)
		end
		return { frame = part }
	end

	local function updateAttack(row: any, item: QuaisClientLogic.Attack)
		local part: BasePart = row.frame
		local center = Vector3.new(item.x, bossFloorY + ATTACK_LIFT, item.z)
		if part.Position ~= center then
			part.Position = center
		end
	end

	-- Capitaine Ronce --------------------------------------------------------------
	-- The server's greybox `Workspace.Quais.CapitaineRonce` stays the fallback;
	-- once the place holds the owner's model (`ReplicatedStorage.QuaisProps
	-- .CapitaineRonce`, Open Cloud asset 112242730077643) a clone of it under
	-- Workspace.QuaisClient is the boss and the greybox is hidden locally. Its
	-- 173 parts follow the bones of the clip baked in RonceClips (rule 66):
	-- part = spot * bone delta(t) * the part's rest offset, moved in one
	-- BulkMoveTo a frame, only while the camera is near.

	local bossHome = QuaisWorld.bossPart()
	local bossY = bossHome.center.y
	local bossPose: QuaisClientLogic.BossPose? = nil
	local bossDefeated = false
	local bossShown: CFrame? = nil
	local clock = RonceAnim.newClock(RonceAnim.IDLE, 0, os.clock())
	local dashFromX: number?, dashFromZ: number? = nil, nil

	type Ronce = {
		model: Model,
		root: BasePart,
		parts: { BasePart },
		rest: { CFrame },
		bones: { number },
		frames: { CFrame },
		shown: boolean,
	}
	local ronce: Ronce? = nil

	local function greybox(): BasePart?
		local quaisFolder = Workspace:FindFirstChild("Quais")
		local part = quaisFolder and quaisFolder:FindFirstChild("CapitaineRonce")
		return if part and part:IsA("BasePart") then part else nil
	end

	local function setGreyboxVisible(part: BasePart, visible: boolean)
		part.LocalTransparencyModifier = if visible then 0 else 1
		for _, d in part:GetDescendants() do
			if d:IsA("BillboardGui") or d:IsA("SurfaceGui") then
				d.Enabled = visible
			end
		end
	end

	-- the client's Ronce, cloned once from the template (nil in a place without it)
	local function ronceModel(): Ronce?
		if ronce then
			return ronce
		end
		local props = ReplicatedStorage:FindFirstChild("QuaisProps")
		local template = props and props:FindFirstChild("CapitaineRonce")
		if template == nil or not template:IsA("Model") or template.PrimaryPart == nil then
			return nil
		end
		local model = template:Clone()
		local root = model.PrimaryPart :: BasePart
		local rootFrame = root.CFrame
		local r: Ronce = {
			model = model,
			root = root,
			parts = { root },
			rest = { CFrame.identity },
			bones = { 1 },
			frames = { CFrame.identity },
			shown = true,
		}
		for _, d in model:GetDescendants() do
			if d:IsA("BasePart") then
				d.Anchored = true
				d.CanCollide = false
				d.CanTouch = false
				d.CanQuery = false
				if d ~= root then
					table.insert(r.parts, d)
					table.insert(r.rest, rootFrame:ToObjectSpace(d.CFrame))
					table.insert(r.bones, RonceClips.parts[d.Name] or 1)
					table.insert(r.frames, d.CFrame)
				end
			end
		end
		model.Name = "CapitaineRonce"
		model.Parent = folder
		ronce = r
		QuaisWorldController.BossAnchor = root
		return r
	end

	local function setRonceShown(r: Ronce, shown: boolean)
		if r.shown ~= shown then
			r.shown = shown
			r.model.Parent = if shown then folder else nil
		end
	end

	-- the bone deltas of `clip` at clip time `t` (nil: the bone holds its rest)
	local boneFrames: { [number]: CFrame } = {}
	local STRIDE = RonceAnim.STRIDE
	local function poseBones(clip: RonceAnim.Clip, t: number)
		table.clear(boneFrames)
		local j, k = RonceAnim.sample(clip, t)
		for bone, flat in clip.tracks do
			local a, b = j * STRIDE, (j + 1) * STRIDE
			local from = CFrame.new(
				flat[a + 1],
				flat[a + 2],
				flat[a + 3],
				flat[a + 4],
				flat[a + 5],
				flat[a + 6],
				flat[a + 7]
			)
			local to = CFrame.new(
				flat[b + 1],
				flat[b + 2],
				flat[b + 3],
				flat[b + 4],
				flat[b + 5],
				flat[b + 6],
				flat[b + 7]
			)
			boneFrames[bone] = from:Lerp(to, k)
		end
	end

	local function drawRonce(r: Ronce, spot: CFrame, clipName: string, t: number)
		local camera = Workspace.CurrentCamera
		if camera and (camera.CFrame.Position - spot.Position).Magnitude > RONCE_DRAW_DISTANCE then
			return -- too far to see him move
		end
		poseBones(RonceAnim.clip(clipName), t)
		local frames = r.frames
		frames[1] = spot
		for i = 2, #r.parts do
			frames[i] = spot * (boneFrames[r.bones[i]] or CFrame.identity) * r.rest[i]
		end
		Workspace:BulkMoveTo(r.parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
	end

	trove:Connect(RunService.RenderStepped, function(dt: number)
		local box = greybox()
		local r = ronceModel()
		if box and r then
			setGreyboxVisible(box, false)
		end
		local now = os.clock()
		local pose = bossPose
		if pose == nil then
			-- out of a fight: at his spot, idle (gone for good once beaten)
			bossShown = nil
			RonceAnim.sync(clock, RonceAnim.IDLE, RonceAnim.time(clock, now), now)
			local home = CFrame.lookAt(
				Vector3.new(bossHome.center.x, bossFloorY, bossHome.center.z),
				Vector3.new(bossHome.center.x - 1, bossFloorY, bossHome.center.z)
			)
			if r then
				setRonceShown(r, not bossDefeated)
				if not bossDefeated then
					drawRonce(r, home, RonceAnim.IDLE, RonceAnim.time(clock, now))
				end
			elseif box then
				box.CFrame = CFrame.new(bossHome.center.x, bossY, bossHome.center.z)
				setGreyboxVisible(box, not bossDefeated)
			end
			return
		end
		local t = RonceAnim.time(clock, now)
		if pose.clip ~= "charge_scie" or t < QuaisTuning.Boss.ronce.charge_scie.telegraph then
			dashFromX, dashFromZ = pose.x, pose.z
		end
		local x, z, visible, exact = RonceAnim.place(pose :: any, t, dashFromX, dashFromZ)
		local at = Vector3.new(x, bossFloorY, z)
		local goal = CFrame.lookAt(at, at + Vector3.new(pose.dirX, 0, pose.dirZ))
		local shown = bossShown
		if exact or shown == nil or (shown.Position - at).Magnitude > BOSS_SNAP then
			shown = goal
		else
			shown = shown:Lerp(goal, 1 - math.exp(-BOSS_EASE * dt))
		end
		bossShown = shown
		if r then
			setRonceShown(r, visible)
			if visible then
				drawRonce(r, shown, pose.clip, t)
			end
		elseif box then
			box.CFrame = shown + Vector3.new(0, bossY - bossFloorY, 0)
			setGreyboxVisible(box, visible)
		end
	end)

	-- The rebirth key (rule 67): when he falls, a gold key of our own rises
	-- where he stood and flies to the player; the HUD's key icon then pops
	-- (QuaisBossController).
	local function dropKey()
		local character = player.Character
		local target = character and character:FindFirstChild("HumanoidRootPart")
		local from = if bossShown
			then bossShown.Position
			else Vector3.new(bossHome.center.x, bossFloorY, bossHome.center.z)
		local key: Model = Gui.make("Model", { Name = "RebirthKey" }, folder)
		local function piece(name: string, size: Vector3, offset: CFrame, shape: Enum.PartType?)
			return Gui.make("Part", {
				Name = name,
				Anchored = true,
				CanCollide = false,
				CanTouch = false,
				CanQuery = false,
				CastShadow = false,
				Material = Enum.Material.Neon,
				Color = KEY_COLOR,
				Shape = shape or Enum.PartType.Block,
				Size = size,
				CFrame = offset,
			}, key)
		end
		-- a round bow, a shaft and two teeth, 3 studs long, held upright
		local bow = piece(
			"Bow",
			Vector3.new(0.35, 1.4, 1.4),
			CFrame.new(0, 1.1, 0) * CFrame.Angles(0, math.pi / 2, 0),
			Enum.PartType.Cylinder
		)
		piece("Shaft", Vector3.new(0.3, 2.2, 0.3), CFrame.new(0, -0.6, 0))
		piece("ToothA", Vector3.new(0.3, 0.3, 0.6), CFrame.new(0, -1.5, 0.35))
		piece("ToothB", Vector3.new(0.3, 0.3, 0.45), CFrame.new(0, -1.05, 0.3))
		Gui.make("PointLight", { Color = KEY_COLOR, Brightness = 3, Range = 10 }, bow)
		Gui.make("Sparkles", { SparkleColor = KEY_COLOR }, bow)
		key.PrimaryPart = bow
		local spin = 0
		local start = os.clock()
		local rise = from + Vector3.new(0, 7, 0)
		local connection: RBXScriptConnection
		connection = RunService.RenderStepped:Connect(function(dt: number)
			spin += dt * 4
			local age = os.clock() - start
			local spot: Vector3
			if age < KEY_HOVER then
				spot = from:Lerp(rise, math.min(1, age / 0.4))
			else
				local k = math.min(1, (age - KEY_HOVER) / KEY_FLIGHT)
				local goal = if target and target.Parent
					then (target :: BasePart).Position
					else rise
				spot = rise:Lerp(goal, k * k)
				key:ScaleTo(math.max(0.3, 1 - 0.7 * k))
				if k >= 1 then
					connection:Disconnect()
					key:Destroy()
					return
				end
			end
			key:PivotTo(CFrame.new(spot) * CFrame.Angles(0, spin, 0))
		end)
		trove:Add(connection)
		trove:Add(key)
	end

	-- Arena gates ------------------------------------------------------------------
	-- While a fight runs the two gates of the round arena are shut by bars that
	-- drop from under their lintels, and an invisible wall stands on the round
	-- wall (the local character cannot hop over it; the server puts a player
	-- who still gets out back in, QuaisServerLogic).

	local arena = QuaisWorld.arena()
	local A = QuaisWorldLayout.arena
	local RM = A.radius + A.wallThickness / 2
	local arenaFolder: Folder = Gui.make("Folder", { Name = "Arena" }, folder)
	local function gateFrame(gate: QuaisWorld.ArenaGate): CFrame
		local out = Vector3.new(-gate.facing.x, 0, -gate.facing.z)
		local spot = Vector3.new(arena.center.x, bossFloorY, arena.center.z) + out * RM
		return CFrame.lookAt(spot, spot + out)
	end

	local bars: { { part: BasePart, open: CFrame, shut: CFrame, size: Vector3 } } = {}
	for id, gate in arena.gates do
		local frame = gateFrame(gate)
		local top = A.gateHeight
		local x = -A.gateWidth / 2 + 0.5
		while x <= A.gateWidth / 2 - 0.5 + 1e-6 do
			local size = Vector3.new(0.35, A.gateHeight, 0.35)
			local part: Part = Gui.make("Part", {
				Name = `Bar_{id}`,
				Anchored = true,
				CanCollide = false,
				CanTouch = false,
				CanQuery = false,
				Material = Enum.Material.Metal,
				Color = BAR_COLOR,
				Size = Vector3.new(size.X, 0.05, size.Z),
				CFrame = frame * CFrame.new(x, top - 0.025, 0),
				Transparency = 1,
			}, arenaFolder)
			table.insert(bars, {
				part = part,
				open = frame * CFrame.new(x, top - 0.025, 0),
				shut = frame * CFrame.new(x, top / 2, 0),
				size = size,
			})
			x += 1
		end
	end
	local shutParts: { BasePart } = {}
	local function setGatesShut(shut: boolean)
		for _, bar in bars do
			local part = bar.part
			part.CanCollide = shut
			if shut then
				part.Transparency = 0
			end
			local tween = TweenService:Create(part, GATE_TWEEN, {
				Size = if shut then bar.size else Vector3.new(bar.size.X, 0.05, bar.size.Z),
				CFrame = if shut then bar.shut else bar.open,
			})
			tween.Completed:Connect(function()
				if not shut and part.Size.Y < 0.1 then
					part.Transparency = 1
				end
			end)
			tween:Play()
		end
		for _, part in shutParts do
			part:Destroy()
		end
		table.clear(shutParts)
		if shut then
			-- the invisible wall on the round wall, all round (the bars fill the gates)
			local n = 40
			local length = 2 * (A.radius + A.wallThickness) * math.tan(math.pi / n) + 0.2
			for i = 1, n do
				local a = (i - 0.5) * 2 * math.pi / n
				local out = Vector3.new(math.cos(a), 0, math.sin(a))
				local spot = Vector3.new(
					arena.center.x,
					bossFloorY + WALL_HEIGHT / 2,
					arena.center.z
				) + out * RM
				table.insert(
					shutParts,
					Gui.make("Part", {
						Name = "ArenaWall",
						Anchored = true,
						CanCollide = true,
						CanTouch = false,
						CanQuery = false,
						Transparency = 1,
						Size = Vector3.new(length, WALL_HEIGHT, A.wallThickness),
						CFrame = CFrame.lookAt(spot, spot + out),
					}, arenaFolder)
				)
			end
		end
	end

	-- no status plate over the front gate any more (rule 115): it read as a
	-- wide black bar across the screen. The defeat says itself with the
	-- victory sound, the key drop and the notice's small toast.

	local wasActive = false
	local function renderBoss(snap: any)
		bossPose = QuaisClientLogic.boss(snap)
		local view = QuaisView.boss(snap)
		local now = os.clock()
		if bossPose then
			RonceAnim.sync(clock, bossPose.clip, bossPose.clipTime, now)
		end
		local box = greybox()
		if box and bossPose then
			box:SetAttribute("Clip", bossPose.clip)
			box:SetAttribute("ClipTime", bossPose.clipTime)
		end
		if snap ~= nil and view.defeated and not bossDefeated and wasActive then
			Sfx.play("Victory", 0.6)
			dropKey()
		end
		bossDefeated = snap ~= nil and view.defeated
		if view.active ~= wasActive then
			wasActive = view.active
			setGatesShut(view.active)
		end
	end

	-- Tree plates ------------------------------------------------------------------

	local Look = QuaisWorldLayout.look
	local RIMS = {
		owned = Look.rimOwned,
		buy = Look.rimBuyable,
		poor = Look.rimLocked,
		locked = Look.rimLocked,
	}
	local PRICE_COLORS = {
		owned = Color3.fromRGB(110, 230, 140),
		buy = Color3.fromRGB(255, 215, 90),
		poor = Color3.fromRGB(255, 110, 110),
		locked = Color3.fromRGB(170, 176, 188),
	}

	local function setText(parent: Instance, name: string, text: string, color: Color3?)
		local label = parent:FindFirstChild(name)
		if label and label:IsA("TextLabel") then
			if label.Text ~= text then
				label.Text = text
			end
			if color and label.TextColor3 ~= color then
				label.TextColor3 = color
			end
		end
	end

	local function relabelTree(snap: any)
		local quaisFolder = Workspace:FindFirstChild("Quais")
		local arbre = if quaisFolder then quaisFolder:FindFirstChild("Arbre") else nil
		if arbre == nil then
			return
		end
		for _, plate in arbre:GetChildren() do
			local nodeId = plate:GetAttribute("NodeId")
			local view = if nodeId then QuaisView.plate(snap, nodeId) else nil
			if view and plate:IsA("BasePart") then
				local face = plate:FindFirstChild("Face")
				if face then
					setText(face, "Name", view.name)
					setText(face, "Effect", view.effect)
					setText(face, "Price", view.price, PRICE_COLORS[view.state])
				end
				local rim = arbre:FindFirstChild(plate.Name .. "_Rim")
				local rgb = RIMS[view.state]
				if rim and rim:IsA("BasePart") then
					local rimColor = Color3.fromRGB(rgb[1], rgb[2], rgb[3])
					if rim.Color ~= rimColor then
						rim.Color = rimColor
					end
				end
			end
		end
	end

	-- Render -----------------------------------------------------------------------

	local function render(snap: any)
		local crateList = QuaisClientLogic.crates(snap)
		Gui.sync(crates, crateList, "id", createCrate, updateCrate)
		-- forget the collected ids that are gone
		for id in collected do
			if crates.rows[id] == nil then
				collected[id] = nil
			end
		end
		Gui.sync(attacks, QuaisClientLogic.attacks(snap), "id", createAttack, updateAttack)
		renderBoss(snap)
		if snap ~= nil then
			relabelTree(snap)
		end
	end

	render(quais:GetSnapshot())
	trove:Connect(quais.Changed, render)
end

return QuaisWorldController
