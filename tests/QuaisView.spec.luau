--!strict
-- The view of the Quais snapshot, checked against real snapshots built by
-- QuaisSession / QuaisServerLogic (never hand-written ones), plus robustness
-- against broken or old snapshots.
local QuaisView = require("../src/shared/Core/QuaisView")
local QuaisSession = require("../src/shared/Core/QuaisSession")
local QuaisServerLogic = require("../src/shared/Core/QuaisServerLogic")
local QuaisRequests = require("../src/shared/Core/QuaisRequests")
local QuaisWorld = require("../src/shared/Core/QuaisWorld")
local BigNum = require("../src/shared/Core/BigNum")
local Pricing = require("../src/shared/Core/Pricing")
local QuaisText = require("../src/shared/Config/QuaisText")
local QuaisTuning = require("../src/shared/Config/QuaisTuning")
local QuaisWorldLayout = require("../src/shared/Config/QuaisWorldLayout")
local ArbreLayout = require("../src/shared/Config/ArbreLayout")

type Session = QuaisSession.Session

local ROOMS = QuaisRequests.ROOMS

local function newRng(seed: number)
	local state = seed % 4294967296
	return {
		NextNumber = function(_self: any): number
			state = (state * 1664525 + 1013904223) % 4294967296
			return state / 4294967296
		end,
	}
end

local function deepCopy(value: any): any
	if type(value) ~= "table" then
		return value
	end
	local out = {}
	for k, v in value do
		out[k] = deepCopy(v)
	end
	return out
end

local function deepEqual(a: any, b: any): boolean
	if type(a) ~= type(b) then
		return false
	end
	if type(a) ~= "table" then
		return a == b or (a ~= a and b ~= b)
	end
	for k, v in a do
		if not deepEqual(v, b[k]) then
			return false
		end
	end
	for k in b do
		if a[k] == nil then
			return false
		end
	end
	return true
end

-- Every room open, standing in `room`.
local function sessionIn(room: string?): Session
	local s = QuaisSession.new()
	s.stairs = QuaisSession.TOTAL_STAIRS
	for _, id in ROOMS do
		s.doors[id] = true
	end
	if room then
		assert(QuaisSession.setRoom(s, room :: any))
	end
	return s
end

local function snap(s: Session): { [string]: any }
	return QuaisSession.snapshot(s)
end

-- The snapshot the server sends, with world.inZone from a real position.
local function serverSnap(s: Session, pos: QuaisWorld.Pos?): { [string]: any }
	local ctx = QuaisServerLogic.newContext(newRng(1), newRng(2))
	ctx.session = s
	return QuaisServerLogic.snapshot(ctx, pos)
end

local function standIn(id: string): QuaisWorld.Pos
	local r = assert(QuaisWorld.room(id))
	return { x = r.center.x, y = r.floorY + 3, z = r.center.z }
end

local function rowById(rows: { any }, id: string): any
	for _, row in rows do
		if row.id == id then
			return row
		end
	end
	error("no row " .. id)
end

local function rowIds(rows: { any }): { string }
	local ids = {}
	for _, row in rows do
		table.insert(ids, row.id)
	end
	return ids
end

local function costOf(button: string, level: number): BigNum.BigNum
	local info = assert(QuaisRequests.buttonInfo(button))
	return Pricing.upgradeCost(info.baseCost, info.costGrowth, level)
end

local function jetonsCostOf(button: string, level: number): number
	local info = assert(QuaisRequests.buttonInfo(button))
	return Pricing.jetonsCost(info.baseCost, info.costGrowth, level)
end

-- Calls every view function on `value`; none may raise.
local function everyView(value: any)
	QuaisView.hud(value)
	QuaisView.panel(value)
	QuaisView.teleport(value)
	QuaisView.chestIndex(value)
	QuaisView.lootBoard(value)
	QuaisView.boss(value)
	QuaisView.titles(value)
	QuaisView.plate(value, "depart_argent")
	QuaisView.plate(value, "nope")
	QuaisView.roulette(value)
end

