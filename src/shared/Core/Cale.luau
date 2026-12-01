--!strict
-- Stage 2 of Les Quais, la Cale: contraband found in chests. Pure rules, no
-- Roblox service; the rarity table lives in QuaisTuning.Cale.
-- selene: allow(incorrect_standard_library_use)
local QuaisTuning = require("../Config/QuaisTuning")

local Entries = QuaisTuning.Cale.contraband

-- Anything with NextNumber(): a Roblox `Random` fits, and so does a seeded
-- stub in headless tests (Lune has no global Random).
export type Rng = { NextNumber: (self: any) -> number }

local Cale = {}

--- One opening yields at most one contraband. Walks from the rarest to the
--- most common; an entry hits with probability min(1, luck / oneIn) (luck only
--- applies to entries with oneIn > 1) and the first hit wins. luck <= 0 or NaN
--- counts as 1. The common entry (oneIn 1) is the fallback.
function Cale.rollContraband(rng: Rng, luck: number): string?
	local multiplier = 1
	if luck == luck and luck > 1 then
		multiplier = luck
	end
	for i = #Entries, 1, -1 do
		local entry = Entries[i]
		local odds = if entry.oneIn > 1 then multiplier / entry.oneIn else 1
		if rng:NextNumber() < math.min(1, odds) then
			return entry.id
		end
	end
	return nil
end

--- Most of an item a player can hold; 0 for an unknown id.
function Cale.contrabandCap(itemId: string): number
	for _, entry in Entries do
		if entry.id == itemId then
			return entry.cap
		end
	end
	return 0
end

--- New counts table with one more `itemId`. Unknown ids and items already at
--- their cap leave the counts unchanged. Never mutates the input.
function Cale.applyFind(counts: { [string]: number }, itemId: string): { [string]: number }
	local out: { [string]: number } = table.clone(counts)
	local cap = Cale.contrabandCap(itemId)
	local current = out[itemId] or 0
	if cap > 0 and current < cap then
		out[itemId] = current + 1
	end
	return out
end

return Cale
