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

return {
	["sign layout: every text at least 24 px on the canvas"] = function()
		assert(S.minText >= 24)
		local all = texts(S, "S", {})
		assert(#all >= 14, `{#all} texts`)
		for _, t in all do
			assert(type(t.size) == "number" and t.size >= S.minText, `{t.path} = {t.size}`)
		end
	end,

	["sign layout: the canvas has the board's ratio, every sign the same size"] = function()
		for _, room in QuaisWorld.rooms() do
			local sign = assert(QuaisWorld.sign(room.id))
			local perStudX = S.canvas.x / sign.size.x
			local perStudY = S.canvas.y / sign.size.y
			assert(math.abs(perStudX - perStudY) < 1e-9, `{room.id}: stretched canvas`)
			-- about 55 px per stud: 24 px text is ~0.44 stud tall
			assert(perStudX >= 50, room.id)
		end
		assert(S.maxDistance == 70)
		assert(S.screenScale > 0 and S.screenScale <= 1)
	end,

	["sign layout: header above the body, body inside the canvas"] = function()
		local h = S.header
		local moneyBottom = h.top + h.pillHeight / 2 + h.barHeight
		assert(moneyBottom < S.body.top, "the money bar runs into the body")
		assert(h.pillHeight / 2 < h.barHeight)
		local titleLeft = S.pad + h.moneyWidth + h.titleGap
		local titleWidth = S.canvas.x - S.pad - titleLeft
		-- the title band holds its two icons and a dozen big letters
		assert(titleWidth >= 2 * h.titleIcon + 12 * h.titleText * 0.6, `title {titleWidth} px`)
		assert(h.titleIcon <= h.barHeight and h.titleText <= h.barHeight)
		assert(S.body.top + 2 * S.line.height < S.canvas.y - S.pad, "a body too short")
	end,

	["sign layout: three columns fit across, their pieces inside a column"] = function()
		local c = S.column
		local bodyWidth = S.canvas.x - 2 * S.pad - S.body.scrollBar - 2 * S.body.inset
		assert(3 * c.width + 2 * c.gap <= bodyWidth, "three columns do not fit")
		local inner = c.height - 2 * c.padding
		local buttonTop = inner - c.button.height
		-- top to bottom, none overlapping: name, level, icon, effect, button
		assert(c.name.y >= 0 and c.name.y + c.name.height <= c.level.y)
		assert(c.level.y + c.level.height <= c.icon.y)
		assert(c.icon.y + c.icon.size <= c.effect.y)
		assert(c.effect.y + c.effect.height <= buttonTop)
		assert(c.icon.size <= c.width - 2 * c.padding)
		-- each text fits its box
		assert(c.name.text <= c.name.height and c.level.text <= c.level.height)
		assert(2 * c.effect.text <= c.effect.height, "two lines of effect")
		assert(c.button.text <= c.button.height)
		-- a room with three columns shows them without scrolling
		assert(S.body.top + c.height + 2 * S.body.inset <= S.canvas.y - S.pad)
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
