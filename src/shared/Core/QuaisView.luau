--!strict
-- What the Quais interface shows, from the server's snapshot: pure, no Roblox
-- service, no engine type. Every function takes the snapshot exactly as
-- QuaisService sends it (docs/quais-client-contract.md) and returns plain
-- tables of strings, booleans and numbers; the GUI draws them and decides
-- nothing. The texts come from QuaisText.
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
local Chests = require("./Chests")

-- selene: allow(incorrect_standard_library_use)
local Arbre = require("./Arbre")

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
	rebirth: string?, -- "Rebirth 2 · Money x100" once a rebirth is done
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

--- A colour as plain numbers, 0..255 each (no engine type in the view).
export type Color = { r: number, g: number, b: number }

--- One line of the loot board on the wall of a Chests floor (lootBoard): `odds` "1/20"
--- ("Common" for the item found at every hit), `state` "7/30" then "MAX",
--- `color` the colour of the item's rarity.
export type LootBoardRow = {
	id: string,
	name: string,
	odds: string,
	state: string,
	maxed: boolean,
	color: Color,
}

--- The loot board of a Chests floor: its title, "5.2K chests broken", one row per item
--- from the most common to the rarest, "1.2K money per hit".
export type LootBoard = {
	title: string,
	strikes: string,
	rows: { LootBoardRow },
	moneyPerStrike: string,
}

--- One card of the index of a Chests floor (chestIndex). `progress` is "7/30" then
--- "MAX 30/30"; `bonuses` what the item gives at MAX, one text per currency
--- ("Money x1.5"), and `buff` the same on one line; `shiny` is "Shiny 2/50".
--- An item never found keeps its name, odds and progress: its bonuses are
--- { "???" }, its buff "???" and its shiny "".
export type ChestIndexRow = {
	id: string,
	name: string,
	odds: string,
	count: number,
	cap: number,
	progress: string,
	maxed: boolean,
	found: boolean,
	bonuses: { string },
	buff: string,
	shiny: string,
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

--- One walk-on plate of the tree: its name, one line of effect, the price line
--- ("Owned", or "450 jetons"), and its state: owned, buy (buyable and
--- affordable now), poor (buyable, too expensive), locked (no owned neighbour).
export type PlateView = {
	name: string,
	effect: string,
	price: string,
	state: "owned" | "buy" | "poor" | "locked",
}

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

-- Thousands apart: 100000 -> "100,000".
local function grouped(n: number): string
	local digits = whole(n)
	local out = ""
	while #digits > 3 do
		out = "," .. string.sub(digits, -3) .. out
		digits = string.sub(digits, 1, -4)
	end
	return digits .. out
end

local function perSecond(parts: any): string
	return string.format(T.hud.perSecond, textOf(parts))
end

-- A short number, without the useless zeros of BigNum.format: 20 -> "20",
-- 1000 -> "1K", 5200 -> "5.2K", 1234567 -> "1.23M". Negative counts as 0.
local function short(n: number): string
	local text = BigNum.format(BigNum.new(math.max(0, n)))
	local head, frac, rest = string.match(text, "^(%d+)%.(%d+)(.*)$")
	if head == nil or frac == nil then
		return text
	end
	local kept = string.gsub(frac, "0+$", "")
	return head .. (if kept == "" then "" else "." .. kept) .. (rest or "")
end

--- The short number of the HUD for a plain count: 1550 -> "1.55K".
function QuaisView.shortCount(n: number): string
	return short(n)
end

-- HUD ----------------------------------------------------------------------------

--- Money and its per second, the jetons (only inside the zone), the stair
--- counter, the room and what the next room still needs.
-- The small HUD line of the rebirths: nil until one is done.
local function rebirthLine(s: { [any]: any }): string?
	local r = tbl(s.rebirth)
	local count = math.floor(num(r.count, 0) + EPS)
	if count <= 0 then
		return nil
	end
	return string.format(
		T.rebirth.hud,
		whole(count),
		QuaisView.shortCount(math.max(1, num(r.multiplier, 1)))
	)
end

function QuaisView.hud(snap: any): Hud
	local s = tbl(snap)
	local stairs = tbl(s.stairs)
	local world = tbl(s.world)

	local jetons = nil
	-- the jetons pill shows once the room that gives them (the Caisses) is unlocked
	local caissesUnlocked = false
	for _, room in tbl(s.unlockedRooms) do
		if room == "caisses" then
			caissesUnlocked = true
		end
	end
	if world.inZone == true and caissesUnlocked then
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
		rebirth = rebirthLine(s),
	}
