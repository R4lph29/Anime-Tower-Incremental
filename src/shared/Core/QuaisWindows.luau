--!strict
-- What the Titles, Index and Teleport windows show (rules 110, 111), from the
-- server's snapshot: pure, no engine type. The controllers draw it.
--
-- Each window has LEFT tabs by name (a zone for Titles and Teleport, a chest
-- room for the Index), data-driven: a title's room is its `zone` field
-- (default the first zone), a chest room is a ChestsDef, a place is a room of
-- QuaisRequests.ROOMS in the first zone. Today each list holds one tab.
-- The Teleport window's tabs are the WORLDS; its body lists each zone of the
-- chosen world as a section (a header, then its places), rule 119.
-- selene: allow(incorrect_standard_library_use)
local QuaisView = require("./QuaisView")

-- selene: allow(incorrect_standard_library_use)
local QuaisWorld = require("./QuaisWorld")

-- selene: allow(incorrect_standard_library_use)
local Chests = require("./Chests")

-- selene: allow(incorrect_standard_library_use)
local QuaisText = require("../Config/QuaisText")

-- selene: allow(incorrect_standard_library_use)
local QuaisTuning = require("../Config/QuaisTuning")

-- selene: allow(incorrect_standard_library_use)
local TitleRarities = require("../Config/TitleRarities")

-- selene: allow(incorrect_standard_library_use)
local WorldConfig = require("../Config/WorldConfig")

local T = QuaisText.windows
local EPS = 1e-9

local QuaisWindows = {}

--- Metres per stud for a place's height (Roblox's usual 1 stud = 0.28 m).
QuaisWindows.METRES_PER_STUD = 0.28

--- The zone every title and place of today belongs to (zone 1).
QuaisWindows.DEFAULT_ZONE = WorldConfig.Worlds[1].zones[1].id
-- zone 2 (Helion Sands): its places appear once its stairs are open
local ZONE2 = WorldConfig.Worlds[1].zones[2].id

export type Tab = { id: string, name: string }

export type TitleCard = {
	id: string,
	name: string, -- "???" while not rolled
	rarity: string, -- "Rare": the Common to Cosmic ladder
	odds: string, -- "1 in 12", "Common" for the one found at every roll
	bonus: { string }, -- "x1.1 Money" (none while not rolled, rule 114, nor for a title with no live effect)
	owned: boolean,
	equipped: boolean,
	canEquip: boolean,
	canUnequip: boolean,
}

export type ChestCard = {
	id: string,
	name: string, -- "?" while never found
	color: QuaisView.Color, -- the colour of its rarity
	odds: string, -- "1 in 25", "Common" for the item of every hit
	count: string, -- "3/30"
	bonus: string, -- "x1.08 Money/s": what it gives now
	found: boolean,
	maxed: boolean,
}

export type ChestPage = { cards: { ChestCard }, found: string, foundCount: number, total: number }

export type PlaceCard = {
	room: string,
	name: string, -- "???" while not reached (rule 119)
	reached: boolean, -- its steps are climbed: its name and picture show
	height: string, -- "28 m"
	enabled: boolean, -- Go: the server would teleport there
	alert: boolean, -- the red "!"
	percent: string, -- "40 % done"
	locked: string?, -- "Reach 49 m", or the door's hint, when not enabled
}

local function tbl(value: any): { [any]: any }
	return if type(value) == "table" then value else {}
end

local function num(value: any, default: number): number
	return if type(value) == "number"
			and value == value
			and value ~= math.huge
			and value ~= -math.huge
		then value
		else default
end

-- 1.08 -> "1.08", 2 -> "2": two decimals at most, no trailing zero
local function decimal(n: number): string
	local text = string.format("%.2f", n)
	text = string.gsub(text, "0+$", "")
	text = string.gsub(text, "%.$", "")
	return text
end

local function odds(oneIn: number): string
	if oneIn <= 1 then
		return T.common
	end
	return string.format(T.oneIn, QuaisView.shortCount(oneIn))
end

local function zoneName(id: string): string
	return (QuaisText.zones :: any)[id] or id
end

local function titleZone(entry: any): string
	return if type(entry.zone) == "string" then entry.zone else QuaisWindows.DEFAULT_ZONE
end

-- Titles ---------------------------------------------------------------------------

