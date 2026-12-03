--!strict
-- Les Quais, les Titres: the title luck the player chooses on the roll HUD's
-- slider, pure. The slider goes from x1 to the player's whole luck (the
-- Chance button x the chests' luck); the choice is the value between, in
-- tenths. The server alone validates it (SetTitleLuck).
local TitleLuck = {}

TitleLuck.MIN = 1
TitleLuck.STEP = 0.1

local function finite(n: any, fallback: number): number
	if type(n) == "number" and n == n and n > -math.huge and n < math.huge then
		return n
	end
	return fallback
end

--- The most the slider can reach: the player's luck, at least x1.
function TitleLuck.max(luck: any): number
	return math.max(TitleLuck.MIN, finite(luck, TitleLuck.MIN))
end

--- The luck at `fraction` (0..1) of the slider: x1 at 0, `max` at 1, in tenths.
function TitleLuck.value(fraction: number, max: number): number
	local top = TitleLuck.max(max)
	local f = math.clamp(finite(fraction, 0), 0, 1)
	local raw = TitleLuck.MIN + f * (top - TitleLuck.MIN)
	local rounded = math.floor(raw / TitleLuck.STEP + 0.5) * TitleLuck.STEP
	return math.clamp(rounded, TitleLuck.MIN, top)
end

--- Where `value` sits on the slider, 0..1 (a slider with no range is full).
function TitleLuck.fraction(value: number, max: number): number
	local top = TitleLuck.max(max)
	if top <= TitleLuck.MIN then
		return 1
	end
	return math.clamp((finite(value, top) - TitleLuck.MIN) / (top - TitleLuck.MIN), 0, 1)
end

--- A kept choice made for another maximum, brought back inside 1..max.
function TitleLuck.clamp(value: any, max: number): number
	return math.clamp(finite(value, TitleLuck.max(max)), TitleLuck.MIN, TitleLuck.max(max))
end

--- "x1", "x2.5", "x197".
function TitleLuck.text(value: number): string
	local v = finite(value, TitleLuck.MIN)
	if math.abs(v - math.floor(v + 0.5)) < 0.05 then
		return string.format("x%d", math.floor(v + 0.5))
	end
	return string.format("x%.1f", v)
end

return TitleLuck
