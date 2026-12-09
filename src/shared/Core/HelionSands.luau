--!strict
-- Helion Sands, zone 2: its stairs from 89 to 176, its six rooms and their
-- doors, the two chest rooms ("sables", landing 99; "profonds", landing 154),
-- the special upgrades (landing 165, they act on zone 1) and the bonuses of
-- its loops. The merchant (132) and the boss (176) have their room and door
-- only, for now. Pure rules, no Roblox service;
-- every number is Zone2Tuning's. QuaisSession calls it; Income reads
-- `moneyMultiplier` (it never requires Income, so no require loop).
--
-- A player enters zone 2 after the zone 1 rebirth (rule 16: "Zone N+1
-- requires the rebirth of zone N"): its first stair is refused before it.
-- selene: allow(incorrect_standard_library_use)
local BigNum = require("./BigNum")

-- selene: allow(incorrect_standard_library_use)
local Pricing = require("./Pricing")

-- selene: allow(incorrect_standard_library_use)
local Chests = require("./Chests")

-- selene: allow(incorrect_standard_library_use)
local Incubators = require("./Incubators")

-- selene: allow(incorrect_standard_library_use)
local Bazaar = require("./Bazaar")

-- selene: allow(incorrect_standard_library_use)
local Zone2Tuning = require("../Config/Zone2Tuning")

-- selene: allow(incorrect_standard_library_use)
local QuaisTuning = require("../Config/QuaisTuning")

type BigNum = BigNum.BigNum

local Stairs = Zone2Tuning.Stairs

local HelionSands = {}

--- The rooms of zone 2, bottom to top. "palais" is the boss room of landing
--- 176 ("boss" in Zone2Tuning; zone 1 already has a room "boss").
HelionSands.ROOMS =
	table.freeze({ "sables", "incubateurs", "marchand", "profonds", "speciales", "palais" })

-- a room's key in Zone2Tuning (Stairs.roomSteps, Doors)
local TUNING_KEY: { [string]: string } = { palais = "boss" }

--- The chest room of landing 99 (Zone2Tuning.Sables).
HelionSands.SABLES = Zone2Tuning.Sables

--- The chest room of landing 154 (Zone2Tuning.Profonds).
HelionSands.PROFONDS = Zone2Tuning.Profonds

--- The special upgrades of landing 165 (Zone2Tuning.Speciales), in the order
--- of their buttons on the map table.
HelionSands.SPECIALS = table.freeze({ "garderZone1", "ramassage", "grandBoost" })

--- The first stair of zone 2 (Zone2Tuning.Stairs.first).
HelionSands.FIRST_STAIR = Stairs.first

--- The last stair of zone 2: the boss's landing.
HelionSands.LAST_STAIR = Stairs.roomSteps.boss

--- How many incubators the room holds (Zone2Tuning.Incubators.count).
HelionSands.INCUBATORS = Zone2Tuning.Incubators.count

--- Rebirths needed before the first stair of zone 2.
HelionSands.REBIRTHS_NEEDED = Zone2Tuning.start.rebirths

-- The flights renumbered from 1 (stair FIRST_STAIR is stair 1 of the first
-- flight), the form Pricing.stairCost reads.
local OFFSET = Stairs.first - 1
local FLIGHTS: { Pricing.Flight } = {}
for _, f in Stairs.flights do
	table.insert(FLIGHTS, { to = f.to - OFFSET, start = f.start, growth = f.growth })
end

local function isRoom(room: any): boolean
	return type(room) == "string" and table.find(HelionSands.ROOMS, room) ~= nil
end

--- Whether `room` is a room of zone 2.
HelionSands.isRoom = isRoom

--- Whether stair `index` belongs to zone 2.
function HelionSands.isZoneStair(index: number): boolean
	return index >= HelionSands.FIRST_STAIR
end

--- Price of stair `index` of zone 2 (FIRST_STAIR and up), rounded as zone 1.
function HelionSands.stairCost(index: number): BigNum
	return Pricing.stairCost(index - OFFSET, FLIGHTS)
end

--- Stairs needed to enter a zone 2 room; nil for anything else.
function HelionSands.roomSteps(room: any): number?
	if not isRoom(room) then
		return nil
	end
	return (Stairs.roomSteps :: any)[TUNING_KEY[room] or room]
end

--- Money price of a zone 2 room's door; nil for anything else.
function HelionSands.doorPrice(room: any): number?
	if not isRoom(room) then
		return nil
	end
	return (Zone2Tuning.Doors :: any)[TUNING_KEY[room] or room]
end

--- Whether `rebirths` rebirths open zone 2. Anything not a number is 0.
function HelionSands.rebirthsOpen(rebirths: any): boolean
	local n = if type(rebirths) == "number" and rebirths == rebirths then rebirths else 0
	return n >= HelionSands.REBIRTHS_NEEDED
end

--- Bonuses of a zone 2 chest room's finds: money, relics and strike luck,
--- each 1 + the items' bonuses weighted as Chests.multipliers does (count /
--- cap, shiny x factor). Broken finds give 1 each.
export type SablesBonus = { money: number, relics: number, luck: number }

