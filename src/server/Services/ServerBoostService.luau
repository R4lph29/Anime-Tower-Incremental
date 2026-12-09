--!strict
-- The server boost (rules 107 and 108), server side. Owns the end time of this
-- server's boost; the rules are Core/ServerBoost's (tested headless).
--
-- - A granted receipt of the boost product (QuaisTuning.ServerBoost.productId,
--   routed by ReceiptService) extends the end: 15 minutes from now, or 15 more
--   minutes on the time left, never more than 2 hours left. x2, never more.
-- - The end is the Workspace attribute ServerBoostEnds (in
--   workspace:GetServerTimeNow() seconds): it replicates, so every client,
--   including one that joins during a boost, shows the timer and the sparkles.
-- - QuaisService reads :Multiplier() every frame and gives it to every
--   player's session (QuaisSession.setBoost): Income then doubles every
--   currency gain and every luck.
-- - On each grant every client gets Boosted({ name, userId, endsAt }): the
--   red banner, the sound and the gold burst on the buyer.
-- - Top Boosters of the month (rule 108): each granted PurchaseId adds 1 to
--   the buyer's count in the month's OrderedDataStore ("Boosters_2026_12",
--   UTC); a board near the spawn shows the top 10, read every 60 s.
--
-- Idempotent grant (roblox-monetization): a receipt is first claimed in the
-- receipt DataStore (UpdateAsync on its PurchaseId, written once); only the
-- call that writes the claim applies the boost and counts it, then answers
-- Processed. A receipt already recorded answers Processed with no grant; a
-- DataStore failure answers NotProcessedYet with nothing applied. The claim
-- and the grant are back to back with no yield between them.
local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Knit = require(ReplicatedStorage.Packages.Knit)
local QuaisTuning = require(ReplicatedStorage.Shared.Config.QuaisTuning)
local ServerBoost = require(ReplicatedStorage.Shared.Core.ServerBoost)

local Tuning = QuaisTuning.ServerBoost
local Board = Tuning.board
local IS_STUDIO = RunService:IsStudio()
local BOARD_NAME = "TopBoostersBoard"
local NAME_TRIES = 2
local COUNT_TRIES = 3
local COUNT_RETRY = 6 -- seconds between two tries of the board count

local ServerBoostService = Knit.CreateService({
	Name = "ServerBoostService",
	Client = {
		-- every client: { name: string, userId: number, endsAt: number }
		Boosted = Knit.CreateSignal(),
	},
})

local endsAt: number? = nil
local ledger = ServerBoost.newLedger()
local boardPart: BasePart? = nil

local function now(): number
	return workspace:GetServerTimeNow()
end

--- x2 while this server's boost runs, else 1.
function ServerBoostService:Multiplier(): number
	return ServerBoost.multiplier(endsAt, now())
end

-- Top Boosters of the month ----------------------------------------------------------

-- The requests of one kind this server may still send now (roblox-server-data:
-- budget before a burst). The first request type that exists is read (the
-- newer "OrderedWrite" / "OrderedList", else the older names); none known:
-- no limit seen, the pcall around the request still guards it.
local function budget(kinds: { string }): number
	for _, kind in kinds do
		local ok, value = pcall(function()
			return DataStoreService:GetRequestBudgetForRequestType(
				(Enum.DataStoreRequestType :: any)[kind]
			)
		end)
		if ok and type(value) == "number" then
			return value
		end
	end
	return math.huge
end

local WRITE_BUDGET = { "OrderedWrite", "SetIncrementSortedAsync" }
local LIST_BUDGET = { "OrderedList", "GetSortedAsync" }

local warned: { [string]: boolean } = {}

-- Warns `message` once per server (a Studio without DataStore access would
-- warn every minute otherwise).
local function warnOnce(key: string, message: string)
	if not warned[key] then
		warned[key] = true
		warn(message)
	end
end

local function monthStore(): OrderedDataStore?
	local ok, store = pcall(function()
		return DataStoreService:GetOrderedDataStore(ServerBoost.storeName(os.time(), IS_STUDIO))
	end)
	if not ok then
		warn(`[Boost] no Top Boosters store: {store}`)
		return nil
	end
	return store
end

