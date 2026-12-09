--!strict
-- The pure logic of the Quais client: Ready() retry delays, keyed-list diff,
-- pending-request guard, the expected level of a Buy click, which rows get a
-- button, and the crate and attack lists the world draws (checked against
-- real snapshots from QuaisSession / QuaisServerLogic where it matters).
local QuaisClientLogic = require("../src/shared/Core/QuaisClientLogic")
local QuaisView = require("../src/shared/Core/QuaisView")
local QuaisSession = require("../src/shared/Core/QuaisSession")
local QuaisServerLogic = require("../src/shared/Core/QuaisServerLogic")
local QuaisRequests = require("../src/shared/Core/QuaisRequests")
local QuaisWorld = require("../src/shared/Core/QuaisWorld")
local BigNum = require("../src/shared/Core/BigNum")
local QuaisText = require("../src/shared/Config/QuaisText")
local QuaisTuning = require("../src/shared/Config/QuaisTuning")
local Icons = require("../src/client/QuaisUi/Icons")

type Session = QuaisSession.Session

local L = QuaisClientLogic
local ROOMS = QuaisRequests.ROOMS
local NAN = 0 / 0

local function newRng(seed: number)
	local state = seed % 4294967296
	return {
		NextNumber = function(_self: any): number
			state = (state * 1664525 + 1013904223) % 4294967296
			return state / 4294967296
		end,
	}
end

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

local function standIn(id: string, dx: number?, dz: number?): QuaisWorld.Pos
	local r = assert(QuaisWorld.room(id))
	return { x = r.center.x + (dx or 0), y = r.floorY + 3, z = r.center.z + (dz or 0) }
end

-- Where a character stands `dx`, `dz` studs from the boss (on the arena's
-- floor, root part height): the boss stands at the arena's far side.
local function nearBoss(dx: number, dz: number): QuaisWorld.Pos
	local c = QuaisWorld.bossCenter()
	return { x = c.x + dx, y = assert(QuaisWorld.room("boss")).floorY + 3, z = c.z + dz }
end

local function same(a: { any }, b: { any }): boolean
	if #a ~= #b then
		return false
	end
	for i, v in a do
		if b[i] ~= v then
			return false
		end
	end
	return true
end

local function rowById(rows: { any }, id: string): any
	for _, row in rows do
		if row.id == id then
			return row
		end
	end
	error("no row " .. id)
end

