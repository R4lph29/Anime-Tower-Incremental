--!strict
-- The pixels of the room panel's sign (src/client/QuaisUi/SignLayout): what
-- can be checked without Roblox. The orientation of the Front face, mirrored
-- text, readability and clicks are checked in Studio.
local SignLayout = require("../src/client/QuaisUi/SignLayout")
local QuaisWorld = require("../src/shared/Core/QuaisWorld")

local S = SignLayout

-- every `text` field of the layout, with its path
local function texts(node: any, path: string, out: { { path: string, size: number } })
	for key, value in node do
		local here = `{path}.{tostring(key)}`
		if type(value) == "table" then
			texts(value, here, out)
		elseif key == "text" or (type(key) == "string" and string.sub(key, -4) == "Text") then
			table.insert(out, { path = here, size = value })
		end
	end
	return out
end

-- the inner height of the body (the scrolling frame minus its padding)
local function bodyInner(): number
	return S.canvas.y - S.body.top - S.pad - 2 * S.body.inset
end

-- the pieces of one column layout, top to bottom, inside its inner height
local function checkColumn(name: string, c: any)
	local inner = c.height - 2 * S.column.padding
	local buttonTop = inner - c.button.height
	assert(c.name.y >= 0 and c.name.y + c.name.height <= c.level.y, name)
	assert(c.level.y + c.level.height <= c.icon.y, name)
	assert(c.icon.y + c.icon.size <= c.effect.y, name)
	assert(c.effect.y + c.effect.height <= buttonTop, `{name}: effect runs into the button`)
	if c.price then
		assert(c.effect.y + c.effect.height <= c.price.y, `{name}: price runs into the effect`)
		assert(c.price.y + c.price.height <= buttonTop, `{name}: price runs into the buttons`)
		assert(c.price.text <= c.price.height, name)
	end
	assert(c.icon.size <= S.column.width - 2 * S.column.padding, name)
	assert(c.name.text <= c.name.height and c.level.text <= c.level.height, name)
	assert(c.effect.text <= c.effect.height and c.button.text <= c.button.height, name)
end

return {
	["sign layout: every text at least 24 px on the canvas"] = function()
		assert(S.minText >= 24)
		local all = texts(S, "S", {})
		assert(#all >= 18, `{#all} texts`)
		for _, t in all do
			assert(type(t.size) == "number" and t.size >= S.minText, `{t.path} = {t.size}`)
		end
	end,

	["sign layout: the canvas has the board's ratio, every sign 20 x 10"] = function()
		assert(S.canvas.x == 1100 and S.canvas.y == 550)
		for _, room in QuaisWorld.rooms() do
			-- the boss room has no sign (rule 22), nor the tree room (rule 72)
			local sign = QuaisWorld.sign(room.id)
			if sign == nil then
				assert(room.id == "boss" or room.id == "arbre", room.id)
				continue
			end
			local perStudX = S.canvas.x / sign.size.x
			local perStudY = S.canvas.y / sign.size.y
			assert(math.abs(perStudX - perStudY) < 1e-9, `{room.id}: stretched canvas`)
			assert(perStudX >= 50, room.id)
		end
		assert(S.maxDistance == 70)
		assert(S.screenScale > 0 and S.screenScale <= 1)
	end,

	["sign layout: the header row, money left and title right, above the body"] = function()
		local h = S.header
		assert(h.top + h.height < S.body.top, "the header runs into the body")
		local bar = h.height - h.pillHeight / 2
		assert(bar > h.pillHeight / 2)
		assert(h.icon <= bar, "the banknote is taller than its bar")
		-- the amount sits under the half of the pill that overlaps the bar
		assert(h.amountText <= bar - h.pillHeight / 2 - 4, "the amount does not fit")
		assert(h.pillText <= h.pillHeight)
		local titleLeft = S.pad + h.moneyWidth + h.titleGap
		local titleWidth = S.canvas.x - S.pad - titleLeft
		assert(titleWidth >= 2 * h.titleIcon + 12 * h.titleText * 0.6, `title {titleWidth} px`)
		assert(h.titleIcon <= bar and h.titleText <= bar)
		assert(h.moneyWidth > h.icon + 4 * h.amountText, "no room for the amount")
	end,

	["sign layout: full columns fill the body, three fit across"] = function()
		local c = S.column
		local bodyWidth = S.canvas.x - 2 * S.pad - S.body.scrollBar - 2 * S.body.inset
		assert(3 * c.width + 2 * c.gap <= bodyWidth, "three columns do not fit")
		assert(3 * c.width + 2 * c.gap >= 0.95 * bodyWidth, "the columns leave the sides empty")
		assert(c.full.height == bodyInner(), `full columns {c.full.height} px, body {bodyInner()}`)
		checkColumn("full", c.full)
		-- the coordinator's sizes, about
		assert(c.full.name.text >= 40 and c.full.level.text >= 30)
		assert(c.full.icon.size >= 140 and c.full.button.height >= 85)
		assert(c.full.button.text >= 38)
		assert(c.full.effect.text <= c.full.effect.height, "one line of effect")
	end,

	["sign layout: compact columns take about 60 % of the body"] = function()
		local c = S.column.compact
		local share = c.height / bodyInner()
		assert(share >= 0.55 and share <= 0.65, `compact share {share}`)
		checkColumn("compact", c)
	end,

	["sign layout: lines and the roulette hold their texts"] = function()
		local l = S.line
		local inner = l.height - 2 * l.padding
		assert(l.label.height + l.detail.height <= inner)
		assert(l.info.height + l.state.height <= inner)
		for _, part in { l.label, l.detail, l.info, l.state } do
			assert(part.text <= part.height)
		end
		assert(l.leftShare > 0.5 and l.leftShare < 1)
		local r = S.roulette
		local rInner = r.height - 2 * r.padding
		assert(r.row.height + r.button.height <= rInner)
		assert(r.row.text <= r.row.height and r.button.text <= r.button.height)
	end,
}