-- +1 boost for `userId` this month, a few tries with a wait (OrderedDataStore
-- writes are limited per server). Called once per granted PurchaseId.
local function countBoost(userId: number)
	for attempt = 1, COUNT_TRIES do
		if budget(WRITE_BUDGET) > 0 then
			local store = monthStore()
			if store then
				local ok, err = pcall(function()
					store:IncrementAsync(ServerBoost.playerKey(userId), 1)
				end)
				if ok then
					return
				end
				warn(`[Boost] Top Boosters +1 for {userId} failed (try {attempt}): {err}`)
			end
		end
		task.wait(COUNT_RETRY)
	end
end

local names: { [number]: string } = {}

local function nameOf(userId: number): string?
	local present = Players:GetPlayerByUserId(userId)
	if present then
		names[userId] = present.DisplayName
		return present.DisplayName
	end
	if names[userId] then
		return names[userId]
	end
	for _ = 1, NAME_TRIES do
		local ok, name = pcall(function()
			return Players:GetNameFromUserIdAsync(userId)
		end)
		if ok and type(name) == "string" then
			names[userId] = name
			return name
		end
	end
	return nil
end

-- Reads the month's top 10 and writes it on the board part (JSON rows, the
-- month label), for the clients to draw.
local function refreshBoard()
	local part = boardPart
	if part == nil then
		return
	end
	if budget(LIST_BUDGET) <= 0 then
		return
	end
	local store = monthStore()
	if store == nil then
		return
	end
	local ok, page = pcall(function()
		return store:GetSortedAsync(false, Board.top):GetCurrentPage()
	end)
	if not ok then
		warnOnce("read", `[Boost] Top Boosters read failed (warned once): {page}`)
		return
	end
	local entries: { ServerBoost.Entry } = {}
	local found: { [number]: string } = {}
	for _, item in page :: any do
		table.insert(entries, { key = item.key, value = item.value })
		local userId = ServerBoost.userIdOfKey(item.key)
		if userId then
			local name = nameOf(userId)
			if name then
				found[userId] = name
			end
		end
	end
	local rows = ServerBoost.boardRows(entries, found, Board.top)
	local encoded, json = pcall(HttpService.JSONEncode, HttpService, rows)
	if encoded then
		part:SetAttribute(Board.dataAttribute, json)
		part:SetAttribute(Board.monthAttribute, ServerBoost.monthLabel(os.time()))
	end
end

-- The board: a dark plank on two posts near the active spawn, its front face
-- turned toward the spawn (the client mounts the kit SurfaceGui on it).
local function activeSpawn(): SpawnLocation?
	for _, item in workspace:GetDescendants() do
		if item:IsA("SpawnLocation") and item.Enabled then
			return item
		end
	end
	return nil
end

local function boardPiece(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3
): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = true
	part.CastShadow = false
	part.Size = size
	part.CFrame = cf
	part.Color = color
	part.Material = Enum.Material.SmoothPlastic
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = parent
	return part
end

local function buildBoard()
	local spawn = activeSpawn()
	if spawn == nil then
		warn("[Boost] no enabled SpawnLocation: no Top Boosters board")
		return
	end
	local old = workspace:FindFirstChild(BOARD_NAME)
	if old then
		old:Destroy()
	end
	local o, s = Board.offset, Board.size
	local ground = spawn.Position.Y + spawn.Size.Y / 2
	local spot = (spawn.CFrame * CFrame.new(o.x, 0, o.z)).Position
	local hit = workspace:Raycast(spot + Vector3.new(0, 20, 0), Vector3.new(0, -60, 0))
	if hit then
		ground = hit.Position.Y
	end
	local lift = 1.5 -- studs between the ground and the board's bottom
	local center = Vector3.new(spot.X, ground + lift + s.y / 2, spot.Z)
	local facing = Vector3.new(spawn.Position.X, center.Y, spawn.Position.Z)
	local cf = CFrame.lookAt(center, facing)
	local model = Instance.new("Model")
	model.Name = BOARD_NAME
	local plank =
		boardPiece(model, "Board", Vector3.new(s.x, s.y, s.z), cf, Color3.fromRGB(28, 24, 40))
	local postHeight = lift + s.y + 0.4
	for _, side in { -1, 1 } do
		boardPiece(
			model,
			"Post",
			Vector3.new(0.7, postHeight, 0.7),
			cf * CFrame.new(side * (s.x / 2 + 0.35), postHeight / 2 - (lift + s.y / 2), 0),
			Color3.fromRGB(110, 78, 40)
		)
	end
	model.PrimaryPart = plank
	-- always sent to every client (the place streams): the board never streams out
	model.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	-- the month shows even before the first read answers
	plank:SetAttribute(Board.monthAttribute, ServerBoost.monthLabel(os.time()))
	model.Parent = workspace
	boardPart = plank