return {
	-- texts --------------------------------------------------------------------
	["text: the room names are the ones on the floors and prompts"] = function()
		assert(deepEqual(QuaisText.rooms, QuaisWorldLayout.names))
		for _, info in QuaisRequests.BUTTONS do
			local b = QuaisText.buttons[info.id]
			assert(b and type(b.name) == "string" and type(b.description) == "string", info.id)
		end
		for _, node in ArbreLayout do
			local n = QuaisText.nodes[node.id]
			assert(n and type(n.name) == "string" and type(n.description) == "string", node.id)
		end
		for _, item in QuaisTuning.SmugglersDen.items do
			assert(type(QuaisText.chestItems[item.id]) == "string", item.id)
		end
		for _, entry in QuaisTuning.Titres.list do
			assert(type(QuaisText.titles[entry.id]) == "string", entry.id)
		end
	end,

	-- hud ----------------------------------------------------------------------
	["hud: money and its per second; jetons only inside the zone"] = function()
		local s = sessionIn(nil)
		s.jetons = 42
		local outside = serverSnap(s, nil)
		local hud = QuaisView.hud(outside)
		assert(hud.money == outside.money.text)
		assert(hud.moneyPerSecond == `+{outside.incomePerSecond.text}/s`, hud.moneyPerSecond)
		assert(hud.jetons == nil, "no jetons outside the zone")

		-- inside the zone but before the Caisses are unlocked: still no jetons
		s.stairs = QuaisTuning.Stairs.roomSteps.caisses - 1
		local inside = serverSnap(s, standIn("registre"))
		assert(inside.world.inZone)
		assert(QuaisView.hud(inside).jetons == nil, "no jetons before the Caisses are unlocked")

		-- once the stairs of the Caisses are owned the pill shows
		s.stairs = QuaisTuning.Stairs.roomSteps.caisses
		local unlocked = serverSnap(s, standIn("registre"))
		local jetons = assert(QuaisView.hud(unlocked).jetons)
		assert(jetons.text == "42", jetons.text)
		assert(jetons.perSecond == `+{unlocked.jetonsPerSecond.text}/s`, jetons.perSecond)
	end,

	["hud: the stair counter at 0, 12 and the last step"] = function()
		local total = QuaisTuning.Stairs.total
		local s = QuaisSession.new()
		assert(QuaisView.hud(snap(s)).stairs == `Step 0 / {total}`)
		s.stairs = 12
		assert(QuaisView.hud(snap(s)).stairs == `Step 12 / {total}`)
		s.stairs = total
		assert(QuaisView.hud(snap(s)).stairs == `Step {total} / {total}`)
	end,

	["hud: the next room, steps missing, door to buy, all open"] = function()
		local steps = QuaisTuning.Stairs.roomSteps
		local s = QuaisSession.new()
		s.stairs = steps.registre + 1
		local hud = QuaisView.hud(snap(s))
		assert(hud.nextRoom == "The Ledger: buy the door", hud.nextRoom)
		assert(hud.room == nil, "walking")
		s.doors.registre = true
		hud = QuaisView.hud(snap(s))
		local missing = steps.den - steps.registre - 1
		assert(hud.nextRoom == `The Smuggler's Chest: {missing} more steps`, hud.nextRoom)
		s.stairs = steps.den - 1
		assert(QuaisView.hud(snap(s)).nextRoom == "The Smuggler's Chest: 1 more step")
		local open = sessionIn("den")
		hud = QuaisView.hud(snap(open))
		assert(hud.nextRoom == nil, "all open")
		assert(hud.room == "The Smuggler's Chest")
	end,

	-- panel --------------------------------------------------------------------
	["panel: registre rows with level, price and state"] = function()
		local s = sessionIn("registre")
		s.state.registre.rendement = 3
		local panel = QuaisView.panel(snap(s))
		assert(panel.title == "The Ledger")
		local ids = rowIds(panel.rows)
		assert(deepEqual(ids, { "rendement", "frequence", "vitesse" }), table.concat(ids, ","))
		local row = rowById(panel.rows, "rendement")
		assert(row.level == `3/{QuaisTuning.Registre.rendement.maxLevel}`, row.level)
		assert(row.price == snap(s).buttons.rendement.price.text)
		assert(row.currency == QuaisText.currencies.argent)
		assert(row.label == QuaisText.buttons.rendement.name)
		assert(row.detail == QuaisText.buttons.rendement.description)
		assert(row.state == "poor" and row.canBuy == false, "no money")
	end,

	["panel: a price exactly at the money is buy, one unit below is poor"] = function()
		local s = sessionIn("registre")
		s.state.registre.rendement = 3
		local cost = costOf("rendement", 3)
		s.money = cost
		local row = rowById(QuaisView.panel(snap(s)).rows, "rendement")
		assert(row.state == "buy" and row.canBuy, row.state)
		s.money = BigNum.sub(cost, BigNum.new(1))
		row = rowById(QuaisView.panel(snap(s)).rows, "rendement")
		assert(row.state == "poor" and not row.canBuy, row.state)
		-- the view agrees with the server at the exact balance
		s.money = cost
		assert(QuaisSession.buy(s, "rendement", 4))
	end,

	["panel: maxed wins over money"] = function()
		local s = sessionIn("registre")
		local maxLevel = QuaisTuning.Registre.rendement.maxLevel
		s.state.registre.rendement = maxLevel
		s.money = BigNum.new(1e40)
		local row = rowById(QuaisView.panel(snap(s)).rows, "rendement")
		assert(row.state == "maxed" and not row.canBuy, row.state)
		assert(row.level == `{maxLevel}/{maxLevel}`)
		assert(row.price == nil)
	end,

	["panel: jetons buttons compare the exact amount, never the text"] = function()
		local s = sessionIn("caisses")
		local price = jetonsCostOf("valeur", 0)
		s.jetons = price
		local view = snap(s)
		local row = rowById(QuaisView.panel(view).rows, "valeur")
		assert(row.state == "buy", row.state)
		assert(row.currency == QuaisText.currencies.jetons)
		s.jetons = price - 0.5
		view = snap(s)
		view.jetons.text = "999K" -- a text that would read as rich
		row = rowById(QuaisView.panel(view).rows, "valeur")
		assert(row.state == "poor", row.state)
		local ids = rowIds(QuaisView.panel(view).rows)
		assert(deepEqual(ids, { "valeur", "apparition", "boost" }), table.concat(ids, ","))
	end,

	["panel: titres buttons and the roulette info row"] = function()
		local s = sessionIn("titres")
		s.money = BigNum.new(QuaisTuning.Titres.rollCost * 2)
		local panel = QuaisView.panel(snap(s))
		local ids = rowIds(panel.rows)
		assert(
			deepEqual(ids, { "titresChance", "titresVitesse", "roulette" }),
			table.concat(ids, ",")
		)
		local roulette = rowById(panel.rows, "roulette")
		assert(roulette.state == "info")
		assert(roulette.price == snap(s).roll.price.text)
		assert(type(roulette.detail) == "string" and #roulette.detail > 0)
		assert(roulette.canBuy, "a roll is possible: no cooldown, money enough")
		s.rollCooldown = 1
		assert(not rowById(QuaisView.panel(snap(s)).rows, "roulette").canBuy)
	end,

	["panel: arbre rows follow tree.buyable, the currency and the money"] = function()
		local s = sessionIn("arbre")
		local costs: { [string]: number } = {}
		for _, node in ArbreLayout do
			costs[node.id] = node.cost
		end
		s.money = BigNum.new(costs.plus_argent_2)
		local panel = QuaisView.panel(snap(s))
		assert(#panel.rows == #ArbreLayout)
		for i, node in ArbreLayout do
			assert(panel.rows[i].id == node.id, "layout order")
		end
		assert(rowById(panel.rows, "depart_argent").state == "buy")
		assert(rowById(panel.rows, "plus_argent_2").state == "locked")

		s.state.arbre.depart_argent = true
		panel = QuaisView.panel(snap(s))
		assert(rowById(panel.rows, "depart_argent").state == "maxed")
		assert(rowById(panel.rows, "plus_argent_2").state == "locked") -- no owned neighbour yet
		local first = rowById(panel.rows, "argent_jetons_1")
		assert(first.state == "poor", first.state) -- a jetons price, none held
		assert(first.currency == QuaisText.currencies.jetons)
		assert(rowById(panel.rows, "plus_coffres_1").state == "locked")
		s.jetons = costs.argent_jetons_1
		assert(rowById(QuaisView.panel(snap(s)).rows, "argent_jetons_1").state == "buy")
	end,

	["panel: walking gives an empty panel; the Smugglers' Den and boss give info"] = function()
		local walking = QuaisView.panel(snap(sessionIn(nil)))
		assert(walking.title == QuaisText.panel.walking)
		assert(#walking.rows == 0)
		local den = QuaisView.panel(snap(sessionIn("den")))
		assert(den.title == "The Smuggler's Chest" and #den.rows > 0)
		for _, row in den.rows do
			-- its 3 upgrade buttons (rule 87), the rest info
			if row.kind ~= "button" then
				assert(row.state == "info" and not row.canBuy)
			end
		end
		local boss = QuaisView.panel(snap(sessionIn("boss")))
		assert(boss.title == "The Boss" and #boss.rows == 1)
		assert(boss.rows[1].canBuy, "the fight can start")
	end,

	-- teleport -----------------------------------------------------------------
	["teleport: six rooms in order, hints for steps and door"] = function()
		local s = QuaisSession.new()
		s.stairs = 12
		local list = QuaisView.teleport(snap(s))
		assert(#list == 6)
		for i, room in ROOMS do
			assert(list[i].room == room and list[i].name == QuaisText.rooms[room])
			assert(list[i].enabled == false)
		end
		assert(list[1].hint == `Door to buy: {QuaisTuning.Doors.registre}`, list[1].hint)
		assert(list[1].hint == "Door to buy: 100", list[1].hint)
		assert(list[2].hint == "Steps missing", list[2].hint)
		s.doors.registre = true
		list = QuaisView.teleport(snap(s))
		assert(list[1].enabled and list[1].hint == nil)
	end,

	["teleport: alert copied from canUpgrade"] = function()
		local s = sessionIn(nil)
		s.money = BigNum.new(QuaisTuning.Registre.rendement.baseCost * 5)
		local view = snap(s)
		local list = QuaisView.teleport(view)
		local anyAlert = false
		for i, room in ROOMS do
			assert(list[i].enabled)
			assert(list[i].alert == view.canUpgrade[room], room)
			anyAlert = anyAlert or list[i].alert
		end
		assert(anyAlert, "rendement (100) is affordable")
		assert(not list[2].alert, "nothing to buy in the Smugglers' Den")
	end,

	["teleport: 0 % done on a new session"] = function()
		local list = QuaisView.teleport(snap(QuaisSession.new()))
		for _, entry in list do
			assert(entry.percent == 0, `{entry.room}: {entry.percent}`)
			assert(entry.percentText == "0 % done", entry.percentText)
		end
	end,

	["teleport: a partial percentage per room, rounded down"] = function()
		local s = sessionIn(nil)
		-- registre: levels bought / max levels of its three buttons
		s.state.registre.rendement = 15
		s.state.registre.frequence = 4
		s.state.registre.vitesse = 5
		local registreMax = 0
		for _, info in QuaisRequests.BUTTONS do
			if info.room == "registre" then
				registreMax += info.maxLevel
			end
		end
		-- arbre: owned / total nodes
		s.state.arbre.depart_argent = true
		s.state.arbre.plus_argent_2 = true
		-- den: items found / caps over the items
		s.state.smugglersDen = { counts = { nail = 25, rope = 3 }, shiny = {} }
		local caps = 0
		for _, item in QuaisTuning.SmugglersDen.items do
			caps += item.cap
		end
		local list = QuaisView.teleport(snap(s))
		local byRoom = {}
		for _, entry in list do
			byRoom[entry.room] = entry
		end
		local registre = math.floor(100 * 24 / registreMax)
		assert(byRoom.registre.percent == registre, tostring(byRoom.registre.percent))
		assert(byRoom.registre.percentText == `{registre} % done`, byRoom.registre.percentText)
		assert(
			byRoom.arbre.percent == math.floor(200 / #ArbreLayout),
			tostring(byRoom.arbre.percent)
		)
		assert(byRoom.den.percent == math.floor(100 * 28 / caps), tostring(byRoom.den.percent))
		assert(byRoom.caisses.percent == 0 and byRoom.titres.percent == 0)
		assert(byRoom.boss.percent == 0, "not defeated")
		for _, entry in list do
			assert(entry.percent == math.floor(entry.percent), "a whole number")
		end
	end,

	["teleport: 100 % done once everything of a room is done"] = function()
		local s = sessionIn(nil)
		for _, info in QuaisRequests.BUTTONS do
			if info.id == "titresChance" then
				s.state.titres.chanceLevel = info.maxLevel
			elseif info.id == "titresVitesse" then
				s.state.titres.vitesseLevel = info.maxLevel
			elseif info.room == "caisses" then
				(s.state.caisses :: any)[info.id] = info.maxLevel
			else
				(s.state.registre :: any)[info.id] = info.maxLevel
			end
		end
		for _, node in ArbreLayout do
			s.state.arbre[node.id] = true
		end
		local full = {}
		for _, item in QuaisTuning.SmugglersDen.items do
			full[item.id] = item.cap
		end
		s.state.smugglersDen = { counts = full, shiny = {} }
		s.bossDefeated = true
		for _, entry in QuaisView.teleport(snap(s)) do
			assert(entry.percent == 100, `{entry.room}: {entry.percent}`)
			assert(entry.percentText == "100 % done", entry.percentText)
		end
	end,

	-- bonus page -----------------------------------------------------------------
	["denBonuses: only the finds' three totals, Money/s, Luck, Jetons (rule 117)"] = function()
		local fresh = assert(QuaisView.denBonuses(snap(QuaisSession.new())))
		assert(fresh.title == "Chest Bonuses" and #fresh.finds == 3 and #fresh.tree == 0)
		assert(fresh.treeTitle == "", "no tree heading")
		assert(fresh.finds[1].name == "Money/s" and fresh.finds[2].name == "Luck")
		assert(fresh.finds[3].name == "Jetons")
		for _, row in fresh.finds do
			assert(row.value == "x1" and not row.active, row.name)
		end
		-- the tree's plates no longer show here: owning some changes nothing
		local s = QuaisSession.new()
		s.state.arbre.plus_coffres_1 = true
		s.state.arbre.chance_contrebande_1 = true
		s.state.arbre.depart_argent = true
		local view = assert(QuaisView.denBonuses(snap(s)))
		assert(#view.finds == 3 and #view.tree == 0)
		for _, row in view.finds do
			assert(row.value == "x1", row.name)
		end
		local snapshot = snap(QuaisSession.new())
		snapshot.smugglersDen.mult = { money = 1.3, jetons = 2, luck = 1.25 }
		local found = assert(QuaisView.denBonuses(snapshot))
		assert(found.finds[1].value == "x1.3" and found.finds[1].active)
		assert(found.finds[2].value == "x1.25" and found.finds[3].value == "x2")
	end,

	["denBonuses: no den, nothing; a broken snapshot never raises"] = function()
		assert(QuaisView.denBonuses({}) == nil and QuaisView.denBonuses(nil) == nil)
		local broken =
			{ smugglersDen = { mult = { money = "x", luck = 0 / 0 } }, tree = { owned = 5 } }
		local view = assert(QuaisView.denBonuses(broken))
		assert(view.finds[1].value == "x1" and view.finds[3].value == "x1")
	end,

	-- loot board ---------------------------------------------------------------
	["lootBoard: the title, ten rows in the order of the definition"] = function()
		local board = assert(QuaisView.lootBoard(snap(QuaisSession.new())))
		assert(board.title == "Smuggler's Chest", board.title)
		assert(#board.rows == #QuaisTuning.SmugglersDen.items)
		for i, item in QuaisTuning.SmugglersDen.items do
			assert(board.rows[i].id == item.id, item.id)
			assert(board.rows[i].name == QuaisText.chestItems[item.id], item.id)
		end
		assert(board.rows[1].name == "Bent Nail" and board.rows[10].name == "Midnight Pearl")
	end,

	["lootBoard: the odds are short, the common item says Common"] = function()
		local rows = assert(QuaisView.lootBoard(snap(QuaisSession.new()))).rows
		assert(rowById(rows, "nail").odds == "Common", rowById(rows, "nail").odds)
		assert(rowById(rows, "rope").odds == "1/4", rowById(rows, "rope").odds)
		assert(rowById(rows, "salt").odds == "1/10", rowById(rows, "salt").odds)
		assert(rowById(rows, "spyglass").odds == "1/250", rowById(rows, "spyglass").odds)
		assert(rowById(rows, "ring").odds == "1/5K", rowById(rows, "ring").odds)
		assert(rowById(rows, "map").odds == "1/25K", rowById(rows, "map").odds)
		assert(rowById(rows, "pearl").odds == "1/150K", rowById(rows, "pearl").odds)
	end,

	["lootBoard: a count over its cap, then MAX"] = function()
		local s = QuaisSession.new()
		s.state.smugglersDen.counts.salt = 7
		local salt = rowById(assert(QuaisView.lootBoard(snap(s))).rows, "salt")
		assert(salt.state == "7/30" and salt.maxed == false, salt.state)
		local nail = rowById(assert(QuaisView.lootBoard(snap(s))).rows, "nail")
		assert(nail.state == "0/50" and nail.maxed == false, nail.state)
		s.state.smugglersDen.counts.salt = 30
		salt = rowById(assert(QuaisView.lootBoard(snap(s))).rows, "salt")
		assert(salt.state == "MAX" and salt.maxed == true, salt.state)
	end,

	["lootBoard: chests broken and money per hit, as short numbers"] = function()
		local s = QuaisSession.new()
		local board = assert(QuaisView.lootBoard(snap(s)))
		assert(board.strikes == "0 chests broken", board.strikes)
		-- the den's fixed moneyPerStrike (100, rule 34) at the start
		assert(board.moneyPerStrike == "100 money per hit", board.moneyPerStrike)
		s.strikes = 5200
		local view = snap(s)
		view.smugglersDen.moneyPerStrike = 1200
		board = assert(QuaisView.lootBoard(view))
		assert(board.strikes == "5.2K chests broken", board.strikes)
		assert(board.moneyPerStrike == "1.2K money per hit", board.moneyPerStrike)
		view.smugglersDen.strikes = 1234567
		view.smugglersDen.moneyPerStrike = 1e9
		board = assert(QuaisView.lootBoard(view))
		assert(board.strikes == "1.23M chests broken", board.strikes)
		assert(board.moneyPerStrike == "1B money per hit", board.moneyPerStrike)
	end,

	["lootBoard: a colour per row, the rarest unlike the common"] = function()
		local rows = assert(QuaisView.lootBoard(snap(QuaisSession.new()))).rows
		for _, row in rows do
			for _, key in { "r", "g", "b" } do
				local c = row.color[key]
				assert(type(c) == "number" and c >= 0 and c <= 255, `{row.id}.{key}`)
			end
		end
		local nail, pearl = rows[1].color, rows[#rows].color
		assert(nail.r ~= pearl.r or nail.g ~= pearl.g or nail.b ~= pearl.b)
	end,

	["lootBoard: no snapshot, no board; a broken one never raises"] = function()
		for _, value in { nil, 1, "x", true, {}, { smugglersDen = 5 }, { smugglersDen = "x" } } do
			assert(QuaisView.lootBoard(value) == nil, tostring(value))
		end
		local nan = 0 / 0
		local board = assert(QuaisView.lootBoard({
			smugglersDen = {
				strikes = nan,
				moneyPerStrike = -math.huge,
				items = { { id = "nail", count = nan, cap = "x" }, 5, { id = {} } },
			},
		}))
		assert(board.strikes == "0 chests broken", board.strikes)
		assert(board.moneyPerStrike == "0 money per hit", board.moneyPerStrike)
		assert(#board.rows == #QuaisTuning.SmugglersDen.items)
		assert(rowById(board.rows, "nail").state == "0/50")
		-- a count past its cap is shown at its cap
		board = assert(
			QuaisView.lootBoard({ smugglersDen = { items = { { id = "pearl", count = 99 } } } })
		)
		assert(rowById(board.rows, "pearl").state == "MAX")
	end,

	["panel: the Smugglers' Den shows its chest, the money per hit and its index"] = function()
		local s = sessionIn("den")
		s.strikes = 5200
		s.state.smugglersDen.counts = { nail = 3, rope = 1 }
		local rows = QuaisView.panel(snap(s)).rows
		assert(
			deepEqual(rowIds(rows), { "denLoot", "denSpeed", "denLuck", "chest", "hit", "index" }),
			table.concat(rowIds(rows), ",")
		)
		local chest = rowById(rows, "chest")
		assert(chest.label == "Smuggler's Chest", chest.label)
		assert(chest.detail == "5.2K chests broken", chest.detail)
		local hit = rowById(rows, "hit")
		assert(hit.label == "Chests", hit.label)
		assert(string.find(hit.detail, " money per hit", 1, true), hit.detail)
		local index = rowById(rows, "index")
		assert(index.label == "Chest Index", index.label)
		assert(index.detail == "2 / 10 items found", index.detail)
	end,

	-- chest index --------------------------------------------------------------
	["chestIndex: one card per item, with odds and progress"] = function()
		local s = QuaisSession.new()
		s.state.smugglersDen.counts.nail = 12
		local cards = QuaisView.chestIndex(snap(s))
		assert(#cards == #QuaisTuning.SmugglersDen.items)
		for i, item in QuaisTuning.SmugglersDen.items do
			assert(cards[i].id == item.id, item.id)
		end
		local nail = rowById(cards, "nail")
		assert(nail.name == "Bent Nail" and nail.odds == "Common", nail.odds)
		assert(nail.found and nail.count == 12 and nail.cap == 50)
		assert(nail.progress == "12/50" and nail.maxed == false, nail.progress)
		assert(rowById(cards, "salt").odds == "1/10")
		assert(rowById(cards, "pearl").odds == "1/150K")
		s.state.smugglersDen.counts.nail = 50
		nail = rowById(QuaisView.chestIndex(snap(s)), "nail")
		assert(nail.progress == "MAX 50/50" and nail.maxed == true, nail.progress)
	end,

	["chestIndex: the bonuses are the item's multipliers at MAX, as texts"] = function()
		local s = QuaisSession.new()
		s.state.smugglersDen.counts = { nail = 12, spyglass = 1, map = 1 }
		local cards = QuaisView.chestIndex(snap(s))
		local nail = rowById(cards, "nail")
		assert(deepEqual(nail.bonuses, { "Money x1.3" }), table.concat(nail.bonuses, ","))
		assert(nail.buff == "Money x1.3", nail.buff)
		local spyglass = rowById(cards, "spyglass")
		assert(
			deepEqual(spyglass.bonuses, { "Money x2", "Tokens x1.5" }),
			table.concat(spyglass.bonuses, ",")
		)
		local map = rowById(cards, "map")
		assert(
			deepEqual(map.bonuses, { "Money x4.5", "Tokens x2.5", "Luck x2" }),
			table.concat(map.bonuses, ",")
		)
		assert(map.buff == "Money x4.5 · Tokens x2.5 · Luck x2", map.buff)
	end,

	["chestIndex: an item never found keeps its name and odds, hides the rest"] = function()
		local s = QuaisSession.new()
		s.state.smugglersDen.counts.nail = 1
		local rope = rowById(QuaisView.chestIndex(snap(s)), "rope")
		assert(not rope.found and rope.count == 0 and rope.maxed == false)
		assert(rope.name == "Frayed Rope" and rope.odds == "1/4")
		assert(rope.progress == "0/40", rope.progress)
		assert(deepEqual(rope.bonuses, { "???" }) and rope.buff == "???", rope.buff)
		assert(rope.shiny == "", rope.shiny)
	end,

	["chestIndex: the shiny line of a found item, its own count and cap"] = function()
		local s = QuaisSession.new()
		s.state.smugglersDen.counts.nail = 5
		local nail = rowById(QuaisView.chestIndex(snap(s)), "nail")
		assert(nail.shiny == "Shiny 0/50", nail.shiny)
		s.state.smugglersDen.shiny.nail = 2
		nail = rowById(QuaisView.chestIndex(snap(s)), "nail")
		assert(nail.shiny == "Shiny 2/50", nail.shiny)
		-- the shiny cap is the snapshot's (shinyCap), not the item's cap
		local view = snap(s)
		view.smugglersDen.items[1].shinyCap = 8
		view.smugglersDen.items[1].shiny = 99
		nail = rowById(QuaisView.chestIndex(view), "nail")
		assert(nail.shiny == "Shiny 8/8", nail.shiny)
	end,

	-- titles -------------------------------------------------------------------
	["headTitle: the worn title's name, rarity and the roll cards' odds (rule 84)"] = function()
		local head = QuaisView.headTitle("maitre_de_quai")
		assert(head and head.name == QuaisText.titles.maitre_de_quai and head.rarity == "Rare")
		assert(head.odds == "1 in 500", head.odds)
		-- the very text of the roll cards
		for _, card in QuaisView.reel({}).cards do
			local h = QuaisView.headTitle(card.id)
			assert(
				h and h.odds == card.odds and h.name == card.name and h.rarity == card.rarity,
				card.id
			)
		end
		assert(QuaisView.headTitle("leviathan_etoile").odds == "1 in 10,000,000")
		assert(QuaisView.headTitle("docker").odds == "Common")
		assert(QuaisView.headTitle(nil) == nil and QuaisView.headTitle("nope") == nil)
		assert(QuaisView.headTitle(12) == nil)
	end,

	["headTitle: one line, the name then the odds to its right (rule 92)"] = function()
		local head = QuaisView.headTitle("maitre_de_quai")
		assert(
			head and head.line == `{QuaisText.titles.maitre_de_quai}  1 in 500`,
			head and head.line
		)
		for _, card in QuaisView.reel({}).cards do
			local h = QuaisView.headTitle(card.id)
			assert(h, card.id)
			-- no second line, the name first, the odds last
			assert(not string.find(h.line, "\n", 1, true), h.line)
			assert(string.sub(h.line, 1, #h.name) == h.name, h.line)
			assert(string.sub(h.line, -#h.odds) == h.odds and #h.line > #h.name + #h.odds, h.line)
		end
		assert(QuaisView.headTitle("docker").line == `{QuaisText.titles.docker}  Common`)
	end,

	["titles: one worn, every other owned title can replace it (rule 84)"] = function()
		local s = QuaisSession.new()
		s.ownedTitles = { "docker", "calfat", "arrimeur" }
		s.state.titres.equipped = { "calfat" }
		local view = QuaisView.titles(snap(s))
		assert(view.slots == 1 and view.equippedCount == 1)
		assert(
			view.header == string.format(QuaisText.ui.worn, QuaisText.titles.calfat),
			view.header
		)
		assert(#view.owned == 3)
		local calfat = rowById(view.owned, "calfat")
		assert(calfat.effect == "Money x4.2  Jetons x2.2", calfat.effect)
		assert(calfat.equipped and calfat.canUnequip)
		assert(not calfat.canEquip)
		local docker = rowById(view.owned, "docker")
		assert(docker.effect == "Money x1.7", docker.effect)
		assert(docker.odds == "1 in 1")
		assert(docker.canEquip and not docker.equipped, "replaces the worn one")
		local arrimeur = rowById(view.owned, "arrimeur")
		assert(arrimeur.owned and not arrimeur.equipped and arrimeur.canEquip)
		assert(arrimeur.effect == "Money x3.3  Jetons x1.8", arrimeur.effect)
		assert(arrimeur.name == QuaisText.titles.arrimeur)

		-- an older list of two: only its first is worn
		s.state.titres.equipped = { "docker", "calfat" }
		view = QuaisView.titles(snap(s))
		assert(view.equippedCount == 1)
		assert(rowById(view.owned, "docker").equipped)
		assert(
			not rowById(view.owned, "calfat").equipped and rowById(view.owned, "calfat").canEquip
		)
		-- every title of the roulette, owned or not
		assert(#view.all == #QuaisTuning.Titres.list)
		local amiral = rowById(view.all, "amiral_des_marees")
		assert(not amiral.owned and not amiral.canEquip and amiral.odds == "1 in 250,000")
	end,

	-- boss ---------------------------------------------------------------------
	["boss: the three statuses and canHit, no countdown after a loss"] = function()
		local s = sessionIn("boss")
		local view = QuaisView.boss(snap(s))
		assert(view.visible and view.canStart and not view.canHit)
		assert(view.status == QuaisText.boss.ready, view.status)
		assert(view.hpFraction == 1 and view.lives == QuaisTuning.Boss.lives)

		assert(QuaisSession.startBoss(s))
		view = QuaisView.boss(snap(s))
		assert(view.status == string.format(QuaisText.boss.fighting, 3), view.status)
		assert(view.canHit and not view.canStart)
		assert(QuaisSession.bossHit(s))
		view = QuaisView.boss(snap(s))
		assert(not view.canHit, "hit cooldown")
		assert(view.hpFraction < 1)

		-- a lost fight: the Fight button is back at once (rule 76)
		s.fight = nil
		view = QuaisView.boss(snap(s))
		assert(view.status == QuaisText.boss.ready, view.status)
		assert(view.canStart and not view.canHit)

		s.bossDefeated = true
		view = QuaisView.boss(snap(s))
		assert(view.status == QuaisText.boss.defeated and not view.canStart)

		assert(not QuaisView.boss(snap(sessionIn("registre"))).visible)
	end,

	-- tree plates --------------------------------------------------------------
	["plate: name, effect line, price line and state of each plate"] = function()
		local s = sessionIn("arbre")
		s.money = BigNum.new(1e6)
		local plate = assert(QuaisView.plate(snap(s), "depart_argent"))
		assert(plate.state == "buy" and plate.name == "Start", plate.name)
		assert(plate.effect == "Money x1.5", plate.effect)
		assert(plate.price == "200K money", plate.price)
		plate = assert(QuaisView.plate(snap(s), "argent_jetons_1"))
		assert(plate.state == "locked" and plate.price == "20.0K jetons", plate.price)
		s.state.arbre.depart_argent = true
		plate = assert(QuaisView.plate(snap(s), "depart_argent"))
		assert(plate.state == "owned" and plate.price == "Owned", plate.price)
		plate = assert(QuaisView.plate(snap(s), "argent_jetons_1"))
		assert(plate.state == "poor", "linked but no jetons held")
		s.jetons = 100000
		plate = assert(QuaisView.plate(snap(s), "argent_jetons_1"))
		assert(plate.state == "buy")
		assert(QuaisView.plate(snap(s), "nope") == nil)
		assert(QuaisView.plate(nil, "depart_argent") ~= nil, "a broken snapshot never raises")
	end,

	["plate: every plate has a name, an effect and a price, in English, one line each"] = function()
		local s = sessionIn("arbre")
		for _, node in ArbreLayout do
			local plate = assert(QuaisView.plate(snap(s), node.id), node.id)
			assert(plate.name ~= "" and plate.effect ~= "" and plate.price ~= "", node.id)
			for _, text in { plate.name, plate.effect, plate.price } do
				assert(not string.find(text, "\n", 1, true), `{node.id}: a line breaks`)
			end
			assert(
				string.find(plate.price, node.currency == "argent" and "money" or "jetons"),
				node.id
			)
		end
		local plate = assert(QuaisView.plate(snap(s), "caisses_dorees_1"))
		assert(plate.effect == "5 % of crates are golden", plate.effect)
	end,

	-- rebirth --------------------------------------------------------------------
	["rebirth panel: boss first, then the price, then the button is on"] = function()
		local s = sessionIn(nil)
		local panel = QuaisView.rebirth(snap(s))
		assert(panel.title == "Rebirth" and panel.count == "Rebirths: 0", panel.count)
		assert(panel.multiplier == "Money x1 -> x10", panel.multiplier)
		assert(panel.hint == QuaisText.reasons.boss and not panel.canRebirth)
		assert(
			string.find(panel.price, "Price: ", 1, true)
				and string.find(panel.price, "money", 1, true)
		)
		assert(not panel.affordable)
		assert(
			string.find(panel.resets, "stairs", 1, true)
				and string.find(panel.stays, "titles", 1, true)
		)
		s.bossDefeated = true
		panel = QuaisView.rebirth(snap(s))
		assert(not panel.canRebirth and panel.hint == QuaisText.reasons.not_enough_money)
		s.money = BigNum.new(1e40)
		panel = QuaisView.rebirth(snap(s))
		assert(panel.canRebirth and panel.affordable and panel.hint == "")
		s.state.rebirths = 2
		panel = QuaisView.rebirth(snap(s))
		assert(
			panel.count == "Rebirths: 2" and panel.multiplier == "Money x100 -> x1K",
			panel.multiplier
		)
		assert(#QuaisView.rebirth(nil).title > 0, "a broken snapshot never raises")
	end,

	["rebirthConfirm: the price, the gain, what resets, what stays"] = function()
		local s = sessionIn(nil)
		local confirm = QuaisView.rebirthConfirm(snap(s))
		assert(
			confirm.title == "Rebirth?"
				and confirm.confirm == "Rebirth"
				and confirm.cancel == "Cancel"
		)
		assert(#confirm.lines == 4)
		assert(
			string.find(confirm.lines[1], "money", 1, true)
				and string.find(confirm.lines[1], "pay", 1, true)
		)
		assert(confirm.lines[2] == "Money x1 -> x10 for good.", confirm.lines[2])
		for _, word in { "Stairs", "jetons", "upgrades", "upgrade tree", "doors" } do
			assert(string.find(confirm.lines[3], word, 1, true), word)
		end
		assert(
			string.find(confirm.lines[4], "Titles", 1, true)
				and string.find(confirm.lines[4], "chest finds", 1, true)
		)
		assert(#QuaisView.rebirthConfirm(nil).lines == 4)
	end,

	["rebirthDoorLook: shut with the price until the boss of the run is beaten, then open"] = function()
		local s = sessionIn(nil)
		local look = QuaisView.rebirthDoorLook(snap(s))
		assert(look.state == "locked" and look.hint == QuaisText.reasons.boss, look.hint)
		-- free: the boss's key opens it, the plate asks for the key (rule 67)
		assert(
			look.price == QuaisText.rebirth.doorKey
				and not string.find(look.price, "money", 1, true)
		)
		s.bossDefeated = true
		look = QuaisView.rebirthDoorLook(snap(s))
		assert(look.state == "open" and look.hint == "")
		assert(QuaisView.rebirthDoorLook(nil).state == "locked")
	end,

	["hud: the rebirth line shows only once a rebirth is done"] = function()
		local s = sessionIn(nil)
		assert(QuaisView.hud(snap(s)).rebirth == nil)
		s.state.rebirths = 1
		assert(
			QuaisView.hud(snap(s)).rebirth == "Rebirth 1 · Money x10",
			QuaisView.hud(snap(s)).rebirth
		)
		s.state.rebirths = 3
		assert(QuaisView.hud(snap(s)).rebirth == "Rebirth 3 · Money x1K")
		assert(QuaisView.hud({}).rebirth == nil)
	end,

	-- titles index ------------------------------------------------------------
	["titlesIndex: a cell per title in its rarity colour with its odds, N/M found, x0 without a counter"] = function()
		local s = sessionIn("titres")
		-- a snapshot without titles.rolls (an older server): no counter
		local function withoutRolls(sn: any): any
			sn.titles.rolls = nil
			return sn
		end
		local index = QuaisView.titlesIndex(withoutRolls(snap(s)))
		assert(index.title == "Titles Index" and #index.cells == #QuaisTuning.Titres.list)
		assert(index.found == `0/{#index.cells} found`, index.found)
		assert(index.cells[1].odds == "Common" and index.cells[2].odds == "1/4")
		assert(index.cells[1].rarity == "Common" and index.cells[#index.cells].rarity == "Cosmic")
		assert(index.cells[#index.cells].odds == "1/10M", index.cells[#index.cells].odds)
		for _, cell in index.cells do
			assert(cell.count == "x0" and not cell.found and cell.name ~= "")
		end
		s.ownedTitles = { "docker", "arrimeur" }
		index = QuaisView.titlesIndex(withoutRolls(snap(s)))
		assert(index.found == `2/{#index.cells} found`)
		assert(index.cells[1].count == "x0" and index.cells[1].found)
		assert(
			index.cells[1].color.r ~= index.cells[#index.cells].color.r
				or index.cells[1].color.g ~= index.cells[#index.cells].color.g
		)
		assert(#QuaisView.titlesIndex(nil).cells > 0, "a broken snapshot never raises")
	end,

	["rule 90b: the titles index is sorted by rarity and fills column by column"] = function()
		local Rarities = require("../src/shared/Config/TitleRarities")
		local index = QuaisView.titlesIndex(snap(sessionIn("titres")))
		local n = #index.cells
		-- sorted: the rarity never goes down
		for i = 2, n do
			local a = Rarities.byName[index.cells[i - 1].rarity].order
			local b = Rarities.byName[index.cells[i].rarity].order
			assert(a <= b, `{i}: {index.cells[i - 1].rarity} then {index.cells[i].rarity}`)
		end
		-- three columns of six: slot 1 (top left) is the first cell, slot 2
		-- (top middle) the 7th, slot 4 (second row, left) the 2nd, the
		-- bottom right slot the last (the best)
		assert(index.columns == 3 and index.rows == math.ceil(n / 3), tostring(index.rows))
		assert(#index.slots == index.rows * 3)
		assert(index.slots[1] == 1 and index.slots[2] == index.rows + 1)
		assert(index.slots[4] == 2)
		assert(index.slots[#index.slots] == n, "the best ends bottom right")
		local seen = {}
		for _, k in index.slots do
			if k > 0 then
				assert(not seen[k], "a cell twice")
				seen[k] = true
			end
		end
		for k = 1, n do
			assert(seen[k], `cell {k} missing`)
		end
		-- a ragged last column leaves its bottom slots empty
		local slots, rows = QuaisView.columnSlots(7, 3)
		assert(
			rows == 3 and table.concat(slots, ",") == "1,4,7,2,5,0,3,6,0",
			table.concat(slots, ",")
		)
	end,

	["titlesIndex: the times rolled come from titles.rolls when the snapshot has it"] = function()
		local plain = snap(sessionIn("titres"))
		local withRolls: any = table.clone(plain)
		withRolls.titles =
			{ owned = { "docker" }, equipped = {}, rolls = { docker = 41, cordier = 1500 } }
		local index = QuaisView.titlesIndex(withRolls)
		assert(index.cells[1].count == "x41", index.cells[1].count)
		assert(index.cells[2].count == "x1500", index.cells[2].count)
		assert(index.cells[3].count == "x0", index.cells[3].count)
		assert(index.found == `1/{#index.cells} found`)
	end,

	-- title upgrades ----------------------------------------------------------
	["titleUpgrades: luck and roll speed with level, effect now and a buy row"] = function()
		local up = QuaisView.titleUpgrades(snap(sessionIn("titres")))
		assert(up.luck.id == "titresChance" and up.speed.id == "titresVitesse")
		assert(up.luck.level == "0/20" and up.speed.level == "0/8", up.luck.level)
		assert(up.luck.effect == "x1" and up.speed.effect == "2.4 s", up.speed.effect)
		assert(up.luck.row.kind == "button" and up.speed.row.price ~= nil)
		local broken = QuaisView.titleUpgrades(nil)
		assert(broken.luck.effect == "x1", "a broken snapshot never raises")
	end,

	-- title reel ---------------------------------------------------------------
	["reel: every title with its rarity colour, effect and odds, in English, and the roll price"] = function()
		local view = QuaisView.reel(snap(sessionIn("titres")))
		assert(#view.cards == #QuaisTuning.Titres.list)
		for i, card in view.cards do
			assert(card.id == QuaisTuning.Titres.list[i].id and card.name ~= "")
			assert(
				card.effect ~= ""
					and card.odds ~= ""
					and card.color.r + card.color.g + card.color.b > 0
			)
		end
		assert(
			view.cards[1].odds == "Common" and view.cards[1].effect == "Money x1.7",
			view.cards[1].effect
		)
		assert(view.cards[2].odds == "1 in 4", view.cards[2].odds)
		for _, card in view.cards do
			if card.id == "calfat" then
				assert(card.effect == "Money x4.2  Jetons x2.2", card.effect)
			end
		end
		assert(view.inTitres and not view.canRoll, "no money for a roll")
		assert(view.auto == "Auto roll: off" and string.find(view.price, "money", 1, true))
		assert(not QuaisView.reel(snap(sessionIn("registre"))).inTitres)
		assert(view.luck >= 1, "the whole luck is the slider maximum")
		assert(view.titlesPerRoll == 1, "one title a roll by default")
		assert(not view.inCircle and view.last == nil and view.chosenLuck >= 1)
		local inside: any = table.clone(snap(sessionIn("titres")))
		inside.roll = { inCircle = true, luck = 5, chosenLuck = 2.5 }
		inside.titles = { owned = {}, last = "arrimeur" }
		local seen = QuaisView.reel(inside)
		assert(seen.inCircle and seen.chosenLuck == 2.5 and seen.last == "arrimeur")
		local three: any = table.clone(snap(sessionIn("titres")))
		three.roll = { titlesPerRoll = 3, luck = 2 }
		assert(QuaisView.reel(three).titlesPerRoll == 3)
		three.roll = { titlesPerRoll = 2 }
		assert(QuaisView.reel(three).titlesPerRoll == 1, "only 1 or 3")
		assert(#QuaisView.reel(nil).cards > 0, "a broken snapshot never raises")
	end,

	-- notices ------------------------------------------------------------------
	["notice: English text for each kind"] = function()
		assert(QuaisView.notice({ kind = "title", id = "calfat" }) == "New title: Caulker")
		assert(QuaisView.notice({ kind = "boss_won" }) == QuaisText.notices.boss_won)
		assert(QuaisView.notice({ kind = "boss_lost" }) == QuaisText.notices.boss_lost)
		assert(
			QuaisView.notice({ kind = "refused", id = "den", text = "Trop loin" }) == "Trop loin"
		)
		assert(QuaisView.notice({ kind = "refused" }) == QuaisText.notices.refused)
		assert(QuaisView.notice({ kind = "nope" }) == nil)
		assert(QuaisView.notice(nil) == nil)
		assert(QuaisView.notice("x") == nil)
	end,

	-- robustness ---------------------------------------------------------------
	["robustness: empty snapshots give well-formed tables"] = function()
		local hud = QuaisView.hud({})
		assert(hud.money == "0" and hud.moneyPerSecond == "+0/s")
		assert(hud.stairs == `Step 0 / {QuaisTuning.Stairs.total}` and hud.jetons == nil)
		local panel = QuaisView.panel({})
		assert(type(panel.title) == "string" and #panel.rows == 0)
		local list = QuaisView.teleport({})
		assert(#list == 6)
		for _, entry in list do
			assert(entry.enabled == false and entry.alert == false)
			assert(type(entry.name) == "string")
			assert(entry.percent == 0 and entry.percentText == "0 % done", entry.room)
		end
		assert(#QuaisView.chestIndex({}) == #QuaisTuning.SmugglersDen.items)
		local titles = QuaisView.titles({})
		assert(#titles.owned == 0 and titles.equippedCount == 0 and titles.slots == 1)
		assert(titles.header == QuaisText.ui.noneWorn)
		local boss = QuaisView.boss({})
		assert(not boss.visible and not boss.canStart and not boss.canHit)
		assert(type(boss.status) == "string")
	end,

	["robustness: garbage never raises"] = function()
		local nan = 0 / 0
		for _, value in { nil, 1, "x", true, {}, { money = "x" } } do
			everyView(value)
		end
		local broken = {
			money = { m = nan, e = math.huge, text = 5 },
			jetons = { m = "a", amount = nan },
			incomePerSecond = 7,
			stairs = { count = "x", total = {} },
			room = "registre",
			buttons = { rendement = { level = "a", price = "b" }, frequence = 3 },
			tree = { owned = "x", buyable = { 1, 2 }, prices = { depart_argent = 9 } },
			titles = { owned = { 5, {} }, equipped = "x" },
			smugglersDen = { items = { { id = "nail", count = nan, cap = "x" }, 5, { id = {} } } },
			boss = { hpFraction = nan, lives = math.huge, restartIn = -1 },
			roll = { price = {}, cooldown = nan },
			teleport = { registre = "yes" },
			canUpgrade = 4,
			world = { inZone = "yes" },
			nextRoom = 12,
		}
		everyView(broken)
		for _, room in ROOMS do
			broken.room = room
			everyView(broken)
		end
		assert(QuaisView.hud(broken).jetons == nil, "inZone must be true, not truthy")
	end,

	["robustness: a negative or zero number never shows a negative price or income"] = function()
		local view = snap(sessionIn("registre"))
		view.money = { m = -5, e = 2, text = "-500" }
		view.incomePerSecond = { m = -1, e = 0, text = "-1" }
		view.buttons.rendement.price = { m = -1, e = 1, text = "-10" }
		local hud = QuaisView.hud(view)
		assert(hud.money == "0", hud.money)
		assert(hud.moneyPerSecond == "+0/s", hud.moneyPerSecond)
		local row = rowById(QuaisView.panel(view).rows, "rendement")
		assert(row.price == "0", tostring(row.price))
		-- a zero balance is never negative either, in the session or the view
		local s = sessionIn("registre")
		s.money = BigNum.sub(BigNum.new(5), BigNum.new(10))
		assert(BigNum.isZero(s.money))
		assert(QuaisView.hud(snap(s)).money == "0")
	end,

	["robustness: a negative or broken price is never affordable"] = function()
		local s = sessionIn("registre")
		s.money = BigNum.new(1e6)
		local view = snap(s)
		assert(rowById(QuaisView.panel(view).rows, "rendement").state == "buy")
		local brokenPrices: { any } = {
			{ m = -1, e = 1, text = "-10" },
			{ m = 0 / 0, e = 0, text = "1" },
			{ m = 1, e = math.huge, text = "1" },
			{ m = -math.huge, e = 0 },
			"10",
		}
		for _, price in brokenPrices do
			view.buttons.rendement.price = price
			local row = rowById(QuaisView.panel(view).rows, "rendement")
			assert(row.state == "poor" and row.canBuy == false, row.state)
		end
		-- jetons: a negative or broken amount
		local c = sessionIn("caisses")
		c.jetons = 1e6
		local cview = snap(c)
		assert(rowById(QuaisView.panel(cview).rows, "valeur").state == "buy")
		for _, amount in { -1, 0 / 0, math.huge } do
			cview.buttons.valeur.price.amount = amount
			local row = rowById(QuaisView.panel(cview).rows, "valeur")
			assert(row.state == "poor" and row.canBuy == false, tostring(amount))
		end
		-- the roulette and a tree node read the same rule
		local t = sessionIn("titres")
		t.money = BigNum.new(1e6)
		local tview = snap(t)
		tview.roll.price = { m = -1, e = 1, text = "-10" }
		assert(not rowById(QuaisView.panel(tview).rows, "roulette").canBuy)
		assert(not QuaisView.roulette(tview).canRoll)
		local a = sessionIn("arbre")
		a.money = BigNum.new(1e6)
		local aview = snap(a)
		aview.tree.prices.depart_argent = { m = -2, e = 3, text = "-2K", currency = "argent" }
		assert(rowById(QuaisView.panel(aview).rows, "depart_argent").state == "poor")
		assert(QuaisView.plate(aview, "depart_argent").state == "poor")
	end,

	-- roulette -----------------------------------------------------------------
	["roulette: visible in the titres, cooldown, auto toggle, canRoll"] = function()
		local s = sessionIn("titres")
		s.money = BigNum.new(QuaisTuning.Titres.rollCost * 2)
		local r = QuaisView.roulette(snap(s))
		assert(r.visible and r.canRoll, "no cooldown, money enough")
		assert(r.cooldown == QuaisText.roulette.ready, r.cooldown)
		assert(r.autoRoll == false)
		assert(r.auto == "Auto roll: off", r.auto)
		assert(r.price == `{snap(s).roll.price.text} money`, r.price)
		s.rollCooldown = 2.2
		r = QuaisView.roulette(snap(s))
		assert(not r.canRoll)
		assert(r.cooldown == "Next roll in 3 s", r.cooldown)
		s.rollCooldown = 0
		s.money = BigNum.ZERO
		assert(not QuaisView.roulette(snap(s)).canRoll, "no money")
		local view = snap(s)
		view.autoRoll = true
		r = QuaisView.roulette(view)
		assert(r.autoRoll and r.auto == "Auto roll: on", r.auto)
		local outside = QuaisView.roulette(snap(sessionIn("registre")))
		assert(not outside.visible and not outside.canRoll)
		local empty = QuaisView.roulette({})
		assert(not empty.visible and type(empty.cooldown) == "string")
		QuaisView.roulette(nil)
		QuaisView.roulette({ roll = { cooldown = 0 / 0, price = "x" }, room = "titres" })
	end,

	-- refusals -----------------------------------------------------------------
	["refusal: every reason of the contract has an English text"] = function()
		local reasons = {
			"rate_limited",
			"bad_request",
			"too_far",
			"error",
			"max_level",
			"not_enough_money",
			"not_enough_jetons",
			"locked",
			"wrong_room",
			"stale_level",
			"already_owned",
			"no_crate",
			"cooldown",
			"not_owned",
			"already_equipped",
			"not_equipped",
			"defeated",
			"fighting",
			"not_fighting",
			"no_character",
		}
		for _, reason in reasons do
			local text = QuaisView.refusal(reason)
			assert(text == QuaisText.reasons[reason] and #text > 0, reason)
		end
		assert(QuaisView.refusal("not_enough_money") == "Not enough money")
		assert(QuaisView.refusal("nope") == QuaisText.notices.refused)
		assert(QuaisView.refusal(nil) == QuaisText.notices.refused)
		assert(QuaisView.refusal(3) == QuaisText.notices.refused)
	end,

	["no view function changes the snapshot"] = function()
		local s = sessionIn("arbre")
		s.money = BigNum.new(1e6)
		s.ownedTitles = { "docker" }
		s.state.titres.equipped = { "docker" }
		s.state.smugglersDen.counts.nail = 3
		for _, room in { "arbre", "registre", "caisses", "titres", "den", "boss" } do
			QuaisSession.setRoom(s, room :: any)
			local view = serverSnap(s, standIn(room))
			local before = deepCopy(view)
			everyView(view)
			QuaisView.notice({ kind = "title", id = "docker" })
			assert(deepEqual(before, view), room)
		end
	end,

	["rebirthRecap: what is lost and gained, the numbers from QuaisTuning (rule 67)"] = function()
		local recap = QuaisView.rebirthRecap()
		local R = QuaisTuning.Rebirth
		assert(recap.title == QuaisText.recap.title)
		assert(#recap.lost == 4, "money and steps, buttons, rooms, chest room")
		local function has(list: { string }, word: string): boolean
			for _, line in list do
				if string.find(string.lower(line), word, 1, true) then
					return true
				end
			end
			return false
		end
		assert(has(recap.lost, "money") and has(recap.lost, "step") and has(recap.lost, "button"))
		assert(has(recap.lost, "room"))
		-- rule 85: the chest room's finds and upgrades, still four lines (the
		-- board holds four rows 62 px apart)
		assert(has(recap.lost, "chest"), "the chest finds (rule 85)")
		assert(has(recap.lost, "upgrade"), "the chest upgrades (rule 85)")
		assert(has(recap.gained, "value"), "the crates' value (rule 88)")
		assert(
			recap.gained[1] == string.format(QuaisText.recap.money, tostring(R.moneyMultiplier)),
			recap.gained[1]
		)
		assert(
			recap.gained[2] == string.format(QuaisText.recap.crates, tostring(R.cratesMultiplier)),
			recap.gained[2]
		)
		assert(has(recap.gained, "luck"), "the chest loot (rule 83)")
		assert(has(recap.gained, "title"))
		-- a copy: the board cannot change the texts
		table.insert(recap.lost, "x")
		assert(#QuaisText.recap.lost == 4)
	end,

	["nextZone: the next zone's first step costs zone 1's last one x10 (rule 67)"] = function()
		local view = QuaisView.nextZone()
		local stairs = QuaisTuning.Stairs
		local last = Pricing.stairCost(stairs.total, stairs.flights)
		local first = BigNum.mulN(last, QuaisTuning.NextZone.priceMultiplier)
		assert(view.name == QuaisTuning.NextZone.name and view.name == "Zone 2")
		assert(QuaisTuning.NextZone.priceMultiplier == 10)
		assert(
			view.price == string.format(QuaisText.nextZone.price, BigNum.format(first)),
			view.price
		)
		assert(view.status == QuaisText.nextZone.soon)
	end,

	["bossDamage: a hit's number over him, nothing for other notices (rule 66)"] = function()
		assert(QuaisView.bossDamage({ kind = "boss_hit", text = "1.20M" }) == "-1.20M")
		assert(QuaisView.bossDamage({ kind = "boss_won" }) == nil)
		assert(QuaisView.bossDamage({ kind = "boss_hit" }) == nil)
		assert(QuaisView.bossDamage(nil) == nil)
		-- no toast for a hit: one a second would bury the others
		assert(QuaisView.notice({ kind = "boss_hit", text = "1" }) == nil)
	end,
}
