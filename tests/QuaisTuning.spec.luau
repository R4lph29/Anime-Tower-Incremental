--!strict
-- The data of Les Quais that no rule module checks on its own: the definition
-- of the Smugglers' Den (QuaisTuning.SmugglersDen, a ChestsDef) and its texts.
local QuaisTuning = require("../src/shared/Config/QuaisTuning")
local QuaisText = require("../src/shared/Config/QuaisText")

-- the ten items of the Smugglers' Den of zone 1, from the most common to the rarest
local IDS = {
	"nail",
	"rope",
	"salt",
	"hook",
	"compass",
	"spyglass",
	"spice",
	"ring",
	"map",
	"pearl",
}

local NAMES = {
	nail = "Bent Nail",
	rope = "Frayed Rope",
	salt = "Salt Crystal",
	hook = "Rusty Hook",
	compass = "Cracked Compass",
	spyglass = "Brass Spyglass",
	spice = "Spice Tin",
	ring = "Captain's Ring",
	map = "Treasure Map",
	pearl = "Midnight Pearl",
}

-- the currencies each item raises (design, "Les objets")
local CURRENCIES = {
	nail = { "money" },
	rope = { "money" },
	salt = { "luck" },
	hook = { "money" },
	compass = { "jetons" },
	spyglass = { "money", "jetons" },
	spice = { "money", "luck" },
	ring = { "money", "jetons" },
	map = { "money", "jetons", "luck" },
	pearl = { "money", "jetons", "luck" },
}

local KEYS = { "money", "jetons", "luck" }

local function isFinite(n: any): boolean
	return type(n) == "number" and n == n and n ~= math.huge and n ~= -math.huge
end

return {
	["smugglers den: the definition of zone 1, its strike and its shiny"] = function()
		local def = QuaisTuning.SmugglersDen
		assert(def.id == "quais", tostring(def.id))
		assert(isFinite(def.strikeInterval) and def.strikeInterval > 0, "strikeInterval")
		assert(isFinite(def.moneyPerStrike) and def.moneyPerStrike > 0, "moneyPerStrike")
		assert(def.moneyPerStrike == math.floor(def.moneyPerStrike), "a whole number per hit")
		assert((def :: any).moneyFraction == nil, "rule 34: no fraction of the Registre")
		assert(isFinite(def.shiny.oneIn) and def.shiny.oneIn > 1, "shiny.oneIn")
		assert(isFinite(def.shiny.factor) and def.shiny.factor > 1, "shiny.factor")
		assert((def :: any).contraband == nil, "the old contraband is gone")
	end,

	["smugglers den: ten items, unique ids, in the order of the design"] = function()
		local items = QuaisTuning.SmugglersDen.items
		assert(#items == 10, tostring(#items))
		local seen: { [string]: boolean } = {}
		for i, item in items do
			assert(item.id == IDS[i], `item {i}: {item.id}`)
			assert(not seen[item.id], "duplicate " .. item.id)
			seen[item.id] = true
		end
	end,

	["smugglers den: odds strictly rarer from 1, caps above 0 and smaller for rarer items"] = function()
		local items = QuaisTuning.SmugglersDen.items
		assert(items[1].oneIn == 1, "the most common item is found at every strike")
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

	["smugglers den: every item raises the currencies of the design, and only those"] = function()
		for _, item in QuaisTuning.SmugglersDen.items do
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

	["smugglers den: the money bonus at MAX grows with rarity, the Midnight Pearl is the strongest"] = function()
		local previous = 0
		for _, item in QuaisTuning.SmugglersDen.items do
			local money = item.bonus.money or 0
			if money > 0 then
				assert(money > previous, item.id .. " money bonus does not grow")
				previous = money
			end
		end
		local items = QuaisTuning.SmugglersDen.items
		local pearl = items[#items]
		for _, key in KEYS do
			for _, item in items do
				local value = (item.bonus :: any)[key] or 0
				assert(value <= (pearl.bonus :: any)[key], `{item.id}.{key} beats the pearl`)
			end
		end
	end,

	["rebirth config: multiplier 10, price and growth positive"] = function()
		local R = QuaisTuning.Rebirth
		assert(R.moneyMultiplier == 10)
		assert(type(R.price) == "number" and R.price > 0 and R.price == math.floor(R.price))
		assert(type(R.priceGrowth) == "number" and R.priceGrowth > 1)
	end,

	["smugglers den: the old chest tuning is gone"] = function()
		local income = QuaisTuning.Income :: any
		assert(income.denChestInterval == nil)
		assert(income.denChestMoneyFraction == nil)
		assert(income.contrabandBonusPerFind == nil)
	end,

	["text: every chest item has its name, and the board and index have their texts"] = function()
		for _, item in QuaisTuning.SmugglersDen.items do
			assert(QuaisText.chestItems[item.id] == NAMES[item.id], item.id)
		end
		local count = 0
		for _ in QuaisText.chestItems do
			count += 1
		end
		assert(count == 10, "a name for an item that does not exist")
		local ui = QuaisText.ui.chests
		assert(
			ui.names[QuaisTuning.SmugglersDen.id] == "The Smuggler's Chest",
			"the title of the Chests floor of zone 1"
		)
		for _, key in { "strikes", "moneyPerStrike", "odds", "common", "progress", "maxed" } do
			assert(type((ui :: any)[key]) == "string", "ui.chests." .. key)
		end
		for _, key in { "shiny", "bonus", "hidden", "index", "found", "maxedProgress", "separator" } do
			assert(type((ui :: any)[key]) == "string", "ui.chests." .. key)
		end
		for _, key in KEYS do
			assert(type((ui.currencies :: any)[key]) == "string", "ui.chests.currencies." .. key)
		end
		assert(string.format(ui.odds, "20") == "1/20", ui.odds)
		assert(string.format(ui.bonus, ui.currencies.money, "1.5") == "Money x1.5", ui.bonus)
		-- the English names of the Chests (design, "Noms en jeu")
		assert(ui.subtitle == "Chests", ui.subtitle)
		assert(ui.chest == "Smuggler's Chest", ui.chest)
		assert(ui.title == "Smuggler's Chest", ui.title)
		assert(string.format(ui.strikes, "5.2K") == "5.2K chests broken", ui.strikes)
		assert(string.format(ui.moneyPerStrike, "1.2K") == "1.2K money per hit", ui.moneyPerStrike)
		assert(ui.common == "Common" and ui.maxed == "MAX")
		assert(string.format(ui.progress, "7", "30") == "7/30", ui.progress)
		assert(string.format(ui.shiny, "2", "50") == "Shiny 2/50", ui.shiny)
		assert(ui.currencies.luck == "Luck" and ui.currencies.jetons == "Tokens")
		assert(QuaisText.rooms.den == "The Smuggler's Chest")
		assert(ui.index == "Chest Index" and QuaisText.panel.chestIndex == ui.index, ui.index)
	end,
}
