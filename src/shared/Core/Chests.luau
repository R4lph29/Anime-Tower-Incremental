--!strict
-- Chests, the floor that comes back in every zone under its own name (zone 1:
-- the Smugglers' Den): what a strike
-- (a hammer hit on its floating chest) finds, the counts and their caps, the shiny versions and the multipliers they give to
-- money, jetons and the luck of the Titres. Pure rules, no Roblox service.
-- Every function reads the Chests definition it is given (a ChestsDef, see
-- QuaisTuning; QuaisTuning.SmugglersDen for zone 1), never a global table, so a new
-- Chests floor is a new definition and nothing else.
--
-- Finds come from the network-free server session, but every function still
-- reads them defensively: a count that is not a number, NaN or negative reads
-- as 0, a count over the cap reads as the cap.
-- selene: allow(incorrect_standard_library_use)
local QuaisTuning = require("../Config/QuaisTuning")

export type ChestsDef = QuaisTuning.ChestsDef
export type ChestItem = QuaisTuning.ChestItem

-- Anything with NextNumber(): a Roblox `Random` fits, and so does a seeded
-- stub in headless tests (Lune has no global Random).
export type Rng = { NextNumber: (self: any) -> number }

--- What a player found on a Chests floor: item id -> count, and item id -> count of
--- its shiny version. Each up to the item's cap.
export type Finds = { counts: { [string]: number }, shiny: { [string]: number } }

--- Total multiplier per currency: 1 + the sum of the items' bonuses.
export type Multipliers = { money: number, jetons: number, luck: number }

local Chests = {}

local function tbl(value: any): { [any]: any }
	return if type(value) == "table" then value else {}
end

-- A count as the rules read it: a whole number in [0, cap].
local function countIn(map: any, id: string, cap: number): number
	local n = tbl(map)[id]
	if type(n) ~= "number" or n ~= n or n <= 0 then
		return 0
	end
	return math.floor(math.min(n, cap))
end

local function itemOf(def: ChestsDef, id: any): ChestItem?
	if type(id) ~= "string" then
		return nil
	end
	for _, item in def.items do
		if item.id == id then
			return item
		end
	end
	return nil
end

--- The count of item `id` and of its shiny version, as the rules read them
--- (whole, in [0, cap]); 0, 0 for an id that is not an item of `def`.
function Chests.countOf(def: ChestsDef, finds: Finds, id: string): (number, number)
	local item = itemOf(def, id)
	if item == nil then
		return 0, 0
	end
	local f = tbl(finds)
	return countIn(f.counts, item.id, item.cap), countIn(f.shiny, item.id, item.cap)
end

--- One strike finds at most one item. Walks from the rarest to the most common,
--- skipping every item already at MAX; an item hits with probability
--- min(1, luck / oneIn) and the first hit wins (an item with oneIn 1 always
--- hits). luck below 1, NaN or not a number counts as 1. nil when nothing hits,
--- which is always the case once every item is at MAX.
function Chests.rollStrike(def: ChestsDef, rng: Rng, luck: number, finds: Finds): string?
	local multiplier = if type(luck) == "number" and luck == luck and luck > 1 then luck else 1
	local counts = tbl(finds).counts
	local items = def.items
	for i = #items, 1, -1 do
		local item = items[i]
		if countIn(counts, item.id, item.cap) < item.cap then
			local odds = if item.oneIn > 1 then multiplier / item.oneIn else 1
			if rng:NextNumber() < math.min(1, odds) then
				return item.id
			end
		end
	end
	return nil
end

--- The shiny versions found at one strike: every item found at least once whose
--- shiny is not at MAX comes out shiny with chance 1 / shiny.oneIn (one draw
--- each, from the most common to the rarest; luck plays no part). Never an
--- item that was never found.
function Chests.rollShiny(def: ChestsDef, rng: Rng, finds: Finds): { string }
	local f = tbl(finds)
	local chance = 1 / def.shiny.oneIn
	local out: { string } = {}
	for _, item in def.items do
		if
			countIn(f.counts, item.id, item.cap) > 0
			and countIn(f.shiny, item.id, item.cap) < item.cap
		then
			if rng:NextNumber() < chance then
				table.insert(out, item.id)
			end
		end
	end
	return out
end

--- New finds with one more `id` (its shiny version when `shiny`), up to the
--- item's cap. An id that is not an item of `def`, or the shiny of an item
--- never found, changes nothing. Always a copy: never mutates the input.
function Chests.applyFind(def: ChestsDef, finds: Finds, id: string, shiny: boolean): Finds
	local f = tbl(finds)
	local out: Finds = { counts = table.clone(tbl(f.counts)), shiny = table.clone(tbl(f.shiny)) }
	local item = itemOf(def, id)
	if item == nil then
		return out
	end
	local count, shinyCount = Chests.countOf(def, f :: Finds, item.id)
	if shiny == true then
		if count > 0 then
			out.shiny[item.id] = math.min(item.cap, shinyCount + 1)
		end
	else
		out.counts[item.id] = math.min(item.cap, count + 1)
	end
	return out
end

--- Multiplier per currency: 1 + the sum over the items of
--- bonus x (count / cap + shiny.factor x shiny count / cap). An item gives its
--- whole bonus at MAX, its shiny shiny.factor times that. Unknown ids and
--- broken counts add nothing, so a multiplier is never below 1.
function Chests.multipliers(def: ChestsDef, finds: Finds): Multipliers
	local f = tbl(finds)
	local out: Multipliers = { money = 1, jetons = 1, luck = 1 }
	for _, item in def.items do
		local weight = countIn(f.counts, item.id, item.cap) / item.cap
			+ def.shiny.factor * countIn(f.shiny, item.id, item.cap) / item.cap
		if weight > 0 then
			out.money += (item.bonus.money or 0) * weight
			out.jetons += (item.bonus.jetons or 0) * weight
			out.luck += (item.bonus.luck or 0) * weight
		end
	end
	return out
end

--- Seconds between two strikes: the definition's strikeInterval divided by `speed`
--- (the tree's strikeSpeed). A speed that is not a finite number above 0 counts
--- as 1.
function Chests.strikeInterval(def: ChestsDef, speed: number): number
	local s = if type(speed) == "number"
			and speed == speed
			and speed > 0
			and speed < math.huge
		then speed
		else 1
	return def.strikeInterval / s
end

--- How many items are at MAX (their normal count at the cap).
function Chests.maxed(def: ChestsDef, finds: Finds): number
	local counts = tbl(finds).counts
	local n = 0
	for _, item in def.items do
		if countIn(counts, item.id, item.cap) >= item.cap then
			n += 1
		end
	end
	return n
end

return Chests
