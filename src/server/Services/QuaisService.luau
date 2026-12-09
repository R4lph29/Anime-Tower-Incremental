--!strict
-- Les Quais, server: one game of the zone per player. Glue only: every rule
-- and decision is in QuaisSession and QuaisServerLogic (both tested headless);
-- this file reads the character, runs one Heartbeat loop and fires remotes.
--
-- Everything is per player and decided here (spec, "Par joueur ou partagé"):
-- the room comes from where the character stands, never from the client.
-- No saving: it is out of scope of this lot (spec, "Hors périmètre"), so a
-- game starts from zero on join and is dropped on leave.
--
-- Client contract (methods, reasons, Snapshot, Notice): docs/quais-client-contract.md
--
-- Rooms: every room has a door on the tower wall at its landing, bought by
-- walking into it (QuaisWorldService binds its touch part to TouchDoorFor; the
-- client draws the door). Every room is a real room of the tower, entered on
-- foot once its door is open; Teleport takes a player to the landing of a
-- room whose door is open (the server moves the character there).
--
-- The tower (Studio place): this service owns the player's money, steps and
-- door. It writes the attributes Cash, Steps, DoorOpen and leaderstats.Cash
-- that the place's scripts read, and answers their RemoteFunction
-- ReplicatedStorage.UIPack.Remotes.Action ("BuyStep", "BuyDoor"). That remote
-- lives in the place, not in the Rojo tree: it is looked up, never created.
-- The UI kit's ServerScriptService.UIPackServer owned the same money: while it
-- is enabled, this service leaves the tower alone (two owners of one money
-- must never run together).
local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local Knit = require(ReplicatedStorage.Packages.Knit)
local Friends = require(ReplicatedStorage.Shared.Core.Friends)
local QuaisFall = require(ReplicatedStorage.Shared.Core.QuaisFall)
local QuaisSession = require(ReplicatedStorage.Shared.Core.QuaisSession)
local QuaisServerLogic = require(ReplicatedStorage.Shared.Core.QuaisServerLogic)
local QuaisWorld = require(ReplicatedStorage.Shared.Core.QuaisWorld)
local QuaisText = require(ReplicatedStorage.Shared.Config.QuaisText)
local QuaisTuning = require(ReplicatedStorage.Shared.Config.QuaisTuning)

type Context = QuaisServerLogic.Context
type Pos = { x: number, y: number, z: number }
type Decide = (ctx: Context, now: number, pos: Pos?, room: any) -> (boolean, string?, Pos?)

local COLLISION_GROUP = QuaisTuning.Server.collisionGroup
local ACTION_WAIT = 10 -- seconds to find the tower's Action RemoteFunction

local QuaisService = Knit.CreateService({
	Name = "QuaisService",
	Client = {
		Snapshot = Knit.CreateSignal(),
		Notice = Knit.CreateSignal(),
	},
})

local contexts: { [Player]: Context } = {}
local worldService: any = nil
local boostService: any = nil -- ServerBoostService: the server boost (rule 107)

local function positionOf(player: Player)
	return worldService:CharacterPosition(player)
end

local function fireNotices(player: Player, ctx: Context)
	for _, notice in QuaisServerLogic.drainNotices(ctx) do
		QuaisService.Client.Notice:Fire(player, notice)
	end
end

-- The tower ------------------------------------------------------------------------

-- false while the kit's UIPackServer is enabled: then this service writes no
-- tower attribute and answers no tower action (decided once, at start).
local ownsTower = false

-- The kit's server script, if it is still there and running.
local function uiPackServerRunning(): boolean
	local kit = ServerScriptService:FindFirstChild("UIPackServer")
	return kit ~= nil and kit:IsA("BaseScript") and kit.Enabled
end

local warnedLeaderstats = false

