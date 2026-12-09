--!strict
local Zone2View = require("../src/shared/Core/Zone2View")
local QuaisView = require("../src/shared/Core/QuaisView")
local QuaisWindows = require("../src/shared/Core/QuaisWindows")
local QuaisText = require("../src/shared/Config/QuaisText")
local Zone2Tuning = require("../src/shared/Config/Zone2Tuning")

local function incubators(): any
	return {
		stairs = { count = 110, total = 110, zone2Open = true },
		incubators = {
			relics = 75,
			owned = 2,
			count = 6,
			spinTime = 20,
			buyPrice = 60,
			moneyMultiplier = 1.5,
			machines = {
				{ ready = false, clock = 5, relics = 0 },
				{ ready = true, clock = 20, relics = 12, result = 4 },
			},
			upgrades = {
				value = { level = 2, max = 30, price = 40 },
				speed = { level = 10, max = 10 },
				money = { level = 0, max = 30, price = 500 },
			},
		},
	}
end

return {
	["every zone 2 item has an English name"] = function()
		for _, def in { Zone2Tuning.Sables, Zone2Tuning.Profonds } do
			for _, item in def.items do
				assert((QuaisText.zone2.items :: any)[item.id], `no name for {item.id}`)
			end
		end
	end,

	["relics: shown only once zone 2 is open"] = function()
		assert(Zone2View.relics({}) == nil)
		assert(
			Zone2View.relics({ stairs = { zone2Open = false }, incubators = { relics = 5 } }) == nil
		)
		assert(Zone2View.relics(incubators()) == "75 relics")
	end,

	["lootBoard: ten rows, counts, MAX and the finds' bonuses"] = function()
		local snap = {
			sables = {
				items = {
					{ id = "sable", count = 50, cap = 50 },
					{ id = "tesson", count = 3, cap = 40 },
				},
				money = 2,
				relics = 1.5,
				luck = 1,
				strikes = 1200,
			},
		}
		local view = Zone2View.lootBoard(snap, "sables") :: Zone2View.LootBoard
		assert(view.title == QuaisText.zone2.chests.sables)
		assert(#view.rows == 10)
		assert(
			view.rows[1].name == "Sand Grain" and view.rows[1].maxed and view.rows[1].state == "MAX"
		)
		assert(view.rows[2].state == "3/40", view.rows[2].state)
		assert(view.footer == "Money x2  Relics x1.5", view.footer)
		assert(view.footerActive)
		assert(view.strikes == "1.2K chests broken", view.strikes)
		assert(Zone2View.lootBoard(snap, "profonds") == nil)
		assert(Zone2View.lootBoard(snap, "den") == nil)
		local empty = Zone2View.lootBoard({ profonds = {} }, "profonds") :: Zone2View.LootBoard
		assert(not empty.footerActive and #empty.rows == 10)
	end,

	["incubatorBoard: levels, prices, MAX and what the relics pay"] = function()
		local view = Zone2View.incubatorBoard(incubators())
		assert(view.relics == "75 relics")
		assert(view.owned == "2/6 incubators")
		assert(view.moneyBoost == "Money x1.5")
		assert(view.upgrades[1].key == "value" and view.upgrades[1].affordable)
		assert(view.upgrades[1].level == "Lv 2/30" and view.upgrades[1].price == "40 relics")
		assert(
			view.upgrades[2].maxed
				and view.upgrades[2].price == "MAX"
				and not view.upgrades[2].affordable
		)
		assert(not view.upgrades[3].affordable)
		assert(view.nextAvailable and view.nextAffordable and view.nextPrice == "60 relics")
		local broken = Zone2View.incubatorBoard({})
		assert(not broken.nextAvailable and broken.nextPrice == QuaisText.zone2.incubators.allOwned)
	end,

	["machines: spinning, ready, the next to buy, locked, hidden when shut"] = function()
		local list = Zone2View.machines(incubators(), 6)
		assert(
			list[1].state == "spinning"
				and list[1].text == "25%"
				and math.abs(list[1].progress - 0.25) < 1e-9
		)
		assert(list[2].state == "ready" and list[2].text == "READY +12 relics")
		assert(list[3].state == "locked" and list[3].text == "60 relics")
		assert(list[4].state == "locked" and list[4].text == "Locked")
		for _, m in Zone2View.machines({}, 6) do
			assert(m.state == "hidden")
		end
	end,

	["relicNotice: only kind relics"] = function()
		local index, text = Zone2View.relicNotice({ kind = "relics", id = 3, text = "14" })
		assert(index == 3 and text == "+14 relics")
		assert(Zone2View.relicNotice({ kind = "title" }) == nil)
	end,

	["specialPrompt: level and price, MAX"] = function()
		local snap = {
			speciales = {
				upgrades = {
					grandBoost = {
						level = 3,
						max = 20,
						price = { m = 2.5, e = 15, text = "2.5Qa" },
					},
					garderZone1 = { level = 1, max = 1 },
				},
			},
		}
		local p = Zone2View.specialPrompt(snap, "grandBoost")
		assert(
			p.objectText == "Grand Boost  Lv 3/20" and p.actionText == "Buy  $2.5Qa" and not p.maxed
		)
		local done = Zone2View.specialPrompt(snap, "garderZone1")
		assert(done.maxed and done.actionText == "MAX")
	end,

	["teleport: zone 2's places appear only once its stairs are open"] = function()
		assert(#QuaisView.teleport({}, "citernes") == 0)
		local list = QuaisView.teleport({ stairs = { count = 100, zone2Open = true } }, "citernes")
		assert(#list == 6 and list[1].room == "sables" and list[1].name == "Sand Vault")
		assert(
			#QuaisWindows.places({ stairs = { count = 100, zone2Open = true } }, "citernes") == 6
		)
		assert(#QuaisView.teleport({}) == 6, "zone 1 unchanged")
	end,

	["doorLook: a zone 2 door counts its own stairs"] = function()
		local look = QuaisView.doorLook({ stairs = { count = 90 } }, "sables")
		assert(look and look.state == "locked", "9 steps short")
	end,

	["bazaar: one card per item, priced, out of stock and MAX"] = function()
		local snap = {
			money = { m = 5, e = 12 },
			bazaar = {
				restockIn = 125,
				items = {
					{
						id = "fortune",
						rarity = "Common",
						level = 1,
						max = 5,
						price = { m = 3, e = 12 },
						inStock = true,
					},
					{
						id = "poussiere",
						rarity = "Common",
						level = 0,
						max = 5,
						price = { m = 9, e = 12 },
						inStock = true,
					},
					{
						id = "flair",
						rarity = "Uncommon",
						level = 0,
						max = 5,
						price = { m = 1, e = 13 },
						inStock = false,
					},
					{ id = "vent", rarity = "Epic", level = 4, max = 4, inStock = true },
				},
			},
		}
		local view = Zone2View.bazaar(snap)
		assert(#view.cards == #Zone2Tuning.Merchant.items)
		local c = view.cards
		assert(c[1].name == "Lucky Coin" and c[1].state == "buy" and c[1].level == "Lv 1/5")
		assert(c[1].effect == "+20% money per level", c[1].effect)
		assert(c[2].state == "poor")
		assert(c[3].state == "out" and c[3].price == "Out of stock")
		assert(c[4].state == "max" and c[4].price == "MAX")
		assert(c[6].state ~= "buy", "no row: not buyable")
		assert(view.restockIn == 125 and view.restockSign == "New stock in 02:05", view.restockSign)
		local empty = Zone2View.bazaar({})
		assert(#empty.cards == #Zone2Tuning.Merchant.items and empty.cards[1].state ~= "buy")
	end,

	["boss2: the Sovereign's HUD, shown in his palace or his fight"] = function()
		local idle = Zone2View.boss2({ room = "palais", boss2 = { defeated = false } })
		assert(idle.name == "Dune Sovereign" and idle.canStart and not idle.active)
		assert(Zone2View.boss2Shown({ room = "palais" }))
		assert(not Zone2View.boss2Shown({ room = "boss" }))
		local fight = Zone2View.boss2({
			room = "palais",
			boss2 = {
				active = true,
				hpFraction = 0.5,
				lives = 2,
				hp = { m = 2.5, e = 14, text = "250T" },
				maxHp = { m = 5, e = 14, text = "500T" },
			},
		})
		assert(fight.active and not fight.canStart and fight.lives == 2 and fight.hpFraction == 0.5)
		assert(fight.hpText == "250T / 500T", fight.hpText)
		assert(not Zone2View.boss2({ room = "palais", boss2 = { defeated = true } }).canStart)
		assert(not Zone2View.boss2({}).canStart, "out of the palace")
	end,

	["zonePieces: a disc, a ring of tiles, a fan of strips"] = function()
		local disc = Zone2View.zonePieces({ shape = "circle", x = 1, z = 2, radius = 5 })
		assert(#disc == 1 and disc[1].disc and disc[1].length == 10)
		local ring = Zone2View.zonePieces({ shape = "ring", x = 0, z = 0, radius = 20, inner = 12 })
		assert(#ring == 32 and ring[1].width == 8)
		for _, p in ring do
			local d = math.sqrt(p.x * p.x + p.z * p.z)
			assert(math.abs(d - 16) < 1e-6, "on the ring's middle")
		end
		local cone = Zone2View.zonePieces({
			shape = "cone",
			x = 0,
			z = 0,
			radius = 10,
			dirX = 1,
			dirZ = 0,
			halfAngle = 40,
		})
		assert(#cone == 10)
		for _, p in cone do
			assert(p.x > 0, "the fan opens towards +x")
		end
		assert(#Zone2View.zonePieces({ shape = "circle", radius = 5 }) == 0, "no centre")
		assert(#Zone2View.zonePieces({ shape = "star", x = 0, z = 0, radius = 5 }) == 0)
		assert(#Zone2View.zonePieces(nil) == 0)
	end,

	["rebirth 2: locked, poor, ready, done; zone 1 kept replaces its loss line"] = function()
		local base = {
			rebirth2 = {
				price = { m = 1, e = 20, text = "100Qa" },
				doorOpen = false,
				canRebirth = false,
				done = false,
				keepZone1 = false,
				multiplier = 100,
				cratesMultiplier = 9,
				relicsMultiplier = 3,
			},
		}
		local locked = Zone2View.rebirth2(base)
		assert(locked.state == "locked" and locked.promptText == "Defeat the Dune Sovereign first")
		assert(not locked.portalLit and locked.portal == "Zone 3 - Coming soon")
		assert(locked.lines[1] == "Gain: money x100, crates x9, relics x3", locked.lines[1])
		assert(
			locked.lines[2] == "You lose zone 1: money, steps, doors, upgrades, jetons, finds, tree"
		)
		base.rebirth2.doorOpen = true
		assert(Zone2View.rebirth2(base).state == "poor")
		base.rebirth2.canRebirth = true
		local ready = Zone2View.rebirth2(base)
		assert(ready.state == "ready" and ready.promptText == "Rebirth 2")
		base.rebirth2.keepZone1 = true
		assert(Zone2View.rebirth2(base).lines[2] == "Zone 1 kept (Keep Zone 1)")
		base.rebirth2.done = true
		local done = Zone2View.rebirth2(base)
		assert(done.state == "done" and done.portalLit and done.promptText == "Done")
	end,

	["tree2: effect, price, owned / buy / poor / locked"] = function()
		local snap = {
			money = { m = 6, e = 11 },
			incubators = { relics = 100 },
			arbre2 = {
				{
					id = "depart",
					cost = 5e11,
					currency = "argent",
					key = "moneyMult",
					value = 1.5,
					owned = true,
					canBuy = false,
				},
				{
					id = "r1",
					needs = "depart",
					cost = 300,
					currency = "reliques",
					key = "relicsMult",
					value = 1.5,
					owned = false,
					canBuy = true,
				},
				{
					id = "c1",
					needs = "depart",
					cost = 50,
					currency = "reliques",
					key = "strikeLuck",
					value = 1.5,
					owned = false,
					canBuy = true,
				},
				{
					id = "r2",
					needs = "r1",
					cost = 3e12,
					currency = "argent",
					key = "spinSpeed",
					value = 1.2,
					owned = false,
					canBuy = false,
				},
			},
		}
		local v = Zone2View.tree2(snap)
		assert(#v == 4)
		assert(
			v[1].state == "owned" and v[1].price == "Owned" and v[1].title == "Money x1.5",
			v[1].title
		)
		assert(v[2].state == "poor" and v[2].price == "300 relics", v[2].price)
		assert(v[3].state == "buy" and v[3].title == "Chest luck x1.5")
		assert(
			v[4].state == "locked" and v[4].price == "Locked" and v[4].title == "Storm speed x1.2"
		)
		assert(#Zone2View.tree2({}) == 0)
	end,
}
