--!strict
-- The data of Les Quais that no rule module checks on its own: the definition
-- of the Cale (QuaisTuning.Cale, a CaleDef) and its texts.
local QuaisTuning = require("../src/shared/Config/QuaisTuning")
local QuaisText = require("../src/shared/Config/QuaisText")

-- the ten items of the Cale of zone 1, from the most common to the rarest
local IDS = {
	"clou",
	"piece",
	"bouteille",
	"dent",
	"boussole",
	"longuevue",
	"epices",
	"boussole_or",
	"carte",
	"perle",
}

local NAMES = {
	clou = "Clou rouillé",
	piece = "Pièce de cuivre",
	bouteille = "Bouteille à message",
	dent = "Dent de requin",
	boussole = "Boussole cassée",
	longuevue = "Longue-vue",
	epices = "Coffret d'épices",
	boussole_or = "Boussole dorée",
	carte = "Carte au trésor",
	perle = "Perle noire",
}

-- the currencies each item raises (design, "Les objets")
local CURRENCIES = {
	clou = { "money" },
	piece = { "money" },
	bouteille = { "luck" },
	dent = { "money" },
	boussole = { "jetons" },
	longuevue = { "money", "jetons" },
	epices = { "money", "luck" },
	boussole_or = { "money", "jetons" },
	carte = { "money", "jetons", "luck" },
	perle = { "money", "jetons", "luck" },
}

local KEYS = { "money", "jetons", "luck" }

local function isFinite(n: any): boolean
	return type(n) == "number" and n == n and n ~= math.huge and n ~= -math.huge
end

return {
	["cale: the definition of zone 1, its dig and its shiny"] = function()
		local def = QuaisTuning.Cale
		assert(def.id == "quais", tostring(def.id))
		assert(isFinite(def.digInterval) and def.digInterval > 0, "digInterval")
		assert(isFinite(def.moneyFraction) and def.moneyFraction > 0, "moneyFraction")
		assert(isFinite(def.shiny.oneIn) and def.shiny.oneIn > 1, "shiny.oneIn")
		assert(isFinite(def.shiny.factor) and def.shiny.factor > 1, "shiny.factor")
		assert((def :: any).contraband == nil, "the old contraband is gone")
	end,

	["cale: ten items, unique ids, in the order of the design"] = function()
		local items = QuaisTuning.Cale.items
		assert(#items == 10, tostring(#items))
		local seen: { [string]: boolean } = {}
		for i, item in items do
			assert(item.id == IDS[i], `item {i}: {item.id}`)
			assert(not seen[item.id], "duplicate " .. item.id)
			seen[item.id] = true
		end
	end,

	["cale: odds strictly rarer from 1, caps above 0 and smaller for rarer items"] = function()
		local items = QuaisTuning.Cale.items
		assert(items[1].oneIn == 1, "the most common item is found at every dig")
		for i, item in items do
			assert(isFinite(item.oneIn) and item.oneIn >= 1, item.id)
			assert(
				isFinite(item.cap) and item.cap > 0 and item.cap == math.floor(item.cap),
				item.id
			)
			if i > 1 then
				assert(item.oneIn > items[i - 1].oneIn, item.id .. " is not rarer")
				assert(item.cap < items[i - 1].cap, item.id .. " cap is not smaller")
			end
		end
	end,

	["cale: every item raises the currencies of the design, and only those"] = function()
		for _, item in QuaisTuning.Cale.items do
			local bonus = item.bonus :: any
			local expected: { [string]: boolean } = {}
			for _, key in CURRENCIES[item.id] do
				expected[key] = true
			end
			local positive = 0
			for key, value in bonus do
				assert(table.find(KEYS, key) ~= nil, `{item.id}: unknown currency {key}`)
				assert(isFinite(value) and value >= 0, `{item.id}.{key}`)
				if value > 0 then
					positive += 1
					assert(expected[key], `{item.id} must not raise {key}`)
				end
			end
			for key in expected do
				assert((bonus[key] or 0) > 0, `{item.id} must raise {key}`)
			end
			assert(positive >= 1, item.id .. " has no bonus")
		end
	end,

	["cale: the money bonus at MAX grows with rarity, the black pearl is the strongest"] = function()
		local previous = 0
		for _, item in QuaisTuning.Cale.items do
			local money = item.bonus.money or 0
			if money > 0 then
				assert(money > previous, item.id .. " money bonus does not grow")
				previous = money
			end
		end
		local items = QuaisTuning.Cale.items
		local perle = items[#items]
		for _, key in KEYS do
			for _, item in items do
				local value = (item.bonus :: any)[key] or 0
				assert(value <= (perle.bonus :: any)[key], `{item.id}.{key} beats the pearl`)
			end
		end
	end,

	["cale: the old chest tuning is gone"] = function()
		local income = QuaisTuning.Income :: any
		assert(income.caleChestInterval == nil)
		assert(income.caleChestMoneyFraction == nil)
		assert(income.contrabandBonusPerFind == nil)
	end,

	["text: every cale item has its name, and the board and index have their texts"] = function()
		for _, item in QuaisTuning.Cale.items do
			assert(QuaisText.caleItems[item.id] == NAMES[item.id], item.id)
		end
		local count = 0
		for _ in QuaisText.caleItems do
			count += 1
		end
		assert(count == 10, "a name for an item that does not exist")
		local ui = QuaisText.ui.cale
		assert(ui.names[QuaisTuning.Cale.id] == "La Cale", "the name of the Cale of zone 1")
		for _, key in { "digs", "moneyPerDig", "odds", "common", "progress", "maxed" } do
			assert(type((ui :: any)[key]) == "string", "ui.cale." .. key)
		end
		for _, key in { "shiny", "bonus", "hidden", "index" } do
			assert(type((ui :: any)[key]) == "string", "ui.cale." .. key)
		end
		for _, key in KEYS do
			assert(type((ui.currencies :: any)[key]) == "string", "ui.cale.currencies." .. key)
		end
		assert(string.format(ui.odds, "20") == "1/20", ui.odds)
		assert(string.format(ui.bonus, ui.currencies.money, "1.5") == "Argent : ×1.5", ui.bonus)
	end,
}