local function chestBonus(def: any, finds: any): SablesBonus
	local out = { money = 1, relics = 1, luck = 1 }
	for _, item in def.items do
		local count, shiny = Chests.countOf(def, finds, item.id)
		local weight = count / item.cap + def.shiny.factor * shiny / item.cap
		if weight > 0 then
			out.money += (item.bonus.money or 0) * weight
			out.relics += (item.bonus.relics or 0) * weight
			out.luck += (item.bonus.luck or 0) * weight
		end
	end
	return out
end

--- The sables finds' bonuses (landing 99).
function HelionSands.sablesBonus(finds: any): SablesBonus
	return chestBonus(HelionSands.SABLES, finds)
end

--- The deep chest room's finds' bonuses (landing 154).
function HelionSands.profondsBonus(finds: any): SablesBonus
	return chestBonus(HelionSands.PROFONDS, finds)
end

-- Special upgrades (landing 165) ---------------------------------------------------
-- Paid in money, they act on zone 1 (rule 8). `garderZone1` is bought once;
-- `ramassage` has one level per share; `grandBoost` goes on past the crates'
-- money boost MAX. State: { garderZone1: boolean, ramassage: number,
-- grandBoost: number }; anything broken reads as nothing bought.

export type Specials = { garderZone1: boolean, ramassage: number, grandBoost: number }

local SPECIALS = Zone2Tuning.Speciales

local function whole(n: any, max: number): number
	if type(n) ~= "number" or n ~= n or n < 0 then
		return 0
	end
	return math.min(max, math.floor(n))
end

