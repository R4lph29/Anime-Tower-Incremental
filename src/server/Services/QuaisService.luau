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
local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Knit = require(ReplicatedStorage.Packages.Knit)
local QuaisServerLogic = require(ReplicatedStorage.Shared.Core.QuaisServerLogic)
local QuaisTuning = require(ReplicatedStorage.Shared.Config.QuaisTuning)

type Context = QuaisServerLogic.Context

local COLLISION_GROUP = QuaisTuning.Server.collisionGroup

local QuaisService = Knit.CreateService({
	Name = "QuaisService",
	Client = {
		Snapshot = Knit.CreateSignal(),
		Notice = Knit.CreateSignal(),
	},
})

local contexts: { [Player]: Context } = {}
local worldService: any = nil

local function positionOf(player: Player)
	return worldService:CharacterPosition(player)
end

local function fireNotices(player: Player, ctx: Context)
	for _, notice in QuaisServerLogic.drainNotices(ctx) do
		QuaisService.Client.Notice:Fire(player, notice)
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

local function removePlayer(player: Player)
	contexts[player] = nil
	forgetCharacter(player)
	for _, connection in playerConnections[player] or {} do
		connection:Disconnect()
	end
	playerConnections[player] = nil
end

local function stepPlayer(player: Player, ctx: Context, dt: number)
	local pos = positionOf(player)
	local due = QuaisServerLogic.step(ctx, dt, pos)
	fireNotices(player, ctx)
	applyWalkSpeed(player, ctx)
	if due then
		QuaisService.Client.Snapshot:Fire(player, QuaisServerLogic.snapshot(ctx, pos))
	end
end

local function onHeartbeat(dt: number)
	for player, ctx in contexts do
		local ok, err = pcall(stepPlayer, player, ctx, dt)
		if not ok then
			warn(`[Quais] step of {player.Name} failed: {err}`)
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
	return ok, reason, extra
end

--- A tree tile's prompt was triggered: the same path as the BuyNode remote.
function QuaisService:BuyNodeFor(player: Player, nodeId: string)
	handle(player, "BuyNode", nodeId)
end

function QuaisService:KnitStart()
	worldService = Knit.GetService("QuaisWorldService")
	if not PhysicsService:IsCollisionGroupRegistered(COLLISION_GROUP) then
		PhysicsService:RegisterCollisionGroup(COLLISION_GROUP)
	end
	PhysicsService:CollisionGroupSetCollidable(COLLISION_GROUP, COLLISION_GROUP, false)
	Players.PlayerAdded:Connect(addPlayer)
	Players.PlayerRemoving:Connect(removePlayer)
	for _, player in Players:GetPlayers() do
		addPlayer(player)
	end
	RunService.Heartbeat:Connect(onHeartbeat)
end

-- Client API (RemoteFunctions through Knit) -----------------------------------------

function QuaisService.Client:BuyStair(player: Player, ...: any)
	return handle(player, "BuyStair", ...)
end

function QuaisService.Client:Buy(player: Player, ...: any)
	return handle(player, "Buy", ...)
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

function QuaisService.Client:EquipTitle(player: Player, ...: any)
	return handle(player, "EquipTitle", ...)
end

function QuaisService.Client:UnequipTitle(player: Player, ...: any)
	return handle(player, "UnequipTitle", ...)
end

function QuaisService.Client:StartBoss(player: Player, ...: any)
	return handle(player, "StartBoss", ...)
end

function QuaisService.Client:BossHit(player: Player, ...: any)
	return handle(player, "BossHit", ...)
end

return QuaisService