end

-- The grant -------------------------------------------------------------------------

-- Applies one boost bought by `player` (no yield): the new end, its attribute,
-- the banner on every client, then the board count (async).
local function applyBoost(player: Player)
	endsAt = ServerBoost.extend(endsAt, now())
	workspace:SetAttribute(Tuning.endsAttribute, endsAt)
	ServerBoostService.Client.Boosted:FireAll({
		name = player.DisplayName,
		userId = player.UserId,
		endsAt = endsAt,
	})
	task.spawn(countBoost, player.UserId)
end

local receiptStore: DataStore? = nil
local warnedStudioStore = false

-- Writes the claim of `purchaseId` once: "claimed" (written now), "already"
-- (written before, by this or another server) or "failed" (the store did not
-- answer). In Studio without DataStore access the in-server ledger alone is
-- the record (never on a live server).
local function claim(userId: number, purchaseId: string): "claimed" | "already" | "failed"
	if receiptStore == nil then
		local name = Tuning.receiptStore .. (if IS_STUDIO then Board.studioSuffix else "")
		local ok, store = pcall(function()
			return DataStoreService:GetDataStore(name)
		end)
		receiptStore = if ok then store else nil
	end
	local store = receiptStore
	local already = false
	local ok, err = false, "no receipt store"
	if store then
		ok, err = pcall(function()
			store:UpdateAsync(ServerBoost.playerKey(userId) .. "_" .. purchaseId, function(old: any)
				already = old ~= nil
				if already then
					return nil
				end
				return { t = os.time(), job = game.JobId }
			end)
		end)
	end
	if ok then
		return if already then "already" else "claimed"
	end
	if IS_STUDIO then
		if not warnedStudioStore then
			warnedStudioStore = true
			warn(
				`[Boost] Studio: receipt store unavailable ({err}), the in-server ledger is the record`
			)
		end
		return "claimed"
	end
	warn(`[Boost] receipt {purchaseId} not recorded: {err}`)
	return "failed"
end

-- The receipt of the boost product (ReceiptService): true = Processed.
local function onReceipt(receipt: { [string]: any }): boolean
	local player = Players:GetPlayerByUserId(receipt.PlayerId)
	if player == nil then
		-- Roblox delivers it again where the buyer is
		return false
	end
	local purchaseId = tostring(receipt.PurchaseId)
	local step = ServerBoost.begin(ledger, purchaseId)
	if step == "done" then
		return true
	elseif step == "busy" then
		return false
	end
	local outcome = claim(player.UserId, purchaseId)
	if outcome == "claimed" then
		applyBoost(player)
		return ServerBoost.finish(ledger, purchaseId, "granted")
	end
	return ServerBoost.finish(ledger, purchaseId, outcome)
end

function ServerBoostService:KnitInit()
	Knit.GetService("ReceiptService"):Register(Tuning.productId, onReceipt)
end

function ServerBoostService:KnitStart()
	-- a boost already running (none at start; kept for a hot reload)
	workspace:SetAttribute(Tuning.endsAttribute, endsAt)
	local ok, err = pcall(buildBoard)
	if not ok then
		warn(`[Boost] Top Boosters board not built: {err}`)
	end
	task.spawn(function()
		while true do
			local refreshed, why = pcall(refreshBoard)
			if not refreshed then
				warn(`[Boost] Top Boosters refresh failed: {why}`)
			end
			task.wait(Board.refreshSeconds)
		end
	end)
end

-- STUDIO ONLY, for tests: one boost bought by `player`, as a granted receipt
-- would give it (timer, banner, sparkles, the Studio Top Boosters store).
-- Refused ("refused") on any server that is not Studio's.
function ServerBoostService.Client:DevBoost(player: Player)
	if not IS_STUDIO then
		return false, "refused"
	end
	applyBoost(player)
	task.delay(2, function()
		pcall(refreshBoard)
	end)
	return true
end

return ServerBoostService