-- leaderstats.Cash (a NumberValue, created if missing) follows Cash.
local function syncLeaderstats(player: Player, cash: number)
	local stats = player:FindFirstChild("leaderstats")
	if stats == nil then
		stats = Instance.new("Folder")
		stats.Name = "leaderstats"
		stats.Parent = player
	end
	local value = (stats :: Instance):FindFirstChild("Cash")
	if value == nil then
		local created = Instance.new("NumberValue")
		created.Name = "Cash"
		created.Value = cash
		created.Parent = stats
	elseif value:IsA("NumberValue") then
		if value.Value ~= cash then
			value.Value = cash
		end
	elseif not warnedLeaderstats then
		warnedLeaderstats = true
		warn(`[Quais] leaderstats.Cash is a {value.ClassName}, not a NumberValue: left alone`)
	end
end

-- Cash, Steps, DoorOpen and leaderstats.Cash from the session; an attribute
-- is written only when its value changed.
local function syncTower(player: Player, ctx: Context)
	if not ownsTower then
		return
	end
	local wanted = QuaisServerLogic.towerAttributes(ctx.session)
	local current = {
		Cash = player:GetAttribute("Cash"),
		Steps = player:GetAttribute("Steps"),
		DoorOpen = player:GetAttribute("DoorOpen"),
	}
	for name, value in QuaisServerLogic.attributeChanges(current, wanted :: any) do
		player:SetAttribute(name, value)
	end
	syncLeaderstats(player, wanted.Cash)
end

-- The worn title (rule 84) in the Player attribute every client reads to draw
-- it over the head (QuaisHeadTitleController): written only when it changed,
-- removed (nil) when nothing is worn. The server decides it; clients only draw.
local WORN_ATTRIBUTE = QuaisTuning.Titres.wornAttribute
local function syncWornTitle(player: Player, ctx: Context)
	local worn = QuaisServerLogic.wornTitle(ctx.session)
	if player:GetAttribute(WORN_ATTRIBUTE) ~= worn then
		player:SetAttribute(WORN_ATTRIBUTE, worn)
	end
end

local function trySyncTower(player: Player, ctx: Context)
	local ok, err = pcall(syncTower, player, ctx)
	if not ok then
		warn(`[Quais] tower attributes of {player.Name} failed: {err}`)
	end
	local wornOk, wornErr = pcall(syncWornTitle, player, ctx)
	if not wornOk then
		warn(`[Quais] worn title of {player.Name} failed: {wornErr}`)
	end
end

local ACTION_PATH = { "UIPack", "Remotes", "Action" }

local function asAction(node: Instance?): RemoteFunction?
	if node and node:IsA("RemoteFunction") then
		return node
	end
	return nil
end

-- UIPack.Remotes.Action if it is already there (no wait).
local function actionNow(): RemoteFunction?
	local node: Instance? = ReplicatedStorage
	for _, name in ACTION_PATH do
		node = if node then node:FindFirstChild(name) else nil
	end
	return asAction(node)
end

-- UIPack.Remotes.Action, found with a bounded wait (it belongs to the place).
local function waitAction(): RemoteFunction?
	local deadline = os.clock() + ACTION_WAIT
	local node: Instance? = ReplicatedStorage
	for _, name in ACTION_PATH do
		local left = deadline - os.clock()
		node = if node and left > 0 then node:WaitForChild(name, left) else nil
		if node == nil then
			return nil
		end
	end
	return asAction(node)
end

local function onTowerAction(player: Player, name: any): (boolean, string?)
	local ctx = contexts[player]
	if ctx == nil then
		return false, "Unavailable"
	end
	-- only the name is passed on: the client never supplies anything else
	local ok, message = QuaisServerLogic.towerRequest(ctx, os.clock(), name)
	trySyncTower(player, ctx)
	return ok, message
end

local function bind(action: RemoteFunction?)
	if action == nil then
		warn("[Quais] ReplicatedStorage.UIPack.Remotes.Action not found: tower actions unbound")
		return
	end
	action.OnServerInvoke = onTowerAction
end