end

-- The Chests floor: its loot board and its index ---------------------------------

local CURRENCIES = { "money", "jetons", "luck" }

-- The colour of an item on the board, by rarity: the odds up to `upTo` take
-- `color`, anything rarer takes RAREST.
local RARITIES: { { upTo: number, color: Color } } = {
	{ upTo = 5, color = { r = 235, g = 235, b = 235 } }, -- common, white
	{ upTo = 80, color = { r = 90, g = 205, b = 95 } }, -- uncommon, green
	{ upTo = 1000, color = { r = 70, g = 150, b = 255 } }, -- rare, blue
	{ upTo = 25000, color = { r = 175, g = 95, b = 255 } }, -- epic, purple
	{ upTo = 100000, color = { r = 255, g = 190, b = 40 } }, -- legendary, gold
}
local RAREST: Color = { r = 255, g = 80, b = 95 } -- mythic, red

local function rarityColor(oneIn: number): Color
	local color = RAREST
	for _, rarity in RARITIES do
		if oneIn <= rarity.upTo then
			color = rarity.color
			break
		end
	end
	return { r = color.r, g = color.g, b = color.b }
end

-- "Common" for the item found at every hit, else "1/20", "1/1K", "1/1M".
local function itemOdds(oneIn: number): string
	if oneIn <= 1 then
		return T.ui.chests.common
	end
	return string.format(T.ui.chests.odds, short(oneIn))
end

-- What an item gives at MAX, one text per currency it raises, from the Chests
-- rules: { "Money x4", "Tokens x2.5", "Luck x2" }.
local function bonusesOf(item: QuaisTuning.ChestItem): { string }
	local def = QuaisTuning.SmugglersDen
	local mult = Chests.multipliers(def, { counts = { [item.id] = item.cap }, shiny = {} }) :: any
	local out: { string } = {}
	for _, key in CURRENCIES do
		if mult[key] > 1 + EPS then
			local label = (T.ui.chests.currencies :: any)[key]
			table.insert(out, string.format(T.ui.chests.bonus, label, decimal(mult[key])))
		end
	end
	return out
end

type Held = {
	item: QuaisTuning.ChestItem,
	count: number,
	cap: number,
	shiny: number,
	shinyCap: number,
}

-- Every item of the Smugglers' Den's definition, from the most common to the
-- rarest, with what the snapshot (`smugglersDen.items`, an array of rows with an
-- id) says is held:
-- whole counts, never below 0 nor above their cap; a missing or broken row
-- counts as nothing held.
local function heldItems(snap: any): { Held }
	local rows: { [string]: { [any]: any } } = {}
	for _, row in tbl(tbl(tbl(snap).smugglersDen).items) do
		if type(row) == "table" and type(row.id) == "string" then
			rows[row.id] = row
		end
	end
	local out: { Held } = {}
	for _, item in QuaisTuning.SmugglersDen.items do
		local row = tbl(rows[item.id])
		local cap = math.max(0, math.floor(num(row.cap, item.cap) + EPS))
		local shinyCap = math.max(0, math.floor(num(row.shinyCap, cap) + EPS))
		table.insert(out, {
			item = item,
			count = math.clamp(math.floor(num(row.count, 0) + EPS), 0, cap),
			cap = cap,
			shiny = math.clamp(math.floor(num(row.shiny, 0) + EPS), 0, shinyCap),
			shinyCap = shinyCap,
		})
	end
	return out
