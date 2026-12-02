--!strict
local Arbre = require("../src/shared/Core/Arbre")
local ArbreLayout = require("../src/shared/Config/ArbreLayout")
local QuaisText = require("../src/shared/Config/QuaisText")

local function near(a: number, b: number): boolean
	return math.abs(a - b) < 1e-9
end

return {
	["a node needs a bought neighbour"] = function()
		assert(not Arbre.canBuy({}, "plus_argent_2"))
	end,

	["start nodes are always buyable"] = function()
		assert(Arbre.canBuy({}, "depart_argent"))
	end,

	["unknown id is refused"] = function()
		assert(not Arbre.canBuy({}, "nope"))
		assert(not Arbre.canBuy({ depart_argent = true }, "nope"))
	end,

	["owned node is refused"] = function()
		assert(not Arbre.canBuy({ depart_argent = true }, "depart_argent"))
	end,

	["neighbour rule works in both directions"] = function()
		-- depart_argent lists plus_argent_2; plus_argent_2 lists depart_argent.
		assert(Arbre.canBuy({ depart_argent = true }, "plus_argent_2"))
		-- chance_contrebande_1 only lists plus_coffres_1, and plus_coffres_1
		-- lists it back: buying from either side works.
		assert(Arbre.canBuy({ plus_coffres_1 = true }, "chance_contrebande_1"))
		assert(Arbre.canBuy({ chance_contrebande_1 = true }, "plus_coffres_1"))
		-- depart_argent lists plus_caisses_1 but not the reverse of a far node.
		assert(not Arbre.canBuy({ depart_argent = true }, "portee_ramassage_1"))
	end,

	["effectsOf with nothing owned is neutral"] = function()
		local fx = Arbre.effectsOf({})
		assert(fx.moneyMult == 1)
		assert(fx.strikeSpeed == 1)
		assert(fx.strikeLuck == 1)
		assert(fx.contrabandLuck == nil and fx.denChests == nil, "the chest effects are gone")
		assert(fx.maxAliveBonus == 0)
		assert(fx.pickupRange == 0)
		assert(fx.goldenShare == 0)
	end,

	["the two Smugglers' Den nodes speed up the strike and raise its luck"] = function()
		local fx = Arbre.effectsOf({ plus_coffres_1 = true })
		assert(near(fx.strikeSpeed, 1.25) and fx.strikeLuck == 1, tostring(fx.strikeSpeed))
		fx = Arbre.effectsOf({ plus_coffres_1 = true, chance_contrebande_1 = true })
		assert(near(fx.strikeSpeed, 1.25) and near(fx.strikeLuck, 1.5), tostring(fx.strikeLuck))
		assert(QuaisText.nodes.plus_coffres_1.name == "Strike Speed")
		assert(QuaisText.nodes.chance_contrebande_1.name == "Strike Luck")
		for _, id in { "plus_coffres_1", "chance_contrebande_1" } do
			local description = QuaisText.nodes[id].description
			assert(not string.find(string.lower(description), "coffre", 1, true), id)
			assert(not string.find(string.lower(description), "contrebande", 1, true), id)
		end
	end,

	["multipliers multiply"] = function()
		local fx = Arbre.effectsOf({ depart_argent = true, plus_argent_2 = true })
		assert(near(fx.moneyMult, 3))
	end,

	["additive effects sum and unknown ids are ignored"] = function()
		local fx = Arbre.effectsOf({ plus_caisses_1 = true, ghost = true })
		assert(fx.maxAliveBonus == 2)
		assert(fx.moneyMult == 1)
	end,

	["effectsOf does not mutate owned"] = function()
		local owned = { depart_argent = true }
		Arbre.effectsOf(owned)
		Arbre.canBuy(owned, "plus_argent_2")
		assert(owned.depart_argent == true)
		local n = 0
		for _ in owned do
			n += 1
		end
		assert(n == 1)
	end,

	["cost returns price and currency, nil for unknown"] = function()
		local cost, currency = Arbre.cost("depart_argent")
		assert(cost ~= nil and cost > 0)
		assert(currency == "argent")
		assert(Arbre.cost("nope") == nil)
	end,

	["layout integrity"] = function()
		local byId: { [string]: boolean } = {}
		local hasStart = false
		for _, node in ArbreLayout do
			assert(not byId[node.id], "duplicate id " .. node.id)
			byId[node.id] = true
			if node.start then
				hasStart = true
			end
			assert(node.cost > 0)
			assert(node.currency == "jetons" or node.currency == "argent")
		end
		assert(hasStart, "no start node")
		for _, node in ArbreLayout do
			for _, neighbour in node.neighbours do
				assert(byId[neighbour], node.id .. " links to unknown " .. neighbour)
			end
		end
		-- Every node reachable from a start through the undirected graph.
		local adjacent: { [string]: { string } } = {}
		for _, node in ArbreLayout do
			adjacent[node.id] = adjacent[node.id] or {}
			for _, neighbour in node.neighbours do
				table.insert(adjacent[node.id], neighbour)
				adjacent[neighbour] = adjacent[neighbour] or {}
				table.insert(adjacent[neighbour], node.id)
			end
		end
		local seen: { [string]: boolean } = {}
		local queue: { string } = {}
		for _, node in ArbreLayout do
			if node.start then
				seen[node.id] = true
				table.insert(queue, node.id)
			end
		end
		local head = 1
		while head <= #queue do
			local id = queue[head]
			head += 1
			for _, nextId in adjacent[id] do
				if not seen[nextId] then
					seen[nextId] = true
					table.insert(queue, nextId)
				end
			end
		end
		for _, node in ArbreLayout do
			assert(seen[node.id], node.id .. " unreachable")
		end
	end,
}
