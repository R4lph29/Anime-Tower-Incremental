--!strict
-- The shape of the Registre's prices (QuaisTuning.Registre), apart from the
-- simulator: the three buttons cost alike at the same share of their levels,
-- each price grows faster than what its level adds (the wall that sends the
-- player to the next rooms), the first levels go in a burst, and there are
-- levels enough for a long climb.
local BigNum = require("../src/shared/Core/BigNum")
local Pricing = require("../src/shared/Core/Pricing")
local Registre = require("../src/shared/Core/Registre")
local QuaisTuning = require("../src/shared/Config/QuaisTuning")

local Tuning = QuaisTuning.Registre :: any
local BUTTONS = { "rendement", "frequence", "vitesse" }

local function price(button: string, level: number): number
	local t = Tuning[button]
	return BigNum.toNumber(Pricing.upgradeCost(t.baseCost, t.costGrowth, level))
end

-- income (or speed) after the level over before it, for level -> level + 1
local function effectStep(button: string, level: number): number
	if button == "rendement" then
		return Tuning.rendement.growth
	elseif button == "frequence" then
		return Registre.interval(level) / Registre.interval(level + 1)
	end
	return Registre.speedMultiplier(level + 1) / Registre.speedMultiplier(level)
end

return {
	["at the same share of their levels the three next prices are within x3"] = function()
		for tenth = 0, 9 do
			local prices = {}
			for _, button in BUTTONS do
				local level = math.floor(tenth / 10 * Tuning[button].maxLevel + 0.5)
				prices[button] = price(button, level)
			end
			for _, a in BUTTONS do
				for _, b in BUTTONS do
					local ratio = prices[a] / prices[b]
					assert(
						ratio <= 3,
						`{tenth}/10 of the levels: {a} {prices[a]} vs {b} {prices[b]}`
					)
				end
			end
		end
	end,

	["every price grows faster than what its level adds"] = function()
		for _, button in BUTTONS do
			for level = 0, Tuning[button].maxLevel - 1 do
				local step = effectStep(button, level)
				assert(step > 1, `{button} level {level} adds nothing`)
				assert(
					Tuning[button].costGrowth > step,
					`{button} level {level}: price x{Tuning[button].costGrowth} for x{step}`
				)
			end
		end
	end,

	["rules 91 and 91b: the first level of each costs 25, then each level clearly dearer"] = function()
		for _, button in BUTTONS do
			assert(price(button, 0) == 25, `{button} first level {price(button, 0)}`)
			for level = 1, Tuning[button].maxLevel - 1 do
				-- wide steps: never +1, +2 or +20 % at a time
				local ratio = price(button, level) / price(button, level - 1)
				assert(ratio >= 1.35, `{button} level {level}: x{ratio}`)
			end
		end
		-- the first levels take a little while: five of each Yield and
		-- Frequency take more than 20 s of the starting income
		local spent = 0
		for level = 0, 4 do
			spent += price("rendement", level) + price("frequence", level)
		end
		assert(spent > 20 * QuaisTuning.Income.baseTickMoney, `10 levels cost {spent}`)
	end,

	["levels enough for about 100 purchases before the boss and some left after"] = function()
		local total = 0
		for _, button in BUTTONS do
			total += Tuning[button].maxLevel
		end
		assert(total >= 100, `{total} levels in all`)
		assert(Registre.interval(Tuning.frequence.maxLevel) == Tuning.frequence.minInterval)
		assert(Registre.speedMultiplier(Tuning.vitesse.maxLevel) == Tuning.vitesse.cap)
	end,

	["the boss counts the Registre a few levels short of its max, left for the returns"] = function()
		local reference = (QuaisTuning.Boss.reference :: any).registre
		for _, button in BUTTONS do
			local left = Tuning[button].maxLevel - reference[button]
			assert(left >= 1 and left <= 5, `{button}: {left} levels above the boss reference`)
		end
	end,
}
