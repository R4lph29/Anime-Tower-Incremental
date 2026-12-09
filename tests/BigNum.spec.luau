--!strict
local BigNum = require("../src/shared/Core/BigNum")

local function close(a: number, b: number): boolean
	return math.abs(a - b) <= 1e-9 * math.max(1, math.abs(b))
end

return {
	["a plain number is normalized"] = function()
		local a = BigNum.new(1500)
		assert(close(a.m, 1.5) and a.e == 3)
		assert(BigNum.new(1000).e == 3 and close(BigNum.new(1000).m, 1))
		assert(BigNum.isZero(BigNum.new(0)) and BigNum.isZero(BigNum.new(-5)))
		assert(close(BigNum.toNumber(BigNum.new(0.25)), 0.25))
	end,

	["add and sub"] = function()
		local a = BigNum.add(BigNum.new(950), BigNum.new(75))
		assert(close(BigNum.toNumber(a), 1025))
		assert(close(BigNum.toNumber(BigNum.sub(BigNum.new(1025), BigNum.new(25))), 1000))
		-- never negative
		assert(BigNum.isZero(BigNum.sub(BigNum.new(5), BigNum.new(9))))
		assert(BigNum.isZero(BigNum.sub(BigNum.new(5), BigNum.new(5))))
		-- a tiny number does not change a huge one, and nothing breaks
		local huge = BigNum.fromParts(3, 400)
		assert(BigNum.cmp(BigNum.add(huge, BigNum.new(1)), huge) == 0)
		assert(BigNum.cmp(BigNum.sub(huge, BigNum.new(1)), huge) == 0)
	end,

	["infinity and NaN normalize to zero, never a NaN mantissa"] = function()
		for _, bad in { math.huge, -math.huge, 0 / 0 } do
			local a = BigNum.new(bad)
			assert(a.m == 0 and a.e == 0, `{bad}: {a.m} {a.e}`)
			local b = BigNum.fromParts(bad, 5)
			assert(b.m == b.m and b.e == b.e, `{bad}: NaN parts`)
		end
	end,

	["mul goes past what a number holds"] = function()
		local a = BigNum.mul(BigNum.fromParts(5, 200), BigNum.fromParts(4, 200))
		assert(close(a.m, 2) and a.e == 401)
		assert(BigNum.toNumber(a) == math.huge)
		local b = BigNum.mulN(BigNum.new(250), 10)
		assert(close(BigNum.toNumber(b), 2500))
		assert(BigNum.isZero(BigNum.mulN(BigNum.new(250), 0)))
	end,

	["cmp and gte"] = function()
		assert(BigNum.cmp(BigNum.new(10), BigNum.new(9)) == 1)
		assert(BigNum.cmp(BigNum.new(9), BigNum.new(10)) == -1)
		assert(BigNum.cmp(BigNum.new(0), BigNum.new(0)) == 0)
		assert(BigNum.cmp(BigNum.new(0), BigNum.new(1)) == -1)
		assert(BigNum.gte(BigNum.fromParts(1, 80), BigNum.fromParts(9, 79)))
		assert(not BigNum.gte(BigNum.new(99), BigNum.new(100)))
	end,

	["ratio: how many times one fits in the other"] = function()
		-- 300 M of boss health at 10 M per second: 30 seconds
		assert(close(BigNum.ratio(BigNum.new(300e6), BigNum.new(10e6)), 30))
		assert(BigNum.ratio(BigNum.new(1), BigNum.ZERO) == math.huge)
		assert(BigNum.ratio(BigNum.ZERO, BigNum.new(1)) == 0)
		assert(close(BigNum.ratio(BigNum.fromParts(6, 500), BigNum.fromParts(2, 499)), 30))
	end,

	["pow: a price that grows each step"] = function()
		local p = BigNum.pow(BigNum.new(100), 1.5, 2)
		assert(close(BigNum.toNumber(p), 225))
		assert(close(BigNum.toNumber(BigNum.pow(BigNum.new(100), 1.5, 0)), 100))
		local far = BigNum.pow(BigNum.new(100), 10, 400)
		assert(far.e == 402 and close(far.m, 1))
	end,

	["format"] = function()
		local function f(n: number): string
			return BigNum.format(BigNum.new(n))
		end
		assert(f(0) == "0")
		assert(f(476) == "476")
		assert(f(999.9) == "999")
		assert(f(1000) == "1.00K", f(1000))
		assert(f(16100) == "16.1K", f(16100))
		assert(f(38500) == "38.5K")
		assert(f(151e3) == "151K")
		-- cut, not rounded up
		assert(f(999999) == "999K", f(999999))
		assert(f(1.2e6) == "1.20M")
		assert(BigNum.format(BigNum.fromParts(1.56, 69)) == "1.56Dvg")
		assert(BigNum.format(BigNum.fromParts(7.29, 65)) == "729Vg")
		assert(BigNum.format(BigNum.fromParts(2.1, 61)) == "21.0Nod")
		-- a suffix up to 1e120 (rule 18: readable at every size), then the
		-- power of ten
		assert(BigNum.format(BigNum.fromParts(1.234, 120)) == "1.23Notg")
		assert(BigNum.format(BigNum.fromParts(1.234, 123)) == "1.23e123")
	end,

	["format reads well at 1e33, 1e63, 1e100 and 1e120, scientific past"] = function()
		local function f(m: number, e: number): string
			return BigNum.format(BigNum.fromParts(m, e))
		end
		assert(f(1, 33) == "1.00Dc", f(1, 33))
		assert(f(1, 36) == "1.00Ud", f(1, 36))
		assert(f(1, 63) == "1.00Vg", f(1, 63))
		assert(f(1, 93) == "1.00Tg", f(1, 93))
		assert(f(1, 96) == "1.00Utg", f(1, 96))
		assert(f(1, 100) == "10.0Dtg", f(1, 100))
		assert(f(4.56, 102) == "4.56Ttg", f(4.56, 102))
		assert(f(1, 120) == "1.00Notg", f(1, 120))
		assert(f(9.99, 122) == "999Notg", f(9.99, 122))
		assert(f(1, 123) == "1.00e123", f(1, 123))
		assert(f(2.5, 400) == "2.50e400", f(2.5, 400))
		-- one suffix per power of 1000, none twice, from K to Notg
		local seen: { [string]: boolean } = {}
		for group = 1, 40 do
			local suffix = assert(BigNum.suffix(group), `group {group}`)
			assert(not seen[suffix], suffix)
			seen[suffix] = true
		end
		assert(BigNum.suffix(41) == nil and BigNum.suffix(0) == nil)
	end,

	["arithmetic at 1e33, 1e63, 1e100, 1e120 and past 1e308: no inf, no nan"] = function()
		local function sane(a: BigNum.BigNum, label: string)
			assert(a.m == a.m and a.e == a.e, `{label}: nan`)
			assert(a.m ~= math.huge and a.e ~= math.huge, `{label}: inf`)
			assert(a.m == 0 or (a.m >= 1 and a.m < 10), `{label}: mantissa {a.m}`)
		end
		for _, e in { 33, 63, 100, 120, 308, 400, 1000 } do
			local a = BigNum.fromParts(3, e)
			local b = BigNum.fromParts(2, e - 1)
			local sum = BigNum.add(a, b)
			sane(sum, `add {e}`)
			assert(sum.e == e and close(sum.m, 3.2), `add {e}`)
			local diff = BigNum.sub(a, b)
			sane(diff, `sub {e}`)
			assert(diff.e == e and close(diff.m, 2.8), `sub {e}`)
			local product = BigNum.mul(a, b)
			sane(product, `mul {e}`)
			assert(product.e == 2 * e - 1 and close(product.m, 6), `mul {e}`)
			assert(BigNum.cmp(a, b) == 1 and BigNum.cmp(b, a) == -1 and BigNum.gte(a, a))
			assert(close(BigNum.ratio(a, b), 15), `ratio {e}`)
			sane(BigNum.mulN(a, 10), `mulN {e}`)
			assert(BigNum.mulN(a, 10).e == e + 1)
		end
		-- a price grown to 1e100 and past: base 1.5e9 x 10^n
		local price = BigNum.pow(BigNum.new(1.5e9), 10, 91)
		sane(price, "pow")
		assert(price.e == 100 and close(price.m, 1.5), `{price.m}e{price.e}`)
		local far = BigNum.pow(BigNum.new(1.5e9), 10, 400)
		sane(far, "pow far")
		assert(far.e == 409)
	end,

	["mulN takes factors near 1e308 without overflowing"] = function()
		local a = BigNum.fromParts(9, 50)
		local big = BigNum.mulN(a, 1.5e308)
		assert(big.e == 359 and close(big.m, 1.35), `{big.m}e{big.e}`)
		local tiny = BigNum.mulN(BigNum.fromParts(5, 200), 1e-300)
		assert(tiny.e == -100 and close(tiny.m, 5), `{tiny.m}e{tiny.e}`)
		for _, bad in { 0, -2, 0 / 0, math.huge, -math.huge } do
			assert(BigNum.isZero(BigNum.mulN(a, bad)), tostring(bad))
		end
	end,
}
