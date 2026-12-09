--!strict
-- A token bucket: `burst` requests at once, then `ratePerSecond` on average.
-- Pure, no Roblox service: the caller passes a monotonic clock in seconds
-- (os.clock() on the server). A NaN, infinite or backwards clock never adds a
-- token, and time already counted is never counted twice.

export type RateLimiter = {
	rate: number,
	burst: number,
	tokens: number,
	last: number?, -- the latest clock seen; nil before the first finite one
	allow: (self: RateLimiter, now: number) -> boolean,
}

local RateLimiter = {}

local function isFinite(n: any): boolean
	return type(n) == "number" and n == n and n ~= math.huge and n ~= -math.huge
end

local function allow(self: RateLimiter, now: number): boolean
	if isFinite(now) then
		local last = self.last
		if last == nil then
			self.last = now
		elseif now > last then
			self.tokens = math.min(self.burst, self.tokens + (now - last) * self.rate)
			self.last = now
		end
	end
	if self.tokens >= 1 then
		self.tokens -= 1
		return true
	end
	return false
end

--- A full bucket. Both numbers must be finite and positive.
function RateLimiter.new(ratePerSecond: number, burst: number): RateLimiter
	assert(isFinite(ratePerSecond) and ratePerSecond > 0, "RateLimiter: bad rate")
	assert(isFinite(burst) and burst >= 1, "RateLimiter: bad burst")
	return {
		rate = ratePerSecond,
		burst = burst,
		tokens = burst,
		last = nil,
		allow = allow,
	}
end

return RateLimiter
