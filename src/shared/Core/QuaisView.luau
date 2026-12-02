--!strict
-- What the Quais interface shows, from the server's snapshot: pure, no Roblox
-- service, no engine type. Every function takes the snapshot exactly as
-- QuaisService sends it (docs/quais-client-contract.md) and returns plain
-- tables of strings, booleans and numbers; the GUI draws them and decides
-- nothing. The French texts come from QuaisText.
--
-- The server stays authoritative: a "buy" state only says the click is worth
-- sending. Affordability uses the exact fields (BigNum.gte on money parts,
-- `amount` for jetons), never the display `text`.
--
-- A snapshot is never changed. A missing, old or broken field never raises:
-- it falls back to a default (zero, locked, not owned), so one bad packet
-- cannot break the whole interface.
-- selene: allow(incorrect_standard_library_use)
local BigNum = require("./BigNum")

-- selene: allow(incorrect_standard_library_use)
local QuaisRequests = require("./QuaisRequests")

-- selene: allow(incorrect_standard_library_use)
local QuaisText = require("../Config/QuaisText")

-- selene: allow(incorrect_standard_library_use)
local QuaisTuning = require("../Config/QuaisTuning")

-- selene: allow(incorrect_standard_library_use)
local ArbreLayout = require("../Config/ArbreLayout")

-- selene: allow(incorrect_standard_library_use)
local Registre = require("./Registre")

-- selene: allow(incorrect_standard_library_use)
local Caisses = require("./Caisses")

-- selene: allow(incorrect_standard_library_use)
local Titres = require("./Titres")

-- selene: allow(incorrect_standard_library_use)
local Cale = require("./Cale")

type BigNum = BigNum.BigNum

export type RowState = "buy" | "maxed" | "poor" | "locked" | "info"

export type Row = {
	id: string,
	kind: "button" | "node" | "info",
	label: string,
	detail: string,
	price: string?,
	currency: string?,
	state: RowState,
	canBuy: boolean,
	level: string?,
	effect: string?, -- a button's value now (and after the next level): "x1,25 » x1,56"
}

export type Hud = {
	money: string,
	moneyPerSecond: string,
	jetons: { text: string, perSecond: string }?,
	stairs: string,
	room: string?,
	nextRoom: string?,
}

export type Panel = { title: string, rows: { Row } }

export type TeleportEntry = {
	room: string,
	name: string,
	enabled: boolean,
	alert: boolean,
	hint: string?,
	percent: number, -- whole, 0..100: how much of the room is done
	percentText: string, -- "40 % terminé"
}

export type CaleRow = {
	id: string,
	name: string,
	odds: string,
	count: number,
	cap: number,
	progress: string,
	found: boolean,
	buff: string,
}

export type BossView = {
	visible: boolean,
	hpFraction: number,
	lives: number,
	status: string,
	canStart: boolean,
	canHit: boolean,
}

export type TitleRow = {
	id: string,
	name: string,
	odds: string,
	effect: string?,
	owned: boolean,
	equipped: boolean,
	canEquip: boolean,
	canUnequip: boolean,
}

export type TitlesView = {
	owned: { TitleRow }, -- the titles drawn, in roulette order
	all: { TitleRow }, -- every title of the roulette, owned or not
	equippedCount: number,
	slots: number,
}

export type TreeLabel = { text: string, enabled: boolean }

--- A room's door on its landing (doorLook): `price` the door's price in the
--- money ("" once open), `hint` the line under it ("" once open).
export type DoorLook = {
	state: "locked" | "poor" | "buyable" | "open",
	price: string,
	hint: string,
}

export type RouletteView = {
	visible: boolean, -- in the titres only
	canRoll: boolean, -- a manual roll would be accepted now
	autoRoll: boolean,
	auto: string, -- "Tirage auto : activé"
	cooldown: string, -- "Prochain tirage dans 3 s" or "Tirage prêt"
	price: string, -- "100 argent"
}

local ROOMS = QuaisRequests.ROOMS
local SLOTS = QuaisTuning.Titres.maxEquipped
local EPS = 1e-9
local T = QuaisText

