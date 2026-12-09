--!strict
-- The one Developer Product receipt router of the game's code (roblox-monetization:
-- one server-owned receipt path). A service registers its product in KnitInit
-- (ReceiptService:Register(productId, handler)); in KnitStart this router binds
-- ONE MarketplaceService:BindReceiptHandler for the Developer Product receipts,
-- filtered on exactly the registered product ids, and sends each receipt to
-- its product's handler. Nothing is bound when no product is registered (a
-- product id of 0 is "not created yet" and never registered).
--
-- Why a bound handler and not ProcessReceipt: the place's own UIverse kit
-- script ServerScriptService.HUDServer (not in this Rojo tree) already sets
-- MarketplaceService.ProcessReceipt for its shop's products (all of their ids
-- are 0 today, so it grants nothing yet). ProcessReceipt can only have one
-- owner and the last script to set it wins, in no fixed order. A filtered
-- bound handler takes precedence over ProcessReceipt for its own product ids,
-- whatever the start order, and leaves every other product to ProcessReceipt.
-- So: our products are routed here, the kit's (if it ever gets ids) stay with
-- HUDServer, and no product has two owners. Moving the kit's products here
-- and removing HUDServer's ProcessReceipt is the owner's call (a place edit).
--
-- A handler returns true only once its grant is durably done (or was done
-- before): the router then answers Processed. Anything else (false, an error,
-- an unknown product) answers NotProcessedYet, so Roblox delivers it again.
local MarketplaceService = game:GetService("MarketplaceService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Knit = require(ReplicatedStorage.Packages.Knit)

export type Handler = (receipt: { [string]: any }) -> boolean

local ReceiptService = Knit.CreateService({
	Name = "ReceiptService",
	Client = {},
})

local handlers: { [number]: Handler } = {}
local bound: RBXScriptConnection? = nil

local function route(receipt: any): Enum.ReceiptDecision
	local productId = if type(receipt) == "table" then receipt.ProductId else nil
	local handler = if type(productId) == "number" then handlers[productId] else nil
	if handler == nil then
		warn(`[Receipts] no handler for product {productId}: left unprocessed`)
		return Enum.ReceiptDecision.NotProcessedYet
	end
	local ok, processed = pcall(handler, receipt)
	if not ok then
		warn(`[Receipts] product {productId} failed: {processed}`)
		return Enum.ReceiptDecision.NotProcessedYet
	end
	if processed == true then
		return Enum.ReceiptDecision.Processed
	end
	return Enum.ReceiptDecision.NotProcessedYet
end

--- Routes the receipts of `productId` to `handler`. Call it in KnitInit. A
--- product id that is not a whole number above 0 is ignored (false): the
--- product is not created yet. A product has one handler only.
function ReceiptService:Register(productId: number, handler: Handler): boolean
	if type(productId) ~= "number" or productId <= 0 or productId % 1 ~= 0 then
		return false
	end
	assert(bound == nil, "[Receipts] register products in KnitInit, before the router binds")
	assert(handlers[productId] == nil, `[Receipts] product {productId} already has a handler`)
	handlers[productId] = handler
	return true
end

function ReceiptService:KnitStart()
	local ids: { number } = {}
	for productId in handlers do
		table.insert(ids, productId)
	end
	if #ids == 0 then
		return
	end
	table.sort(ids)
	local ok, connection = pcall(function()
		return MarketplaceService:BindReceiptHandler(Enum.ReceiptType.DeveloperProduct, route, ids)
	end)
	if ok then
		bound = connection
	else
		warn(
			`[Receipts] BindReceiptHandler failed, products {table.concat(ids, ", ")} unbound: {connection}`
		)
	end
end

return ReceiptService