-- Bound at once when the remote is already in the place (no client invoke
-- can wait on an unbound remote); otherwise after a bounded wait, off the
-- start thread.
local function bindTower()
	local action = actionNow()
	if action then
		bind(action)
	else
		task.spawn(function()
			bind(waitAction())
		end)
	end
end

local function applyWalkSpeed(player: Player, ctx: Context)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		local speed = QuaisServerLogic.walkSpeed(ctx.session)
		if QuaisServerLogic.walkSpeedNeedsSet(humanoid.WalkSpeed, speed) then
			humanoid.WalkSpeed = speed
		end
	end
end

-- Characters do not collide with each other: every part of every character
-- goes into one collision group that does not collide with itself, so no
-- player can push another off a platform or a step.
local playerConnections: { [Player]: { RBXScriptConnection } } = {}
local characterConnections: { [Player]: RBXScriptConnection } = {}

local function setGroup(instance: Instance)
	if instance:IsA("BasePart") then
		instance.CollisionGroup = COLLISION_GROUP
	end
end

local function forgetCharacter(player: Player)
	local connection = characterConnections[player]
	if connection then
		connection:Disconnect()
		characterConnections[player] = nil
	end
end

local function watchCharacter(player: Player, character: Model)
	forgetCharacter(player)
	for _, descendant in character:GetDescendants() do
		setGroup(descendant)
	end
	-- accessories, tools and parts added later
	characterConnections[player] = character.DescendantAdded:Connect(setGroup)
end

local function addPlayer(player: Player)
	if contexts[player] == nil then
		-- one Random per player for the session, one for crate spots and attacks
		contexts[player] = QuaisServerLogic.newContext(Random.new(), Random.new())
		-- the tower scripts wait for Steps before drawing the stairs
		trySyncTower(player, contexts[player])
	end
	if playerConnections[player] == nil then
		playerConnections[player] = {
			player.CharacterAdded:Connect(function(character)
				watchCharacter(player, character)
			end),
			player.CharacterRemoving:Connect(function()
				forgetCharacter(player)
			end),
		}
		if player.Character then
			watchCharacter(player, player.Character)
		end
	end
end

-- The friends bonus (rules 95, 95b) -----------------------------------------
-- The server counts, for each player, his friends present in this server
-- (Player:IsFriendsWith, a web call: one lookup per pair for the life of the
-- server, cached by Friends.pairKey) and gives the count to his session,
-- which caps it and puts the bonus on every luck. Recounted on every join
-- and leave, and once more when a lookup answers. The client never sends it.

local friendPairs: { [string]: boolean } = {} -- pair key -> friends
local friendLookups: { [string]: boolean } = {} -- pair key -> lookup running

local refreshFriends: (leaving: Player?) -> ()

local function lookUpPair(a: Player, b: Player)
	local key = Friends.pairKey(a.UserId, b.UserId)
	if friendPairs[key] ~= nil or friendLookups[key] then
		return
	end
	friendLookups[key] = true
	task.spawn(function()
		local ok, result = pcall(a.IsFriendsWith, a, b.UserId)
		friendLookups[key] = nil
		if ok then
			friendPairs[key] = result == true
			refreshFriends(nil)
		else
			-- not cached: the next join or leave tries again
			warn(`[Quais] IsFriendsWith failed for {key}: {result}`)
		end
	end)
end

refreshFriends = function(leaving: Player?)
	local present: { Player } = {}
	local ids: { number } = {}
	for _, player in Players:GetPlayers() do
		if player ~= leaving then
			table.insert(present, player)
			table.insert(ids, player.UserId)
		end
	end
	for i, a in present do
		for j = i + 1, #present do
			lookUpPair(a, present[j])
		end
	end
	for _, player in present do
		local ctx = contexts[player]
		if ctx then
			QuaisSession.setFriends(ctx.session, Friends.countFor(player.UserId, ids, friendPairs))
		end
	end
end

local fallStates: { [Player]: QuaisFall.State } = {}

