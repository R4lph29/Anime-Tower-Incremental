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

	-- the thirty-node tree ---------------------------------------------------------
	["the tree has about thirty nodes, one start, unique ids, known neighbours"] = function()
		assert(#ArbreLayout >= 28 and #ArbreLayout <= 34, `{#ArbreLayout} nodes`)
		local ids: { [string]: boolean } = {}
		local starts = 0
		for _, node in ArbreLayout do
			assert(not ids[node.id], `duplicate {node.id}`)
			ids[node.id] = true
			if node.start then
				starts += 1
			end
		end
		assert(starts == 1, `{starts} start nodes`)
		for _, node in ArbreLayout do
			for _, other in node.neighbours do
				assert(ids[other], `{node.id} links to unknown {other}`)
				assert(other ~= node.id, `{node.id} links to itself`)
			end
		end
	end,

	["every node can be reached from the start, buying one neighbour after another"] = function()
		local owned: { [string]: boolean } = {}
		local progress = true
		while progress do
			progress = false
			for _, node in ArbreLayout do
				if Arbre.canBuy(owned, node.id) then
					owned[node.id] = true
					progress = true
				end
			end
		end
		for _, node in ArbreLayout do
			assert(owned[node.id], `{node.id} is unreachable`)
		end
	end,

	["every effect key is one the game reads, every cost is positive, every position on the canvas"] = function()
		-- moneyMult, jetonsMult (Income), strikeSpeed, strikeLuck (Income, QuaisSession),
		-- titleLuck (QuaisSession.titresLuck), maxAliveBonus, pickupRange, goldenShare
		local known = {
			moneyMult = true,
			jetonsMult = true,
			strikeSpeed = true,
			strikeLuck = true,
			titleLuck = true,
			maxAliveBonus = true,
			pickupRange = true,
			goldenShare = true,
		}
		for _, node in ArbreLayout do
			assert(known[node.effect.key], `{node.id}: unknown key {node.effect.key}`)
			assert(node.effect.value > 0 and node.effect.value == node.effect.value, node.id)
			assert(node.cost > 0 and node.cost < math.huge, node.id)
			assert(node.pos.x >= 0.05 and node.pos.x <= 0.95, `{node.id} x`)
			assert(node.pos.y >= 0.05 and node.pos.y <= 0.95, `{node.id} y`)
		end
	end,

	["nodes do not overlap on the canvas (1050 x 620, 80 px discs)"] = function()
		for i, a in ArbreLayout do
			for j, b in ArbreLayout do
				if j > i then
					local dx, dy = (a.pos.x - b.pos.x) * 1050, (a.pos.y - b.pos.y) * 620
					assert(math.sqrt(dx * dx + dy * dy) >= 84, `{a.id} touches {b.id}`)
				end
			end
		end
	end,

	["along a branch the cost does not go down (the two legacy chest nodes aside)"] = function()
		local byId: { [string]: ArbreLayout.Node } = {}
		for _, node in ArbreLayout do
			byId[node.id] = node
		end
		-- breadth first from the start
		local depth: { [string]: number } = {}
		local queue: { string } = {}
		for _, node in ArbreLayout do
			if node.start then
				depth[node.id] = 0
				table.insert(queue, node.id)
			end
		end
		local legacy = { chance_contrebande_1 = true }
		local head = 1
		while head <= #queue do
			local id = queue[head]
			head += 1
			local node = byId[id]
			local around = table.clone(node.neighbours)
			for _, other in ArbreLayout do
				if table.find(other.neighbours, id) then
					table.insert(around, other.id)
				end
			end
			for _, next in around do
				if depth[next] == nil then
					depth[next] = depth[id] + 1
					table.insert(queue, next)
					local child = byId[next]
					if not legacy[next] and child.currency == node.currency then
						assert(
							child.cost >= node.cost,
							`{next} ({child.cost}) is cheaper than {id}`
						)
					end
				end
			end
		end
	end,

	["every node has an English name and description with its effect value"] = function()
		for _, node in ArbreLayout do
			local text = (QuaisText.nodes :: any)[node.id]
			assert(text and text.name ~= "" and text.description ~= "", `{node.id}: no text`)
			assert(string.find(text.description, "%s", 1, true), `{node.id}: no value in the text`)
			for _, word in { "caisse", "argent", "Départ", "Portée", "dorée", "Plus de" } do
				assert(
					not string.find(text.name .. text.description, word, 1, true),
					`{node.id}: French "{word}"`
				)
			end
		end
	end,

	["the new keys: jetonsMult and titleLuck multiply, and neutral at the start"] = function()
		local fx = Arbre.effectsOf({})
		assert(fx.jetonsMult == 1 and fx.titleLuck == 1)
		fx = Arbre.effectsOf({ jetons_plus_1 = true, jetons_plus_2 = true, titres_chance_1 = true })
		assert(near(fx.jetonsMult, 1.25 * 1.25) and near(fx.titleLuck, 1.25))
	end,
}
