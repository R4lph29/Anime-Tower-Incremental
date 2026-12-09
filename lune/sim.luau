--!strict
-- Report of the Les Quais simulator: `lune run sim` (from the project root).
--
-- Plays seeds 0..9 with the tuning of QuaisTuning and prints, per floor, when
-- it opens, how long the player stays before the next one, how often he comes
-- back down to it (teleport) and when he last buys there; then the medians.
-- Tuning values can be tried without editing the file:
--   lune run sim Stairs.flights.3.growth=1.01 Registre.rendement.baseCost=15
-- (each `path=number` overwrites one QuaisTuning number for this run only;
-- `Arbre.<node id>=number` the cost of one tree node of ArbreLayout).
local process = require("@lune/process")

local QuaisTuning = require("../src/shared/Config/QuaisTuning")
local ArbreLayout = require("../src/shared/Config/ArbreLayout")
local BigNum = require("../src/shared/Core/BigNum")
local Pricing = require("../src/shared/Core/Pricing")
local QuaisSim = require("../tools/sim_quais/simulate")
local Income = require("../src/shared/Core/Income")
local BossReference = require("../src/shared/Core/BossReference")

local POLICY = "achat le plus rentable"
local SEEDS = 10
local ROOMS = { "registre", "den", "caisses", "arbre", "titres", "boss" }