-- players whose step already failed once: warned once, not every frame
local stepWarned: { [Player]: boolean } = {}

-- The sword (rule 76) ---------------------------------------------------------
-- A Tool built from parts, given (and equipped) while the player is in the
-- boss room and taken away anywhere else. Its clicks are only requests: the
-- tool's Activated / Deactivated (fired on the server by the player's own
-- tool) feed QuaisServerLogic.swordInput, which swings at most once per
-- Boss.hitInterval, checks the reach and deals the damage. Each swing plays
-- the character's tool slash: a StringValue "toolanim" = "Slash" on the
-- tool, read by the default Animate script (its "toolslash" animation), and
-- the built-in sword slash sound.

local SWORD_STEEL = Color3.fromRGB(214, 222, 232)
local SWORD_GOLD = Color3.fromRGB(240, 186, 58)
local SWORD_GRIP = Color3.fromRGB(78, 44, 26)
local SLASH_SOUND = "rbxasset://sounds/swordslash.wav"

local swords: { [Player]: Tool } = {}

local function swordPart(
	parent: Instance,
	name: string,
	size: Vector3,
	color: Color3,
	material: Enum.Material
): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Color = color
	part.Material = material
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.Massless = true
	part.CastShadow = false
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = parent
	return part
end

-- The sword, along the handle's +z from the hand: grip, gold guard, a steel
-- blade with its tip, a gold pommel; held like the classic sword (its grip
-- axes), the blade up from the fist.
local function makeSword(ctx: Context): Tool
	local tool = Instance.new("Tool")
	tool.Name = QuaisText.boss.sword
	tool.CanBeDropped = false
	tool.RequiresHandle = true
	tool.ToolTip = QuaisText.boss.sword
	tool.GripForward = Vector3.new(-1, 0, 0)
	tool.GripRight = Vector3.new(0, 1, 0)
	tool.GripUp = Vector3.new(0, 0, 1)
	tool.GripPos = Vector3.new(0, 0, 0)
	local handle =
		swordPart(tool, "Handle", Vector3.new(0.32, 0.32, 1.1), SWORD_GRIP, Enum.Material.Fabric)
	local function attach(part: Part, z: number)
		part.CFrame = handle.CFrame * CFrame.new(0, 0, z)
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = handle
		weld.Part1 = part
		weld.Parent = part
	end
	attach(
		swordPart(tool, "Guard", Vector3.new(0.36, 1.6, 0.3), SWORD_GOLD, Enum.Material.Metal),
		0.7
	)
	attach(
		swordPart(tool, "Blade", Vector3.new(0.14, 0.56, 3.8), SWORD_STEEL, Enum.Material.Metal),
		2.75
	)
	attach(
		swordPart(tool, "Tip", Vector3.new(0.14, 0.32, 0.4), SWORD_STEEL, Enum.Material.Metal),
		4.85
	)
	attach(
		swordPart(tool, "Pommel", Vector3.new(0.44, 0.44, 0.3), SWORD_GOLD, Enum.Material.Metal),
		-0.7
	)
	local sound = Instance.new("Sound")
	sound.Name = "Slash"
	sound.SoundId = SLASH_SOUND
	sound.Volume = 0.6
	sound.Parent = handle
	tool.Activated:Connect(function()
		QuaisServerLogic.swordInput(ctx, true)
	end)
	tool.Deactivated:Connect(function()
		QuaisServerLogic.swordInput(ctx, false)
	end)
	tool.Unequipped:Connect(function()
		QuaisServerLogic.swordInput(ctx, false)
	end)
	return tool
end

local function dropSword(player: Player)
	local tool = swords[player]
	swords[player] = nil
	if tool then
		tool:Destroy()
	end
end