--- The special upgrades of `state` (state.speciales), cleaned.
function HelionSands.specials(state: any): Specials
	local raw = if type(state) == "table" then state.speciales else nil
	if type(raw) ~= "table" then
		return { garderZone1 = false, ramassage = 0, grandBoost = 0 }
	end
	return {
		garderZone1 = raw.garderZone1 == true,
		ramassage = whole(raw.ramassage, #SPECIALS.ramassage.costs),
		grandBoost = whole(raw.grandBoost, SPECIALS.grandBoost.maxLevel),
	}
end

--- The level of special `key` (garderZone1: 0 or 1) and its MAX.
function HelionSands.specialLevel(specials: Specials, key: string): (number, number)
	if key == "garderZone1" then
		return if specials.garderZone1 then 1 else 0, 1
	elseif key == "ramassage" then
		return specials.ramassage, #SPECIALS.ramassage.costs
	end
	return specials.grandBoost, SPECIALS.grandBoost.maxLevel
end

--- Money price of the next level of special `key`; nil at MAX.
function HelionSands.specialPrice(specials: Specials, key: string): BigNum?
	local level, max = HelionSands.specialLevel(specials, key)
	if level >= max then
		return nil
	elseif key == "garderZone1" then
		return BigNum.new(SPECIALS.garderZone1.cost)
	elseif key == "ramassage" then
		return BigNum.new(SPECIALS.ramassage.costs[level + 1])
	end
	local g = SPECIALS.grandBoost
	return Pricing.upgradeCost(g.baseCost, g.costGrowth, level)
end

--- Share of the crates room's rate the crates are picked up at, away from
--- the room (0 before the first level).
function HelionSands.ramassageShare(specials: Specials): number
	if specials.ramassage <= 0 then
		return 0
	end
	return SPECIALS.ramassage.shares[specials.ramassage]
end

--- What `grandBoost` adds on top of the crates' money boost: x growth a
--- level, only once that boost is at its MAX (`boostLevel`, `boostMax`).
function HelionSands.grandBoostMultiplier(
	specials: Specials,
	boostLevel: any,
	boostMax: number
): number
	if specials.grandBoost <= 0 or type(boostLevel) ~= "number" or boostLevel < boostMax then
		return 1
	end
	return SPECIALS.grandBoost.growth ^ specials.grandBoost
end

--- What the other loops of zone 2 add to the incubators (Incubators.Extra):
--- the relics bonus of both chest rooms. The merchant and the second tree
--- add theirs here when they come.
function HelionSands.incubatorExtra(state: any): Incubators.Extra
	local t = if type(state) == "table" then state else {}
	return {
		relics = HelionSands.sablesBonus(t.sables).relics
			* HelionSands.profondsBonus(t.profonds).relics
			* HelionSands.rebirthRelics(t.rebirths)
			* Bazaar.multipliers(t.bazaar).relicsMult
			* HelionSands.treeMult(t.arbre2, "relicsMult"),
		-- the merchant's Desert Wind and the tree: a faster tornado
		spin = Bazaar.multipliers(t.bazaar).spinSpeed * HelionSands.treeMult(t.arbre2, "spinSpeed"),
	}
end

-- The tree of zone 2 (Zone2Tuning.Arbre): eleven plates at the back of the
-- zone 1 tree room, open from the first rebirth. Each plate needs the one
-- before it (`needs`) and costs money ("argent") or relics ("reliques"); each
-- plate bought MULTIPLIES the key of its effect (moneyMult, relicsMult,
-- spinSpeed, strikeLuck, strikeSpeed), as in the simulator.

local treeById: { [string]: any } = {}
for _, plate in Zone2Tuning.Arbre do
	treeById[plate.id] = plate
end

HelionSands.TREE = Zone2Tuning.Arbre

--- Whether `id` is a plate of the zone 2 tree.
function HelionSands.isTreePlate(id: any): boolean
	return type(id) == "string" and treeById[id] ~= nil
end

--- The plate `id` of the zone 2 tree (nil for anything else).
function HelionSands.treePlate(id: any): any
	return if type(id) == "string" then treeById[id] else nil
end

local function ownedTree(owned: any): { [string]: any }
	return if type(owned) == "table" then owned else {}
end

--- Whether plate `id` can be bought next: not owned, the one it needs owned.
function HelionSands.treeCanBuy(owned: any, id: any): boolean
	local plate = HelionSands.treePlate(id)
	local t = ownedTree(owned)
	return plate ~= nil and t[id] ~= true and (plate.needs == nil or t[plate.needs] == true)
end

--- The product of the effects of key `key` over the plates owned (1 if none).
function HelionSands.treeMult(owned: any, key: string): number
	local t = ownedTree(owned)
	local m = 1
	for _, plate in Zone2Tuning.Arbre do
		if t[plate.id] == true and plate.effect.key == key then
			m *= plate.effect.value
		end
	end
	return m
end

--- The relics a rebirth adds (Économie, rule 15): x Zone2Tuning.Rebirth.
--- relicsMultiplier for each rebirth after the first (zone 2's own one is
--- the second); 1 before it. A broken count is 0 rebirths.
function HelionSands.rebirthRelics(rebirths: any): number
	local n = if type(rebirths) == "number"
			and rebirths == rebirths
			and rebirths ~= math.huge
		then math.floor(rebirths)
		else 0
	return Zone2Tuning.Rebirth.relicsMultiplier ^ math.max(0, n - 1)
end

local function incubatorsOf(state: any): Incubators.State?
	local s = if type(state) == "table" then state.incubators else nil
	if type(s) ~= "table" or type(s.levels) ~= "table" then
		return nil
	end
	return s
end

--- The money multiplier zone 2 gives: the incubators' money upgrade times
--- both chest rooms' money bonus times the special `grandBoost` (the crates'
--- money boost past its MAX: Income already holds the boost itself, so its
--- product goes on). 1 when the state has none of them (an old save,
--- BossReference.state()). Income.moneyMultiplier multiplies by it.
function HelionSands.moneyMultiplier(state: any): number
	local t = if type(state) == "table" then state else {}
	local incubators = incubatorsOf(state)
	local fromIncubators = if incubators then Incubators.moneyMultiplier(incubators) else 1
	local boostLevel = if type(t.caisses) == "table" then t.caisses.boost else nil
	return fromIncubators
		* Bazaar.multipliers(t.bazaar).moneyMult
		* HelionSands.treeMult(t.arbre2, "moneyMult")
		* HelionSands.sablesBonus(t.sables).money
		* HelionSands.profondsBonus(t.profonds).money
		* HelionSands.grandBoostMultiplier(
			HelionSands.specials(state),
			boostLevel,
			QuaisTuning.Caisses.boost.maxLevel
		)
end

return HelionSands
