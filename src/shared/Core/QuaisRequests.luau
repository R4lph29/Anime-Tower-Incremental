--!strict
-- What a client of Les Quais may send, checked before anything else: pure
-- validation, no Roblox service. Every validator takes `any` (a remote can
-- carry anything) and returns false for wrong types, NaN, infinities, tables
-- and nil. Also the catalogue of the eleven upgrade buttons (room, currency,
-- price numbers, max level), read from QuaisTuning.
-- selene: allow(incorrect_standard_library_use)
local Arbre = require("./Arbre")

-- selene: allow(incorrect_standard_library_use)
local QuaisTuning = require("../Config/QuaisTuning")

export type ButtonId =
	"rendement"
	| "frequence"
	| "vitesse"
	| "valeur"
	| "apparition"
	| "boost"
	| "titresChance"
	| "titresVitesse"
	| "denLoot"
	| "denSpeed"
	| "denLuck"

export type Currency = "argent" | "jetons"

export type ButtonInfo = {
	id: ButtonId,
	room: "registre" | "den" | "caisses" | "titres",
	currency: Currency,
	baseCost: number,
	costGrowth: number,
	maxLevel: number,
}

local function info(id: ButtonId, room: any, currency: Currency, cfg: any): ButtonInfo
	return table.freeze({
		id = id,
		room = room,
		currency = currency,
		baseCost = cfg.baseCost,
		costGrowth = cfg.costGrowth,
		maxLevel = cfg.maxLevel,
	})
end

local Registre = QuaisTuning.Registre
local Caisses = QuaisTuning.Caisses
local Titres = QuaisTuning.Titres
local DenUpgrades = QuaisTuning.DenUpgrades

local QuaisRequests = {}

--- The eleven buttons, in panel order (the chest room's three: rule 87).
QuaisRequests.BUTTONS = table.freeze({
	info("rendement", "registre", "argent", Registre.rendement),
	info("frequence", "registre", "argent", Registre.frequence),
	info("vitesse", "registre", "argent", Registre.vitesse),
	info("denLoot", "den", "argent", DenUpgrades.loot),
	info("denSpeed", "den", "argent", DenUpgrades.speed),
	info("denLuck", "den", "argent", DenUpgrades.luck),
	info("valeur", "caisses", "jetons", Caisses.valeur),
	info("apparition", "caisses", "jetons", Caisses.apparition),
	info("boost", "caisses", "jetons", Caisses.boost),
	info("titresChance", "titres", "argent", Titres.chance),
	info("titresVitesse", "titres", "argent", Titres.vitesse),
}) :: { ButtonInfo }

--- The six rooms, bottom to top.
QuaisRequests.ROOMS = table.freeze({ "registre", "den", "caisses", "arbre", "titres", "boss" })

local buttonById: { [string]: ButtonInfo } = {}
for _, button in QuaisRequests.BUTTONS do
	buttonById[button.id] = button
end

local titleIds: { [string]: boolean } = {}
for _, entry in Titres.list do
	titleIds[entry.id] = true
end

local function isWholeNumber(value: any): boolean
	return type(value) == "number"
		and value == value
		and value > -math.huge
		and value < math.huge
		and value == math.floor(value)
end

--- The button with this id, or nil (also for anything that is not a string).
function QuaisRequests.buttonInfo(button: any): ButtonInfo?
	if type(button) ~= "string" then
		return nil
	end
	return buttonById[button]
end

--- A buy request: a known button and the level the client expects to reach,
--- a whole number from 1 to that button's max level.
function QuaisRequests.validateBuy(button: any, expectedLevel: any): boolean
	local found = QuaisRequests.buttonInfo(button)
	if found == nil or not isWholeNumber(expectedLevel) then
		return false
	end
	return expectedLevel >= 1 and expectedLevel <= found.maxLevel
end

--- A "buy as many as possible" request: only the button id is sent.
function QuaisRequests.validateBuyMax(button: any): boolean
	return QuaisRequests.buttonInfo(button) ~= nil
end

--- A node id of the tree layout.
function QuaisRequests.validateNode(nodeId: any): boolean
	return type(nodeId) == "string" and (Arbre.cost(nodeId)) ~= nil
end

--- A title id of QuaisTuning.Titres.list.
function QuaisRequests.validateTitle(titleId: any): boolean
	return type(titleId) == "string" and titleIds[titleId] == true
end

--- One of the six rooms (nil, walking, is not a request a client can send).
function QuaisRequests.validateRoom(room: any): boolean
	return type(room) == "string" and table.find(QuaisRequests.ROOMS, room) ~= nil
end

-- Crate ids are counters: past 2^53 a number no longer holds every integer.
local MAX_CRATE_ID = 2 ^ 53

--- A crate id: a whole number from 1 to 2^53.
function QuaisRequests.validateCrateId(id: any): boolean
	return isWholeNumber(id) and id >= 1 and id <= MAX_CRATE_ID
end

return QuaisRequests
