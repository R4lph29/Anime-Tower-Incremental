--!strict
local QuaisFinds = require("../src/shared/Core/QuaisFinds")

local function items(spec: { { any } }): { any }
	local out = {}
	for _, s in spec do
		table.insert(out, { id = s[1], count = s[2], cap = 10, shiny = s[3] or false })
	end
	return out
end

return {
	["the first snapshot only learns the counts"] = function()
		local finds, seen = QuaisFinds.diff(nil, items({ { "a", 3 }, { "b", 0 } }))
		assert(#finds == 0)
		assert(seen.a.count == 3 and seen.b.count == 0)
	end,

	["an unchanged snapshot finds nothing"] = function()
		local _, seen = QuaisFinds.diff(nil, items({ { "a", 3 } }))
		local finds = QuaisFinds.diff(seen, items({ { "a", 3 } }))
		assert(#finds == 0)
	end,

	["a rise of one is a find with the new total"] = function()
		local _, seen = QuaisFinds.diff(nil, items({ { "a", 3 } }))
		local finds = QuaisFinds.diff(seen, items({ { "a", 4 } }))
		assert(#finds == 1 and finds[1].id == "a" and finds[1].n == 1 and finds[1].count == 4)
		assert(finds[1].shiny == false)
	end,

	["two items rising in one snapshot are two finds, and a burst is one with its size"] = function()
		local _, seen = QuaisFinds.diff(nil, items({ { "a", 1 }, { "b", 0 }, { "c", 5 } }))
		local finds = QuaisFinds.diff(seen, items({ { "a", 4 }, { "b", 1 }, { "c", 5 } }))
		assert(#finds == 2)
		assert(finds[1].id == "a" and finds[1].n == 3 and finds[1].count == 4)
		assert(finds[2].id == "b" and finds[2].n == 1)
	end,

	["a falling count is no find"] = function()
		local _, seen = QuaisFinds.diff(nil, items({ { "a", 5 } }))
		assert(#QuaisFinds.diff(seen, items({ { "a", 2 } })) == 0)
	end,

	["a shiny appearing is a find, also at a full count"] = function()
		local _, seen = QuaisFinds.diff(nil, items({ { "a", 10, false } }))
		local finds = QuaisFinds.diff(seen, items({ { "a", 10, true } }))
		assert(#finds == 1 and finds[1].shiny == true and finds[1].n == 0)
		local _, seenNum = QuaisFinds.diff(nil, items({ { "a", 10, 1 } }))
		assert(#QuaisFinds.diff(seenNum, items({ { "a", 10, 1 } })) == 0, "same shinies")
		assert(#QuaisFinds.diff(seenNum, items({ { "a", 10, 2 } })) == 1, "one more shiny")
	end,

	["broken rows are ignored"] = function()
		local finds = QuaisFinds.diff({}, { 5, { id = 3 }, { id = "a", count = "x" } })
		assert(#finds == 0)
		assert(#QuaisFinds.diff({}, nil) == 0)
	end,

	["the same item merges into its toast, which restarts"] = function()
		local stack = QuaisFinds.newStack()
		QuaisFinds.push(stack, { id = "a", n = 1, count = 4, shiny = false }, 0)
		local toast = QuaisFinds.push(stack, { id = "a", n = 2, count = 6, shiny = false }, 2)
		assert(#stack.toasts == 1)
		assert(toast.n == 3 and toast.count == 6 and toast.born == 2)
		assert(QuaisFinds.alpha(toast, 4.9) == 1, "its life restarted at the merge")
		local shiny = QuaisFinds.push(stack, { id = "a", n = 0, count = 6, shiny = true }, 3)
		assert(shiny.shiny and shiny.n == 3)
	end,

	["one toast past the cap drops the oldest"] = function()
		local stack = QuaisFinds.newStack()
		local max = QuaisFinds.MAX_TOASTS
		for i = 1, max + 1 do
			QuaisFinds.push(stack, { id = `i{i}`, n = 1, count = 1, shiny = false }, i * 0.1)
		end
		assert(#stack.toasts == max and max == 9)
		assert(stack.toasts[1].id == "i2" and stack.toasts[max].id == `i{max + 1}`)
	end,

	["only the first find of an item is new"] = function()
		assert(QuaisFinds.isNew({ id = "a", n = 1, count = 1, shiny = false }))
		assert(QuaisFinds.isNew({ id = "a", n = 3, count = 3, shiny = false }))
		assert(not QuaisFinds.isNew({ id = "a", n = 1, count = 2, shiny = false }))
		assert(not QuaisFinds.isNew({ id = "a", n = 0, count = 5, shiny = true }))
	end,

	["a toast lives, fades, then goes"] = function()
		local stack = QuaisFinds.newStack()
		local toast = QuaisFinds.push(stack, { id = "a", n = 1, count = 1, shiny = false }, 10)
		assert(QuaisFinds.alpha(toast, 10) == 1)
		assert(QuaisFinds.alpha(toast, 10 + QuaisFinds.LIFE) == 1)
		local half = QuaisFinds.alpha(toast, 10 + QuaisFinds.LIFE + QuaisFinds.FADE / 2)
		assert(math.abs(half - 0.5) < 1e-9)
		assert(#QuaisFinds.step(stack, 10 + QuaisFinds.LIFE + 0.1) == 0 and #stack.toasts == 1)
		local gone = QuaisFinds.step(stack, 10 + QuaisFinds.LIFE + QuaisFinds.FADE)
		assert(#gone == 1 and #stack.toasts == 0)
		assert(QuaisFinds.alpha(toast, 99) == 0)
	end,

	["only the expired toasts go"] = function()
		local stack = QuaisFinds.newStack()
		QuaisFinds.push(stack, { id = "old", n = 1, count = 1, shiny = false }, 0)
		QuaisFinds.push(stack, { id = "new", n = 1, count = 1, shiny = false }, 3)
		QuaisFinds.step(stack, 4.5)
		assert(#stack.toasts == 1 and stack.toasts[1].id == "new")
	end,
}