--- The Titles window's left tabs: one per title room (a zone's `zone` id),
--- in the order of the titles list.
function QuaisWindows.titleTabs(): { Tab }
	local out: { Tab } = {}
	local seen: { [string]: boolean } = {}
	for _, entry in QuaisTuning.Titres.list do
		local zone = titleZone(entry)
		if not seen[zone] then
			seen[zone] = true
			table.insert(out, { id = zone, name = zoneName(zone) })
		end
	end
	return out
end

--- The cards of the tab `zone` (nil: every title), Common first: by rarity
--- (Common to Cosmic), then by odds, then in list order. `rarity` filters
--- (nil: every rarity). A title not rolled shows "???" and its odds.
function QuaisWindows.titleCards(snap: any, zone: string?, rarity: string?): { TitleCard }
	local rows: { [string]: QuaisView.TitleRow } = {}
	for _, row in QuaisView.titles(snap).all do
		rows[row.id] = row
	end
	local entries = {}
	for i, entry in QuaisTuning.Titres.list do
		if
			(zone == nil or titleZone(entry) == zone) and (rarity == nil or entry.rarity == rarity)
		then
			table.insert(entries, { entry = entry, position = i })
		end
	end
	local function order(name: string): number
		local r = TitleRarities.byName[name]
		return if r then r.order else 1
	end
	table.sort(entries, function(a, b)
		local ra, rb = order(a.entry.rarity), order(b.entry.rarity)
		if ra ~= rb then
			return ra < rb
		elseif a.entry.oneIn ~= b.entry.oneIn then
			return a.entry.oneIn < b.entry.oneIn
		end
		return a.position < b.position
	end)
	local out: { TitleCard } = {}
	for _, e in entries do
		local entry = e.entry
		local row = rows[entry.id]
		local bonus: { string } = {}
		local owned = row ~= nil and row.owned
		-- a title not rolled shows its odds only: no bonus line (rule 114)
		if owned and row then
			for _, part in QuaisView.titleBonusParts(entry.id) do
				table.insert(bonus, string.format(T.titleBonus, part.value, part.label))
			end
		end
		table.insert(out, {
			id = entry.id,
			name = if owned and row then row.name else T.unknown,
			rarity = entry.rarity,
			odds = odds(entry.oneIn),
			bonus = bonus,
			owned = owned,
			equipped = row ~= nil and row.equipped,
			canEquip = row ~= nil and row.canEquip,
			canUnequip = row ~= nil and row.canUnequip,
		})
	end
	return out
end

-- Chest index ----------------------------------------------------------------------

--- Every chest room (a ChestsDef), bottom to top. Zone 1 has one.
function QuaisWindows.chestDefs(): { QuaisTuning.ChestsDef }
	return { QuaisTuning.SmugglersDen }
end

--- The Index window's left tabs: one per chest room, by its name.
function QuaisWindows.chestTabs(): { Tab }
	local out: { Tab } = {}
	for _, def in QuaisWindows.chestDefs() do
		table.insert(
			out,
			{ id = def.id, name = (QuaisText.ui.chests.names :: any)[def.id] or def.id }
		)
	end
	return out
end

-- The shiny count of each item in `smugglersDen.items` (whole, never below 0).
local function shinyCounts(snap: any): { [string]: number }
	local out: { [string]: number } = {}
	for _, row in tbl(tbl(tbl(snap).smugglersDen).items) do
		if type(row) == "table" and type(row.id) == "string" then
			out[row.id] = math.max(0, math.floor(num(row.shiny, 0) + EPS))
		end
	end
	return out
end

