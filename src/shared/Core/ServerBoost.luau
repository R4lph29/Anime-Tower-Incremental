--!strict
-- Les Quais, the server boost (rules 107 and 108), pure. A Developer Product
-- bought by one player gives EVERY player of the server x2 on every currency
-- gain and on every luck, for 15 minutes. The multiplier never goes above x2:
-- each new purchase only adds 15 minutes to the time left, and the time left
-- never goes above 2 hours. Numbers in QuaisTuning.ServerBoost.
--
-- The server owns the end time (ServerBoostService); every income and luck
-- path reads the multiplier through Income (Income.boostFactor), so a later
-- currency only has to read it there too. The simulator never sets it (the sim
-- plays without Robux): an absent boost is x1.
--
-- Also here: the receipt ledger (the in-server half of the idempotent grant,
-- one PurchaseId granted once), the month key of the "Top Boosters of the
-- month" board and its rows.
-- selene: allow(incorrect_standard_library_use)
local QuaisTuning = require("../Config/QuaisTuning")

local Tuning = QuaisTuning.ServerBoost

local ServerBoost = {}

ServerBoost.MULTIPLIER = Tuning.multiplier
ServerBoost.ADD = Tuning.addSeconds
ServerBoost.MAX_REMAINING = Tuning.maxRemaining

local function finite(x: any): boolean
	return type(x) == "number" and x == x and x > -math.huge and x < math.huge
end

--- The end of the boost after one more purchase at `now`: now + ADD when no
--- boost runs (nil, broken or past end), else the end + ADD, never more than
--- now + MAX_REMAINING. `now` broken: the end is left as it was.
function ServerBoost.extend(endsAt: number?, now: number): number?
	if not finite(now) then
		return if finite(endsAt) then endsAt else nil
	end
	if not finite(endsAt) or (endsAt :: number) <= now then
		return now + math.min(ServerBoost.ADD, ServerBoost.MAX_REMAINING)
	end
	return math.min((endsAt :: number) + ServerBoost.ADD, now + ServerBoost.MAX_REMAINING)
end

--- Whether a boost ending at `endsAt` runs at `now` (strictly before the end).
function ServerBoost.isActive(endsAt: any, now: any): boolean
	return finite(endsAt) and finite(now) and now < endsAt
end

--- Seconds left at `now` (0 when no boost runs).
function ServerBoost.remaining(endsAt: any, now: any): number
	if not ServerBoost.isActive(endsAt, now) then
		return 0
	end
	return endsAt - now
end

--- The multiplier at `now`: MULTIPLIER while the boost runs, else 1. Never more.
function ServerBoost.multiplier(endsAt: any, now: any): number
	return if ServerBoost.isActive(endsAt, now) then ServerBoost.MULTIPLIER else 1
end

--- A multiplier read from a session (Income.boostFactor): 1 for anything that
--- is not a finite number above 1, MULTIPLIER at most. x2 never becomes x4.
function ServerBoost.factor(m: any): number
	if not finite(m) or m <= 1 then
		return 1
	end
	return math.min(m, ServerBoost.MULTIPLIER)
end

--- "mm:ss" of `seconds` left, rounded up (a boost with 0.2 s left shows 00:01);
--- minutes go past 59 (a 2 hour boost starts at 120:00).
function ServerBoost.clock(seconds: any): string
	local s = if finite(seconds) and seconds > 0 then math.ceil(seconds - 1e-9) else 0
	return string.format("%02d:%02d", s // 60, s % 60)
end

-- The receipt ledger -------------------------------------------------------------
-- The in-server half of the idempotent grant: a PurchaseId already granted in
-- this server answers "done" (Processed, no second grant); one being handled
-- answers "busy" (NotProcessedYet: the running call settles it). The durable
-- half is the receipt store (ServerBoostService), claimed before the grant.

export type Ledger = { done: { [string]: boolean }, busy: { [string]: boolean } }
export type Begin = "done" | "busy" | "claim"
export type Outcome = "granted" | "already" | "failed"

function ServerBoost.newLedger(): Ledger
	return { done = {}, busy = {} }
end

--- What to do with receipt `purchaseId`: "done" (granted before in this
--- server), "busy" (being handled) or "claim" (go on: it is now busy).
function ServerBoost.begin(ledger: Ledger, purchaseId: string): Begin
	if ledger.done[purchaseId] then
		return "done"
	elseif ledger.busy[purchaseId] then
		return "busy"
	end
	ledger.busy[purchaseId] = true
	return "claim"
end

--- Settles a claimed receipt: "granted" (the boost was applied now) and
--- "already" (the durable record says another call granted it) are done for
--- good and acknowledged (true); "failed" leaves it free for a retry (false:
--- NotProcessedYet, nothing applied).
function ServerBoost.finish(ledger: Ledger, purchaseId: string, outcome: Outcome): boolean
	ledger.busy[purchaseId] = nil
	if outcome == "granted" or outcome == "already" then
		ledger.done[purchaseId] = true
		return true
	end
	return false
end

-- Top Boosters of the month (rule 108) -------------------------------------------

--- "2026_12": the calendar month (UTC) of the unix time `t`.
function ServerBoost.monthKey(t: number): string
	local d = os.date("!*t", math.floor(t)) :: any
	return string.format("%04d_%02d", d.year, d.month)
end

--- "2026-12", the month as the board shows it.
function ServerBoost.monthLabel(t: number): string
	local d = os.date("!*t", math.floor(t)) :: any
	return string.format("%04d-%02d", d.year, d.month)
end

--- The OrderedDataStore of the month: "Boosters_2026_12" ("Boosters_Studio_2026_12"
--- in Studio, so a test never writes the live board).
function ServerBoost.storeName(t: number, studio: boolean): string
	local board = Tuning.board
	local prefix = if studio then board.storePrefix .. board.studioSuffix else board.storePrefix
	return prefix .. "_" .. ServerBoost.monthKey(t)
end

--- The key of a player in the board's store: "player_<UserId>" (the user id as
--- a plain substring, so a right-to-erasure template finds it).
function ServerBoost.playerKey(userId: number): string
	return "player_" .. tostring(math.floor(userId))
end

--- The user id of a board key, nil for a key that is not "player_<digits>".
function ServerBoost.userIdOfKey(key: any): number?
	if type(key) ~= "string" then
		return nil
	end
	local digits = string.match(key, "^player_(%d+)$")
	return if digits then tonumber(digits) else nil
end

export type Entry = { key: string, value: number }
export type Row = { rank: number, userId: number, name: string, count: number }

--- The board's rows from the store's entries (any order): the most boosts
--- first, ties by the smaller user id, at most `top` rows, keys that are not a
--- player's and counts under 1 skipped. `names` maps a user id to the name
--- shown ("Player <id>" when unknown).
function ServerBoost.boardRows(
	entries: { Entry },
	names: { [number]: string },
	top: number
): { Row }
	local rows: { Row } = {}
	for _, entry in entries do
		local userId = ServerBoost.userIdOfKey(entry.key)
		local count = entry.value
		if userId and finite(count) and count >= 1 then
			table.insert(rows, {
				rank = 0,
				userId = userId,
				name = names[userId] or ("Player " .. tostring(userId)),
				count = math.floor(count),
			})
		end
	end
	table.sort(rows, function(a: Row, b: Row): boolean
		if a.count ~= b.count then
			return a.count > b.count
		end
		return a.userId < b.userId
	end)
	local out: { Row } = {}
	for i = 1, math.min(#rows, math.max(0, math.floor(top))) do
		local row = rows[i]
		row.rank = i
		table.insert(out, row)
	end
	return out
end

return ServerBoost