-- Gives the sword in the boss room (equipped at once; a new one after a
-- respawn emptied the backpack), takes it away anywhere else.
local function syncSword(player: Player, ctx: Context)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local wanted = ctx.session.room == "boss" and humanoid ~= nil and humanoid.Health > 0
	local tool = swords[player]
	if not wanted then
		if tool then
			dropSword(player)
		end
		return
	end
	if tool and (tool:IsDescendantOf(player) or (character and tool:IsDescendantOf(character))) then
		return
	end
	dropSword(player)
	local backpack = player:FindFirstChildOfClass("Backpack")
	if backpack == nil or humanoid == nil then
		return
	end
	tool = makeSword(ctx)
	tool.Parent = backpack
	swords[player] = tool
	humanoid:EquipTool(tool)
end

-- One slash per swing the logic made: the Animate script's tool slash and
-- the sound, on the sword in hand.
local function playSwings(player: Player, count: number)
	local tool = swords[player]
	if count <= 0 or tool == nil or tool.Parent ~= player.Character then
		return
	end
	local anim = Instance.new("StringValue")
	anim.Name = "toolanim"
	anim.Value = "Slash"
	anim.Parent = tool
	-- the Animate script takes it on the client; the server's copy goes too
	task.delay(1, function()
		anim:Destroy()
	end)
	local handle = tool:FindFirstChild("Handle")
	local sound = handle and handle:FindFirstChild("Slash")
	if sound and sound:IsA("Sound") then
		sound:Play()
	end
end

local function removePlayer(player: Player)
	dropSword(player)
	contexts[player] = nil
	stepWarned[player] = nil
	fallStates[player] = nil
	forgetCharacter(player)
	for _, connection in playerConnections[player] or {} do
		connection:Disconnect()
	end
	playerConnections[player] = nil
end

-- the fall rule (QuaisFall), set below once moveCharacter exists
local fallCheck: (player: Player, ctx: Context, pos: Pos?) -> () = function() end

-- the move of a character, set below once moveCharacter exists
local placeCharacter: (player: Player, target: Pos) -> () = function() end

local function stepPlayer(player: Player, ctx: Context, dt: number)
	local pos = positionOf(player)
	-- the server boost, the same for every player (x2 or x1): every income and
	-- luck of the session reads it (Income.boostFactor)
	QuaisSession.setBoost(ctx.session, if boostService then boostService:Multiplier() else 1)
	fallCheck(player, ctx, pos)
	local due = QuaisServerLogic.step(ctx, dt, pos)
	syncSword(player, ctx)
	playSwings(player, QuaisServerLogic.takeSwings(ctx))
	-- the boss arena keeps the character in during a fight, out after a loss
	local moveTo = QuaisServerLogic.takeMove(ctx)
	if moveTo then
		placeCharacter(player, moveTo)
	end
	fireNotices(player, ctx)
	applyWalkSpeed(player, ctx)
	-- only to a client that called Ready
	if QuaisServerLogic.snapshotDue(ctx, due) then
		QuaisService.Client.Snapshot:Fire(player, QuaisServerLogic.snapshot(ctx, pos))
	end
	-- the tower attributes, ready or not (the Studio stair scripts read them)
	if due then
		trySyncTower(player, ctx)
	end
end

local function onHeartbeat(dt: number)
	for player, ctx in contexts do
		local ok, err = pcall(stepPlayer, player, ctx, dt)
		if not ok and not stepWarned[player] then
			stepWarned[player] = true
			warn(`[Quais] step of {player.Name} failed (warned once per player): {err}`)
		end
	end
end

-- Every client method: rate limit, argument check, then the session; returns
-- (ok, reason?) and never throws (QuaisServerLogic.request).
local function handle(player: Player, method: string, ...: any): (boolean, string?, any)
	local ctx = contexts[player]
	if ctx == nil then
		return false, "error"
	end
	local ok, reason, extra =
		QuaisServerLogic.request(ctx, os.clock(), positionOf(player), method, ...)
	fireNotices(player, ctx)
	trySyncTower(player, ctx)
	return ok, reason, extra
end

