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

--- New equipped list. Refuses (returns an unchanged copy) a title that is not
--- owned, already equipped, unknown, or when two titles are already equipped.
--- Never mutates the inputs.
function Titres.equip(equipped: { string }, titleId: string, owned: { string }): { string }
	local out = table.clone(equipped)
	if #out >= MAX_EQUIPPED or find(titleId) == nil then
		return out
	end
	if table.find(owned, titleId) == nil or table.find(out, titleId) ~= nil then
		return out
	end
	table.insert(out, titleId)
	return out
end

--- Product of the effect values of the equipped titles, per key (1 when
--- none). Unknown ids are ignored.
function Titres.effectsOf(equipped: { string }): Effects
	local fx: Effects = { moneyMult = 1, jetonsMult = 1, pickupSpeedMult = 1 }
	for _, id in equipped do
		local entry = find(id)
		if entry then
			local key = entry.effect.key
			if key == "moneyMult" then
				fx.moneyMult *= entry.effect.value
			elseif key == "jetonsMult" then
				fx.jetonsMult *= entry.effect.value
			elseif key == "pickupSpeedMult" then
				fx.pickupSpeedMult *= entry.effect.value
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