end

--- The loot board on the wall of the Smugglers' Den: "Smuggler's Loot", the chests broken,
--- one row per item from the most common to the rarest (odds, then its count
--- over its cap or "MAX", in the colour of its rarity) and the money of one
--- hit. nil when the snapshot has no `smugglersDen` (nothing to show yet).
function QuaisView.lootBoard(snap: any): LootBoard?
	local den = tbl(snap).smugglersDen
	if type(den) ~= "table" then
		return nil
	end
	local rows: { LootBoardRow } = {}
	for _, held in heldItems(snap) do
		local item = held.item
		local maxed = held.cap > 0 and held.count >= held.cap
		table.insert(rows, {
			id = item.id,
			name = (T.chestItems :: any)[item.id] or item.id,
			odds = itemOdds(item.oneIn),
			state = if maxed
				then T.ui.chests.maxed
				else string.format(T.ui.chests.progress, whole(held.count), whole(held.cap)),
			maxed = maxed,
			color = rarityColor(item.oneIn),
		})
	end
	return {
		title = T.ui.chests.title,
		strikes = string.format(T.ui.chests.strikes, short(math.floor(num(den.strikes, 0) + EPS))),
		rows = rows,
		moneyPerStrike = string.format(
			T.ui.chests.moneyPerStrike,
			short(num(den.moneyPerStrike, 0))
		),
	}
end

export type BonusRow = { name: string, value: string, active: boolean }

--- The bonus page of the Smugglers' Den: `finds` the multipliers the items found
--- give (luck, jetons, money), `tree` what the owned skill-tree nodes give the
--- den (strike speed, luck, jetons, money). `value` is "x1.5"; `active` is
--- whether it is above x1. nil when the snapshot has no `smugglersDen`.
export type DenBonuses = {
	title: string,
	findsTitle: string,
	treeTitle: string,
	finds: { BonusRow },
	tree: { BonusRow },
	footer: string,
}

-- 1.5 -> "1.5", 2 -> "2", 1.25 -> "1.25": at most two decimals, no trailing zero
local function multText(value: number): string
	local text = string.format("%.2f", value)
	text = string.gsub(text, "0+$", "")
	text = string.gsub(text, "%.$", "")
	return string.format(T.ui.chests.bonuses.value, text)
end

local function bonusRow(name: string, value: any): BonusRow
	local v = num(value, 1)
	if v < 1 then
		v = 1
	end
	return { name = name, value = multText(v), active = v > 1 + EPS }
end

function QuaisView.denBonuses(snap: any): DenBonuses?
	local den = tbl(snap).smugglersDen
	if type(den) ~= "table" then
		return nil
	end
	local B = T.ui.chests.bonuses
	local mult = tbl(den.mult)
	local owned: { [string]: boolean } = {}
	for key, value in tbl(tbl(tbl(snap).tree).owned) do
		if type(value) == "string" then
			owned[value] = true
		elseif type(key) == "string" and value == true then
			owned[key] = true
		end
	end
	local effects = Arbre.effectsOf(owned)
	return {
		title = B.title,
		findsTitle = B.finds,
		treeTitle = B.tree,
		footer = B.footer,
		finds = {
			bonusRow(B.luck, mult.luck),
			bonusRow(B.jetons, mult.jetons),
			bonusRow(B.money, mult.money),
		},
		tree = {
			bonusRow(B.speed, effects.strikeSpeed),
			bonusRow(B.luck, effects.strikeLuck),
			bonusRow(B.money, effects.moneyMult),
		},
	}
end