return {
	-- retry ----------------------------------------------------------------------
	["retryDelay: 2 s, 4 s, 8 s, then capped at 10 s"] = function()
		assert(L.retryDelay(1) == 2)
		assert(L.retryDelay(2) == 4)
		assert(L.retryDelay(3) == 8)
		assert(L.retryDelay(4) == 10)
		assert(L.retryDelay(5) == 10)
		assert(L.retryDelay(1000) == 10)
		assert(L.retryDelay(math.huge) == 2, "broken attempt counts as the first")
		assert(L.retryDelay(NAN) == 2)
		assert(L.retryDelay(0) == 2 and L.retryDelay(-3) == 2)
		assert(L.retryDelay(nil) == 2)
	end,

	-- keys and diff --------------------------------------------------------------
	["keys: ids of a list, skipping garbage and repeats"] = function()
		local keys = L.keys({
			{ id = 3 },
			{ id = "a" },
			{ id = 3 },
			{ id = NAN },
			{ id = {} },
			"x",
			{ nope = 1 },
			{ id = 7 },
		}, "id")
		assert(same(keys, { 3, "a", 7 }), table.concat(keys :: any, ","))
		assert(#L.keys(nil, "id") == 0 and #L.keys("x", "id") == 0)
	end,

	["diff: same list, added, removed, reordered"] = function()
		local d = L.diff({ "a", "b" }, { "a", "b" })
		assert(d.same and #d.added == 0 and #d.removed == 0)
		d = L.diff({ "a", "b" }, { "a", "b", "c" })
		assert(not d.same and same(d.added, { "c" }) and #d.removed == 0)
		d = L.diff({ 1, 2, 3 }, { 3, 4 })
		assert(not d.same and same(d.added, { 4 }) and same(d.removed, { 1, 2 }))
		d = L.diff({ "a", "b" }, { "b", "a" })
		assert(not d.same and #d.added == 0 and #d.removed == 0, "order change only")
		d = L.diff({}, {})
		assert(d.same)
		d = L.diff({ "x" }, {})
		assert(not d.same and same(d.removed, { "x" }))
	end,

	["diff: the panel keeps its row ids while the snapshot changes"] = function()
		local s = sessionIn("registre")
		local before = L.keys(QuaisView.panel(QuaisSession.snapshot(s)).rows, "id")
		s.money = BigNum.new(1e9)
		s.state.registre.rendement = 4
		local after = L.keys(QuaisView.panel(QuaisSession.snapshot(s)).rows, "id")
		assert(L.diff(before, after).same, "a new snapshot of the same room rebuilds nothing")
		assert(QuaisSession.setRoom(s, "caisses"))
		local caisses = L.keys(QuaisView.panel(QuaisSession.snapshot(s)).rows, "id")
		local d = L.diff(after, caisses)
		assert(not d.same and #d.added == 3 and #d.removed == 3)
	end,

	-- pending --------------------------------------------------------------------
	["pending: a second click of the same request is ignored until its answer"] = function()
		local pending: QuaisClientLogic.Pending = {}
		assert(L.tryStart(pending, "Buy:rendement"))
		assert(not L.tryStart(pending, "Buy:rendement"), "same request pending")
		assert(L.tryStart(pending, "Buy:frequence"), "another request is free")
		assert(L.tryStart(pending, 12), "crate ids are numbers")
		L.finish(pending, "Buy:rendement")
		assert(L.tryStart(pending, "Buy:rendement"), "answered: free again")
		L.finish(pending, "never started") -- harmless
	end,

	-- expected level -------------------------------------------------------------
	["expectedLevel: the snapshot's level + 1, accepted by the session"] = function()
		local s = sessionIn("registre")
		s.money = BigNum.new(1e9)
		s.state.registre.rendement = 3
		local view = QuaisSession.snapshot(s)
		local level = L.expectedLevel(view, "rendement")
		assert(level == 4, tostring(level))
		assert(QuaisSession.buy(s, "rendement", level :: number))
		-- the same level again is stale: a repeated click pays once
		local again, reason = QuaisSession.buy(s, "rendement", level :: number)
		assert(not again and reason == "stale_level", tostring(reason))
		assert(L.expectedLevel(QuaisSession.snapshot(s), "rendement") == 5)
		assert(L.expectedLevel(QuaisSession.snapshot(s), "frequence") == 1)
	end,

	["expectedLevel: nil for a broken snapshot"] = function()
		assert(L.expectedLevel(nil, "rendement") == nil)
		assert(L.expectedLevel({}, "rendement") == nil)
		assert(L.expectedLevel({ buttons = { rendement = { level = "3" } } }, "rendement") == nil)
		assert(L.expectedLevel({ buttons = { rendement = { level = 2.5 } } }, "rendement") == nil)
		assert(L.expectedLevel({ buttons = { rendement = { level = -1 } } }, "rendement") == nil)
		assert(L.expectedLevel({ buttons = { rendement = { level = NAN } } }, "rendement") == nil)
		assert(L.expectedLevel({ buttons = { rendement = { level = 0 } } }, 5) == nil)
	end,

	-- row control ----------------------------------------------------------------
	["rowControl: buttons only for kind button; info and node rows never"] = function()
		local s = sessionIn("registre")
		s.money = BigNum.new(1e9)
		local row = rowById(QuaisView.panel(QuaisSession.snapshot(s)).rows, "rendement")
		local control = L.rowControl(row)
		assert(control.button and control.enabled and control.text == QuaisText.states.buy)
		s.money = BigNum.ZERO
		row = rowById(QuaisView.panel(QuaisSession.snapshot(s)).rows, "rendement")
		control = L.rowControl(row)
		assert(control.button and not control.enabled and control.text == QuaisText.states.poor)

		-- the roulette info row carries canBuy = true: still no button
		local t = sessionIn("titres")
		t.money = BigNum.new(1e9)
		local roulette = rowById(QuaisView.panel(QuaisSession.snapshot(t)).rows, "roulette")
		assert(roulette.canBuy and roulette.kind == "info")
		control = L.rowControl(roulette)
		assert(not control.button and not control.enabled)

		-- a buyable tree node: no button, its state as text
		local a = sessionIn("arbre")
		a.money = BigNum.new(1e9)
		local node = rowById(QuaisView.panel(QuaisSession.snapshot(a)).rows, "depart_argent")
		assert(node.canBuy and node.kind == "node")
		control = L.rowControl(node)
		assert(not control.button and control.text == QuaisText.states.buy)

		-- the boss info row (canBuy = canStart): no button
		local b = rowById(QuaisView.panel(QuaisSession.snapshot(sessionIn("boss"))).rows, "boss")
		assert(b.canBuy and not L.rowControl(b).button)

		for _, garbage in { nil, 3, {}, { kind = "button" }, { state = "nope" } } do
			local c = L.rowControl(garbage)
			assert(type(c.text) == "string" and not c.enabled)
		end
	end,

	-- panel columns --------------------------------------------------------------
	["a button row shows its value now and after the next level, then only the value at the max"] = function()
		local s = sessionIn("registre")
		local function effectOf(id: string): string?
			return rowById(QuaisView.panel(QuaisSession.snapshot(s)).rows, id).effect
		end
		assert(effectOf("rendement") == "x1 » x1.156", tostring(effectOf("rendement")))
		assert(effectOf("frequence") == "1 s » 0.98 s", tostring(effectOf("frequence")))
		assert(effectOf("vitesse") == "x1 » x1.1", tostring(effectOf("vitesse")))
		s.state.registre.frequence = 3
		assert(effectOf("frequence") == "0.94 s » 0.92 s", tostring(effectOf("frequence")))
		s.state.registre.vitesse = QuaisTuning.Registre.vitesse.maxLevel
		assert(effectOf("vitesse") == "x2", tostring(effectOf("vitesse")))
	end,

	["doorLook: every door shows its price, locked, poor, buyable, then open"] = function()
		for _, room in QuaisRequests.ROOMS do
			local need = (QuaisTuning.Stairs.roomSteps :: any)[room] :: number
			local s = QuaisSession.new()
			s.money = BigNum.new(1e12)
			local function look(): QuaisView.DoorLook
				return assert(QuaisView.doorLook(QuaisSession.snapshot(s), room), room)
			end
			-- from the start, far below: the price is already there
			s.stairs = 0
			local l = look()
			assert(l.state == "locked", `{room}: {l.state}`)
			assert(string.find(l.price, QuaisText.currencies.argent, 1, true) ~= nil, l.price)
			assert(l.hint == string.format(QuaisText.ui.doorSteps, tostring(need)), l.hint)
			-- one step short: its landing
			s.stairs = need - 1
			l = look()
			assert(l.state == "locked" and l.hint == QuaisText.ui.doorStep, l.hint)
			-- the landing bought: green while the money pays it, red when not
			s.stairs = need
			l = look()
			assert(l.state == "buyable" and l.hint == QuaisText.ui.doorBuy, `{room}: {l.state}`)
			s.money = BigNum.ZERO
			l = look()
			assert(l.state == "poor" and l.hint == QuaisText.ui.doorPoor, `{room}: {l.state}`)
			assert(l.price ~= "", "the price stays")
			-- bought: open, nothing written
			s.money = BigNum.new(1e12)
			assert(QuaisSession.buyDoor(s, room))
			l = look()
			assert(l.state == "open" and l.price == "" and l.hint == "", `{room}: {l.state}`)
		end
		for _, bad in { "grenier", 1, {}, 0 / 0 } :: { any } do
			assert(QuaisView.doorLook({}, bad) == nil)
		end
		-- nothing from the server yet: still a look, never an error
		local l = assert(QuaisView.doorLook(nil, "den"))
		assert(l.state == "locked")
	end,

	["buyMaxButton: MAX lit only while the price button can buy"] = function()
		local s = sessionIn("registre")
		s.money = BigNum.new(1e9)
		local row = rowById(QuaisView.panel(QuaisSession.snapshot(s)).rows, "rendement")
		local look = L.buyMaxButton(row)
		assert(look.enabled and look.colorKey == "button" and look.text == "MAX", look.text)

		s.money = BigNum.ZERO
		row = rowById(QuaisView.panel(QuaisSession.snapshot(s)).rows, "rendement")
		look = L.buyMaxButton(row)
		assert(not look.enabled and look.colorKey == "disabled")

		s.money = BigNum.new(1e9)
		s.state.registre.rendement = QuaisTuning.Registre.rendement.maxLevel
		row = rowById(QuaisView.panel(QuaisSession.snapshot(s)).rows, "rendement")
		assert(not L.buyMaxButton(row).enabled)
	end,

	["buyButton: price in green when affordable, in grey when not, AU MAXIMUM"] = function()
		local s = sessionIn("registre")
		s.money = BigNum.new(1e9)
		local row = rowById(QuaisView.panel(QuaisSession.snapshot(s)).rows, "rendement")
		local look = L.buyButton(row)
		assert(look.enabled and look.colorKey == "button")
		assert(look.text == `{row.price} {QuaisText.currencies.argent}`, look.text)

		s.money = BigNum.ZERO
		row = rowById(QuaisView.panel(QuaisSession.snapshot(s)).rows, "rendement")
		look = L.buyButton(row)
		assert(not look.enabled and look.colorKey == "disabled")
		assert(look.text == `{row.price} {QuaisText.currencies.argent}`, look.text)

		s.money = BigNum.new(1e9)
		s.state.registre.rendement = QuaisTuning.Registre.rendement.maxLevel
		row = rowById(QuaisView.panel(QuaisSession.snapshot(s)).rows, "rendement")
		assert(row.state == "maxed")
		look = L.buyButton(row)
		assert(not look.enabled and look.colorKey == "maxed")
		assert(look.text == QuaisText.ui.maxed and look.text == "MAXED")

		-- the caisses buttons are priced in jetons
		local c = sessionIn("caisses")
		c.jetons = 1e9
		local valeur = rowById(QuaisView.panel(QuaisSession.snapshot(c)).rows, "valeur")
		look = L.buyButton(valeur)
		assert(
			look.enabled and look.text == `{valeur.price} {QuaisText.currencies.jetons}`,
			look.text
		)
	end,

	["buyButton: locked and broken rows are never a green button"] = function()
		local look = L.buyButton({ kind = "button", state = "locked", canBuy = false })
		assert(not look.enabled and look.colorKey == "disabled")
		assert(look.text == QuaisText.states.locked)
		-- "buy" without canBuy, canBuy without "buy": not clickable
		look = L.buyButton({ kind = "button", state = "buy", canBuy = false, price = "5" })
		assert(not look.enabled and look.colorKey == "disabled" and look.text == "")
		look = L.buyButton({ kind = "button", state = "poor", canBuy = true, price = "5" })
		assert(not look.enabled and look.text == "5", look.text)
		look = L.buyButton({ kind = "button", state = "poor", canBuy = false })
		assert(not look.enabled and look.text == QuaisText.states.poor)
		-- a buy row with no price or currency still gives a clean text
		look = L.buyButton({ kind = "button", state = "buy", canBuy = true })
		assert(look.enabled and look.text == "", look.text)
		look = L.buyButton({ kind = "button", state = "buy", canBuy = true, price = "12" })
		assert(look.text == "12", look.text)
		for _, garbage in { nil, 3, "x", {}, { state = "nope" }, { state = "info" } } do
			local g = L.buyButton(garbage)
			assert(type(g.text) == "string" and not g.enabled and g.colorKey == "disabled")
		end
	end,

	["splitRows: purchasable buttons as columns, every other row as a line"] = function()
		for _, room in ROOMS do
			local rows = QuaisView.panel(QuaisSession.snapshot(sessionIn(room))).rows
			local split = L.splitRows(rows)
			assert(#split.columns + #split.lines == #rows, room)
			for _, row in split.columns do
				assert(row.kind == "button", room)
			end
			for _, row in split.lines do
				assert(row.kind ~= "button", room)
			end
			local expected = 0
			for _, info in QuaisRequests.BUTTONS do
				if info.room == room then
					expected += 1
				end
			end
			assert(#split.columns == expected, `{room}: {#split.columns} columns`)
			assert(#split.columns <= 3, "at most three columns")
		end
		-- order kept
		local split = L.splitRows({
			{ id = "a", kind = "info" },
			{ id = "b", kind = "button" },
			"x",
			{ id = "c", kind = "button" },
			{ id = "d", kind = "node" },
		})
		assert(split.columns[1].id == "b" and split.columns[2].id == "c")
		assert(split.lines[1].id == "a" and split.lines[2].id == "d" and #split.lines == 2)
		assert(#L.splitRows(nil).columns == 0 and #L.splitRows(3).lines == 0)
	end,

	["Icons: every purchasable button has a kit icon source and a fallback colour"] = function()
		local sources = { money = true, Teleport = true, Spin = true, Inventory = true }
		local count = 0
		for _, info in QuaisRequests.BUTTONS do
			local entry = Icons[info.id]
			assert(entry, "no icon for " .. info.id)
			assert(sources[entry.source], info.id .. ": " .. tostring(entry.source))
			assert(#entry.fallback == 3, info.id)
			for _, c in entry.fallback do
				assert(c >= 0 and c <= 255 and c == math.floor(c), info.id)
			end
			-- an uploaded image, when one is set, is a whole asset id
			local assetId = entry.assetId
			assert(
				assetId == nil
					or (
						type(assetId) == "number"
						and assetId >= 1
						and assetId == math.floor(assetId)
					),
				info.id
			)
			count += 1
		end
		assert(count == 11, tostring(count))
		assert(Icons.rendement.source == "money" and Icons.boost.source == "money")
		assert(Icons.vitesse.source == "Spin" and Icons.frequence.source == "Teleport")
		-- the Caisses buttons and the titres upgrades have their own icons (rule 39)
		assert(Icons.valeur.assetId == 107690710507648 and Icons.valeur.pending == nil)
		assert(Icons.apparition.assetId == 134647189828183 and Icons.apparition.pending == nil)
		assert(Icons.titresChance.assetId == 122269732124682)
		assert(Icons.titresVitesse.assetId == 71236602727224)
	end,

	-- teleport alert -------------------------------------------------------------
	["anyAlert: true when one teleport entry has the red !"] = function()
		local s = sessionIn(nil)
		s.money = BigNum.new(QuaisTuning.Registre.rendement.baseCost * 5)
		assert(L.anyAlert(QuaisView.teleport(QuaisSession.snapshot(s))))
		assert(not L.anyAlert(QuaisView.teleport(QuaisSession.snapshot(QuaisSession.new()))))
		assert(not L.anyAlert(nil) and not L.anyAlert({ 1, "x" }))
	end,

	-- world ----------------------------------------------------------------------
	["crates and attacks: real snapshots pass through whole"] = function()
		local ctx = QuaisServerLogic.newContext(newRng(1), newRng(2))
		ctx.ready = true
		ctx.session.money = BigNum.new(1e40)
		ctx.session.jetons = 1e9
		ctx.session.stairs = QuaisSession.TOTAL_STAIRS
		for _, id in ROOMS do
			ctx.session.doors[id] = true
		end
		local pos = standIn("caisses")
		QuaisServerLogic.step(ctx, 3, pos)
		local snap = QuaisServerLogic.snapshot(ctx, pos)
		local crates = L.crates(snap)
		assert(#crates == #snap.world.crates and #crates > 0)
		for i, c in crates do
			local raw = snap.world.crates[i]
			assert(c.id == raw.id and c.x == raw.x and c.y == raw.y and c.z == raw.z)
			assert(c.golden == raw.golden)
		end

		local bossPos = nearBoss(-8, 0)
		QuaisServerLogic.step(ctx, 0.1, bossPos)
		-- the Fight button starts it (rule 76)
		assert(QuaisServerLogic.request(ctx, 0.5, bossPos, "StartBoss"))
		assert(ctx.session.fight ~= nil, "the fight starts")
		for _ = 1, 100 do
			if #ctx.boss.attacks >= 1 then
				break
			end
			QuaisServerLogic.step(ctx, 0.1, bossPos)
		end
		local snap2 = QuaisServerLogic.snapshot(ctx, bossPos)
		local attacks = L.attacks(snap2)
		assert(#attacks == #snap2.world.attacks and #attacks >= 1)
		local pose = L.boss(snap2)
		assert(pose ~= nil and pose.clip == snap2.world.boss.clip and pose.x == snap2.world.boss.x)
		assert(L.boss(snap) == nil, "no fight, no boss pose")
		assert(
			L.boss({ world = { boss = { x = 0 / 0, z = 1 } } }) == nil,
			"a broken spot is dropped"
		)
		local mended =
			L.boss({ world = { boss = { x = 1, z = 2, dirX = 0, dirZ = 0, clipTime = -3 } } })
		assert(
			mended ~= nil and mended.dirX == 1 and mended.clip == "arret" and mended.clipTime == 0
		)
		-- no dash end or landing spot: where he stands
		assert(mended ~= nil and mended.toX == 1 and mended.toZ == 2, "to defaults to his spot")
		assert(
			pose ~= nil and pose.toX == snap2.world.boss.toX and pose.toZ == snap2.world.boss.toZ
		)
		for i, a in attacks do
			local raw = snap2.world.attacks[i]
			assert(a.id == raw.id and a.shape == raw.shape and a.x == raw.x and a.z == raw.z)
			if a.shape == "circle" then
				assert(a.radius == raw.radius)
			else
				assert(a.sizeX == raw.sizeX and a.sizeZ == raw.sizeZ and a.yaw == raw.yaw)
			end
		end
	end,

	["crates and attacks: garbage is dropped, never raises"] = function()
		for _, value in { nil, 1, "x", {}, { world = 3 }, { world = { crates = "x" } } } do
			assert(#L.crates(value) == 0 and #L.attacks(value) == 0)
		end
		local crates = L.crates({
			world = {
				crates = {
					{ id = 1, golden = true, x = 1, y = 2, z = 3 },
					{ id = 1, x = 9, y = 9, z = 9 }, -- repeated id
					{ id = 0, x = 1, y = 1, z = 1 },
					{ id = 2.5, x = 1, y = 1, z = 1 },
					{ id = 3, x = NAN, y = 1, z = 1 },
					{ id = 4, x = 1, y = 1, z = 1, golden = "yes" },
					"x",
				},
			},
		})
		assert(#crates == 2 and crates[1].id == 1 and crates[1].golden == true)
		assert(crates[2].id == 4 and crates[2].golden == false, "golden must be true")
		local attacks = L.attacks({
			world = {
				attacks = {
					{ id = 1, shape = "circle", x = 0, z = 0, radius = 5 },
					{ id = 2, shape = "circle", x = 0, z = 0, radius = -1 },
					{ id = 3, shape = "rect", x = 0, z = 0, sizeX = 4, sizeZ = 2 },
					{ id = 4, shape = "rect", x = 0, z = 0, sizeX = 4, sizeZ = NAN },
					{ id = 5, shape = "star", x = 0, z = 0, radius = 5 },
					{ id = 1, shape = "circle", x = 9, z = 9, radius = 9 },
					{ id = 6, shape = "circle", x = math.huge, z = 0, radius = 5 },
				},
			},
		})
		assert(#attacks == 2, tostring(#attacks))
		assert(attacks[1].id == 1 and attacks[1].radius == 5)
		assert(attacks[2].id == 3 and attacks[2].yaw == 0, "a missing yaw is 0")
	end,
}