local QuaisView = {}

-- Reading the snapshot safely --------------------------------------------------

local function tbl(value: any): { [any]: any }
	return if type(value) == "table" then value else {}
end

local function isFinite(value: any): boolean
	return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

local function num(value: any, default: number): number
	return if isFinite(value) then value else default
end

local function roomName(id: any): string?
	if type(id) ~= "string" then
		return nil
	end
	return (T.rooms :: any)[id]
end

-- A set of the strings of an array (anything else ignored).
local function stringSet(list: any): { [string]: boolean }
	local out: { [string]: boolean } = {}
	if type(list) == "table" then
		for _, value in list do
			if type(value) == "string" then
				out[value] = true
			end
		end
	end
	return out
end

-- The BigNum of number parts { m, e }: nil when they are not numbers; a
-- negative or zero mantissa is zero (a BigNum is never negative).
local function bigOf(parts: any): BigNum?
	if type(parts) ~= "table" or not isFinite(parts.m) or not isFinite(parts.e) then
		return nil
	end
	local m: number, e: number = parts.m, parts.e
	if m <= 0 then
		return BigNum.ZERO
	elseif m >= 1 and m < 10 then
		return { m = m, e = e }
	end
	return BigNum.fromParts(m, e)
end

-- The display text of number parts: the server's `text` when the parts are
-- sound, else formatted here; "0" for anything broken or negative.
local function textOf(parts: any): string
	local value = bigOf(parts)
	if value == nil then
		return "0"
	elseif value.m > 0 and type(parts.text) == "string" then
		return parts.text
	end
	return BigNum.format(value)
end

-- An exact jetons amount (`amount`), nil when missing or broken.
local function amountOf(parts: any): number?
	if type(parts) ~= "table" or not isFinite(parts.amount) then
		return nil
	end
	return math.max(0, parts.amount)
end

-- Whether the snapshot's money or jetons cover `price` in `currency`. A price
-- that is negative or not finite is a broken packet: never affordable (a held
-- balance is clamped at zero, a price is not).
local function affords(snap: { [any]: any }, currency: string, price: any): boolean
	if type(price) ~= "table" then
		return false
	end
	if currency == "jetons" then
		if not isFinite(price.amount) or price.amount < 0 then
			return false
		end
		local held, cost = amountOf(snap.jetons), amountOf(price)
		return held ~= nil and cost ~= nil and held >= cost
	end
	if not isFinite(price.m) or price.m < 0 then
		return false
	end
	local held, cost = bigOf(snap.money), bigOf(price)
	return held ~= nil and cost ~= nil and BigNum.gte(held, cost)
end

-- Formatting -------------------------------------------------------------------

-- A whole number: "12".
local function whole(n: number): string
	if math.abs(n) >= 2 ^ 53 then
		return tostring(n)
	end
	return string.format("%d", math.floor(n + EPS))
end

-- A short decimal: 1.1 -> "1.1", 2 -> "2", 12.000000000000002 -> "12".
local function decimal(n: number): string
	if math.abs(n) >= 2 ^ 53 then
		return tostring(n)
	end
	local text = string.format("%.2f", n)
	text = string.gsub(text, "0+$", "")
	text = string.gsub(text, "%.$", "")
	return text
end

-- Thousands apart: 100000 -> "100 000".
local function grouped(n: number): string
	local digits = whole(n)
	local out = ""
	while #digits > 3 do
		out = " " .. string.sub(digits, -3) .. out
		digits = string.sub(digits, 1, -4)
	end
	return digits .. out
end

local function perSecond(parts: any): string
	return string.format(T.hud.perSecond, textOf(parts))
end

-- HUD ----------------------------------------------------------------------------

