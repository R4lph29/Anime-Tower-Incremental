--!strict
local RateLimiter = require("../src/shared/Core/RateLimiter")

local function count(limiter: RateLimiter.RateLimiter, now: number, tries: number): number
	local n = 0
	for _ = 1, tries do
		if limiter:allow(now) then
			n += 1
		end
	end
	return n
end

return {
	["a full bucket allows the burst, then refuses"] = function()
		local limiter = RateLimiter.new(20, 30)
		assert(count(limiter, 100, 50) == 30)
		assert(not limiter:allow(100))
	end,

	["tokens come back at the rate, never above the burst"] = function()
		local limiter = RateLimiter.new(20, 30)
		assert(count(limiter, 0, 30) == 30)
		-- 0.5 s at 20/s: 10 tokens
		assert(count(limiter, 0.5, 100) == 10)
		-- a long wait refills to the burst only
		assert(count(limiter, 1000, 100) == 30)
	end,

	["a steady stream at the rate always passes"] = function()
		local limiter = RateLimiter.new(20, 30)
		local refused = 0
		for i = 1, 2000 do
			if not limiter:allow(i / 20) then
				refused += 1
			end
		end
		assert(refused == 0)
	end,

	["a clock going backwards grants nothing"] = function()
		local limiter = RateLimiter.new(10, 5)
		assert(count(limiter, 100, 5) == 5)
		assert(count(limiter, 50, 10) == 0)
		-- back to 100: the time already counted is not counted twice
		assert(count(limiter, 100, 10) == 0)
		assert(count(limiter, 100.5, 10) == 5)
	end,

	["NaN and infinite clocks grant nothing"] = function()
		local limiter = RateLimiter.new(10, 3)
		assert(count(limiter, 0, 3) == 3)
		assert(count(limiter, 0 / 0, 10) == 0)
		assert(count(limiter, math.huge, 10) == 0)
		assert(count(limiter, -math.huge, 10) == 0)
		assert(count(limiter, "5" :: any, 10) == 0)
		-- the clock still works afterwards
		assert(count(limiter, 0.1, 10) == 1)
	end,

	["a NaN first call still spends the starting burst only"] = function()
		local limiter = RateLimiter.new(10, 2)
		assert(count(limiter, 0 / 0, 10) == 2)
		assert(count(limiter, 1, 10) == 0, "the first real time is the start")
		assert(count(limiter, 1.5, 10) == 2, "refilled up to the burst")
	end,

	["bad settings are refused"] = function()
		for _, args in
			{ { 0, 1 }, { -1, 1 }, { 0 / 0, 1 }, { 1, 0 }, { 1, 0 / 0 }, { math.huge, 1 } }
		do
			local ok = pcall(RateLimiter.new, args[1], args[2])
			assert(not ok, `new({args[1]}, {args[2]}) must error`)
		end
	end,
}
