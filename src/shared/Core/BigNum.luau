--!strict
-- Big numbers for money and resources: a mantissa and a power of ten, so the
-- values can go far past what a plain number holds (1.8e308). Pure: no engine.
--
-- A BigNum is { m, e } meaning m x 10^e, with 1 <= m < 10, or { m = 0, e = 0 }
-- for zero. Values are never negative: `sub` stops at zero. The table is plain
-- data, so it can be saved and sent over a remote as it is.

local BigNum = {}

export type BigNum = { m: number, e: number }

-- beyond this gap the smaller number does not change the larger one
local PRECISION = 16

-- one suffix per power of 1000, from 10^3 (K) to 10^120 (Notg); past it,
-- format writes the power of ten ("1.23e123")
local SUFFIXES = {
	"K",
	"M",
	"B",
	"T",
	"Qa",
	"Qi",
	"Sx",
	"Sp",
	"Oc",
	"No",
	"Dc",
	"Ud",
	"Dd",
	"Td",
	"Qad",
	"Qid",
	"Sxd",
	"Spd",
	"Ocd",
	"Nod",
	"Vg",
	"Uvg",
	"Dvg",
	"Tvg",
	"Qavg",
	"Qivg",
	"Sxvg",
	"Spvg",
	"Ocvg",
	"Novg",
	"Tg",
	"Utg",
	"Dtg",
	"Ttg",
	"Qatg",
	"Qitg",
	"Sxtg",
	"Sptg",
	"Octg",
	"Notg",
}
table.freeze(SUFFIXES)

local function normalize(m: number, e: number): BigNum
	-- zero, negative, NaN and both infinities: zero (+infinity would give a
	-- NaN mantissa, and cmp would then order by exponent alone)
	if m <= 0 or m ~= m or m == math.huge then
		return { m = 0, e = 0 }
	end
	local shift = math.floor(math.log10(m))
	m /= 10 ^ shift
	e += shift
	-- log10 can land one step off right at a power of ten
	if m >= 10 then
		m /= 10
		e += 1
	elseif m < 1 then
		m *= 10
		e -= 1
	end
	return { m = m, e = e }
end

BigNum.ZERO = table.freeze({ m = 0, e = 0 }) :: BigNum

--- A BigNum from a plain number (negative numbers give zero).
function BigNum.new(n: number): BigNum
	return normalize(n, 0)
end

--- A BigNum from m x 10^e, e.g. fromParts(1.5, 63) for 1.5 Vg.
function BigNum.fromParts(m: number, e: number): BigNum
	return normalize(m, e)
end

function BigNum.isZero(a: BigNum): boolean
	return a.m == 0
end

--- -1 if a < b, 0 if equal, 1 if a > b.
function BigNum.cmp(a: BigNum, b: BigNum): number
	if a.m == 0 or b.m == 0 then
		return if a.m == b.m then 0 elseif a.m == 0 then -1 else 1
	end
	if a.e ~= b.e then
		return if a.e < b.e then -1 else 1
	end
	return if a.m == b.m then 0 elseif a.m < b.m then -1 else 1
end

function BigNum.gte(a: BigNum, b: BigNum): boolean
	return BigNum.cmp(a, b) >= 0
end

function BigNum.add(a: BigNum, b: BigNum): BigNum
	if a.m == 0 then
		return b
	elseif b.m == 0 then
		return a
	end
	if a.e < b.e then
		a, b = b, a
	end
	local gap = a.e - b.e
	if gap > PRECISION then
		return a
	end
	return normalize(a.m + b.m / 10 ^ gap, a.e)
end

--- a - b, or zero when b is larger: check with `gte` before paying.
function BigNum.sub(a: BigNum, b: BigNum): BigNum
	if BigNum.cmp(a, b) <= 0 then
		return { m = 0, e = 0 }
	end
	if b.m == 0 then
		return a
	end
	local gap = a.e - b.e
	if gap > PRECISION then
		return a
	end
	return normalize(a.m - b.m / 10 ^ gap, a.e)
end

function BigNum.mul(a: BigNum, b: BigNum): BigNum
	return normalize(a.m * b.m, a.e + b.e)
end

--- a times a plain number (a multiplier, a duration in seconds...). The
--- number is split into its own mantissa and power of ten first, so even a
--- factor near 1e308 cannot overflow the product (zero, negative, NaN and
--- infinite factors give zero).
function BigNum.mulN(a: BigNum, n: number): BigNum
	local b = normalize(n, 0)
	if a.m == 0 or b.m == 0 then
		return { m = 0, e = 0 }
	end
	return normalize(a.m * b.m, a.e + b.e)
end

--- a / b as a plain number: how many times b fits in a (capped, not exact, when
--- the result is huge). Dividing by zero gives math.huge.
function BigNum.ratio(a: BigNum, b: BigNum): number
	if a.m == 0 then
		return 0
	elseif b.m == 0 then
		return math.huge
	end
	local e = a.e - b.e
	if e > 300 then
		return math.huge
	elseif e < -300 then
		return 0
	end
	return a.m / b.m * 10 ^ e
end

--- base x growth^n, for prices and incomes that grow step by step.
function BigNum.pow(base: BigNum, growth: number, n: number): BigNum
	if base.m == 0 or growth <= 0 then
		return { m = 0, e = 0 }
	end
	local log = math.log10(base.m) + base.e + n * math.log10(growth)
	local e = math.floor(log)
	return normalize(10 ^ (log - e), e)
end

--- The plain number, or math.huge when it does not fit.
function BigNum.toNumber(a: BigNum): number
	if a.e > 300 then
		return math.huge
	end
	return a.m * 10 ^ a.e
end

-- three significant digits, cut (never rounded up: a price must not look paid)
local function digits(v: number): string
	v += 1e-9
	if v < 10 then
		return string.format("%.2f", math.floor(v * 100) / 100)
	elseif v < 100 then
		return string.format("%.1f", math.floor(v * 10) / 10)
	end
	return tostring(math.floor(v))
end

--- The suffix of 1000^group ("K" for 1, "Notg" for 40), or nil past the
--- last one (and for group 0 or less).
function BigNum.suffix(group: number): string?
	return SUFFIXES[group]
end

--- "476", "16.1K", "1.56Dvg", "1.00Notg" (1e120); past the last suffix,
--- "1.23e123".
function BigNum.format(a: BigNum): string
	if a.m == 0 then
		return "0"
	end
	if a.e < 3 then
		return tostring(math.floor(a.m * 10 ^ a.e + 1e-9))
	end
	local group = a.e // 3
	local suffix = SUFFIXES[group]
	if not suffix then
		return `{digits(a.m)}e{a.e}`
	end
	return digits(a.m * 10 ^ (a.e % 3)) .. suffix
end

return BigNum