--- Money and its per second, the jetons (only inside the zone), the stair
--- counter, the room and what the next room still needs.
function QuaisView.hud(snap: any): Hud
	local s = tbl(snap)
	local stairs = tbl(s.stairs)
	local world = tbl(s.world)

	local jetons = nil
	if world.inZone == true then
		jetons = { text = textOf(s.jetons), perSecond = perSecond(s.jetonsPerSecond) }
	end

	local nextRoom: string? = nil
	local nextName = roomName(s.nextRoom)
	if nextName then
		local steps = math.max(0, math.floor(num(s.stairsToNextRoom, 0) + EPS))
		if steps >= 2 then
			nextRoom = string.format(T.hud.nextRoomSteps, nextName, whole(steps))
		elseif steps == 1 then
			nextRoom = string.format(T.hud.nextRoomStep, nextName)
		else
			nextRoom = string.format(T.hud.nextRoomDoor, nextName)
		end
	end

	return {
		money = textOf(s.money),
		moneyPerSecond = perSecond(s.incomePerSecond),
		jetons = jetons,
		stairs = string.format(
			T.hud.stairs,
			whole(math.max(0, num(stairs.count, 0))),
			whole(num(stairs.total, QuaisTuning.Stairs.total))
		),
		room = roomName(s.room),
		nextRoom = nextRoom,
	}
end

-- Panels -------------------------------------------------------------------------

-- 0.8 -> "0,8", 10 -> "10", 1.5625 -> "1,56": two decimals, no trailing zeros,
-- a comma like the rest of the French texts
local function plain(n: number): string
	local text = string.format("%.2f", n)
	text = string.gsub(text, "0+$", "")
	text = string.gsub(text, "%.$", "")
	text = string.gsub(text, "%.", ",")
	return text
end

local function secondsText(n: number): string
	return string.format(T.ui.seconds, plain(n))
end

local function multiplierText(n: number): string
	return string.format(T.ui.multiplier, plain(n))
end

-- what a button gives at `level`, as the text shown on its column
local EFFECTS: { [string]: (level: number) -> string } = {
	rendement = function(level)
		return multiplierText(QuaisTuning.Registre.rendement.growth ^ level)
	end,
	frequence = function(level)
		return secondsText(Registre.interval(level))
	end,
	vitesse = function(level)
		return multiplierText(Registre.speedMultiplier(level))
	end,
	valeur = function(level)
		return string.format(T.ui.jetonsEach, plain(Caisses.jetonsPerCrate(level)))
	end,
	apparition = function(level)
		return secondsText(Caisses.spawnInterval(level))
	end,
	boost = function(level)
		return multiplierText(Caisses.moneyBoost(level))
	end,
	titresChance = function(level)
		return multiplierText(Titres.luckMultiplier(level))
	end,
	titresVitesse = function(level)
		return secondsText(Titres.rollInterval(level))
	end,
}

--- The effect text of button `id` at `level`: its value now, then » the value
--- after one more level unless it is at its maximum. "" for an unknown id.
local function effectText(id: string, level: number, maxLevel: number): string
	local value = EFFECTS[id]
	if value == nil then
		return ""
	end
	local now = value(level)
	if level >= maxLevel then
		return now
	end
	return string.format(T.ui.effectChange, now, value(level + 1))
end

local function buttonRow(s: { [any]: any }, info: QuaisRequests.ButtonInfo): Row
	local b = tbl(tbl(s.buttons)[info.id])
	local text = (T.buttons :: any)[info.id]
	local maxLevel = math.max(0, num(b.maxLevel, info.maxLevel))
	local level = math.max(0, num(b.level, 0))
	local maxed = b.maxed == true or level >= maxLevel
	local currency: string = if b.currency == "argent" or b.currency == "jetons"
		then b.currency
		else info.currency
	local state: RowState = if maxed
		then "maxed"
		elseif affords(s, currency, b.price) then "buy"
		else "poor"
	return {
		id = info.id,
		kind = "button",
		label = text.name,
		detail = text.description,
		effect = effectText(info.id, math.floor(level), math.floor(maxLevel)),
		price = if maxed then nil else textOf(b.price),
		currency = if maxed then nil else (T.currencies :: any)[currency],
		state = state,
		canBuy = state == "buy",
		level = string.format(T.panel.level, whole(level), whole(maxLevel)),
	}
end