-- Puts the character's root part at `target` (a standing position), facing
-- the way it faced. Nothing without a character.
local function moveCharacter(player: Player, target: Pos)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if character == nil or root == nil or not root:IsA("BasePart") then
		return
	end
	local at = Vector3.new(target.x, target.y, target.z)
	local facing = root.CFrame.LookVector
	local flat = Vector3.new(facing.X, 0, facing.Z)
	local look = if flat.Magnitude > 1e-3 then flat.Unit else Vector3.new(0, 0, -1)
	character:PivotTo(CFrame.lookAt(at, at + look))
end

placeCharacter = function(player: Player, target: Pos)
	moveCharacter(player, target)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		root.AssemblyLinearVelocity = Vector3.zero
	end
end

-- The tower's steps and palier blocks as plain boxes (QuaisFall.Support), read
-- once from the place's ReplicatedStorage.StairParts (the client draws the
-- bought ones as local clones: the server never sees them, so it works from
-- these templates and the number of steps owned). Empty when StairParts is
-- missing: the fall rule then does nothing. Since tools/studio/stairs_187.luau
-- every landing is a step (a Model with an Idx); a bare "Bloc palier" with a
-- Need is the older 170-step layout, still read. Since
-- tools/studio/park_zone2_stairs.luau the folder holds steps 1..88 only (the
-- rest waits for zone 2 in ServerStorage.Zone2_Stairs_Parked).
local stairSupports: { QuaisFall.Support }? = nil

local function boxOf(item: Instance): (CFrame?, Vector3?)
	if item:IsA("Model") then
		return item:GetBoundingBox()
	elseif item:IsA("BasePart") then
		return item.CFrame, item.Size
	end
	return nil, nil
end

local function buildSupports(): { QuaisFall.Support }
	local out: { QuaisFall.Support } = {}
	local folder = ReplicatedStorage:FindFirstChild("StairParts")
	if folder == nil then
		return out
	end
	for _, item in folder:GetChildren() do
		local idx = item:GetAttribute("Idx")
		local need = if type(idx) == "number"
			then idx
			elseif item.Name == "Bloc palier" then item:GetAttribute("Need")
			else nil
		if type(need) == "number" then
			local cf, size = boxOf(item)
			if cf and size then
				local right = Vector3.new(cf.RightVector.X, 0, cf.RightVector.Z)
				if right.Magnitude > 1e-3 then
					right = right.Unit
					table.insert(out, {
						x = cf.X,
						y = cf.Y,
						z = cf.Z,
						ux = right.X,
						uz = right.Z,
						hx = size.X / 2,
						hy = size.Y / 2,
						hz = size.Z / 2,
						need = need,
					})
				end
			end
		end
	end
	return out
end

fallCheck = function(player: Player, ctx: Context, pos: Pos?)
	if stairSupports == nil then
		stairSupports = buildSupports()
	end
	local supports = stairSupports :: { QuaisFall.Support }
	if #supports == 0 then
		return
	end
	local state = fallStates[player]
	if state == nil then
		state = QuaisFall.new()
		fallStates[player] = state
	end
	-- the rebirth room is no room of the session, but no stair either
	local inRoom = pos ~= nil and (QuaisWorld.roomAt(pos) ~= nil or QuaisWorld.inRebirthRoom(pos))
	local active = pos ~= nil and not inRoom
	local target = QuaisFall.step(state, pos, supports, ctx.session.stairs, active)
	if target then
		moveCharacter(player, target)
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			root.AssemblyLinearVelocity = Vector3.zero
		end
	end
end

--- A player stepped on a tree plate: the same path as the BuyNode remote.
function QuaisService:BuyNodeFor(player: Player, nodeId: string)
	handle(player, "BuyNode", nodeId)
end

