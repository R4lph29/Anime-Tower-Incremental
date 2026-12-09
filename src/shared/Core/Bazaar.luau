--!strict
-- The merchant of Helion Sands (landing 132, the Caravan Bazaar; rule 9,
-- references 35 to 37): six items, each with levels bought one at a time in
-- money. Every Zone2Tuning.Merchant.restockSeconds each item not at MAX comes
-- back in stock with its rarity's chance; a level bought takes it out of
-- stock until a restock brings it back. Each level adds `perLevel` to the
-- multiplier of its keys: moneyMult (money), relicsMult (the incubators'
-- relics), strikeLuck (the luck of zone 2's chest strikes), spinSpeed (the
-- incubators' tornado). Pure rules, no Roblox service.
-- selene: allow(incorrect_standard_library_use)
local BigNum = require("./BigNum")

-- selene: allow(incorrect_standard_library_use)
local Pricing = require("./Pricing")

-- selene: allow(incorrect_standard_library_use)
local Zone2Tuning = require("../Config/Zone2Tuning")

type BigNum = BigNum.BigNum
export type Rng = { NextNumber: (self: any) -> number }

export type State = {
	levels: { [string]: number },
	stock: { [string]: boolean },
	clock: number, -- seconds to the next restock
}

export type Multipliers = {
	moneyMult: number,
	relicsMult: number,
	strikeLuck: number,
	spinSpeed: number,
}

local M = Zone2Tuning.Merchant

local Bazaar = {}

--- The items, in the order of their spots (4 stalls, then 2 stands).
Bazaar.ITEMS = M.items

local byId: { [string]: any } = {}
for _, item in M.items do
	byId[item.id] = item
end

--- Whether `id` is a merchant item of zone 2.
function Bazaar.isItem(id: any): boolean
	return type(id) == "string" and byId[id] ~= nil
end

--- A new bazaar: nothing bought, nothing in stock; the first restock comes
--- on the first tick.
function Bazaar.new(): State
	return { levels = {}, stock = {}, clock = 0 }
end

local function whole(n: any, max: number): number
	if type(n) ~= "number" or n ~= n or n < 0 then
		return 0
	end
	return math.min(max, math.floor(n))
end

--- The level of item `id` (0 for a broken state).
function Bazaar.level(s: any, id: string): number
	local item = byId[id]
	if item == nil or type(s) ~= "table" or type(s.levels) ~= "table" then
		return 0
	end
	return whole(s.levels[id], item.levels)
end

--- Money price of the next level of `id`; nil at MAX or for anything else.
function Bazaar.price(s: any, id: string): BigNum?
	local item = byId[id]
	if item == nil then
		return nil
	end
	local level = Bazaar.level(s, id)
	if level >= item.levels then
		return nil
	end
	return Pricing.upgradeCost(item.baseCost, item.costGrowth, level)
end

--- A restock: each item not at MAX is in stock with its rarity's chance
--- (one draw per item, in the items' order).
function Bazaar.restock(s: State, rng: Rng)
	for _, item in M.items do
		local u = rng:NextNumber()
		local chance = (M.stockChance :: any)[item.rarity] or 0
		s.stock[item.id] = Bazaar.level(s, item.id) < item.levels
			and type(u) == "number"
			and u < chance
	end
end

--- Time passes: a restock every restockSeconds (the first at once).
function Bazaar.tick(s: State, dt: number, rng: Rng)
	if type(dt) ~= "number" or dt ~= dt or dt <= 0 then
		return
	end
	s.clock -= dt
	while s.clock <= 0 do
		Bazaar.restock(s, rng)
		s.clock += M.restockSeconds
	end
end

export type Reason = "unknown" | "max_level" | "out_of_stock" | "not_enough_money"

--- Buys the next level of `id` with `money`: (ok, reason?, money left).
function Bazaar.buy(s: State, id: any, money: BigNum): (boolean, Reason?, BigNum)
	if not Bazaar.isItem(id) then
		return false, "unknown", money
	end
	local price = Bazaar.price(s, id)
	if price == nil then
		return false, "max_level", money
	elseif not s.stock[id] then
		return false, "out_of_stock", money
	elseif not BigNum.gte(money, price) then
		return false, "not_enough_money", money
	end
	s.levels[id] = Bazaar.level(s, id) + 1
	s.stock[id] = false
	return true, nil, BigNum.sub(money, price)
end

--- The multipliers the levels bought give: 1 + the sum of perLevel x level
--- per key. 1 each for a broken state.
function Bazaar.multipliers(s: any): Multipliers
	local out = { moneyMult = 1, relicsMult = 1, strikeLuck = 1, spinSpeed = 1 }
	for _, item in M.items do
		local level = Bazaar.level(s, item.id)
		if level > 0 then
			for key, value in item.perLevel do
				if (out :: any)[key] ~= nil then
					(out :: any)[key] += value * level
				end
			end
		end
	end
	return out
end

--- Seconds to the next restock (0 for a broken state).
function Bazaar.restockIn(s: any): number
	if type(s) ~= "table" or type(s.clock) ~= "number" or s.clock ~= s.clock then
		return 0
	end
	return math.max(0, s.clock)
end

return Bazaar
