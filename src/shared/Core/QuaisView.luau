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
local Pricing = require("./Pricing")

-- selene: allow(incorrect_standard_library_use)
local QuaisText = require("../Config/QuaisText")

-- selene: allow(incorrect_standard_library_use)
local QuaisTuning = require("../Config/QuaisTuning")

-- selene: allow(incorrect_standard_library_use)
local TitleRarities = require("../Config/TitleRarities")

-- selene: allow(incorrect_standard_library_use)
local QuaisWorldLayout = require("../Config/QuaisWorldLayout")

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
local DenUpgrades = require("./DenUpgrades")

-- selene: allow(incorrect_standard_library_use)
local ChestBoard = require("./ChestBoard")

-- selene: allow(incorrect_standard_library_use)
local HelionSands = require("./HelionSands")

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
	visible: boolean, -- in the boss room
	active: boolean, -- a fight is on: the boss HUD shows (rule 66)
	name: string, -- the boss's name over the health bar
	hpFraction: number,
	hpText: string, -- "1.20M / 3.00M": hp left / max hp, abbreviated
	lives: number,
	maxLives: number, -- the hearts drawn
	status: string,
	canStart: boolean, -- the Fight button shows (rule 76): no fight on, boss not beaten
	canHit: boolean,
	defeated: boolean, -- beaten in this run: the player holds the key (rule 67)
}

export type TitleRow = {
	id: string,
	name: string,
	odds: string,
	rarity: string, -- "Rare": the Common to Cosmic ladder
	color: Color, -- the colour of its rarity
	effect: string?,
	owned: boolean,
	equipped: boolean,
	canEquip: boolean,
	canUnequip: boolean,
}

export type TitlesView = {
	owned: { TitleRow }, -- the titles drawn, in roulette order
	all: { TitleRow }, -- every title of the roulette, owned or not
	equippedCount: number, -- 0 or 1: the worn title (rule 84)
	slots: number, -- 1: one title worn at a time
	header: string, -- "Worn: Dock Master", or "No title worn"
}

