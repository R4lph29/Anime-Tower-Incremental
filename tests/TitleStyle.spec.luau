--!strict
-- Rule 84: a title name is never a flat colour; each rarity has its gradient
-- and a dark tinted outline, and the higher rarities add effects, rising with
-- the rarity.
local TitleStyle = require("../src/shared/Core/TitleStyle")
local TitleRarities = require("../src/shared/Config/TitleRarities")

local TIMES = { 0, 0.13, 0.4, 0.77, 1, 1.5, 2.2, 3.3, 7.9, 12.05, 1000.4, -3 }

local function luminance(c: { r: number, g: number, b: number }): number
	return 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b
end

local function brightest(keys: { TitleStyle.Key }): number
	local most = 0
	for _, k in keys do
		most = math.max(most, luminance(k))
	end
	return most
end

local function checkKeys(name: string, t: number, keys: { TitleStyle.Key })
	local where = `{name} at {t}`
	assert(#keys >= 2 and #keys <= TitleStyle.MAX_KEYS, `{where}: {#keys} keys`)
	assert(keys[1].time == 0 and keys[#keys].time == 1, `{where}: ends`)
	for i, k in keys do
		if i > 1 then
			assert(k.time > keys[i - 1].time, `{where}: keys must rise`)
		end
		for _, v in { k.r, k.g, k.b } do
			assert(v >= 0 and v <= 255 and v == math.floor(v), `{where}: colour {v}`)
		end
	end
end

return {
	["every rarity draws a gradient from its from to its to, never a flat colour"] = function()
		for _, rarity in TitleRarities.ladder do
			local f, t = rarity.from, rarity.to
			assert(f.r ~= t.r or f.g ~= t.g or f.b ~= t.b, `{rarity.name}: from equals to`)
			for _, time in TIMES do
				local frame = TitleStyle.frame(rarity.name, time)
				checkKeys(rarity.name, time, frame.keys)
				local first, last = frame.keys[1], frame.keys[#frame.keys]
				local flat = true
				for _, k in frame.keys do
					if k.r ~= first.r or k.g ~= first.g or k.b ~= first.b then
						flat = false
					end
				end
				assert(not flat, `{rarity.name} at {time}: flat`)
				assert(last ~= nil)
			end
		end
	end,

	["a rarity without effects is its from-to gradient, top to bottom, at any time"] = function()
		for _, name in { "Common", "Uncommon" } do
			local rarity = TitleRarities.byName[name]
			assert(not TitleStyle.animated(name) and TitleStyle.effects(name) == 0)
			for _, time in TIMES do
				local frame = TitleStyle.frame(name, time)
				assert(frame.rotation == 90 and #frame.keys == 2)
				local a, b = frame.keys[1], frame.keys[2]
				assert(a.r == rarity.from.r and a.g == rarity.from.g and a.b == rarity.from.b)
				assert(b.r == rarity.to.r and b.g == rarity.to.g and b.b == rarity.to.b)
				assert(frame.strokeScale == 1)
			end
		end
	end,

	["the outline is a dark tint of the rarity, never pure black"] = function()
		for _, rarity in TitleRarities.ladder do
			local s = rarity.stroke
			assert(s.r + s.g + s.b > 0, `{rarity.name}: pure black outline`)
			assert(luminance(s) < 60, `{rarity.name}: outline too light`)
			assert(
				luminance(s) < luminance(rarity.to) / 2,
				`{rarity.name}: outline not darker than its colour`
			)
			-- at rest (t = 0) the outline is the rarity's own
			local frame = TitleStyle.frame(rarity.name, 0)
			assert(
				frame.stroke.r == s.r and frame.stroke.g == s.g and frame.stroke.b == s.b,
				rarity.name
			)
		end
	end,

	["effects rise with the rarity"] = function()
		local before = -1
		for _, rarity in TitleRarities.ladder do
			local n = TitleStyle.effects(rarity.name)
			assert(n >= before, `{rarity.name}: fewer effects than the rarity under it`)
			before = n
			assert(TitleStyle.animated(rarity.name) == (rarity.order >= 3), rarity.name)
		end
		local by = TitleRarities.byName
		local rareShine = assert(by.Rare.fx.shine)
		local epicShine = assert(by.Epic.fx.shine)
		assert(epicShine.period < rareShine.period, "Epic shines faster than Rare")
		assert(by.Legendary.fx.glow, "Legendary glows")
		assert(
			by.Mythic.fx.glow and (assert(by.Mythic.fx.shine)).bands >= 2,
			"Mythic shimmers and glows"
		)
		for _, name in { "Divine", "Cosmic" } do
			assert(by[name].fx.flow and by[name].fx.glow, `{name}: moving colours and a glow`)
			assert(#(assert(by[name].fx.flow)).palette >= 3, `{name}: a multi-colour palette`)
		end
		assert(TitleStyle.effects("Cosmic") > TitleStyle.effects("Divine"))
	end,

	["a shine sweeps across the name, and is gone between two sweeps"] = function()
		local shine = assert(TitleRarities.byName.Rare.fx.shine)
		local rest = TitleStyle.frame("Rare", shine.sweep + 0.1) -- between two sweeps
		assert(#rest.keys == 2, "no band between two sweeps")
		local mid = TitleStyle.frame("Rare", shine.sweep / 2) -- the band in the middle
		assert(mid.rotation == 0, "a moving name runs left to right")
		assert(brightest(mid.keys) > brightest(rest.keys) + 10, "the band lightens the name")
		-- the band moves: its brightest key is further right later in the sweep
		local function peakAt(t: number): number
			local frame = TitleStyle.frame("Rare", t)
			local best, at = -1, 0
			for _, k in frame.keys do
				if luminance(k) > best then
					best, at = luminance(k), k.time
				end
			end
			return at
		end
		assert(peakAt(shine.sweep * 0.3) < peakAt(shine.sweep * 0.7))
	end,

	["a glow pulses the outline toward its colour and thickens it"] = function()
		for _, name in { "Legendary", "Mythic", "Divine", "Cosmic" } do
			local glow = assert(TitleRarities.byName[name].fx.glow)
			local rest = TitleStyle.frame(name, 0)
			local peak = TitleStyle.frame(name, glow.period / 2)
			assert(rest.strokeScale == 1 and peak.strokeScale > 1, name)
			assert(
				luminance(peak.stroke) > luminance(rest.stroke) + 20,
				`{name}: the glow is too faint`
			)
			-- the text stays readable: the outline never reaches the glow colour
			assert(luminance(peak.stroke) < luminance(glow.color), name)
		end
	end,

	["a flowing palette moves over time"] = function()
		for _, name in { "Divine", "Cosmic" } do
			local a = TitleStyle.frame(name, 0).keys
			local b = TitleStyle.frame(name, 0.5).keys
			local moved = false
			for i = 1, math.min(#a, #b) do
				if a[i].r ~= b[i].r or a[i].g ~= b[i].g or a[i].b ~= b[i].b then
					moved = true
				end
			end
			assert(moved, `{name}: the colours do not move`)
		end
	end,

	["the head title and the last title sign never overlap over the roll circle"] = function()
		local QuaisWorldLayout = require("../src/shared/Config/QuaisWorldLayout")
		local head = TitleRarities.head
		local sign = QuaisWorldLayout.rollCircle.lastTitle
		-- measured in Play (fix 3): a character standing on the circle's centre
		-- has its Head's centre 5.66 studs over the layout's circle y
		local HEAD_CENTRE = 5.7
		local headTop = HEAD_CENTRE + head.offset + head.height / 2
		local signFoot = sign.height - sign.width * 0.3 / 2
		assert(signFoot > headTop + 0.2, `sign foot {signFoot} under the head title top {headTop}`)
		-- the head title stays above the Head (the name tag's place between)
		assert(head.offset - head.height / 2 > 1.5)
		assert(head.maxDistance > 0)
	end,

	["the head title is one small line, readable far away (rule 92)"] = function()
		local head = TitleRarities.head
		-- about 60 percent of the old name (1.18 studs high on an 8 x 1.9 box)
		assert(head.height <= 1.9 * 0.6 and head.width <= 8, `{head.width} x {head.height}`)
		-- text pixels at a distance on a 1080p screen, 70 degrees of view
		local function pxPerStud(distance: number): number
			return 1080 / (2 * distance * math.tan(math.rad(35)))
		end
		local function textPx(distance: number): number
			return head.height * pxPerStud(distance) + head.heightPx
		end
		assert(
			textPx(head.maxDistance) >= 12,
			`{textPx(head.maxDistance)} px at {head.maxDistance} studs`
		)
		assert(textPx(15) <= 0.7 * 1.18 * pxPerStud(15), `{textPx(15)} px at 15 studs`)
		-- the box fits a mid title on one line ("Quay Master  1 in 500", 21
		-- characters, heavy font about 0.6 of its height wide) at full height
		assert(head.width >= 21 * 0.6 * head.height and head.widthPx >= 21 * 0.6 * head.heightPx)
		-- the pixel part stays a floor, not the size
		assert(head.heightPx > 0 and head.heightPx <= 16)
	end,

	["an unknown rarity and broken times fall back safely"] = function()
		local common = TitleStyle.frame("Common", 0)
		local unknown = TitleStyle.frame("Shiny", 0)
		assert(#unknown.keys == #common.keys and unknown.keys[1].r == common.keys[1].r)
		assert(TitleStyle.rarity(nil).name == "Common" and TitleStyle.rarity(4).name == "Common")
		for _, t in { 0 / 0, math.huge, -math.huge } do
			checkKeys("Cosmic", t, TitleStyle.frame("Cosmic", t).keys)
		end
	end,
}
