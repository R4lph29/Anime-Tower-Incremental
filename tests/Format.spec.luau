--!strict
-- Tests de l'affichage des nombres (Shared/Util/Format).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Format = require(ReplicatedStorage.Shared.Util.Format)

local function expect(value: number, expected: string)
	local got = Format.number(value)
	assert(got == expected, `Format.number({value}) = "{got}", attendu "{expected}"`)
end

return {
	["petits nombres sans suffixe"] = function()
		expect(0, "0")
		expect(999, "999")
	end,
	["milliers et millions"] = function()
		expect(1000, "1K")
		expect(1234, "1.23K")
		expect(5600000, "5.6M")
		expect(100000, "100K")
	end,
}