--- The worn title over a player's head (rule 84): its name, its rarity and
--- its drop chance in the very text of the roll cards ("1 in 1,500"), and the
--- one line it shows as (rule 92): the name, then the odds to its right.
export type HeadTitle = {
	id: string,
	name: string,
	rarity: string, -- "Epic": the Common to Cosmic ladder
	odds: string,
	line: string, -- "Quay Master  1 in 500"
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
local ZONE2 = "citernes" -- WorldConfig's id of zone 2 (Helion Sands)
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

--- The shown bonus lines of a title, money first (Titres.lines): { label, value }
--- for each line that has a label. A pickup speed line shows nothing.
--- `labels` is the table of names by key (T.effects, or the reel's).
local function bonusParts(titleId: string, labels: any): { { label: string, value: string } }
	local out: { { label: string, value: string } } = {}
	for _, line in Titres.lines(titleId) do
		local label = labels[line.key]
		if line.key ~= "pickupSpeedMult" and label ~= nil then
			table.insert(out, { label = label, value = decimal(line.value) })
		end
	end
	return out
end

--- The bonus lines of a title as texts, "<label> x<value>" each (the reel's format).
local function joinedBonus(titleId: string, labels: any, format: string): string?
	local texts: { string } = {}
	for _, part in bonusParts(titleId, labels) do
		table.insert(texts, string.format(format, part.label, part.value))
	end
	if #texts == 0 then
		return nil
	end
	return table.concat(texts, "  ")
end

--- For the windows: the lines of a title as { label, value }.
function QuaisView.titleBonusParts(titleId: string): { { label: string, value: string } }
	return bonusParts(titleId, T.effects)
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

--- The money and the jetons held, as numbers (the gain pop follows them);
--- zero for a broken snapshot.
function QuaisView.amounts(snap: any): { money: BigNum.BigNum, jetons: BigNum.BigNum }
	local s = tbl(snap)
	return { money = bigOf(s.money) or BigNum.ZERO, jetons = bigOf(s.jetons) or BigNum.ZERO }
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

--- The colour of a chest item of odds 1 in `oneIn`, as on the loot board
--- (the Index window's cards use it too).
function QuaisView.itemColor(oneIn: number): Color
	return rarityColor(num(oneIn, 1))
end

-- The kit rarity of a title (Common to Cosmic, Config/TitleRarities) and its
-- colour: the saturated end of the kit's text gradient. A title with an
-- unknown rarity counts as Common.
local function titleRarity(entry: { rarity: string }): TitleRarities.Rarity
	return TitleRarities.byName[entry.rarity] or TitleRarities.ladder[1]
end

local function titleColor(entry: { rarity: string }): Color
	local c = titleRarity(entry).to
	return { r = c.r, g = c.g, b = c.b }
end

-- The drop chance of a title as the roll cards say it (and the head title,
-- rule 84): "Common" for the one found at every roll, else "1 in 1,500".
local function titleOdds(entry: { oneIn: number }): string
	if entry.oneIn <= 1 then
		return T.reel.common
	end
	return string.format(T.reel.odds, grouped(entry.oneIn))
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
		local state = ChestBoard.lootState(held.count, held.cap)
		table.insert(rows, {
			id = item.id,
			name = (T.chestItems :: any)[item.id] or item.id,
			odds = itemOdds(item.oneIn),
			state = if state.maxed
				then T.ui.chests.maxed
				else string.format(T.ui.chests.progress, whole(state.count), whole(state.cap)),
			maxed = state.maxed,
			color = rarityColor(item.oneIn),
		})
	end
	return {
		title = T.ui.chests.title,
		strikes = string.format(T.ui.chests.strikes, short(math.floor(num(den.strikes, 0) + EPS))),
		rows = ChestBoard.lootRows(rows),
		moneyPerStrike = string.format(
			T.ui.chests.moneyPerStrike,
			short(num(den.moneyPerStrike, 0))
		),
	}
end

export type BonusRow = { name: string, value: string, active: boolean }

--- The bonus page of the chest room (rule 117: only what matters): `finds`
--- the three totals the items found give, Money/s, Luck, Jetons, in that
--- order (ChestBoard.bonusLines). `value` is "x1.5"; `active` is whether it
--- is above x1. `tree` stays empty and `treeTitle` blank: the tree's plates
--- say what they give. nil when the snapshot has no `smugglersDen`.
export type DenBonuses = {
	title: string,
	findsTitle: string,
	treeTitle: string,
	finds: { BonusRow },
	tree: { BonusRow },
	footer: string,
}

function QuaisView.denBonuses(snap: any): DenBonuses?
	local den = tbl(snap).smugglersDen
	if type(den) ~= "table" then
		return nil
	end
	local B = T.ui.chests.bonuses
	local finds: { BonusRow } = {}
	for _, line in ChestBoard.bonusLines(den.mult) do
		table.insert(finds, {
			name = (B :: any)[line.key],
			value = string.format(B.value, line.text),
			active = line.active,
		})
	end
	return {
		title = B.title,
		findsTitle = B.finds,
		treeTitle = "",
		footer = B.footer,
		finds = finds,
		tree = {},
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
	-- the chest room's upgrades (rule 87), each on its own (the tree and the
	-- rebirths stack on top)
	denLoot = function(level)
		return string.format(T.ui.rollsPerHit, plain(DenUpgrades.rollsPerHit(level)))
	end,
	denSpeed = function(level)
		local base = QuaisTuning.SmugglersDen.strikeInterval
		return secondsText(DenUpgrades.interval(base, DenUpgrades.speedFactor(level)))
	end,
	denLuck = function(level)
		return multiplierText(DenUpgrades.luckFactor(level))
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
		-- its 3 upgrades (rule 87), then the chest's lines
		rows = buttonRows(s, room)
		for _, row in chestsRows(s) do
			table.insert(rows, row)
		end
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

-- The stairs a room needs (its landing included): zone 1's from QuaisTuning,
-- zone 2's from HelionSands; nil for anything not a room.
local function stepsOf(room: any): number?
	if type(room) ~= "string" then
		return nil
	end
	local need = (QuaisTuning.Stairs.roomSteps :: any)[room]
	if type(need) == "number" then
		return need
	end
	return HelionSands.roomSteps(room)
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
	local need = stepsOf(room)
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
function QuaisView.teleport(snap: any, zone: string?): { TeleportEntry }
	local s = tbl(snap)
	local teleport = tbl(s.teleport)
	local canUpgrade = tbl(s.canUpgrade)
	local count = num(tbl(s.stairs).count, 0)
	local out: { TeleportEntry } = {}
	local list: { string } = ROOMS
	if zone == ZONE2 then
		-- zone 2's rooms, only once its stairs are open (the zone 1 rebirth)
		list = if tbl(s.stairs).zone2Open == true then QuaisRequests.ZONE2_ROOMS else {}
	end
	for _, room in list do
		local percent = roomPercent(s, room)
		local enabled = teleport[room] == true
		local hint: string? = nil
		if not enabled then
			local needed = stepsOf(room) or math.huge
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
			name = (T.rooms :: any)[room] or (T.zone2.rooms :: any)[room],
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

--- The boss bar and its Fight button (shown in the boss room). No countdown
--- after a loss: the Fight button is back at once (rule 76).
function QuaisView.boss(snap: any): BossView
	local s = tbl(snap)
	local b = tbl(s.boss)
	local visible = s.room == "boss"
	local active = b.active == true
	local defeated = b.defeated == true
	local hitCooldown = math.max(0, num(b.hitCooldown, 0))
	local lives = math.max(0, math.floor(num(b.lives, QuaisTuning.Boss.lives) + EPS))
	local status
	if defeated then
		status = T.boss.defeated
	elseif active then
		status = string.format(T.boss.fighting, lives)
	else
		status = T.boss.ready
	end
	return {
		visible = visible,
		active = active,
		name = QuaisWorldLayout.boss.name,
		hpFraction = math.clamp(num(b.hpFraction, if defeated then 0 else 1), 0, 1),
		hpText = string.format(T.boss.hp, textOf(b.hp), textOf(b.maxHp)),
		lives = lives,
		maxLives = QuaisTuning.Boss.lives,
		status = status,
		canStart = visible and not active and not defeated,
		canHit = active and hitCooldown <= EPS,
		defeated = defeated,
	}
end

-- Titles ---------------------------------------------------------------------------

--- The titles inventory: ONE title worn (rule 84), chosen from those drawn;
--- equipping another owned one replaces it, so every owned title that is not
--- worn can be equipped. An older list of two counts its first only.
--- `calfat` (pickupSpeedMult) shows no effect: it has none in this lot.
function QuaisView.titles(snap: any): TitlesView
	local titles = tbl(tbl(snap).titles)
	local owned = stringSet(titles.owned)
	local wornList = Titres.worn(if type(titles.equipped) == "table" then titles.equipped else {})
	local equipped = stringSet(wornList)
	local equippedCount = #wornList
	local wornId = wornList[1]
	local header = if wornId
		then string.format(T.ui.worn, (T.titles :: any)[wornId] or wornId)
		else T.ui.noneWorn
	local ownedRows: { TitleRow } = {}
	local all: { TitleRow } = {}
	for _, entry in QuaisTuning.Titres.list do
		local effect = joinedBonus(entry.id, T.effects, T.titlesView.effect)
		local isOwned = owned[entry.id] == true
		local isEquipped = isOwned and equipped[entry.id] == true
		local row: TitleRow = {
			id = entry.id,
			name = (T.titles :: any)[entry.id] or entry.id,
			odds = string.format(T.titlesView.odds, grouped(entry.oneIn)),
			rarity = entry.rarity,
			color = titleColor(entry),
			effect = effect,
			owned = isOwned,
			equipped = isEquipped,
			canEquip = isOwned and not isEquipped,
			canUnequip = isEquipped,
		}
		table.insert(all, row)
		if isOwned then
			table.insert(ownedRows, row)
		end
	end
	return {
		owned = ownedRows,
		all = all,
		equippedCount = equippedCount,
		slots = SLOTS,
		header = header,
	}
end

--- The worn title of the Player attribute (QuaisTuning.Titres.wornAttribute)
--- as it shows over the head: nil for nil, a non-string or an unknown id. One
--- line (rule 92): the name, two spaces, the odds, drawn in one rarity look.
function QuaisView.headTitle(titleId: any): HeadTitle?
	if type(titleId) ~= "string" then
		return nil
	end
	for _, entry in QuaisTuning.Titres.list do
		if entry.id == titleId then
			local name = (T.titles :: any)[entry.id] or entry.id
			local odds = titleOdds(entry)
			return {
				id = entry.id,
				name = name,
				rarity = entry.rarity,
				odds = odds,
				line = `{name}  {odds}`,
			}
		end
	end
	return nil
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
	rarity: string, -- "Epic": the Common to Cosmic ladder
	odds: string, -- "1/50", "Common" for the first
	count: string, -- "x41": times rolled
	found: boolean,
}

export type TitlesIndex = {
	title: string,
	found: string, -- "2/6 found"
	-- one per title, sorted by rarity (Common first, Cosmic last; within a
	-- rarity the most common first): the reading order of the board
	cells: { TitlesIndexCell },
	columns: number, -- TITLES_INDEX_COLUMNS
	rows: number, -- cells per column: the fullest column
	-- the board's slots row by row (its Cell1, Cell2, ... left to right, then
	-- the next row): the index in `cells` shown there, 0 for an empty slot.
	-- The cells fill column by column, each top to bottom (rule 90b)
	slots: { number },
}

--- Columns of the titles index board (its Cell1..CellN, 3 a row).
QuaisView.TITLES_INDEX_COLUMNS = 3

--- Rule 90b: the board's slots, row by row, given `count` cells filled
--- column by column (each column top to bottom, then the next one) over
--- `columns` columns: slot -> cell index, 0 when empty. Also the rows.
function QuaisView.columnSlots(count: number, columns: number): ({ number }, number)
	local n = math.max(0, math.floor(num(count, 0)))
	local c = math.max(1, math.floor(num(columns, 1)))
	local rows = math.ceil(n / c)
	local slots: { number } = {}
	for row = 1, rows do
		for column = 1, c do
			local index = (column - 1) * rows + row
			table.insert(slots, if index <= n then index else 0)
		end
	end
	return slots, rows
end

--- The titles index of the titres room's wall board: every title with its
--- rarity colour and odds, how many times it was rolled ("xN", from
--- `snap.titles.rolls`, a map title id -> count, x0 when absent) and the N/M
--- found line. Sorted by rarity, laid out column by column so the best end
--- in the last column (rule 90b).
function QuaisView.titlesIndex(snap: any): TitlesIndex
	local s = tbl(snap)
	local B = T.titlesIndex
	local titles = tbl(s.titles)
	local owned = stringSet(titles.owned)
	local rolls = if type(titles.rolls) == "table" then titles.rolls else nil
	local cells: { TitlesIndexCell } = {}
	local found = 0
	local entries = table.clone(QuaisTuning.Titres.list)
	local position: { [any]: number } = {}
	for i, entry in entries do
		position[entry] = i
	end
	table.sort(entries, function(a, b)
		local ra, rb = titleRarity(a).order, titleRarity(b).order
		if ra ~= rb then
			return ra < rb
		elseif a.oneIn ~= b.oneIn then
			return a.oneIn < b.oneIn
		end
		return position[a] < position[b]
	end)
	for _, entry in entries do
		local isOwned = owned[entry.id] == true
		if isOwned then
			found += 1
		end
		local count = string.format(B.times, whole(num(if rolls then rolls[entry.id] else 0, 0)))
		table.insert(cells, {
			name = (T.titles :: any)[entry.id] or entry.id,
			color = titleColor(entry),
			rarity = entry.rarity,
			odds = if entry.oneIn <= 1
				then B.common
				else string.format(B.odds, QuaisView.shortCount(entry.oneIn)),
			count = count,
			found = isOwned,
		})
	end
	local slots, rows = QuaisView.columnSlots(#cells, QuaisView.TITLES_INDEX_COLUMNS)
	return {
		title = B.title,
		found = string.format(B.foundLine, found, #cells),
		cells = cells,
		columns = QuaisView.TITLES_INDEX_COLUMNS,
		rows = rows,
		slots = slots,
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

--- The three upgrades of the chest room (rule 87), as its wall board shows
--- them (reference 99): More Loot (denLoot), Faster Hits (denSpeed) and Chest
--- Luck (denLuck), each with its name (row.label), its level "n/max", what it
--- gives now (effect) and the row for its buy button (price, or MAX:
--- row.state == "maxed").
function QuaisView.chestUpgrades(
	snap: any
): { loot: TitleUpgrade, speed: TitleUpgrade, luck: TitleUpgrade }
	local s = tbl(snap)
	return {
		loot = upgradeOf(s, "denLoot"),
		speed = upgradeOf(s, "denSpeed"),
		luck = upgradeOf(s, "denLuck"),
	}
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
--- (and for good once a rebirth was done). It costs nothing: the key the
--- boss drops opens it (rule 67), so its plate asks for the key, not money.
function QuaisView.rebirthDoorLook(snap: any): RebirthDoorLook
	local _, r = rebirthParts(snap)
	local open = r.doorOpen == true
	return {
		state = if open then "open" else "locked",
		price = T.rebirth.doorKey,
		hint = if open then "" else T.reasons.boss,
	}
end

export type RecapView = {
	title: string,
	lostTitle: string,
	lost: { string },
	gainedTitle: string,
	gained: { string },
}

--- The recap board of the rebirth room (rule 67): what a rebirth takes and
--- what it gives, its numbers from QuaisTuning.Rebirth.
function QuaisView.rebirthRecap(): RecapView
	local R = T.recap
	local tuning = QuaisTuning.Rebirth
	return {
		title = R.title,
		lostTitle = R.lostTitle,
		lost = table.clone(R.lost),
		gainedTitle = R.gainedTitle,
		gained = {
			string.format(R.money, plain(tuning.moneyMultiplier)),
			string.format(R.crates, plain(tuning.cratesMultiplier)),
			string.format(R.chestLuck, plain(tuning.luckPerRebirth * 100), plain(tuning.luckCap)),
			R.titles,
		},
	}
end

export type NextZoneView = { name: string, status: string, price: string }

--- The sign on the shut doorway to the next zone's stairs (rule 67): its
--- name and the price of its first step, zone 1's last step times
--- QuaisTuning.NextZone.priceMultiplier.
function QuaisView.nextZone(): NextZoneView
	local Z = QuaisTuning.NextZone
	local stairs = QuaisTuning.Stairs
	local first = BigNum.mulN(Pricing.stairCost(stairs.total, stairs.flights), Z.priceMultiplier)
	return {
		name = Z.name,
		status = T.nextZone.soon,
		price = string.format(T.nextZone.price, BigNum.format(first)),
	}
end

--- The number over Ronce for one hit (a `boss_hit` notice, rule 66): "-1.2M",
--- nil for any other notice.
function QuaisView.bossDamage(notice: any): string?
	if type(notice) ~= "table" or notice.kind ~= "boss_hit" or type(notice.text) ~= "string" then
		return nil
	end
	return string.format(T.boss.damage, notice.text)
end

-- Title reel -----------------------------------------------------------------------

export type ReelCard = {
	id: string,
	name: string,
	color: Color, -- the colour of its rarity (the kit's Common to Cosmic ladder)
	rarity: string, -- "Rare"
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
		table.insert(cards, {
			id = entry.id,
			name = (T.titles :: any)[entry.id] or entry.id,
			color = titleColor(entry),
			rarity = entry.rarity,
			effect = joinedBonus(entry.id, R.effects, R.effect) or R.noEffect,
			odds = titleOdds(entry),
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

-- Daily reward and friends (rule 95) ---------------------------------------------

export type DailyTileState = "claimed" | "claim" | "wait" | "locked"

export type DailyTile = {
	day: number,
	label: string, -- "DAY 3"
	money: string, -- "$1.2K"
	jetons: string, -- "+40 jetons"
	state: DailyTileState, -- the button: CLAIMED, CLAIM, a countdown, LOCKED
	button: string, -- the button's text
}

export type DailyView = {
	tiles: { DailyTile },
	ready: boolean, -- a day can be claimed now
	day: number, -- the day the next claim gives
	pill: string, -- RichText: "Day 3 is ready!" or "Next reward in 05:12:33"
}

--- "05:12:33" from seconds (whole, never below 0).
function QuaisView.clock(seconds: number): string
	local left = math.max(0, math.ceil(num(seconds, 0) - EPS))
	local h = left // 3600
	local m = (left % 3600) // 60
	return string.format("%02d:%02d:%02d", h, m, left % 60)
end

--- The daily calendar of the snapshot: one tile per day. A day already
--- claimed shows CLAIMED; the day due shows CLAIM when it is ready, else its
--- countdown; the others LOCKED. A missing or broken calendar reads as never
--- claimed.
function QuaisView.daily(snap: any): DailyView
	local D = T.ui.daily
	local daily = tbl(tbl(snap).daily)
	local rewards = tbl(daily.rewards)
	local day = math.clamp(math.floor(num(daily.day, 1)), 1, 7)
	local claimed = math.clamp(math.floor(num(daily.claimed, 0)), 0, 7)
	local ready = daily.ready == true
	local readyIn = math.max(0, num(daily.readyIn, 0))
	local tiles: { DailyTile } = {}
	for d = 1, 7 do
		local reward = tbl(rewards[d])
		local jetons = amountOf(reward.jetons) or 0
		local state: DailyTileState = if d <= claimed and not (ready and d == day)
			then "claimed"
			elseif d == day then (if ready then "claim" else "wait")
			else "locked"
		local button = if state == "claimed"
			then D.claimed
			elseif state == "claim" then D.claim
			elseif state == "wait" then QuaisView.clock(readyIn)
			else D.locked
		tiles[d] = {
			day = d,
			label = string.format(D.day, d),
			money = string.format(D.money, textOf(reward.money)),
			jetons = string.format(D.jetons, BigNum.format(BigNum.new(jetons))),
			state = state,
			button = button,
		}
	end
	return {
		tiles = tiles,
		ready = ready,
		day = day,
		pill = if ready
			then string.format(D.ready, day)
			else string.format(D.nextIn, QuaisView.clock(readyIn)),
	}
end

export type FriendsView = { count: number, max: number, percent: number, text: string }

--- The friends badge: "Friends 3/5  +15% luck" (counted by the server).
function QuaisView.friends(snap: any): FriendsView
	local f = tbl(tbl(snap).friends)
	local max = math.max(0, math.floor(num(f.max, QuaisTuning.Friends.max)))
	local count = math.clamp(math.floor(num(f.count, 0)), 0, max)
	local percent = math.max(0, math.floor(num(f.percent, 0)))
	return {
		count = count,
		max = max,
		percent = percent,
		text = string.format(T.ui.friends, count, max, percent),
	}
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
	elseif kind == "boss_won" and notice.id == "souverain" then
		return T.zone2.boss.won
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