--- One card per item of the Smugglers' Den, from the most common to the rarest: what
--- it gives at MAX and its shiny count; an item never found keeps its name,
--- odds and progress and hides the rest ("???").
function QuaisView.chestIndex(snap: any): { ChestIndexRow }
	local out: { ChestIndexRow } = {}
	for _, held in heldItems(snap) do
		local item = held.item
		local found = held.count > 0
		local maxed = held.cap > 0 and held.count >= held.cap
		local bonuses = if found then bonusesOf(item) else { T.ui.chests.hidden }
		table.insert(out, {
			id = item.id,
			name = (T.chestItems :: any)[item.id] or item.id,
			odds = itemOdds(item.oneIn),
			count = held.count,
			cap = held.cap,
			progress = string.format(
				if maxed then T.ui.chests.maxedProgress else T.ui.chests.progress,
				whole(held.count),
				whole(held.cap)
			),
			maxed = maxed,
			found = found,
			bonuses = bonuses,
			buff = table.concat(bonuses, T.ui.chests.separator),
			shiny = if found
				then string.format(T.ui.chests.shiny, whole(held.shiny), whole(held.shinyCap))
				else "",
		})
	end
	return out
end

-- Panels -------------------------------------------------------------------------

-- 0.8 -> "0.8", 10 -> "10", 1.075 -> "1.075": up to three decimals, no
-- trailing zeros, a dot (English number format)
local function plain(n: number): string
	local text = string.format("%.3f", n)
	text = string.gsub(text, "0+$", "")
	text = string.gsub(text, "%.$", "")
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
		-- bought by walking onto its plate (BuyNode); the row only informs
		canBuy = state == "buy",
	}
end

