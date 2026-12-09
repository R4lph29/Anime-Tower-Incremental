--!strict
-- What the interface shows of zone 2 (Helion Sands), from the server's
-- snapshot: pure, no Roblox service, like QuaisView. The fields read are
-- `stairs.zone2Open`, `sables`, `profonds`, `incubators` and `speciales`
-- (docs/quais-client-contract.md). A missing or broken field never raises.
-- selene: allow(incorrect_standard_library_use)
local BigNum = require("./BigNum")

-- selene: allow(incorrect_standard_library_use)
local ChestBoard = require("./ChestBoard")

-- selene: allow(incorrect_standard_library_use)
local QuaisView = require("./QuaisView")

-- selene: allow(incorrect_standard_library_use)
local QuaisText = require("../Config/QuaisText")

-- selene: allow(incorrect_standard_library_use)
local Zone2Tuning = require("../Config/Zone2Tuning")

local T = QuaisText.zone2
local EPS = 1e-9

local Zone2View = {}

--- The two chest rooms, by snapshot field.
Zone2View.CHEST_ROOMS = table.freeze({ "sables", "profonds" })

--- The incubators' upgrades, in the board's order.
Zone2View.UPGRADES = table.freeze({ "value", "speed", "money" })

local function tbl(value: any): { [any]: any }
	return if type(value) == "table" then value else {}
end

local function num(value: any, default: number): number
	if type(value) ~= "number" or value ~= value or value == math.huge or value == -math.huge then
		return default
	end
	return value
end

local function whole(n: number): number
	return math.max(0, math.floor(n + EPS))
end

-- A short decimal: 1.5 -> "1.5", 2 -> "2".
local function decimal(n: number): string
	local text = string.format("%.2f", n)
	text = string.gsub(text, "0+$", "")
	text = string.gsub(text, "%.$", "")
	return text
end

local function short(n: number): string
	return QuaisView.shortCount(math.max(0, n))
end

local function chestDef(room: string): any
	return if room == "sables" then Zone2Tuning.Sables else Zone2Tuning.Profonds
end

--- Whether zone 2 is open to this player (the zone 1 rebirth is done).
function Zone2View.open(snap: any): boolean
	return tbl(tbl(snap).stairs).zone2Open == true
end

--- The HUD's relics pill ("120 relics"), nil while zone 2 is shut.
function Zone2View.relics(snap: any): string?
	if not Zone2View.open(snap) then
		return nil
	end
	local held = num(tbl(tbl(snap).incubators).relics, 0)
	if math.floor(held + EPS) == 1 then
		return T.relic -- "1 relic"
	end
	return string.format(T.relics, short(held))
end

--- The name of a zone 2 room, nil for anything else.
function Zone2View.roomName(room: any): string?
	if type(room) ~= "string" then
		return nil
	end
	return (T.rooms :: any)[room]
end

--- The name of a zone 2 chest item (its id when unnamed).
function Zone2View.itemName(id: string): string
	return (T.items :: any)[id] or id
end

export type LootRow = {
	id: string,
	name: string,
	odds: string,
	state: string,
	maxed: boolean,
	color: { r: number, g: number, b: number },
}

export type LootBoard = {
	title: string,
	strikes: string,
	rows: { LootRow },
	footer: string,
	footerActive: boolean,
}

-- "Common" for the item found at every hit, else "1/20", "1/1K".
local function odds(oneIn: number): string
	if oneIn <= 1 then
		return QuaisText.ui.chests.common
	end
	return string.format(QuaisText.ui.chests.odds, short(oneIn))
end

--- The loot page of chest room `room` ("sables", "profonds"), drawn on the
--- den's LootBoard screen: the title, the chests broken, the ten items from
--- the most common to the rarest, and in place of the money per hit what
--- the finds give ("Money x2  Relics x1.5"). nil for anything else or when
--- the snapshot has no such field.
function Zone2View.lootBoard(snap: any, room: any): LootBoard?
	if room ~= "sables" and room ~= "profonds" then
		return nil
	end
	local data = tbl(snap)[room]
	if type(data) ~= "table" then
		return nil
	end
	local held: { [string]: { [any]: any } } = {}
	for _, row in tbl(data.items) do
		if type(row) == "table" and type(row.id) == "string" then
			held[row.id] = row
		end
	end
	local rows: { LootRow } = {}
	for _, item in chestDef(room).items do
		local row = tbl(held[item.id])
		local state = ChestBoard.lootState(num(row.count, 0), num(row.cap, item.cap))
		table.insert(rows, {
			id = item.id,
			name = Zone2View.itemName(item.id),
			odds = odds(item.oneIn),
			state = if state.maxed
				then QuaisText.ui.chests.maxed
				else string.format(
					QuaisText.ui.chests.progress,
					tostring(state.count),
					tostring(state.cap)
				),
			maxed = state.maxed,
			color = QuaisView.itemColor(item.oneIn),
		})
	end
	local parts: { string } = {}
	for _, key in { "money", "relics", "luck" } do
		local value = num(data[key], 1)
		if value > 1 + EPS then
			table.insert(parts, string.format(T.bonus, (T.currencies :: any)[key], decimal(value)))
		end
	end
	return {
		title = (T.chests :: any)[room],
		strikes = string.format(QuaisText.ui.chests.strikes, short(whole(num(data.strikes, 0)))),
		rows = ChestBoard.lootRows(rows),
		footer = if #parts > 0 then table.concat(parts, "  ") else T.bonusNone,
		footerActive = #parts > 0,
	}
