--!strict
-- Les Quais, client: the link to QuaisService. Connects Snapshot and Notice
-- FIRST, then calls Ready() (the server sends nothing before), retrying with
-- a growing delay when Ready() fails or times out. Keeps the last snapshot
-- and fires `Changed` for the window controllers; every server method goes
-- through `Request`, which ignores a click while the same request is pending
-- and sends a refusal's French text to the toast.
--
-- Owns the one ScreenGui `QuaisHUD` and the one Trove every Quais controller
-- adds its objects to. Contract: docs/quais-client-contract.md.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Knit = require(ReplicatedStorage.Packages.Knit)
local Promise = require(ReplicatedStorage.Packages.Promise)
local Signal = require(ReplicatedStorage.Packages.Signal)
local Trove = require(ReplicatedStorage.Packages.Trove)
local QuaisClientLogic = require(ReplicatedStorage.Shared.Core.QuaisClientLogic)
local QuaisView = require(ReplicatedStorage.Shared.Core.QuaisView)
local Gui = require(script.Parent.Parent.QuaisUi.Gui)

local READY_TIMEOUT = 10 -- seconds for Ready() to answer before a retry
local REQUEST_TIMEOUT = 15 -- seconds before a pending request is given up

local QuaisController = Knit.CreateController({
	Name = "QuaisController",
})

local trove = Trove.new()
local service: any = nil
local snapshot: any = nil
local pending: QuaisClientLogic.Pending = {}
local destroyed = false

-- Fired with the new snapshot (5 Hz). Window controllers render from it.
QuaisController.Changed = trove:Add(Signal.new())
-- Fired with a French text for the toast.
QuaisController.Toast = trove:Add(Signal.new())
-- Fired with every notice of the server as it came (the boss HUD's hit numbers).
QuaisController.Notices = trove:Add(Signal.new())
-- The single Trove of the Quais interface.
QuaisController.Trove = trove
-- The ScreenGui `QuaisHUD`, set in KnitInit.
QuaisController.Root = (nil :: any) :: ScreenGui

--- The last snapshot received, or nil before the first one.
function QuaisController:GetSnapshot(): any
	return snapshot
end

--- Shows `text` in the toast.
function QuaisController:ShowToast(text: string)
	QuaisController.Toast:Fire(text)
end

local function reasonOf(err: any): string
	if Promise.Error.isKind(err, Promise.Error.Kind.TimedOut) then
		return "timeout"
	end
	return "error"
end

-- Calls `method` of QuaisService unless the request `key` is already pending.
local function send(
	key: string,
	quiet: boolean,
	onDone: ((ok: boolean, reason: string?, extra: any) -> ())?,
	method: string,
	...: any
): boolean
	if service == nil or destroyed or not QuaisClientLogic.tryStart(pending, key) then
		return false
	end
	local args = table.pack(...)
	local ok, promise = pcall(function()
		return service[method](service, table.unpack(args, 1, args.n))
	end)
	if not ok then
		QuaisClientLogic.finish(pending, key)
		warn(`[Quais] {method} could not be sent: {promise}`)
		return false
	end
	local function answered(done: any, reason: any, extra: any)
		QuaisClientLogic.finish(pending, key)
		if done ~= true and not quiet then
			QuaisController.Toast:Fire(QuaisView.refusal(reason))
		end
		if onDone then
			onDone(done == true, if type(reason) == "string" then reason else nil, extra)
		end
	end
	local function failed(err: any)
		QuaisClientLogic.finish(pending, key)
		local reason = reasonOf(err)
		if not quiet then
			QuaisController.Toast:Fire(QuaisView.refusal(reason))
		end
		if onDone then
			onDone(false, reason, nil)
		end
	end
	trove:AddPromise(promise:timeout(REQUEST_TIMEOUT):andThen(answered, failed))
	return true
end

--- Calls QuaisService `method(...)` once at a time per `key` (a click while
--- the same request is pending is ignored: false). A refusal reaches the
--- toast; `onDone(ok, reason, extra)` runs after the answer.
function QuaisController:Request(
	key: string,
	onDone: ((ok: boolean, reason: string?, extra: any) -> ())?,
	method: string,
	...: any
): boolean
	return send(key, false, onDone, method, ...)
end

--- Like Request, but a refusal stays silent (crate touches).
function QuaisController:RequestQuiet(
	key: string,
	onDone: ((ok: boolean, reason: string?, extra: any) -> ())?,
	method: string,
	...: any
): boolean
	return send(key, true, onDone, method, ...)
end

-- Ready(), retried after 2 s, 4 s, 8 s, then every 10 s until it answers.
local function ready(attempt: number)
	if destroyed then
		return
	end
	local function retry(why: any)
		if destroyed then
			return
		end
		local delay = QuaisClientLogic.retryDelay(attempt)
		warn(`[Quais] Ready failed ({why}), retry in {delay} s`)
		trove:Add(task.delay(delay, ready, attempt + 1))
	end
	local ok, promise = pcall(function()
		return service:Ready()
	end)
	if not ok then
		retry(promise)
		return
	end
	local function answered(answer: any)
		if answer ~= true then
			retry("refused")
		end
	end
	local function failed(err: any)
		retry(reasonOf(err))
	end
	trove:AddPromise(promise:timeout(READY_TIMEOUT):andThen(answered, failed))
end

function QuaisController:KnitInit()
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	local old = playerGui:FindFirstChild("QuaisHUD")
	if old then
		old:Destroy()
	end
	QuaisController.Root = trove:Add(Gui.make("ScreenGui", {
		Name = "QuaisHUD",
		ResetOnSpawn = false,
		IgnoreGuiInset = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		DisplayOrder = 5,
	}, playerGui))
end

function QuaisController:KnitStart()
	service = Knit.GetService("QuaisService")
	-- the two signals first: the server fires nothing before Ready().
	-- A Knit remote signal has Connect but no Once, so Trove:Connect refuses
	-- it ("did not receive a signal"): connect directly and track the
	-- connection.
	trove:Add(service.Snapshot:Connect(function(snap: any)
		if type(snap) ~= "table" then
			return
		end
		snapshot = snap
		QuaisController.Changed:Fire(snap)
	end))
	trove:Add(service.Notice:Connect(function(notice: any)
		QuaisController.Notices:Fire(notice)
		if type(notice) == "table" and notice.kind == "title" then
			return -- the Titles menu badge receives the notice instead
		end
		local text = QuaisView.notice(notice)
		if text then
			QuaisController.Toast:Fire(text)
		end
	end))
	ready(1)
end

--- Cleans up everything the Quais interface created.
function QuaisController:Destroy()
	destroyed = true
	trove:Clean()
end

return QuaisController
