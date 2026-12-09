--!strict
-- The merchant of zone 2 (landing 132, Core/Bazaar): stock, restocks, levels
-- bought one at a time in money, and what they give to zone 2.
local Bazaar = require("../src/shared/Core/Bazaar")
local BigNum = require("../src/shared/Core/BigNum")
local HelionSands = require("../src/shared/Core/HelionSands")
local QuaisSession = require("../src/shared/Core/QuaisSession")
local QuaisServerLogic = require("../src/shared/Core/QuaisServerLogic")
local QuaisRequests = require("../src/shared/Core/QuaisRequests")
local QuaisWorld = require("../src/shared/Core/QuaisWorld")
local Zone2Tuning = require("../src/shared/Config/Zone2Tuning")

local M = Zone2Tuning.Merchant

local function rng(value: number): any
	return {
		NextNumber = function()
			return value
		end,
	}
end

return {
	["a restock puts each item in stock with its rarity's chance"] = function()
		local s = Bazaar.new()
		Bazaar.tick(s, 0.1, rng(0.01))
		for _, item in M.items do
			assert(s.stock[item.id], item.id)
		end
		assert(math.abs(Bazaar.restockIn(s) - (M.restockSeconds - 0.1)) < 1e-9)
		-- a draw of 0.5: only the rarities above 50 % (Common, Uncommon)
		local t = Bazaar.new()
		Bazaar.restock(t, rng(0.5))
		for _, item in M.items do
			assert(t.stock[item.id] == ((M.stockChance :: any)[item.rarity] > 0.5), item.id)
		end
	end,

	["a level is bought once per stock, at its price, up to MAX"] = function()
		local s = Bazaar.new()
		Bazaar.restock(s, rng(0))
		local item = M.items[1]
		local money = BigNum.new(1e20)
		local ok, reason, left = Bazaar.buy(s, item.id, money)
		assert(ok and reason == nil)
		assert(
			math.abs(BigNum.ratio(BigNum.sub(money, left), BigNum.new(item.baseCost)) - 1) < 1e-6
		)
		ok, reason = Bazaar.buy(s, item.id, left)
		assert(not ok and reason == "out_of_stock")
		s.levels[item.id] = item.levels
		s.stock[item.id] = true
		ok, reason = Bazaar.buy(s, item.id, left)
		assert(not ok and reason == "max_level")
		Bazaar.restock(s, rng(0))
		assert(not s.stock[item.id], "an item at MAX never comes back")
		ok, reason = Bazaar.buy(s, "nope", left)
		assert(not ok and reason == "unknown")
		local poor = Bazaar.new()
		Bazaar.restock(poor, rng(0))
		ok, reason = Bazaar.buy(poor, item.id, BigNum.new(1))
		assert(not ok and reason == "not_enough_money")
	end,

	["the levels feed zone 2: money, relics, strike luck and the tornado"] = function()
		local state: any =
			{ bazaar = { levels = { fortune = 2, mirage = 1, vent = 1 }, stock = {}, clock = 0 } }
		local m = Bazaar.multipliers(state.bazaar)
		assert(math.abs(m.moneyMult - (1 + 0.2 * 2 + 0.5)) < 1e-9)
		assert(math.abs(m.relicsMult - 1.5) < 1e-9 and math.abs(m.spinSpeed - 1.1) < 1e-9)
		assert(math.abs(HelionSands.moneyMultiplier(state) - m.moneyMult) < 1e-9)
		local extra = HelionSands.incubatorExtra(state)
		assert(
			math.abs((extra.relics :: number) - 1.5) < 1e-9
				and math.abs((extra.spin :: number) - 1.1) < 1e-9
		)
		assert(Bazaar.multipliers(nil).moneyMult == 1)
	end,

	["the bazaar sells in its room once its door is open; the snapshot tells it"] = function()
		local s = QuaisSession.new()
		s.state.rebirths = 1
		s.stairs = HelionSands.roomSteps("marchand") :: number
		for _, room in QuaisRequests.ROOMS do
			s.doors[room] = true
		end
		s.money = BigNum.new(1e16)
		assert(QuaisSession.buyDoor(s, "sables") or true)
		s.doors.sables, s.doors.incubateurs = true, true
		assert(QuaisSession.buyDoor(s, "marchand"))
		QuaisSession.tick(s, 0.1, rng(0))
		local ok, reason = QuaisSession.buyBazaar(s, "fortune")
		assert(not ok and reason == "wrong_room")
		assert(QuaisSession.setRoom(s, "marchand"))
		assert(QuaisSession.buyBazaar(s, "fortune"))
		local snap = QuaisSession.snapshot(s)
		assert(#snap.bazaar.items == #M.items)
		assert(snap.bazaar.items[1].level == 1 and snap.bazaar.items[1].inStock == false)
		assert(snap.bazaar.moneyMult > 1)
		local ctx = QuaisServerLogic.newContext(rng(0.5), rng(0.5))
		ok, reason = QuaisServerLogic.request(ctx, 0, nil, "BuyBazaar", 42)
		assert(not ok and reason == "bad_request")
	end,

	["every item has its stall in the bazaar"] = function()
		for _, item in M.items do
			local at = QuaisWorld.bazaarStall(item.id) :: any
			assert(at and (QuaisWorld.roomAt(at) :: any).id == "marchand", item.id)
		end
		local spot = QuaisWorld.zone2Spot("merchant") :: any
		local f = QuaisWorld.merchantFacing()
		local door = (QuaisWorld.door("marchand") :: any).center
		assert((door.x - spot.x) * f.x + (door.z - spot.z) * f.z > 0, "he faces his door")
	end,
}