end

--- The items of chest room `room` as the finds feed reads them: { id, count,
--- shiny } (QuaisFinds.diff), nil when the snapshot has none.
function Zone2View.items(snap: any, room: string): { any }?
	local data = tbl(snap)[room]
	if type(data) ~= "table" or type(data.items) ~= "table" then
		return nil
	end
	return data.items
end

--- The strikes done in chest room `room` (a whole number, 0 when missing).
function Zone2View.strikes(snap: any, room: string): number
	return whole(num(tbl(tbl(snap)[room]).strikes, 0))
end

export type UpgradeRow = {
	key: string,
	name: string,
	level: string,
	price: string,
	maxed: boolean,
	affordable: boolean,
}

export type IncubatorBoard = {
	title: string,
	relics: string,
	owned: string,
	moneyBoost: string,
	upgrades: { UpgradeRow },
	nextName: string,
	nextPrice: string,
	nextAvailable: boolean, -- a machine is left to buy
	nextAffordable: boolean,
}

--- The upgrade board of the incubators' room (landing 110): the relics
--- held, the machines owned, the three upgrades (level, price in relics or
--- MAX, whether the relics pay it) and the next incubator. The server
--- decides: "affordable" only says the click is worth sending.
function Zone2View.incubatorBoard(snap: any): IncubatorBoard
	local inc = tbl(tbl(snap).incubators)
	local relics = num(inc.relics, 0)
	local upgrades: { UpgradeRow } = {}
	for _, key in Zone2View.UPGRADES do
		local u = tbl(tbl(inc.upgrades)[key])
		local level, max = whole(num(u.level, 0)), whole(num(u.max, 0))
		local price = u.price
		local maxed = type(price) ~= "number" or (max > 0 and level >= max)
		table.insert(upgrades, {
			key = key,
			name = (T.incubators.upgrades :: any)[key],
			level = string.format(T.incubators.level, level, max),
			price = if maxed
				then T.incubators.maxed
				else string.format(T.incubators.price, short(price)),
			maxed = maxed,
			affordable = not maxed and relics + EPS >= num(price, math.huge),
		})
	end
	local buy = inc.buyPrice
	local available = type(buy) == "number"
	return {
		title = T.incubators.title,
		relics = string.format(T.incubators.relics, short(relics)),
		owned = string.format(
			T.incubators.owned,
			whole(num(inc.owned, 0)),
			whole(num(inc.count, 6))
		),
		moneyBoost = string.format(
			T.incubators.moneyBoost,
			decimal(math.max(1, num(inc.moneyMultiplier, 1)))
		),
		upgrades = upgrades,
		nextName = T.incubators.next,
		nextPrice = if available
			then string.format(T.incubators.price, short(buy))
			else T.incubators.allOwned,
		nextAvailable = available,
		nextAffordable = available and relics + EPS >= num(buy, math.huge),
	}
end

export type MachineLabel = {
	state: "spinning" | "ready" | "locked" | "hidden",
	text: string,
	sub: string,
	progress: number, -- 0..1 of the tornado
	buyable: boolean, -- the next machine to buy (its prompt is on)
}