for _, arg in process.args do
	local path, value = string.match(arg, "^([%w%._]+)=([%d%.eE%-]+)$")
	assert(path and value, `bad override "{arg}", expected path=number`)
	-- Arbre.<node id>=cost: the price of one tree node (ArbreLayout)
	local nodeId = string.match(path :: string, "^Arbre%.([%w_]+)$")
	if nodeId then
		local found = false
		for _, node in ArbreLayout do
			if node.id == nodeId then
				(node :: any).cost = tonumber(value)
				found = true
			end
		end
		assert(found, `no tree node {nodeId}`)
		print(`override {path} = {value}`)
		continue
	end
	local node: any = QuaisTuning
	local keys = string.split(path :: string, ".")
	for i = 1, #keys - 1 do
		node = node[tonumber(keys[i]) or keys[i]]
		assert(type(node) == "table", `no table at {path}`)
	end
	local last = tonumber(keys[#keys]) or keys[#keys]
	assert(type(node[last]) == "number", `{path} is not a number`)
	node[last] = tonumber(value)
	print(`override {path} = {value}`)
end

local function median(values: { number }): number
	local sorted = table.clone(values)
	table.sort(sorted)
	local n = #sorted
	if n == 0 then
		return 0
	end
	return if n % 2 == 1 then sorted[(n + 1) / 2] else (sorted[n / 2] + sorted[n / 2 + 1]) / 2
end

local function flight(first: number, last: number): string
	local Stairs = QuaisTuning.Stairs
	local total = BigNum.ZERO
	for index = first, last do
		total = BigNum.add(total, Pricing.stairCost(index, Stairs.flights))
	end
	return BigNum.format(total)
end

local runs = {}
for seed = 0, SEEDS - 1 do
	table.insert(runs, QuaisSim.run(POLICY, { seed = seed }))
end
local r0 = runs[1]

print(
	string.format(
		"\nSeed 0: %s at %.1f min, %d attempt(s), %d hits",
		if r0.bossWon then "won" else "LOST",
		r0.minutes,
		r0.bossAttempts,
		r0.bossHits
	)
)
print(
	string.format(
		"first upgrade at %.2f min (registre entered at %.2f)",
		r0.firstUpgrade or -1,
		r0.timeline.registre or -1
	)
)
print("floor      opens   stays  returns  last buy  time there  flight to it")
local previous = 0
for i, room in ROOMS do
	local opens = r0.timeline[room] or -1
	local nextRoom = ROOMS[i + 1]
	local closes = if nextRoom then r0.timeline[nextRoom] or r0.minutes else r0.minutes
	local need = (QuaisTuning.Stairs.roomSteps :: any)[room]
	print(
		string.format(
			"%-9s %6.1f  %6.1f  %7d  %8s  %9.1f m  %s",
			room,
			opens,
			closes - opens,
			r0.returns[room] or 0,
			if r0.lastBuy[room] then string.format("%.1f", r0.lastBuy[room]) else "-",
			(r0.roomSeconds[room] or 0) / 60,
			flight(previous + 1, need)
		)
	)
	previous = need
end
local p = r0.purchases
print(
	string.format(
		"buys: rendement %d frequence %d vitesse %d | valeur %d apparition %d boost %d | arbre %d | chance %d vitesse %d rolls %d",
		p.rendement,
		p.frequence,
		p.vitesse,
		p.valeur,
		p.apparition,
		p.boost,
		p.arbre,
		p.titresChance,
		p.titresVitesse,
		p.titleRolls
	)
)
local maxed = {}
for key, minute in r0.maxedAt do
	table.insert(maxed, string.format("%s %.1f", key, minute))
end
print("maxed at: " .. (if #maxed > 0 then table.concat(maxed, ", ") else "none"))
print(string.format("longest stretch without an upgrade: %.1f min", r0.longestGap))

local minutes, shares, firsts, incomes, incomesDen = {}, {}, {}, {}, {}
local denPass, maxedCounts = {}, {}
local maxedPerItem: { [string]: number } = {}
local stays: { [string]: { number } } = {}
local backs: { [string]: { number } } = {}
for _, r in runs do
	table.insert(minutes, if r.bossWon then r.minutes else math.huge)
	table.insert(shares, r.bossHitShare)
	table.insert(incomes, r.bossIncome)
	table.insert(incomesDen, r.bossIncomeDen)
	table.insert(denPass, r.denFirstPassSeconds / 60)
	table.insert(maxedCounts, r.chestsMaxed)
	for _, id in r.chestsMaxedIds do
		maxedPerItem[id] = (maxedPerItem[id] or 0) + 1
	end
	table.insert(firsts, (r.firstUpgrade or 0) - (r.timeline.registre or 0))
	for i, room in ROOMS do
		local nextRoom = ROOMS[i + 1]
		if nextRoom and r.timeline[room] and r.timeline[nextRoom] then
			stays[room] = stays[room] or {}
			table.insert(stays[room], r.timeline[nextRoom] - r.timeline[room])
		end
		backs[room] = backs[room] or {}
		table.insert(backs[room], r.returns[room] or 0)
	end
end
table.sort(minutes)
print(
	string.format(
		"\nSeeds 0..%d: median %.1f min (min %.1f, max %.1f), boss hit share median %.1f %%",
		SEEDS - 1,
		median(minutes),
		minutes[1],
		minutes[#minutes],
		median(shares) * 100
	)
)
print(
	string.format(
		"first upgrade, seconds after entering the registre: median %.0f",
		median(firsts) * 60
	)
)
local line = {}
for i, room in ROOMS do
	if ROOMS[i + 1] then
		table.insert(
			line,
			string.format(
				"%s %.1f min (%d back)",
				room,
				median(stays[room] or {}),
				median(backs[room])
			)
		)
	end
end
print("median stay per floor: " .. table.concat(line, ", "))
table.sort(incomes)
print(
	string.format(
		"money per second at the boss: anywhere median %s (lowest %s), in the den (registre + strikes) median %s",
		BigNum.format(BigNum.new(median(incomes))),
		BigNum.format(BigNum.new(incomes[1])),
		BigNum.format(BigNum.new(median(incomesDen)))
	)
)
table.sort(denPass)
table.sort(maxedCounts)
local itemLine = {}
for _, item in QuaisTuning.SmugglersDen.items do
	table.insert(itemLine, string.format("%s %d/%d", item.id, maxedPerItem[item.id] or 0, SEEDS))
end
print(
	string.format(
		"den, first pass: median %.1f min (min %.1f, max %.1f); strikes seed 0: %d",
		median(denPass),
		denPass[1],
		denPass[#denPass],
		r0.strikes
	)
)
print(
	string.format(
		"items at MAX at the boss: median %d (min %d, max %d); seeds with the item at MAX: %s",
		median(maxedCounts),
		maxedCounts[1],
		maxedCounts[#maxedCounts],
		table.concat(itemLine, ", ")
	)
)
local maxState = BossReference.state()
local reborn = table.clone(maxState)
reborn.rebirths = 1
print(
	string.format(
		"zone at its max (boss reference, anywhere): %s/s; after 1 rebirth: %s/s",
		BigNum.format(Income.perSecond(maxState, nil)),
		BigNum.format(Income.perSecond(reborn, nil))
	)
)
-- The first rebirth (QuaisTuning.Rebirth.price): the money held when the
-- boss falls, and the seconds of den income (registre + strikes, the state of
-- the fight) still needed to hold the price after it.
local held, waits = {}, {}
local rebirthPrice = BigNum.toNumber(
	Pricing.upgradeCost(QuaisTuning.Rebirth.price, QuaisTuning.Rebirth.priceGrowth, 0)
)
for _, r in runs do
	table.insert(held, r.moneyAtEnd)
	local rate = math.max(r.bossIncomeDen, 1e-9)
	table.insert(waits, math.max(0, (rebirthPrice - r.moneyAtEnd) / rate))
end
table.sort(held)
table.sort(waits)
print(
	string.format(
		"first rebirth %s: money held at the boss median %s (lowest %s); den seconds still needed after the boss median %.0f (max %.0f)",
		BigNum.format(BigNum.new(rebirthPrice)),
		BigNum.format(BigNum.new(median(held))),
		BigNum.format(BigNum.new(held[1])),
		median(waits),
		waits[#waits]
	)
)
-- Registre buttons bought before the first fight, and the longest run of one
-- button bought in a row while another Registre button is not maxed yet.
local function longestRun(order: { string }): (number, string)
	local levels = { rendement = 0, frequence = 0, vitesse = 0 }
	local best, bestKey, run, previous = 0, "-", 0, nil
	for _, key in order do
		local otherOpen = false
		for other, level in levels do
			if other ~= key and level < (QuaisTuning.Registre :: any)[other].maxLevel then
				otherOpen = true
			end
		end
		run = if otherOpen and key == previous then run + 1 elseif otherOpen then 1 else 0
		previous = key
		levels[key] += 1
		if run > best then
			best, bestKey = run, key
		end
	end
	return best, bestKey
end
local counts, runsLong = {}, {}
local worst, worstKey, worstSeed = 0, "-", 0
for i, r in runs do
	table.insert(counts, #r.registreOrder)
	local n, key = longestRun(r.registreOrder)
	table.insert(runsLong, n)
	if n > worst then
		worst, worstKey, worstSeed = n, key, i - 1
	end
end
table.sort(counts)
local function orderText(order: { string }): string
	local letters = {}
	for _, key in order do
		table.insert(letters, string.sub(key, 1, 1))
	end
	return table.concat(letters)
end
print(
	string.format(
		"registre buys before the boss: seed 0 %d, median %d (min %d, max %d); longest run of one button (another not maxed): %d (%s, seed %d)",
		#r0.registreOrder,
		median(counts),
		counts[1],
		counts[#counts],
		worst,
		worstKey,
		worstSeed
	)
)
print("registre order seed 0: " .. orderText(r0.registreOrder))
if worstSeed ~= 0 then
	print(`registre order seed {worstSeed}: ` .. orderText(runs[worstSeed + 1].registreOrder))
end
-- Registre levels bought per stage of the first pass: from a room's opening
-- to the next room's (the last stage ends at the first fight), and per minute.
local STAGES = { "registre", "den", "caisses", "arbre", "titres" }
local stageLine = {}
local stageCounts: { [string]: { number } } = {}
for _, r in runs do
	for i, room in STAGES do
		local from = r.timeline[room]
		local to = r.timeline[ROOMS[i + 1]]
		local n = 0
		for _, minute in r.registreMinutes do
			if from and to and minute >= from and minute < to then
				n += 1
			end
		end
		stageCounts[room] = stageCounts[room] or {}
		table.insert(stageCounts[room], n)
	end
end
for i, room in STAGES do
	local from = r0.timeline[room] or 0
	local to = r0.timeline[ROOMS[i + 1]] or r0.minutes
	local n = stageCounts[room][1]
	local sorted = table.clone(stageCounts[room])
	table.sort(sorted)
	table.insert(
		stageLine,
		string.format(
			"%s %d (%.1f/min; min over seeds %d)",
			room,
			n,
			n / math.max(to - from, 1e-9),
			sorted[1]
		)
	)
end
print("registre levels per stage, seed 0: " .. table.concat(stageLine, ", "))
local leftLine = {}
for _, key in { "rendement", "frequence", "vitesse" } do
	local least = math.huge
	for _, r in runs do
		local level = if r.bossState then (r.bossState.registre :: any)[key] else 0
		least = math.min(least, (QuaisTuning.Registre :: any)[key].maxLevel - level)
	end
	table.insert(leftLine, string.format("%s %d", key, least))
end
print(
	"registre levels left at the first fight (fewest over seeds): " .. table.concat(leftLine, ", ")
)
local Stairs = QuaisTuning.Stairs
local cuts = {}
for _, room in ROOMS do
	local n = (Stairs.roomSteps :: any)[room]
	table.insert(
		cuts,
		string.format("%s %s", tostring(n), BigNum.format(Pricing.stairCost(n, Stairs.flights)))
	)
end
print(
	string.format(
		"first flight %s; landing steps (door of each floor): %s",
		flight(1, (Stairs.roomSteps :: any).registre),
		table.concat(cuts, ", ")
	)
)
local doors = {}
for _, room in ROOMS do
	table.insert(
		doors,
		string.format("%s %s", room, BigNum.format(BigNum.new((QuaisTuning.Doors :: any)[room])))
	)
end
print("doors: " .. table.concat(doors, ", "))

-- The second life: each seed's run again after one rebirth (rebirths = 1:
-- money income x moneyMultiplier, the boss grown as much), starting from what
-- the rebirth keeps (the chest finds, the titles owned and equipped).
local second = {}
for i, r in runs do
	table.insert(second, QuaisSim.run(POLICY, { seed = i - 1, rebirths = 1, carry = r.carry }))
end
local s0 = second[1]
local opens = {}
for _, room in ROOMS do
	local at = s0.timeline[room]
	table.insert(opens, string.format("%s %s", room, if at then string.format("%.1f", at) else "-"))
end
print(
	string.format(
		"second life (1 rebirth), seed 0: boss at %.1f min, %d fight(s); opens (min): %s",
		s0.minutes,
		s0.bossAttempts,
		table.concat(opens, ", ")
	)
)
local secondMinutes, medianOpens = {}, {}
for _, r in second do
	table.insert(secondMinutes, if r.bossWon then r.minutes else math.huge)
end
for _, room in ROOMS do
	local values = {}
	for _, r in second do
		table.insert(values, r.timeline[room] or math.huge)
	end
	table.insert(medianOpens, string.format("%s %.1f", room, median(values)))
end
table.sort(secondMinutes)
print(
	string.format(
		"second life, seeds 0..9: median %.1f min (min %.1f, max %.1f); median opens (min): %s",
		median(secondMinutes),
		secondMinutes[1],
		secondMinutes[#secondMinutes],
		table.concat(medianOpens, ", ")
	)
)