local function buttonRows(s: { [any]: any }, room: string): { Row }
	local rows: { Row } = {}
	for _, info in QuaisRequests.BUTTONS do
		if info.room == room then
			table.insert(rows, buttonRow(s, info))
		end
	end
	return rows
end

local function infoRow(id: string, label: string, detail: string): Row
	return {
		id = id,
		kind = "info",
		label = label,
		detail = detail,
		state = "info",
		canBuy = false,
	}
end

-- A manual roll would be accepted now: no cooldown and the money for it.
local function canRoll(s: { [any]: any }): boolean
	local roll = tbl(s.roll)
	return num(roll.cooldown, 0) <= EPS and affords(s, "argent", roll.price)
end

local function rouletteRow(s: { [any]: any }): Row
	local roll = tbl(s.roll)
	local row = infoRow(
		"roulette",
		T.panel.roulette,
		string.format(
			T.panel.rouletteDetail,
			decimal(num(roll.luck, 1)),
			decimal(num(roll.interval, 0)),
			if s.autoRoll == true then T.panel.autoOn else T.panel.autoOff
		)
	)
	row.price = textOf(roll.price)
	row.currency = T.currencies.argent
	row.canBuy = canRoll(s)
	return row
end

-- A node's state: owned, buyable and affordable, buyable only, or locked.
local function nodeState(s: { [any]: any }, node: ArbreLayout.Node): (RowState, any)
	local tree = tbl(s.tree)
	local price = tbl(tree.prices)[node.id]
	local currency = tbl(price).currency
	if currency ~= "argent" and currency ~= "jetons" then
		currency = node.currency
	end
	if stringSet(tree.owned)[node.id] then
		return "maxed", price
	elseif stringSet(tree.buyable)[node.id] then
		return if affords(s, currency, price) then "buy" else "poor", price
	end
	return "locked", price
end

local function nodeRow(s: { [any]: any }, node: ArbreLayout.Node): Row
	local text = (T.nodes :: any)[node.id] or { name = node.id, description = "%s" }
	local value = node.effect.value * (if node.effect.key == "goldenShare" then 100 else 1)
	local state, price = nodeState(s, node)
	local currency = tbl(price).currency
	if currency ~= "argent" and currency ~= "jetons" then
		currency = node.currency
	end
	return {
		id = node.id,
		kind = "node",
		label = text.name,
		detail = string.format(text.description, decimal(value)),
		price = if state == "maxed" then nil else textOf(price),
		currency = if state == "maxed" then nil else (T.currencies :: any)[currency],
		state = state,
		-- bought by walking onto its tile (BuyNode); the row only informs
		canBuy = state == "buy",
	}
end

