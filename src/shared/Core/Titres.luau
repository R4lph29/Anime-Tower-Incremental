--!strict
-- Stage 5 of Les Quais, les Titres: a roulette of titles. Pure rules, no
-- Roblox service; the title table lives in QuaisTuning.Titres.
-- selene: allow(incorrect_standard_library_use)
local QuaisTuning = require("../Config/QuaisTuning")

local Tuning = QuaisTuning.Titres
local Entries = Tuning.list

local MAX_EQUIPPED = Tuning.maxEquipped
-- the most the Chance button gives; the chests' luck goes on top (rollLuck)
local MAX_LUCK = Tuning.chance.maxMultiplier

-- Anything with NextNumber(): a Roblox `Random` fits, and so does a seeded
-- stub in headless tests (Lune has no global Random).
export type Rng = { NextNumber: (self: any) -> number }

export type Effects = { moneyMult: number, jetonsMult: number, pickupSpeedMult: number }

-- One bonus line of a title: the money first, then the zone's resources in
-- small (titles rebalance, section 8; references titles-world1). A title in
-- QuaisTuning carries `lines`; an older entry with a single `effect` reads as
-- one line.
export type Line = { key: "moneyMult" | "jetonsMult" | "pickupSpeedMult", value: number }

local Titres = {}

local function clamp(value: number, low: number, high: number): number
	if value ~= value then
		return low
	end
	return math.max(low, math.min(high, value))
end

local function find(titleId: string)
	for _, entry in Entries do
		if entry.id == titleId then
			return entry
		end
	end
	return nil
end

--- One roll yields exactly one title. Walks from the rarest to the most
--- common; an entry hits with probability min(1, luck / oneIn) (luck only
--- applies to entries with oneIn > 1) and the first hit wins. luck below 1,
--- NaN or <= 0 counts as 1; there is no upper bound here (the cap of 4 is on
--- the Chance button, see rollLuck). The common title (oneIn 1) is the
--- fallback, so a roll never fails.
function Titres.roll(rng: Rng, luck: number): string
	local multiplier = clamp(luck, 1, math.huge)
	for i = #Entries, 1, -1 do
		local entry = Entries[i]
		local odds = if entry.oneIn > 1 then multiplier / entry.oneIn else 1
		if rng:NextNumber() < math.min(1, odds) then
			return entry.id
		end
	end
	return Entries[1].id
end

--- The titles that are really worn (rule 84: one): the first maxEquipped
--- known ids of `equipped`, in order, no repeat. An older list holding two
--- titles keeps only its first. A new list; never mutates the input.
function Titres.worn(equipped: { string }): { string }
	local out: { string } = {}
	if type(equipped) ~= "table" then
		return out
	end
	for _, id in equipped do
		if #out >= MAX_EQUIPPED then
			break
		end
		if type(id) == "string" and find(id) ~= nil and table.find(out, id) == nil then
			table.insert(out, id)
		end
	end
	return out
end

--- New worn list after equipping `titleId` (rule 84): an owned title REPLACES
--- the worn one (it goes first, the list is cut to maxEquipped). A title that
--- is not owned, unknown or already worn changes nothing (the worn list, as
--- Titres.worn). Never mutates the inputs.
function Titres.equip(equipped: { string }, titleId: string, owned: { string }): { string }
	local out = Titres.worn(equipped)
	if find(titleId) == nil or table.find(owned, titleId) == nil then
		return out
	end
	if table.find(out, titleId) ~= nil then
		return out
	end
	table.insert(out, 1, titleId)
	while #out > MAX_EQUIPPED do
		table.remove(out)
	end
	return out
end

--- Worn list after a NEW title is drawn: it is worn only when a slot is free
--- (nothing worn yet), never over the worn title. Never mutates the inputs.
function Titres.fill(equipped: { string }, titleId: string, owned: { string }): { string }
	local out = Titres.worn(equipped)
	if #out >= MAX_EQUIPPED then
		return out
	end
	return Titres.equip(out, titleId, owned)
end

--- The bonus lines of a title, money first (the order of its `lines`, or its
--- single `effect`): a fresh list of { key, value }. An unknown id, or a line
--- with a key or a value that is not usable, gives nothing for that line.
function Titres.lines(titleId: string): { Line }
	local out: { Line } = {}
	local entry: any = find(titleId)
	if entry == nil then
		return out
	end
	local source: { any } = entry.lines or { entry.effect }
	for _, line in source do
		local key = line.key
		local value = line.value
		if
			(key == "moneyMult" or key == "jetonsMult" or key == "pickupSpeedMult")
			and type(value) == "number"
			and value == value
			and value > 0
			and value < math.huge
		then
			table.insert(out, { key = key, value = value })
		end
	end
	return out
end

--- Product of the line values of the worn titles (Titres.worn: only the
--- first of an older list of two counts), per key (1 when none). Unknown ids
--- are ignored.
function Titres.effectsOf(equipped: { string }): Effects
	local fx: Effects = { moneyMult = 1, jetonsMult = 1, pickupSpeedMult = 1 }
	for _, id in Titres.worn(equipped) do
		for _, line in Titres.lines(id) do
			if line.key == "moneyMult" then
				fx.moneyMult *= line.value
			elseif line.key == "jetonsMult" then
				fx.jetonsMult *= line.value
			else
				fx.pickupSpeedMult *= line.value
			end
		end
	end
	return fx
end

--- Highest level of a button.
function Titres.maxLevel(button: "chance" | "vitesse"): number
	return Tuning[button].maxLevel
end

--- Luck multiplier of the Chance button: 1 + (max - 1) x level / maxLevel,
--- level clamped to [0, maxLevel] (x4 at the maximum).
function Titres.luckMultiplier(level: number): number
	local cfg = Tuning.chance
	local l = clamp(level, 0, cfg.maxLevel)
	return 1 + (cfg.maxMultiplier - 1) * l / cfg.maxLevel
end

--- Luck from the titles owned (rule 25): 1 + ownedLuckStep x `owned` (x1.6
--- with the six titles of Les Quais). A count that is not a finite number
--- >= 0 counts as 0; only whole titles count.
function Titres.ownedLuck(owned: number?): number
	local n = owned or 0
	if type(n) ~= "number" or n ~= n or n < 0 or n == math.huge then
		n = 0
	end
	return 1 + Tuning.ownedLuckStep * math.floor(n)
end

--- Luck of a roll: min(4, the Chance button's multiplier) x the chests' luck
--- multiplier (Chests.multipliers(...).luck), which goes on top of the
--- button's cap (spec of the Smugglers' Den, "Chance et plafond des Titres"),
--- x the luck of the titles owned (ownedLuck). A chests luck that is not a
--- finite number >= 1 counts as 1.
function Titres.rollLuck(chanceLevel: number, chestsLuck: number, owned: number?): number
	local bonus = if type(chestsLuck) == "number"
			and chestsLuck == chestsLuck
			and chestsLuck >= 1
			and chestsLuck < math.huge
		then chestsLuck
		else 1
	return math.min(MAX_LUCK, Titres.luckMultiplier(chanceLevel)) * bonus * Titres.ownedLuck(owned)
end

--- Seconds between two rolls: 2.4 at level 0 down to 0.8 at level 8, rounded
--- to one decimal, level clamped to [0, maxLevel].
function Titres.rollInterval(level: number): number
	local cfg = Tuning.vitesse
	local l = clamp(level, 0, cfg.maxLevel)
	local raw = math.max(cfg.minInterval, cfg.startInterval - cfg.step * l)
	return math.floor(raw * 10 + 0.5) / 10
end

return Titres