-- The rows of the Smugglers' Den: its chest and the chests broken, the money per hit,
-- and how many items of its index are found. Nothing to buy here.
local function chestsRows(s: { [any]: any }): { Row }
	local board = QuaisView.lootBoard({ smugglersDen = tbl(s.smugglersDen) }) :: LootBoard
	local found = 0
	for _, card in QuaisView.chestIndex(s) do
		if card.found then
			found += 1
		end
	end
	return {
		infoRow("chest", T.ui.chests.chest, board.strikes),
		infoRow("hit", T.ui.chests.subtitle, board.moneyPerStrike),
		infoRow(
			"index",
			T.ui.chests.index,
			string.format(T.ui.chests.found, whole(found), whole(#QuaisTuning.SmugglersDen.items))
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
	elseif room == "den" then
		rows = chestsRows(s)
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
-- owned nodes over all nodes (arbre), the chest items found over the caps
-- (den), and 100 once Capitaine Ronce is beaten (boss). A missing field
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
	elseif room == "den" then
		local found, caps = 0, 0
		for _, held in heldItems(s) do
			found += held.count
			caps += held.cap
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
			odds = string.format(T.titlesView.odds, grouped(entry.oneIn)),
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

-- Tree plates ----------------------------------------------------------------------

--- What the plate of a node shows (the text on its top face and the colour of
--- its rim): nil for an unknown id.
function QuaisView.plate(snap: any, nodeId: any): PlateView?
	local s = tbl(snap)
	for _, node in ArbreLayout do
		if node.id == nodeId then
			local row = nodeRow(s, node)
			local state = if row.state == "maxed" then "owned" else row.state
			local price = if state == "owned"
				then T.tree.owned
				else string.format("%s %s", row.price or "0", row.currency or "")
			return { name = row.label, effect = row.detail, price = price, state = state :: any }
		end
	end
	return nil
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

-- Titles index ---------------------------------------------------------------------

export type TitlesIndexCell = {
	name: string,
	color: Color, -- the colour of its rarity
	odds: string, -- "1/50", "Common" for the first
	count: string, -- "x41": times rolled
	found: boolean,
}

export type TitlesIndex = {
	title: string,
	found: string, -- "2/6 found"
	cells: { TitlesIndexCell }, -- one per title, in roulette order
}

--- The titles index of the titres room's wall board: every title with its
--- rarity colour and odds, how many times it was rolled ("xN", from
--- `snap.titles.rolls`, a map title id -> count, x0 when absent) and the N/M
--- found line.
function QuaisView.titlesIndex(snap: any): TitlesIndex
	local s = tbl(snap)
	local B = T.titlesIndex
	local titles = tbl(s.titles)
	local owned = stringSet(titles.owned)
	local rolls = if type(titles.rolls) == "table" then titles.rolls else nil
	local cells: { TitlesIndexCell } = {}
	local found = 0
	for _, entry in QuaisTuning.Titres.list do
		local isOwned = owned[entry.id] == true
		if isOwned then
			found += 1
		end
		local count = string.format(B.times, whole(num(if rolls then rolls[entry.id] else 0, 0)))
		table.insert(cells, {
			name = (T.titles :: any)[entry.id] or entry.id,
			color = rarityColor(entry.oneIn),
			odds = if entry.oneIn <= 1
				then B.common
				else string.format(B.odds, QuaisView.shortCount(entry.oneIn)),
			count = count,
			found = isOwned,
		})
	end
	return {
		title = B.title,
		found = string.format(B.foundLine, found, #cells),
		cells = cells,
	}
end

-- Title upgrades -------------------------------------------------------------------

export type TitleUpgrade = {
	id: string,
	level: string, -- "3/20"
	effect: string, -- what it gives now: "x2.2", "1.4 s"
	row: Row, -- for the buy button (QuaisClientLogic.buyButton)
}

local function upgradeOf(s: { [any]: any }, id: string): TitleUpgrade
	local row: Row = infoRow(id, "", "")
	local effect = ""
	for _, info in QuaisRequests.BUTTONS do
		if info.id == id then
			row = buttonRow(s, info)
			local level = math.floor(math.max(0, num(tbl(tbl(s.buttons)[id]).level, 0)) + EPS)
			effect = (EFFECTS[id] :: (number) -> string)(level)
		end
	end
	return { id = id, level = row.level or "", effect = effect, row = row }
end

--- The two upgrades of the titres room, as the wall panel shows them: Luck
--- (titresChance) and Roll Speed (titresVitesse), each with its level, what it
--- gives now and the row for its buy button.
function QuaisView.titleUpgrades(snap: any): { luck: TitleUpgrade, speed: TitleUpgrade }
	local s = tbl(snap)
	return { luck = upgradeOf(s, "titresChance"), speed = upgradeOf(s, "titresVitesse") }
end

-- Rebirth --------------------------------------------------------------------------

export type RebirthPanel = {
	title: string,
	count: string, -- "Rebirths: 2"
	multiplier: string, -- "Money x100 -> x1K"
	resets: string,
	stays: string,
	price: string, -- "Price: 4M money"
	affordable: boolean, -- the price is held: green, else red
	button: string,
	canRebirth: boolean, -- the boss of this run is beaten and the price held
	hint: string, -- why the button is off, "" when it is on
}

export type RebirthConfirm = { title: string, lines: { string }, confirm: string, cancel: string }

export type RebirthDoorLook = { state: "locked" | "open", price: string, hint: string }

local function rebirthParts(snap: any): ({ [any]: any }, { [any]: any })
	local s = tbl(snap)
	return s, tbl(s.rebirth)
end

local function multiplierShort(value: any): string
	return QuaisView.shortCount(math.max(1, num(value, 1)))
end

--- The panel of the rebirth room: the count, the multiplier now and after one
--- more, what resets and what stays, the price (green or red) and the button.
function QuaisView.rebirth(snap: any): RebirthPanel
	local s, r = rebirthParts(snap)
	local R = T.rebirth
	local affordable = affords(s, "argent", r.price)
	local canRebirth = r.canRebirth == true
	local hint = ""
	if not canRebirth then
		hint = if tbl(s.boss).defeated == true then T.reasons.not_enough_money else T.reasons.boss
	end
	return {
		title = R.title,
		count = string.format(R.count, whole(math.max(0, num(r.count, 0)))),
		multiplier = string.format(
			R.multiplier,
			multiplierShort(r.multiplier),
			multiplierShort(r.nextMultiplier)
		),
		resets = R.resets,
		stays = R.stays,
		price = string.format(R.price, textOf(r.price)),
		affordable = affordable,
		button = R.button,
		canRebirth = canRebirth,
		hint = hint,
	}
end

--- The confirmation window: the price, the gain, what resets, what stays.
function QuaisView.rebirthConfirm(snap: any): RebirthConfirm
	local _, r = rebirthParts(snap)
	local R = T.rebirth
	return {
		title = R.confirmTitle,
		lines = {
			string.format(R.confirmPrice, textOf(r.price)),
			string.format(
				R.confirmGain,
				multiplierShort(r.multiplier),
				multiplierShort(r.nextMultiplier)
			),
			R.confirmResets,
			R.confirmStays,
		},
		confirm = R.button,
		cancel = R.cancel,
	}
end

--- The rebirth door behind the boss: shut until the boss of the run is beaten
--- (and for good once a rebirth was done), its plate showing the price.
function QuaisView.rebirthDoorLook(snap: any): RebirthDoorLook
	local _, r = rebirthParts(snap)
	local open = r.doorOpen == true
	return {
		state = if open then "open" else "locked",
		price = string.format(T.rebirth.doorPrice, textOf(r.price)),
		hint = if open then "" else T.reasons.boss,
	}
end

-- Title reel -----------------------------------------------------------------------

export type ReelCard = {
	id: string,
	name: string,
	color: Color, -- the colour of its rarity, as on the loot pages
	effect: string, -- "Money x1.1"
	odds: string, -- "1 in 50"
	oneIn: number,
}

export type ReelView = {
	cards: { ReelCard }, -- every title of the roulette, in roulette order
	price: string, -- "4M money"
	canRoll: boolean, -- a manual roll would be accepted now
	inTitres: boolean, -- the roll is only taken in the titres room
	autoRoll: boolean,
	auto: string, -- "Auto roll: on"
	luck: number, -- the player's whole title luck (the slider's maximum)
	titlesPerRoll: number, -- 1, or 3 with the merchant upgrade: how many reels
	inCircle: boolean, -- standing in the roll circle: the roll HUD shows
	chosenLuck: number, -- the luck the rolls use now (the slider's value)
	last: string?, -- id of the last title rolled
}

--- The title reel window: the cards (name, rarity colour, effect, odds), the
--- roll price and the roll and auto-roll state.
function QuaisView.reel(snap: any): ReelView
	local s = tbl(snap)
	local R = T.reel
	local cards: { ReelCard } = {}
	for _, entry in QuaisTuning.Titres.list do
		local key = entry.effect.key
		local label = (R.effects :: any)[key]
		table.insert(cards, {
			id = entry.id,
			name = (T.titles :: any)[entry.id] or entry.id,
			color = rarityColor(entry.oneIn),
			effect = if key == "pickupSpeedMult" or label == nil
				then R.noEffect
				else string.format(R.effect, label, decimal(entry.effect.value)),
			odds = if entry.oneIn <= 1
				then "Common"
				else string.format(R.odds, grouped(entry.oneIn)),
			oneIn = entry.oneIn,
		})
	end
	local autoRoll = s.autoRoll == true
	return {
		cards = cards,
		price = string.format(R.price, textOf(tbl(s.roll).price), T.currencies.argent),
		canRoll = s.room == "titres" and canRoll(s),
		inTitres = s.room == "titres",
		autoRoll = autoRoll,
		auto = string.format(R.auto, if autoRoll then R.autoOn else R.autoOff),
		luck = num(tbl(s.roll).luck, 1),
		titlesPerRoll = if num(tbl(s.roll).titlesPerRoll, 1) >= 3 then 3 else 1,
		inCircle = tbl(s.roll).inCircle == true,
		chosenLuck = num(tbl(s.roll).chosenLuck, num(tbl(s.roll).luck, 1)),
		last = if type(tbl(s.titles).last) == "string" then tbl(s.titles).last else nil,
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