local function caleRows(s: { [any]: any }): { Row }
	local found = 0
	for _, entry in QuaisView.caleIndex(s) do
		if entry.found then
			found += 1
		end
	end
	return {
		infoRow("coffres", T.panel.caleChests, T.panel.caleChestsDetail),
		infoRow("revenu", T.panel.caleIncome, perSecond(s.incomePerSecond)),
		infoRow(
			"index",
			T.panel.caleIndex,
			string.format(T.panel.caleIndexDetail, whole(found), whole(#QuaisTuning.Cale.items))
		),
	}
end

--- The panel of the room the player stands in (`snap.room`); walking gives a
--- title saying so and no row.
function QuaisView.panel(snap: any): Panel
	local s = tbl(snap)
	local room = s.room
	local title = roomName(room)
	if title == nil then
		return { title = T.panel.walking, rows = {} }
	end
	local rows: { Row }
	if room == "registre" or room == "caisses" then
		rows = buttonRows(s, room)
	elseif room == "titres" then
		rows = buttonRows(s, room)
		table.insert(rows, rouletteRow(s))
	elseif room == "arbre" then
		rows = {}
		for _, node in ArbreLayout do
			table.insert(rows, nodeRow(s, node))
		end
	elseif room == "cale" then
		rows = caleRows(s)
	else
		local boss = QuaisView.boss(s)
		local row = infoRow("boss", T.panel.boss, boss.status)
		row.canBuy = boss.canStart
		rows = { row }
	end
	return { title = title :: string, rows = rows }
end

-- Teleport window ----------------------------------------------------------------

-- Whole percent of `done` out of `total`, rounded down (100 only when all is
-- done); 0 when there is nothing to count.
local function percentOf(done: number, total: number): number
	if total <= 0 then
		return 0
	end
	return math.clamp(math.floor(100 * done / total + EPS), 0, 100)
end

-- How much of a room is done, 0..100, from the snapshot alone: the levels
-- bought over the max levels of its buttons (registre, caisses, titres), the
-- owned nodes over all nodes (arbre), the Cale items found over the caps
-- (cale), and 100 once Capitaine Ronce is beaten (boss). A missing field
-- counts as 0.
local function roomPercent(s: { [any]: any }, room: string): number
	if room == "arbre" then
		local owned = stringSet(tbl(s.tree).owned)
		local count = 0
		for _, node in ArbreLayout do
			if owned[node.id] then
				count += 1
			end
		end
		return percentOf(count, #ArbreLayout)
	elseif room == "cale" then
		local found, caps = 0, 0
		for _, entry in QuaisView.caleIndex(s) do
			found += entry.count
			caps += entry.cap
		end
		return percentOf(found, caps)
	elseif room == "boss" then
		return if tbl(s.boss).defeated == true then 100 else 0
	end
	local levels, maxLevels = 0, 0
	local buttons = tbl(s.buttons)
	for _, info in QuaisRequests.BUTTONS do
		if info.room == room then
			local b = tbl(buttons[info.id])
			local maxLevel = math.max(0, math.floor(num(b.maxLevel, info.maxLevel) + EPS))
			levels += math.clamp(math.floor(num(b.level, 0) + EPS), 0, maxLevel)
			maxLevels += maxLevel
		end
	end
	return percentOf(levels, maxLevels)
end

--- The door of `room` on its landing, as drawn there (QuaisDoorController):
--- "open" once it is bought (its leaves open, no plate). A shut door always
--- shows its price, with a line under it: "locked" while the room's steps
--- (its landing included) are not all owned, the line telling how many are
--- missing (and a red "Verrouillé" tag on the plate); "poor" when the money
--- does not pay it (the price in red); "buyable" (the price in green). nil
--- for anything not a room.
function QuaisView.doorLook(snap: any, room: any): DoorLook?
	local s = tbl(snap)
	local need = if type(room) == "string" then (QuaisTuning.Stairs.roomSteps :: any)[room] else nil
	if type(need) ~= "number" then
		return nil
	end
	if tbl(s.doors)[room] == true then
		return { state = "open", price = "", hint = "" }
	end
	local price = tbl(s.doorPrices)[room]
	local text = string.format(T.ui.price, textOf(price), T.currencies.argent)
	local missing = need - math.max(0, math.floor(num(tbl(s.stairs).count, 0) + EPS))
	if missing > 0 then
		local hint = if missing == 1
			then T.ui.doorStep
			else string.format(T.ui.doorSteps, tostring(missing))
		return { state = "locked", price = text, hint = hint }
	elseif affords(s, "argent", price) then
		return { state = "buyable", price = text, hint = T.ui.doorBuy }
	end
	return { state = "poor", price = text, hint = T.ui.doorPoor }
end

--- The six rooms in tower order: clickable when `teleport[room]`, a red "!"
--- when `canUpgrade[room]`, for a locked room what it still needs, and for
--- every room how much of it is done ("40 % terminé").
function QuaisView.teleport(snap: any): { TeleportEntry }
	local s = tbl(snap)
	local teleport = tbl(s.teleport)
	local canUpgrade = tbl(s.canUpgrade)
	local count = num(tbl(s.stairs).count, 0)
	local out: { TeleportEntry } = {}
	for _, room in ROOMS do
		local percent = roomPercent(s, room)
		local enabled = teleport[room] == true
		local hint: string? = nil
		if not enabled then
			local needed = (QuaisTuning.Stairs.roomSteps :: any)[room] :: number
			if count >= needed then
				local price = tbl(s.doorPrices)[room]
				local value = bigOf(price)
				local text = if value ~= nil and value.m == 0
					then T.teleport.freeDoor
					else textOf(price)
				hint = string.format(T.teleport.door, text)
			else
				hint = T.teleport.steps
			end
		end
		table.insert(out, {
			room = room,
			name = (T.rooms :: any)[room],
			enabled = enabled,
			alert = canUpgrade[room] == true,
			hint = hint,
			percent = percent,
			percentText = string.format(T.teleport.percent, whole(percent)),
		})
	end
	return out
end

-- Index of the Cale ---------------------------------------------------------------

local CURRENCIES = { "money", "jetons", "luck" }

-- What an item gives at MAX, per currency, from the Cale rules:
-- "Argent : ×4 · Jetons : ×2.5 · Chance : ×2".
local function buffOf(item: QuaisTuning.CaleItem): string
	local def = QuaisTuning.Cale
	local mult = Cale.multipliers(def, { counts = { [item.id] = item.cap }, shiny = {} }) :: any
	local parts: { string } = {}
	for _, key in CURRENCIES do
		if mult[key] > 1 + EPS then
			local label = (T.ui.cale.currencies :: any)[key]
			table.insert(parts, string.format(T.ui.cale.bonus, label, decimal(mult[key])))
		end
	end
	return table.concat(parts, T.ui.cale.separator)
end

-- The Cale items of the snapshot (`cale.items`, an array) by id.
local function caleItemsById(snap: any): { [string]: { [any]: any } }
	local out: { [string]: { [any]: any } } = {}
	for _, row in tbl(tbl(tbl(snap).cale).items) do
		if type(row) == "table" and type(row.id) == "string" then
			out[row.id] = row
		end
	end
	return out
end

--- One row per item of the Cale, from the most common to the rarest; an
--- unfound one keeps its odds and hides its buff.
function QuaisView.caleIndex(snap: any): { CaleRow }
	local items = caleItemsById(snap)
	local out: { CaleRow } = {}
	for _, entry in QuaisTuning.Cale.items do
		local c = tbl(items[entry.id])
		local cap = math.max(0, math.floor(num(c.cap, entry.cap) + EPS))
		local count = math.clamp(math.floor(num(c.count, 0) + EPS), 0, cap)
		local found = count > 0
		table.insert(out, {
			id = entry.id,
			name = (T.caleItems :: any)[entry.id] or entry.id,
			odds = string.format(T.cale.odds, grouped(entry.oneIn)),
			count = count,
			cap = cap,
			progress = string.format(
				if cap > 0 and count >= cap then T.cale.maxed else T.cale.progress,
				whole(count),
				whole(cap)
			),
			found = found,
			buff = if found then buffOf(entry) else T.cale.hidden,
		})
	end
	return out
end

-- Boss -----------------------------------------------------------------------------

--- The boss bar and its buttons (shown in the boss room).
function QuaisView.boss(snap: any): BossView
	local s = tbl(snap)
	local b = tbl(s.boss)
	local visible = s.room == "boss"
	local active = b.active == true
	local defeated = b.defeated == true
	local restartIn = math.max(0, num(b.restartIn, 0))
	local hitCooldown = math.max(0, num(b.hitCooldown, 0))
	local lives = math.max(0, math.floor(num(b.lives, QuaisTuning.Boss.lives) + EPS))
	local status
	if defeated then
		status = T.boss.defeated
	elseif active then
		status = string.format(T.boss.fighting, lives)
	elseif restartIn > EPS then
		status = string.format(T.boss.restart, math.ceil(restartIn - EPS))
	else
		status = T.boss.ready
	end
	return {
		visible = visible,
		hpFraction = math.clamp(num(b.hpFraction, if defeated then 0 else 1), 0, 1),
		lives = lives,
		status = status,
		canStart = visible and not active and not defeated and restartIn <= EPS,
		canHit = active and hitCooldown <= EPS,
	}
end

-- Titles ---------------------------------------------------------------------------

--- The titles inventory: two slots; a title is equipped from those drawn.
--- `calfat` (pickupSpeedMult) shows no effect: it has none in this lot.
function QuaisView.titles(snap: any): TitlesView
	local titles = tbl(tbl(snap).titles)
	local owned = stringSet(titles.owned)
	local equipped = stringSet(titles.equipped)
	local equippedCount = 0
	for _, entry in QuaisTuning.Titres.list do
		if equipped[entry.id] then
			equippedCount += 1
		end
	end
	local ownedRows: { TitleRow } = {}
	local all: { TitleRow } = {}
	for _, entry in QuaisTuning.Titres.list do
		local key = entry.effect.key
		local label = (T.effects :: any)[key]
		local effect = if key == "pickupSpeedMult" or label == nil
			then nil
			else string.format(T.titlesView.effect, label, decimal(entry.effect.value))
		local isOwned = owned[entry.id] == true
		local isEquipped = isOwned and equipped[entry.id] == true
		local row: TitleRow = {
			id = entry.id,
			name = (T.titles :: any)[entry.id] or entry.id,
			odds = string.format(T.cale.odds, grouped(entry.oneIn)),
			effect = effect,
			owned = isOwned,
			equipped = isEquipped,
			canEquip = isOwned and not isEquipped and equippedCount < SLOTS,
			canUnequip = isEquipped,
		}
		table.insert(all, row)
		if isOwned then
			table.insert(ownedRows, row)
		end
	end
	return { owned = ownedRows, all = all, equippedCount = equippedCount, slots = SLOTS }
end

-- Tree tiles -----------------------------------------------------------------------

--- The text of a tree tile's prompt, and whether it is worth triggering.
function QuaisView.treeLabel(snap: any, nodeId: any): TreeLabel
	local s = tbl(snap)
	for _, node in ArbreLayout do
		if node.id == nodeId then
			local state, price = nodeState(s, node)
			if state == "maxed" then
				return { text = T.tree.owned, enabled = false }
			elseif state == "buy" then
				return { text = string.format(T.tree.buy, textOf(price)), enabled = true }
			elseif state == "poor" then
				return { text = T.tree.poor, enabled = false }
			end
			break
		end
	end
	return { text = T.tree.locked, enabled = false }
end

-- Roulette -------------------------------------------------------------------------

--- The roulette controls of the titres: the "Lancer" button, the auto-roll
--- toggle and the cooldown line.
function QuaisView.roulette(snap: any): RouletteView
	local s = tbl(snap)
	local roll = tbl(s.roll)
	local autoRoll = s.autoRoll == true
	local cooldown = math.max(0, num(roll.cooldown, 0))
	local visible = s.room == "titres"
	return {
		visible = visible,
		canRoll = visible and canRoll(s),
		autoRoll = autoRoll,
		auto = string.format(T.roulette.auto, if autoRoll then T.panel.autoOn else T.panel.autoOff),
		cooldown = if cooldown > EPS
			then string.format(T.roulette.cooldown, whole(math.ceil(cooldown - EPS)))
			else T.roulette.ready,
		price = string.format(T.roulette.price, textOf(roll.price), T.currencies.argent),
	}
end

-- Notices --------------------------------------------------------------------------

--- The French text of a refusal reason answered by a QuaisService method
--- ("not_enough_money" -> "Pas assez d'argent"); unknown or missing reasons
--- give the generic refusal.
function QuaisView.refusal(reason: any): string
	if type(reason) == "string" then
		local text = (T.reasons :: any)[reason]
		if type(text) == "string" then
			return text
		end
	end
	return T.notices.refused
end

--- The French text of a Notice; nil for an unknown kind.
function QuaisView.notice(notice: any): string?
	if type(notice) ~= "table" then
		return nil
	end
	local kind = notice.kind
	if kind == "title" then
		local id = notice.id
		local name = if type(id) == "string" then (T.titles :: any)[id] or id else "?"
		return string.format(T.notices.title, name)
	elseif kind == "boss_won" then
		return T.notices.boss_won
	elseif kind == "boss_lost" then
		return T.notices.boss_lost
	elseif kind == "refused" then
		return if type(notice.text) == "string" then notice.text else T.notices.refused
	end
	return nil
end

return QuaisView
