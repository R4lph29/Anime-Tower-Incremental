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
		-- depart_argent lists argent_jetons_1: buying from the start works.
		assert(Arbre.canBuy({ depart_argent = true }, "argent_jetons_1"))
		-- coffres_argent_1 lists plus_coffres_1 and is listed by nobody: buying
		-- works from either side.
		assert(Arbre.canBuy({ coffres_argent_1 = true }, "chance_contrebande_1"))
		assert(Arbre.canBuy({ chance_contrebande_1 = true }, "coffres_argent_1"))
		assert(Arbre.canBuy({ plus_coffres_1 = true }, "coffres_argent_1"))
		-- the start does not unlock a far plate.
		assert(not Arbre.canBuy({ depart_argent = true }, "plus_argent_2"))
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

	-- the walk-on tree: a start plate and three branches ---------------------------
	["the tree has 10 to 13 plates, one start, unique ids, known neighbours"] = function()
		assert(#ArbreLayout >= 10 and #ArbreLayout <= 13, `{#ArbreLayout} plates`)
		local ids: { [string]: boolean } = {}
		local starts = 0
		for _, node in ArbreLayout do
			assert(not ids[node.id], `duplicate {node.id}`)
			ids[node.id] = true
			if node.start then
				starts += 1
			end
		end
		assert(starts == 1, `{starts} start plates`)
		for _, node in ArbreLayout do
			for _, other in node.neighbours do
				assert(ids[other], `{node.id} links to unknown {other}`)
				assert(other ~= node.id, `{node.id} links to itself`)
			end
		end
	end,

	["the seven original nodes keep their ids, prices and effects"] = function()
		-- the jetons prices x about 20 to 30 since rule 89 (bigger crate values)
		local original = {
			depart_argent = { 200000, "argent", "moneyMult", 1.5 },
			plus_argent_2 = { 20000000, "argent", "moneyMult", 2 },
			plus_coffres_1 = { 12000, "jetons", "strikeSpeed", 1.25 },
			chance_contrebande_1 = { 4000, "jetons", "strikeLuck", 1.5 },
			plus_caisses_1 = { 15000, "jetons", "maxAliveBonus", 2 },
			portee_ramassage_1 = { 40000, "jetons", "pickupRange", 1.5 },
			-- rule 64: moved to the left branch, so bought with money (was 1800 jetons)
			caisses_dorees_1 = { 1250000, "argent", "goldenShare", 0.05 },
		}
		for _, node in ArbreLayout do
			local o = (original :: any)[node.id]
			if o then
				assert(node.cost == o[1] and node.currency == o[2], node.id .. " price")
				assert(node.effect.key == o[3] and near(node.effect.value, o[4]), node.id)
				original[node.id] = nil
			end
		end
		assert(next(original) == nil, "an original node is missing")
	end,

	-- the branches: what hangs off the start, one connected path-or-fork each
	["three branches leave the start, each a separate group of plates"] = function()
		local byId: { [string]: ArbreLayout.Node } = {}
		local start: ArbreLayout.Node? = nil
		for _, node in ArbreLayout do
			byId[node.id] = node
			if node.start then
				start = node
			end
		end
		local from = assert(start)
		assert(#from.neighbours == 3, `{#from.neighbours} branches`)
		-- adjacency without the start
		local adjacent: { [string]: { string } } = {}
		for _, node in ArbreLayout do
			adjacent[node.id] = adjacent[node.id] or {}
			for _, other in node.neighbours do
				adjacent[other] = adjacent[other] or {}
				if node.id ~= from.id and other ~= from.id then
					table.insert(adjacent[node.id], other)
					table.insert(adjacent[other], node.id)
				end
			end
		end
		local owner: { [string]: number } = {}
		for index, head in from.neighbours do
			local stack = { head }
			while #stack > 0 do
				local id = table.remove(stack) :: string
				assert(owner[id] == nil or owner[id] == index, `{id} joins two branches`)
				if owner[id] == nil then
					owner[id] = index
					for _, other in adjacent[id] do
						table.insert(stack, other)
					end
				end
			end
		end
		for _, node in ArbreLayout do
			assert(node.start or owner[node.id], `{node.id} is on no branch`)
		end
	end,

	["every plate can be reached from the start, buying one neighbour after another"] = function()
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

	["every effect key is one the game reads, every cost is positive"] = function()
		-- moneyMult (Income), strikeSpeed, strikeLuck (Income, QuaisSession),
		-- maxAliveBonus, pickupRange, goldenShare
		local known = {
			moneyMult = true,
			strikeSpeed = true,
			strikeLuck = true,
			maxAliveBonus = true,
			pickupRange = true,
			goldenShare = true,
		}
		for _, node in ArbreLayout do
			assert(known[node.effect.key], `{node.id}: unknown key {node.effect.key}`)
			assert(node.effect.value > 0 and node.effect.value == node.effect.value, node.id)
			assert(node.cost > 0 and node.cost < math.huge, node.id)
		end
	end,

	["every plate costs exactly one currency, and both currencies appear"] = function()
		local seen: { [string]: boolean } = {}
		for _, node in ArbreLayout do
			assert(node.currency == "argent" or node.currency == "jetons", node.id)
			assert(type(node.cost) == "number", `{node.id}: one price`)
			assert((node :: any).cost2 == nil and (node :: any).costJetons == nil, node.id)
			seen[node.currency] = true
		end
		assert(seen.argent and seen.jetons, "both currencies are needed")
	end,

	["along every branch the currency changes from one plate to the next"] = function()
		local byId: { [string]: ArbreLayout.Node } = {}
		for _, node in ArbreLayout do
			byId[node.id] = node
		end
		local links = 0
		for _, node in ArbreLayout do
			for _, other in node.neighbours do
				links += 1
				assert(
					node.currency ~= byId[other].currency,
					`{node.id} and {other} cost the same currency`
				)
			end
		end
		assert(links == #ArbreLayout - 1, "a tree has one link fewer than plates")
	end,

	["along a branch the price rises, plate after plate of the same currency"] = function()
		local byId: { [string]: ArbreLayout.Node } = {}
		for _, node in ArbreLayout do
			byId[node.id] = node
		end
		-- walk each branch away from the start; compare a plate with the last
		-- plate before it that costs the same currency
		local function walk(id: string, lastOf: { [string]: number }, parent: string?)
			local node = byId[id]
			local before = lastOf[node.currency]
			if before then
				assert(node.cost > before, `{id} ({node.cost}) is not dearer than the plate before`)
			end
			local carried = table.clone(lastOf)
			carried[node.currency] = node.cost
			for _, other in ArbreLayout do
				if other.id ~= parent and table.find(other.neighbours, id) then
					walk(other.id, carried, id)
				end
			end
			for _, nextId in node.neighbours do
				if nextId ~= parent then
					walk(nextId, carried, id)
				end
			end
		end
		for _, node in ArbreLayout do
			if node.start then
				for _, head in node.neighbours do
					walk(head, { [node.currency] = node.cost }, node.id)
				end
			end
		end
	end,

	["every plate has an English name and description with its effect value"] = function()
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
		for id in QuaisText.nodes do
			assert(
				table.find(
					(function()
						local ids = {}
						for _, node in ArbreLayout do
							table.insert(ids, node.id)
						end
						return ids
					end)(),
					id
				),
				`text for unknown plate {id}`
			)
		end
	end,

	["the dropped keys are gone: no plate gives jetonsMult or titleLuck"] = function()
		local fx = Arbre.effectsOf({})
		assert(fx.jetonsMult == nil and fx.titleLuck == nil)
	end,
}