-- A door touch or an exit prompt (the room is the part's own, bound by
-- QuaisWorldService): the pure decision, then the move; a refusal goes out as
-- a Notice.
local function doorPrompt(player: Player, room: string, decide: Decide)
	local ctx = contexts[player]
	if ctx == nil then
		return
	end
	local ok, reason, target = decide(ctx, os.clock(), positionOf(player), room)
	if reason == "repeat" then
		return -- the same touch again: nothing happened
	end
	if ok and target then
		moveCharacter(player, target)
	end
	fireNotices(player, ctx)
	trySyncTower(player, ctx)
end

--- The character of `player` touched the door of `room` on its landing.
function QuaisService:TouchDoorFor(player: Player, room: string)
	doorPrompt(player, room, QuaisServerLogic.touchDoor)
end

function QuaisService:KnitStart()
	worldService = Knit.GetService("QuaisWorldService")
	boostService = Knit.GetService("ServerBoostService")
	ownsTower = not uiPackServerRunning()
	if ownsTower then
		bindTower()
	else
		warn(
			"[Quais] UIPackServer is still enabled: tower money, steps and door left to it"
				.. " (no Action binding, no Cash/Steps/DoorOpen written)"
		)
	end
	if not PhysicsService:IsCollisionGroupRegistered(COLLISION_GROUP) then
		PhysicsService:RegisterCollisionGroup(COLLISION_GROUP)
	end
	PhysicsService:CollisionGroupSetCollidable(COLLISION_GROUP, COLLISION_GROUP, false)
	Players.PlayerAdded:Connect(function(player: Player)
		addPlayer(player)
		refreshFriends(nil)
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		removePlayer(player)
		refreshFriends(player)
	end)
	for _, player in Players:GetPlayers() do
		addPlayer(player)
	end
	refreshFriends(nil)
	RunService.Heartbeat:Connect(onHeartbeat)
end

-- Client API (RemoteFunctions through Knit) -----------------------------------------

function QuaisService.Client:BuyStair(player: Player, ...: any)
	return handle(player, "BuyStair", ...)
end

function QuaisService.Client:Buy(player: Player, ...: any)
	return handle(player, "Buy", ...)
end

function QuaisService.Client:BuyMax(player: Player, ...: any)
	return handle(player, "BuyMax", ...)
end

function QuaisService.Client:BuyNode(player: Player, ...: any)
	return handle(player, "BuyNode", ...)
end

function QuaisService.Client:CollectCrate(player: Player, ...: any)
	return handle(player, "CollectCrate", ...)
end

function QuaisService.Client:RollTitle(player: Player, ...: any)
	return handle(player, "RollTitle", ...)
end

function QuaisService.Client:SetAutoRoll(player: Player, ...: any)
	return handle(player, "SetAutoRoll", ...)
end

function QuaisService.Client:SetTitleLuck(player: Player, ...: any)
	return handle(player, "SetTitleLuck", ...)
end

function QuaisService.Client:BuyMerchant(player: Player, ...: any)
	return handle(player, "BuyMerchant", ...)
end

function QuaisService.Client:EquipTitle(player: Player, ...: any)
	return handle(player, "EquipTitle", ...)
end

function QuaisService.Client:UnequipTitle(player: Player, ...: any)
	return handle(player, "UnequipTitle", ...)
end

-- The daily reward (rule 95): no argument, the server's clock decides
-- (QuaisServerLogic "ClaimDaily"); answers (ok, reason?, day?).
function QuaisService.Client:ClaimDaily(player: Player, ...: any)
	return handle(player, "ClaimDaily", ...)
end

-- The incubators of zone 2 (rule 133): the next machine, then an upgrade
-- ("value", "speed" or "money"), in relics. Collecting is the plates' job.
function QuaisService.Client:BuyIncubator(player: Player, ...: any)
	return handle(player, "BuyIncubator", ...)
end

function QuaisService.Client:UpgradeIncubator(player: Player, ...: any)
	return handle(player, "UpgradeIncubator", ...)
end

-- The merchant of zone 2 (landing 132): one level of an item, in money, in
-- the bazaar.
function QuaisService.Client:BuyBazaar(player: Player, ...: any)
	return handle(player, "BuyBazaar", ...)