--- The label over each of the `count` machines (QuaisWorld.machines): an owned
--- one spins (its tornado's progress, clock / spinTime) or is READY with the
--- relics its plate pays; the next one to buy shows its price; the others
--- say Locked. All hidden while the room is shut (no machine owned).
function Zone2View.machines(snap: any, count: number): { MachineLabel }
	local inc = tbl(tbl(snap).incubators)
	local owned = whole(num(inc.owned, 0))
	local spin = num(inc.spinTime, 0)
	local list = tbl(inc.machines)
	local out: { MachineLabel } = {}
	for i = 1, count do
		local m = list[i]
		if owned == 0 then
			table.insert(
				out,
				{ state = "hidden", text = "", sub = "", progress = 0, buyable = false }
			)
		elseif i <= owned and type(m) == "table" then
			if m.ready == true then
				table.insert(out, {
					state = "ready",
					text = string.format(T.incubators.ready, short(num(m.relics, 0))),
					sub = T.incubators.collect,
					progress = 1,
					buyable = false,
				})
			else
				local p = if spin > 0 then math.clamp(num(m.clock, 0) / spin, 0, 1) else 0
				table.insert(out, {
					state = "spinning",
					text = string.format(T.incubators.spinning, math.floor(p * 100 + EPS)),
					sub = "",
					progress = p,
					buyable = false,
				})
			end
		elseif i == owned + 1 and type(inc.buyPrice) == "number" then
			table.insert(out, {
				state = "locked",
				text = string.format(T.incubators.locked, short(inc.buyPrice)),
				sub = T.incubators.next,
				progress = 0,
				buyable = true,
			})
		else
			table.insert(out, {
				state = "locked",
				text = T.incubators.lockedLater,
				sub = "",
				progress = 0,
				buyable = false,
			})
		end
	end
	return out
end

--- The "+N relics" of a relics notice (kind "relics": id the machine, text
--- the relics gained), nil for anything else.
function Zone2View.relicNotice(notice: any): (number?, string?)
	local n = tbl(notice)
	if n.kind ~= "relics" then
		return nil, nil
	end
	local index = tonumber(n.id)
	local gained = tonumber(n.text)
	local text = if gained
		then string.format(T.incubators.gained, short(gained))
		else (if type(n.text) == "string" then n.text else nil)
	return index, text
end

export type SpecialPrompt = { objectText: string, actionText: string, maxed: boolean }

--- The texts of the observatory's prompt for special upgrade `key`: its name
--- with its level, and "Buy $price" or MAX.
function Zone2View.specialPrompt(snap: any, key: string): SpecialPrompt
	local u = tbl(tbl(tbl(tbl(snap).speciales).upgrades)[key])
	local level, max = whole(num(u.level, 0)), whole(num(u.max, 1))
	local name = (T.specials.names :: any)[key] or key
	local price = u.price
	local maxed = type(price) ~= "table" or (max > 0 and level >= max)
	local priceText = ""
	if not maxed then
		local p = tbl(price)
		if type(p.text) == "string" then
			priceText = p.text
		elseif type(p.m) == "number" and type(p.e) == "number" then
			priceText = BigNum.format(BigNum.fromParts(p.m, p.e))
		end
	end
	return {
		objectText = string.format(T.specials.object, name, level, max),
		actionText = if maxed then T.specials.maxed else string.format(T.specials.buy, priceText),
		maxed = maxed,
	}
end

-- Bazaar ----------------------------------------------------------------------------

local function bigOf(parts: any): BigNum.BigNum?
	if type(parts) ~= "table" or type(parts.m) ~= "number" or type(parts.e) ~= "number" then
		return nil
	end
	if parts.m ~= parts.m or parts.e ~= parts.e then
		return nil
	end
	if parts.m <= 0 then
		return BigNum.ZERO
	end
	return BigNum.fromParts(parts.m, parts.e)
end

local function moneyText(parts: any): string
	local value = bigOf(parts)
	if value == nil then
		return "0"
	elseif type(parts.text) == "string" and value.m > 0 then
		return parts.text
	end
	return BigNum.format(value)
end

-- "+20% money, +20% relics per level", from the item's tuning
local function bazaarEffect(item: any): string
	local B = T.bazaar
	local parts: { string } = {}
	for _, key in { "moneyMult", "relicsMult", "strikeLuck", "spinSpeed" } do
		local v = item.perLevel[key]
		if type(v) == "number" then
			table.insert(parts, string.format((B.effects :: any)[key], decimal(v * 100)))
		end
	end
	return string.format(B.perLevel, table.concat(parts, ", "))
end

export type BazaarCard = {
	id: string,
	name: string,
	rarity: string,
	effect: string,
	level: string,
	price: string,
	state: "buy" | "poor" | "max" | "out",
}

export type BazaarView = {
	cards: { BazaarCard },
	restock: string,
	restockSign: string,
	restockIn: number,
}

--- The bazaar's window: one card per item of Zone2Tuning (name, rarity, what a
--- level gives, its level, its money price), its state ("buy" when the money
--- pays it, "poor", "max", "out" of stock), and the restock countdown.
function Zone2View.bazaar(snap: any): BazaarView
	local s = tbl(snap)
	local b = tbl(s.bazaar)
	local rows: { [string]: { [any]: any } } = {}
	for _, row in tbl(b.items) do
		if type(row) == "table" and type(row.id) == "string" then
			rows[row.id] = row
		end
	end
	local money = bigOf(s.money) or BigNum.ZERO
	local cards: { BazaarCard } = {}
	for _, item in (Zone2Tuning :: any).Merchant.items do
		local row = tbl(rows[item.id])
		local level, max = whole(num(row.level, 0)), whole(num(row.max, item.levels))
		local price = bigOf(row.price)
		local state: "buy" | "poor" | "max" | "out" = "poor"
		if price == nil or (max > 0 and level >= max) then
			state = "max"
		elseif row.inStock ~= true then
			state = "out"
		elseif BigNum.gte(money, price) then
			state = "buy"
		end
		table.insert(cards, {
			id = item.id,
			name = (T.bazaar.items :: any)[item.id] or item.id,
			rarity = if type(row.rarity) == "string" then row.rarity else item.rarity,
			effect = bazaarEffect(item),
			level = string.format(T.bazaar.level, level, max),
			price = if state == "max"
				then T.bazaar.maxed
				elseif state == "out" then T.bazaar.outOfStock
				else string.format(T.bazaar.price, moneyText(row.price)),
			state = state,
		})
	end
	local left = math.max(0, math.ceil(num(b.restockIn, 0) - EPS))
	local clock = string.format("%02d:%02d", left // 60, left % 60)
	return {
		cards = cards,
		restock = string.format(T.bazaar.restock, clock),
		restockSign = string.format(T.bazaar.restockSign, clock),
		restockIn = left,
	}
end

-- Dune Sovereign ---------------------------------------------------------------------

export type Boss2View = {
	visible: boolean, -- the player is in the Sun Palace
	active: boolean,
	name: string,
	hpFraction: number,
	hpText: string,
	lives: number,
	maxLives: number,
	canStart: boolean, -- in the palace, no fight on, not beaten
	defeated: boolean,
}

--- The Sovereign's fight HUD, shaped as QuaisView.boss (the zone 1 boss).
function Zone2View.boss2(snap: any): Boss2View
	local s = tbl(snap)
	local b = tbl(s.boss2)
	local maxLives = (Zone2Tuning :: any).Boss.lives
	local active = b.active == true
	local defeated = b.defeated == true
	local visible = s.room == "palais"
	return {
		visible = visible,
		active = active,
		name = T.boss.name,
		hpFraction = math.clamp(num(b.hpFraction, if defeated then 0 else 1), 0, 1),
		hpText = string.format(QuaisText.boss.hp, moneyText(b.hp), moneyText(b.maxHp)),
		lives = math.max(0, whole(num(b.lives, maxLives))),
		maxLives = maxLives,
		canStart = visible and not active and not defeated,
		defeated = defeated,
	}
end

--- Whether the boss HUD shows the Sovereign rather than zone 1's boss: his
--- fight runs, or the player stands in his palace.
function Zone2View.boss2Shown(snap: any): boolean
	local s = tbl(snap)
	return tbl(s.boss2).active == true or s.room == "palais"
end

export type Piece = {
	x: number, -- centre, on the floor
	z: number,
	length: number, -- studs along `yaw`
	width: number,
	yaw: number, -- radians, about +Y, from +Z
	disc: boolean, -- a round disc of diameter `length` (circle zones)
}

local RING_PIECES = 32
local CONE_STEP = math.rad(8)

local function piece(x: number, z: number, length: number, width: number, yaw: number): Piece
	return { x = x, z = z, length = length, width = width, yaw = yaw, disc = false }
end

--- The flat pieces that draw one of the Sovereign's zones on the floor: a
--- disc for a circle, 32 tiles round a ring, a fan of strips for a cone. A
--- broken zone gives none.
function Zone2View.zonePieces(zone: any): { Piece }
	local z = tbl(zone)
	local x, zz, r = num(z.x, 0 / 0), num(z.z, 0 / 0), num(z.radius, 0)
	if x ~= x or zz ~= zz or r <= 0 then
		return {}
	end
	local out: { Piece } = {}
	if z.shape == "circle" then
		table.insert(out, { x = x, z = zz, length = 2 * r, width = 2 * r, yaw = 0, disc = true })
	elseif z.shape == "ring" then
		local inner = math.clamp(num(z.inner, 0), 0, r)
		local mid, band = (r + inner) / 2, r - inner
		if band <= 0 then
			return {}
		end
		local arc = 2 * math.pi * mid / RING_PIECES * 1.08
		for i = 1, RING_PIECES do
			local a = (i - 0.5) / RING_PIECES * 2 * math.pi
			local sx, sz = math.sin(a), math.cos(a)
			-- the tile runs along the ring: its length is the arc
			table.insert(out, piece(x + sx * mid, zz + sz * mid, arc, band, a + math.pi / 2))
		end
	elseif z.shape == "cone" then
		local dx, dz = num(z.dirX, 0), num(z.dirZ, 1)
		local len = math.sqrt(dx * dx + dz * dz)
		if len <= EPS then
			return {}
		end
		local base = math.atan2(dx / len, dz / len)
		local half = math.rad(math.clamp(num(z.halfAngle, 30), 1, 180))
		local count = math.max(1, math.ceil(2 * half / CONE_STEP))
		local step = 2 * half / count
		local width = 2 * r * math.tan(step / 2) * 1.08
		for i = 1, count do
			local a = base - half + (i - 0.5) * step
			table.insert(out, piece(x + math.sin(a) * r / 2, zz + math.cos(a) * r / 2, r, width, a))
		end
	end
	return out
end

-- Rebirth 2 ------------------------------------------------------------------------

export type Rebirth2View = {
	state: "locked" | "poor" | "ready" | "done",
	title: string,
	price: string,
	lines: { string }, -- the board: gain, what is lost, what is kept
	promptText: string, -- the throne's prompt: its action
	portal: string,
	portalLit: boolean,
}

--- The rebirth 2 board and prompt at the throne (QuaisWorld.zone2Spot
--- "rebirth"): locked until the Sovereign is beaten, poor when the money does
--- not pay, ready, then done (the portal lights, "Zone 3 - Coming soon").
function Zone2View.rebirth2(snap: any): Rebirth2View
	local R = T.rebirth2
	local s = tbl(snap)
	local r = tbl(s.rebirth2)
	local price = moneyText(r.price)
	local state: "locked" | "poor" | "ready" | "done" = "locked"
	if r.done == true then
		state = "done"
	elseif r.doorOpen ~= true then
		state = "locked"
	elseif r.canRebirth == true then
		state = "ready"
	else
		state = "poor"
	end
	local zone1 = if r.keepZone1 == true then R.keptZone1 else R.loseZone1
	local promptText = if state == "done"
		then R.done
		elseif state == "locked" then R.locked
		elseif state == "poor" then R.poor
		else R.ready
	return {
		state = state,
		title = R.title,
		price = string.format(R.price, price),
		lines = {
			string.format(
				R.gain,
				short(num(r.multiplier, 1)),
				short(num(r.cratesMultiplier, 1)),
				short(num(r.relicsMultiplier, 1))
			),
			zone1,
			R.loseZone2,
			R.keep,
		},
		promptText = promptText,
		portal = R.portal,
		portalLit = state == "done",
	}
end

-- Tree annex ------------------------------------------------------------------------

export type PlateView = {
	id: string,
	title: string, -- what it gives: "Money x1.5"
	price: string, -- "$500B", "300 relics", or "Owned" / "Locked"
	state: "owned" | "buy" | "poor" | "locked",
}

--- The tree annex's plates, in tuning order: what each gives, its price in
--- money or relics, and its state: owned, buyable now ("buy"), needed
--- plate owned but too poor ("poor"), or still locked behind another.
function Zone2View.tree2(snap: any): { PlateView }
	local B = T.tree2
	local s = tbl(snap)
	local money = bigOf(s.money) or BigNum.ZERO
	local relics = num(tbl(s.incubators).relics, 0)
	local out: { PlateView } = {}
	for _, node in tbl(s.arbre2) do
		if type(node) ~= "table" or type(node.id) ~= "string" then
			continue
		end
		local cost = num(node.cost, 0)
		local effect = (B.effects :: any)[node.key]
		local title = if effect then string.format(effect, decimal(num(node.value, 1))) else node.id
		local price = if node.currency == "reliques"
			then string.format(B.relics, short(cost))
			else string.format(B.money, short(cost))
		local state: "owned" | "buy" | "poor" | "locked" = "locked"
		if node.owned == true then
			state = "owned"
			price = B.owned
		elseif node.canBuy == true then
			local pays = if node.currency == "reliques"
				then relics + EPS >= cost
				else BigNum.gte(money, BigNum.new(cost))
			state = if pays then "buy" else "poor"
		else
			price = B.locked
		end
		table.insert(out, { id = node.id, title = title, price = price, state = state })
	end
	return out
end

return Zone2View
