--!strict
local QuaisText = require("../src/shared/Config/QuaisText")

return {
	["every room but the upgrade tree has a guide: a title and three numbered lines"] = function()
		local count = 0
		for room in QuaisText.rooms do
			local guide = (QuaisText.guides :: any)[room]
			if room == "arbre" then
				-- rule 64: no guide panel in the tree room
				assert(guide == nil, "the tree room has no guide")
				continue
			end
			assert(guide ~= nil, `{room} has no guide`)
			assert(type(guide.title) == "string" and guide.title ~= "", room)
			assert(#guide.lines == 3, `{room} needs three lines`)
			for _, line in guide.lines do
				assert(type(line) == "string" and #line > 10 and #line <= 80, `{room}: {line}`)
			end
			count += 1
		end
		assert(count == 5, "five rooms with a guide")
	end,

	["no guide for a room that does not exist"] = function()
		for room in QuaisText.guides do
			assert((QuaisText.rooms :: any)[room] ~= nil, `{room} is not a room`)
		end
	end,
}