--- The cards of the chest room `id` (nil or unknown: the first), from the most
--- common item to the rarest, and its "7/10 found" line. An item never found
--- shows "?"; a found one its odds, its count over its cap and what it gives
--- now (its first raised currency: money, then tokens, then luck).
function QuaisWindows.chestPage(snap: any, id: string?): ChestPage
	local def = QuaisWindows.chestDefs()[1]
	for _, d in QuaisWindows.chestDefs() do
		if d.id == id then
			def = d
		end
	end
	local items: { [string]: QuaisTuning.ChestItem } = {}
	for _, item in def.items do
		items[item.id] = item
	end
	local shiny = shinyCounts(snap)
	local cards: { ChestCard } = {}
	local found = 0
	for _, row in QuaisView.chestIndex(snap) do
		local item = items[row.id]
		if item == nil then
			continue
		end
		if row.found then
			found += 1
		end
		local mult = Chests.multipliers(def, {
			counts = { [item.id] = row.count },
			shiny = { [item.id] = shiny[item.id] or 0 },
		}) :: any
		local bonus = ""
		for _, key in { "money", "jetons", "luck" } do
			if (item.bonus :: any)[key] and (item.bonus :: any)[key] > 0 then
				bonus =
					string.format(T.itemBonus, decimal(mult[key]), (T.itemCurrencies :: any)[key])
				break
			end
		end
		table.insert(cards, {
			id = row.id,
			name = if row.found then row.name else T.unfound,
			color = QuaisView.itemColor(item.oneIn),
			odds = odds(item.oneIn),
			count = string.format(T.count, tostring(row.count), tostring(row.cap)),
			bonus = bonus,
			found = row.found,
			maxed = row.maxed,
		})
	end
	return {
		cards = cards,
		found = string.format(T.found, found, #cards),
		foundCount = found,
		total = #cards,
	}
end

-- Teleport -------------------------------------------------------------------------

export type PlaceSection = { id: string, name: string, places: { PlaceCard } }

-- the English name of a world: QuaisText.worlds, else "World N"
local function worldName(world: any, index: number): string
	return (QuaisText.worlds :: any)[world.id] or `World {index}`
end

--- The Teleport window's left tabs: the worlds that have places (world 1
--- today), by name.
function QuaisWindows.teleportTabs(): { Tab }
	local out: { Tab } = {}
	for i, world in WorldConfig.Worlds do
		if #QuaisWindows.teleportSections({}, world.id) > 0 then
			table.insert(out, { id = world.id, name = worldName(world, i) })
		end
	end
	return out
end

--- The Teleport window's body for the world `world` (nil: the first): one
--- section per zone that has places, in the world's order, each with its
--- name (the header) and its places (QuaisWindows.places). An unknown world
--- has none.
function QuaisWindows.teleportSections(snap: any, world: string?): { PlaceSection }
	local chosen: WorldConfig.World? = WorldConfig.Worlds[1]
	if world ~= nil then
		chosen = nil
		for _, w in WorldConfig.Worlds do
			if w.id == world then
				chosen = w
			end
		end
	end
	local out: { PlaceSection } = {}
	if chosen == nil then
		return out
	end
	for _, zone in chosen.zones do
		local places = QuaisWindows.places(snap, zone.id)
		if #places > 0 then
			table.insert(out, { id = zone.id, name = zoneName(zone.id), places = places })
		end
	end
	return out
end

--- The height of a room's landing over the foot of the tower, whole metres
--- (0 for anything not a room).
function QuaisWindows.heightOf(room: any): number
	local landing = QuaisWorld.landing(room)
	if landing == nil then
		return 0
	end
	local tower = QuaisWorld.tower()
	local foot = tower.center.y - tower.size.y / 2
	return math.max(0, math.floor((landing.y - foot) * QuaisWindows.METRES_PER_STUD + 0.5))
end

--- The places of the zone `zone` in tower order (QuaisView.teleport: same Go
--- state, alerts and hints). A place not reached shows "Reach N m" while its
--- steps are missing, the door's hint once only the door is left; its name
--- is "???" until its steps are climbed (rule 119).
function QuaisWindows.places(snap: any, zone: string?): { PlaceCard }
	if zone ~= nil and zone ~= QuaisWindows.DEFAULT_ZONE and zone ~= ZONE2 then
		return {}
	end
	local out: { PlaceCard } = {}
	for _, entry in QuaisView.teleport(snap, zone) do
		local metres = QuaisWindows.heightOf(entry.room)
		local locked: string? = nil
		local reached = entry.enabled or entry.hint ~= QuaisText.teleport.steps
		if not entry.enabled then
			locked = if entry.hint == QuaisText.teleport.steps
				then string.format(T.reach, tostring(metres))
				else entry.hint
		end
		table.insert(out, {
			room = entry.room,
			name = if reached then entry.name else T.unknown,
			reached = reached,
			height = string.format(T.metres, tostring(metres)),
			enabled = entry.enabled,
			alert = entry.alert,
			percent = entry.percentText,
			locked = locked,
		})
	end
	return out
end

return QuaisWindows
