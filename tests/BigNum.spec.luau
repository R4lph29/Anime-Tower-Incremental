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
		assert(BigNum.format(BigNum.fromParts(1.234, 120)) == "1.23e120")
	end,
}
