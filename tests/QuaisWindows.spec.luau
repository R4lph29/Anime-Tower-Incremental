--!strict
-- The Titles, Index and Teleport windows (rules 110, 111): tabs by name,
-- the Common-first order of the title cards, the chest found count and the
-- places' heights, checked on real session snapshots.
local QuaisWindows = require("../src/shared/Core/QuaisWindows")
local QuaisSession = require("../src/shared/Core/QuaisSession")
local QuaisRequests = require("../src/shared/Core/QuaisRequests")
local QuaisText = require("../src/shared/Config/QuaisText")
local QuaisTuning = require("../src/shared/Config/QuaisTuning")
local TitleRarities = require("../src/shared/Config/TitleRarities")

local function snap(s: QuaisSession.Session): { [string]: any }
	return QuaisSession.snapshot(s)
end

local function cardById(cards: { any }, id: string): any
	for _, card in cards do
		if card.id == id or card.room == id then
			return card
		end
	end
	error("no card " .. id)
end

return {
	["tabs: one named tab per zone or chest room today"] = function()
		local titles = QuaisWindows.titleTabs()
		assert(#titles == 1 and titles[1].id == "quais", "one title room today")
		assert(titles[1].name == QuaisText.zones.quais, titles[1].name)
		local chests = QuaisWindows.chestTabs()
		assert(#chests == 1 and chests[1].name == QuaisText.ui.chests.names.quais)
		local worlds = QuaisWindows.teleportTabs()
		assert(#worlds == 1 and worlds[1].id == "world1", "one world with places today")
		assert(worlds[1].name == "World 1", worlds[1].name)
	end,

	["title cards: every title, Common first, rarest last"] = function()
		local cards = QuaisWindows.titleCards(snap(QuaisSession.new()), nil, nil)
		assert(#cards == #QuaisTuning.Titres.list)
		local last = 0
		for _, card in cards do
			local order = TitleRarities.byName[card.rarity].order
			assert(order >= last, "sorted by rarity")
			last = order
		end
		assert(cards[1].rarity == "Common" and cards[#cards].rarity == "Cosmic")
	end,

	["title cards: unrolled is ??? with its odds, rolled shows name and bonus"] = function()
		local s = QuaisSession.new()
		s.ownedTitles = { "docker", "mousse" }
		s.state.titres.equipped = { "mousse" }
		local cards = QuaisWindows.titleCards(snap(s), "quais", nil)
		local docker = cardById(cards, "docker")
		assert(docker.owned and docker.name == QuaisText.titles.docker)
		assert(docker.odds == "Common", docker.odds)
		assert(docker.bonus[1] == "x1.7 Money", docker.bonus[1])
		assert(docker.canEquip and not docker.equipped)
		local mousse = cardById(cards, "mousse")
		assert(mousse.equipped and mousse.canUnequip)
		local pilote = cardById(cards, "pilote")
		assert(not pilote.owned and pilote.name == "???")
		assert(pilote.odds == "1 in 1K", pilote.odds)
		assert(#pilote.bonus == 0, "rule 114: not rolled, no bonus line")
		assert(#cardById(cards, "calfat").bonus == 0, "not rolled, no bonus line")
	end,

	["title cards: no title not rolled shows a bonus (rule 114)"] = function()
		for _, card in QuaisWindows.titleCards(snap(QuaisSession.new()), nil, nil) do
			assert(not card.owned and card.name == "???", card.id)
			assert(#card.bonus == 0, card.id .. " shows " .. tostring(card.bonus[1]))
			assert(string.match(card.odds, "^1 in ") or card.odds == "Common", card.odds)
		end
	end,

	["title cards: the rarity filter and an unknown zone"] = function()
		local epic = QuaisWindows.titleCards(snap(QuaisSession.new()), nil, "Epic")
		assert(#epic == 3)
		for _, card in epic do
			assert(card.rarity == "Epic")
		end
		assert(#QuaisWindows.titleCards({}, "nowhere", nil) == 0)
	end,

	["chest page: found count, ? for unfound, count over cap and bonus now"] = function()
		local s = QuaisSession.new()
		s.state.smugglersDen.counts = { nail = 25, salt = 6 }
		local page = QuaisWindows.chestPage(snap(s), nil)
		assert(page.total == #QuaisTuning.SmugglersDen.items)
		assert(page.foundCount == 2 and page.found == "2/10 found", page.found)
		local nail = cardById(page.cards, "nail")
		assert(nail.found and nail.count == "25/50", nail.count)
		assert(nail.bonus == "x1.15 Money/s", nail.bonus) -- 1 + 0.3 x 25/50
		assert(nail.odds == "Common")
		assert(cardById(page.cards, "salt").bonus == "x1.05 Luck") -- 1 + 0.25 x 6/30
		local pearl = cardById(page.cards, "pearl")
		assert(not pearl.found and pearl.name == "?" and pearl.odds == "1 in 150K", pearl.odds)
	end,

	["chest page: a broken snapshot finds nothing"] = function()
		local page = QuaisWindows.chestPage({ smugglersDen = "x" }, "nope")
		assert(page.foundCount == 0 and #page.cards == page.total)
	end,

	["places: six rooms, rising heights, Reach N m while steps are missing"] = function()
		local list = QuaisWindows.places(snap(QuaisSession.new()), nil)
		assert(#list == #QuaisRequests.ROOMS)
		local last = -1
		for i, card in list do
			assert(card.room == QuaisRequests.ROOMS[i])
			local metres = QuaisWindows.heightOf(card.room)
			assert(metres > last, "higher up the tower")
			last = metres
			assert(card.height == `{metres} m`)
			if not card.enabled then
				assert(card.locked == `Reach {metres} m`, card.locked)
				assert(not card.reached and card.name == "???", "rule 119: " .. card.name)
			end
		end
		assert(QuaisWindows.heightOf("nowhere") == 0)
		assert(#QuaisWindows.places({}, "orage") == 0)
	end,

	["places: an open room has Go and no lock line"] = function()
		local s = QuaisSession.new()
		s.stairs = QuaisSession.TOTAL_STAIRS
		for _, id in QuaisRequests.ROOMS do
			s.doors[id] = true
		end
		for _, card in QuaisWindows.places(snap(s), "quais") do
			assert(card.enabled and card.locked == nil, card.room)
			assert(card.reached and card.name == QuaisText.rooms[card.room], card.name)
		end
	end,

	["places: steps climbed but door shut shows the name and the door's hint"] = function()
		local s = QuaisSession.new()
		s.stairs = QuaisSession.TOTAL_STAIRS
		local list = QuaisWindows.places(snap(s), nil)
		local den = cardById(list, "den")
		assert(den.reached and not den.enabled, "reached, door not bought")
		assert(den.name == "The Smuggler's Chest", den.name)
		assert(den.locked ~= nil and string.find(den.locked, "Door", 1, true), den.locked)
	end,

	["teleport sections: one header per zone with its places, data-driven"] = function()
		local sections = QuaisWindows.teleportSections(snap(QuaisSession.new()), nil)
		assert(#sections == 1, "one zone with places today")
		assert(sections[1].id == "quais" and sections[1].name == "The Docks", sections[1].name)
		assert(#sections[1].places == #QuaisRequests.ROOMS)
		local same = QuaisWindows.teleportSections(snap(QuaisSession.new()), "world1")
		assert(#same == 1 and #same[1].places == #sections[1].places)
		assert(#QuaisWindows.teleportSections({}, "nowhere") == 0, "unknown world")
		for _, tab in QuaisWindows.teleportTabs() do
			assert(#QuaisWindows.teleportSections({}, tab.id) > 0, "a tab always has places")
		end
	end,
}