end

-- The special upgrades of zone 2 (landing 165): "garderZone1", "ramassage"
-- or "grandBoost", in money, standing in the observatory.
-- The tree of zone 2: one plate, in money or relics, in the tree room.
function QuaisService.Client:BuyNode2(player: Player, ...: any)
	return handle(player, "BuyNode2", ...)
end

function QuaisService.Client:BuySpecial(player: Player, ...: any)
	return handle(player, "BuySpecial", ...)
end

--- A player used a special upgrade's button on the observatory's map table:
--- the same path as the BuySpecial remote.
function QuaisService:BuySpecialFor(player: Player, key: string)
	handle(player, "BuySpecial", key)
end

function QuaisService.Client:StartBoss(player: Player, ...: any)
	return handle(player, "StartBoss", ...)
end

function QuaisService.Client:BuyDoor(player: Player, ...: any)
	return handle(player, "BuyDoor", ...)
end

-- STUDIO ONLY, for tests: every stair, every door, a lot of money and jetons
-- (QuaisServerLogic.devUnlockAll). Refused ("refused") on any server that is
-- not Studio's: nothing live can reach it.
function QuaisService.Client:DevUnlockAll(player: Player)
	if not RunService:IsStudio() then
		return false, "refused"
	end
	local ctx = contexts[player]
	if ctx == nil then
		return false, "error"
	end
	QuaisServerLogic.devUnlockAll(ctx.session)
	trySyncTower(player, ctx)
	return true
end

-- STUDIO ONLY, for tests: adds 1e12 money and 1e9 jetons, on every call
-- (QuaisServerLogic.devGiveMoney). Refused ("refused") on any server that is
-- not Studio's.
function QuaisService.Client:DevGiveMoney(player: Player)
	if not RunService:IsStudio() then
		return false, "refused"
	end
	local ctx = contexts[player]
	if ctx == nil then
		return false, "error"
	end
	QuaisServerLogic.devGiveMoney(ctx.session)
	return true
end

-- STUDIO ONLY, for tests: this run's boss is beaten (QuaisServerLogic
-- .devBeatBoss), so the rebirth can be tried. Refused ("refused") on any
-- server that is not Studio's.
function QuaisService.Client:DevBeatBoss(player: Player)
	if not RunService:IsStudio() then
		return false, "refused"
	end
	local ctx = contexts[player]
	if ctx == nil then
		return false, "error"
	end
	QuaisServerLogic.devBeatBoss(ctx.session)
	return true
end

-- The client listens: from now on snapshots and notices go to it. The notices
-- queued before go out at once (handle), then one snapshot.
function QuaisService.Client:Ready(player: Player, ...: any)
	local ok, reason = handle(player, "Ready", ...)
	local ctx = contexts[player]
	if ctx and QuaisServerLogic.snapshotDue(ctx, false) then
		QuaisService.Client.Snapshot:Fire(
			player,
			QuaisServerLogic.snapshot(ctx, positionOf(player))
		)
	end
	return ok, reason
end

-- The rebirth (QuaisServerLogic "Rebirth": standing in the rebirth room, the
-- boss of the run beaten, the price held). On success the run starts again at
-- the start of the zone: the character respawns at the place's spawn, and the
-- fall rule forgets its safe spot (no step is owned any more).
function QuaisService.Client:Rebirth(player: Player, ...: any)
	local ok, reason = handle(player, "Rebirth", ...)
	if ok then
		fallStates[player] = nil
		task.defer(function()
			if player.Parent ~= nil then
				player:LoadCharacter()
			end
		end)
	end
	return ok, reason
end

-- Only (ok, reason) go back: the landing position stays on the server.
function QuaisService.Client:Teleport(player: Player, ...: any)
	local ok, reason, target = handle(player, "Teleport", ...)
	if ok and type(target) == "table" then
		moveCharacter(player, target)
	end
	return ok, reason
end

return QuaisService
