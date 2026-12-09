--!strict
-- Prints the zone 2 simulator's run: lune run tools/sim_zone2/report [seeds]
-- selene: allow(incorrect_standard_library_use)
local process = require("@lune/process")
-- selene: allow(incorrect_standard_library_use)
local Sim = require("./simulate")

local ROOMS = { "sables", "incubateurs", "arbre", "marchand", "profonds", "speciales", "boss" }

local function fmt(n: number): string
	if n < 1000 then
		return string.format("%.1f", n)
	end
	local e = math.floor(math.log10(n))
	return string.format("%.2fe%d", n / 10 ^ e, e)
end

local seeds = tonumber(process.args[1]) or 1
local r0 = Sim.run({ seed = 0 })
print(
	`I0 {fmt(r0.i0)}/s, boss hp {fmt(r0.bossHp)} (reference {fmt(r0.referenceIncome)}/s), rebirth 2 {fmt(
		r0.rebirthPrice
	)}`
)
for i, f in r0.flights do
	print(`  flight {i} to {f.to}: {f.stairs} stairs, {fmt(f.cost)}`)
end
for seed = 0, seeds - 1 do
	local r = Sim.run({ seed = seed })
	print(
		`seed {seed}: {string.format("%.1f", r.minutes)} min, won {r.bossWon}, attempts {r.bossAttempts}`
	)
	for _, room in ROOMS do
		local at = r.timeline[room]
		print(
			`  {room}: {if at then string.format("%.1f", at) else "-"} min, income {if at
				then fmt(r.incomeAt[room])
				else "-"}, {string.format("%.0f", (r.roomSeconds[room] or 0) / 60)} min there`
		)
	end
	local m = r.multipliers
	print(
		`  boss income {fmt(r.bossIncome)}; chests x{fmt(m.chests)}, incub x{fmt(m.incubators)}, tree x{fmt(
			m.tree
		)}, merchant x{fmt(m.merchant)}; relics x{fmt(m.relics)}, {fmt(r.relicRate)}/s, earned {fmt(
			r.relicsEarned
		)}`
	)
	local inc = r.state.incub
	print(
		`  incubators {inc.owned}, value {inc.value}, speed {inc.speed}, money {inc.money}; money left {fmt(
			r.moneyAtEnd
		)}`
	)
	if seed == 0 then
		for _, p in r.purchases do
			print(`    {string.format("%5.1f", p.t / 60)} {p.label} {fmt(p.cost)} {p.currency}`)
		end
	end
end
