--!strict
-- Les Quais, les Titres: the decision of the title reel, pure. The server
-- decides the title (RollTitle); the client then plays a horizontal strip of
-- cards that scrolls fast, slows down and stops exactly on that title. This
-- module picks the cards of the strip, the card it stops on and the speed
-- curve; drawing and ticks are the controller's.

-- Anything with NextNumber(): a Roblox `Random`, or a seeded stub in tests.
export type Rng = { NextNumber: (self: any) -> number }

export type PoolEntry = { id: string, oneIn: number }

export type Plan = {
	cards: { string }, -- the strip, first card to last
	landing: number, -- index in `cards` of the card the reel stops on
	duration: number, -- seconds of the spin
}

local TitleReel = {}

TitleReel.CARDS = 48 -- cards in the strip
TitleReel.LANDING = 44 -- the card the reel stops on; a few follow it, so it is not the last
TitleReel.DURATION = 2.5 -- seconds from the start to the stop
TitleReel.AUTO_DURATION = 1 -- seconds of the short reel an auto roll plays
TitleReel.HIGHLIGHT = 1.6 -- seconds the won title stays highlighted after the stop

-- Cards are drawn at random, the common ones more often (cosmetic: the result
-- never comes from here).
local function weight(entry: PoolEntry): number
	return 1 / (1 + math.log10(math.max(1, entry.oneIn)))
end

local function pick(pool: { PoolEntry }, total: number, rng: Rng): string
	local roll = rng:NextNumber() * total
	for _, entry in pool do
		roll -= weight(entry)
		if roll < 0 then
			return entry.id
		end
	end
	return pool[#pool].id
end

--- The strip for a roll that won `resultId`: CARDS cards from `pool`, with
--- `resultId` on the landing card. An empty pool, or a result that is not in
--- it, gives nil. `duration` (seconds) defaults to DURATION; the auto-roll reel is
--- AUTO_DURATION.
function TitleReel.plan(pool: { PoolEntry }, resultId: string, rng: Rng, duration: number?): Plan?
	local known = false
	local total = 0
	for _, entry in pool do
		known = known or entry.id == resultId
		total += weight(entry)
	end
	if not known then
		return nil
	end
	local cards: { string } = {}
	for i = 1, TitleReel.CARDS do
		cards[i] = if i == TitleReel.LANDING then resultId else pick(pool, total, rng)
	end
	return { cards = cards, landing = TitleReel.LANDING, duration = duration or TitleReel.DURATION }
end

--- Which card sits under the pointer `t` seconds after the start, as a
--- fractional index (1 = the first card centred, `landing` = the stop). Fast
--- at first, then slower and slower (ease out), exactly `landing` from
--- `duration` on.
function TitleReel.position(plan: Plan, t: number): number
	local p = math.clamp(t / plan.duration, 0, 1)
	local eased = 1 - (1 - p) ^ 3
	return 1 + (plan.landing - 1) * eased
end

--- How many card centres the pointer crossed going from position `a` to `b`
--- (one tick sound or pulse each).
function TitleReel.ticks(a: number, b: number): number
	return math.max(0, math.floor(b + 0.5) - math.floor(a + 0.5))
end

--- The titles in `now` (the snapshot's owned list) that are not in `before`,
--- in order: what an auto roll just won. `before` nil (the first snapshot)
--- only learns: nothing is new then. Anything that is not a list of strings
--- counts as empty.
function TitleReel.newTitles(before: { string }?, now: any): { string }
	local out: { string } = {}
	if before == nil or type(now) ~= "table" then
		return out
	end
	local known: { [string]: boolean } = {}
	for _, id in before do
		known[id] = true
	end
	for _, id in now do
		if type(id) == "string" and not known[id] then
			known[id] = true
			table.insert(out, id)
		end
	end
	return out
end

--- The automatic roll a snapshot's `titles` reports (rule 74): its counter
--- `autoRolls` moved past `seen`, so the titles of the last automatic roll
--- (`lastAuto`) are returned, a duplicate as well as a new title, for a reel.
--- Returns those ids (empty when nothing new was rolled) and the counter to
--- remember. `seen` nil (the first snapshot) only learns; a counter that went
--- down (a new session) is learnt too. Anything malformed reads as no roll.
function TitleReel.autoRolled(seen: number?, titles: any): ({ string }, number?)
	local out: { string } = {}
	local count = if type(titles) == "table" then titles.autoRolls else nil
	if type(count) ~= "number" or count ~= count or count < 0 or count == math.huge then
		return out, seen
	end
	if seen ~= nil and count > seen and type(titles.lastAuto) == "table" then
		for _, id in titles.lastAuto do
			if type(id) == "string" then
				table.insert(out, id)
			end
		end
	end
	return out, count
end

--- Whether the spin is over `t` seconds after the start.
function TitleReel.done(plan: Plan, t: number): boolean
	return t >= plan.duration
end

return TitleReel
