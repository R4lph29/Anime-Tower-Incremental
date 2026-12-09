--!strict
-- Every pixel of the room panel's sign (QuaisPanelController): the SurfaceGui
-- canvas drawn on the Front face of the room's sign part (20 x 10 studs,
-- QuaisWorldLayout.signs), and the sizes of what is in it. Pure data (no
-- Roblox type), checked by tests/QuaisSign.spec.luau: every text at least
-- `minText` pixels, the column pieces inside a column, the header above the
-- body, the canvas in the board's ratio, and the full columns filling the
-- body exactly.
--
-- Fields named `text` (or ending in "Text") are text sizes in pixels (a
-- scaled text never shrinks below `minText`); `y` and `height` are pixel
-- offsets inside their parent.
--
-- The columns have two layouts: `full` when they are alone on the board (the
-- registre, the caisses: they take the whole body), `compact` (about 60 % of
-- the body) when lines or the roulette follow them (the titres, which then
-- scrolls).

local SignLayout = {
	-- the canvas: 1100 px across the 20 studs, 550 px up the 10 studs (55 px
	-- per stud both ways, so nothing is stretched)
	canvas = { x = 1100, y = 550 },
	minText = 24,
	maxDistance = 70, -- studs, SurfaceGui.MaxDistance
	-- the screen window used while the sign part is missing: the same board
	-- at this scale, bottom right
	screenScale = 0.5,

	pad = 14, -- the board's inner margin
	corner = 22,
	boardTransparency = 0.15, -- the board over the dark part

	-- the header row, `top` to `top + height`: the money bar on the left (the
	-- "+x/s" pill on its top edge), the gold title band on the rest
	header = {
		top = 10,
		height = 110,
		moneyWidth = 460,
		pillHeight = 40, -- overlaps the bar by half: bar = height - pill / 2
		icon = 80, -- the banknote in the bar
		amountText = 60,
		pillText = 26,
		titleGap = 16, -- between the money bar and the title band
		titleText = 54,
		titleIcon = 64, -- the banknotes on both sides of the title
	},

	body = { top = 130, gap = 10, scrollBar = 10, inset = 4 },

	column = {
		width = 340,
		gap = 14,
		padding = 8,
		full = {
			height = 398, -- the whole body: 550 - 130 - 14 - 2 * 4
			name = { y = 0, height = 44, text = 44 },
			level = { y = 44, height = 34, text = 34 },
			icon = { y = 78, size = 140 },
			effect = { y = 220, height = 34, text = 30 }, -- the value, one line
			-- above the buttons, which start at 398 - 2 * 8 - 90 = 292 (the
			-- column's padding): the price ends at 286
			price = { y = 256, height = 30, text = 26 },
			button = { height = 90, text = 40 }, -- at the column's foot
		},
		compact = {
			height = 240,
			name = { y = 0, height = 34, text = 30 },
			level = { y = 34, height = 28, text = 26 },
			icon = { y = 62, size = 76 },
			effect = { y = 140, height = 28, text = 24 }, -- one line
			button = { height = 54, text = 30 },
		},
	},

	line = {
		height = 84,
		padding = 10,
		label = { height = 32, text = 28 },
		detail = { height = 32, text = 24 },
		info = { height = 32, text = 24 },
		state = { height = 32, text = 24 },
		leftShare = 0.62, -- label and detail on the left, info and state right
	},

	roulette = {
		height = 130,
		padding = 10,
		row = { height = 34, text = 26 },
		button = { height = 60, text = 28 },
	},
}

return SignLayout
