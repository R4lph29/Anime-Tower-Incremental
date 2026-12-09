--!strict
-- Stage 4 of Les Quais, l'Arbre: upgrade tree rules. Pure, no Roblox service;
-- the nodes live in ArbreLayout. Links are undirected: a node is reachable when
-- a neighbour it lists, or a node that lists it, is owned. Never mutates input.
-- selene: allow(incorrect_standard_library_use)
local ArbreLayout = require("../Config/ArbreLayout")

local Arbre = {}

local nodeById: { [string]: ArbreLayout.Node } = {}
-- Undirected adjacency, built once from the layout.
local adjacent: { [string]: { string } } = {}

for _, node in ArbreLayout do
	nodeById[node.id] = node
	adjacent[node.id] = adjacent[node.id] or {}
end
for _, node in ArbreLayout do
	for _, neighbour in node.neighbours do
		table.insert(adjacent[node.id], neighbour)
		local back = adjacent[neighbour]
		if back then
			table.insert(back, node.id)
		end
	end
end

--- Whether a node can be bought now: it exists, is not owned, and is either a
--- start node or touches an owned node (a link declared on either side).
function Arbre.canBuy(owned: { [string]: boolean }, nodeId: string): boolean
	local node = nodeById[nodeId]
	if node == nil or owned[nodeId] then
		return false
	end
	if node.start then
		return true
	end
	for _, neighbour in adjacent[nodeId] do
		if owned[neighbour] then
			return true
		end
	end
	return false
end

--- Price and currency of a node; nil for an unknown id.
function Arbre.cost(nodeId: string): (number?, ArbreLayout.Currency?)
	local node = nodeById[nodeId]
	if node == nil then
		return nil, nil
	end
	return node.cost, node.currency
end

--- Combined effect of every owned node, for every effect key of the layout:
--- "mul" keys start at 1 and multiply, "add" keys start at 0 and sum. Unknown
--- ids are ignored.
function Arbre.effectsOf(owned: { [string]: boolean }): { [string]: number }
	local result: { [string]: number } = {}
	for _, node in ArbreLayout do
		local effect = node.effect
		if result[effect.key] == nil then
			result[effect.key] = if effect.kind == "mul" then 1 else 0
		end
	end
	for _, node in ArbreLayout do
		if owned[node.id] then
			local effect = node.effect
			if effect.kind == "mul" then
				result[effect.key] *= effect.value
			else
				result[effect.key] += effect.value
			end
		end
	end
	return result
end

return Arbre
