-- Fills Workspace.CashLeaderboard with the top Cash players.
-- Uses a global OrderedDataStore when available, otherwise players in this server.
local Players = game:GetService("Players")
local DataStoreService = game:GetService("DataStoreService")
local rows = workspace:WaitForChild("CashLeaderboard"):WaitForChild("Panel"):WaitForChild("Board"):WaitForChild("Rows")

local function setting(name, fallback)
	local value = script:GetAttribute(name)
	return if value == nil then fallback else value
end

local okStore, store = pcall(function() return DataStoreService:GetOrderedDataStore("CashLeaderboard_v1") end)
if not okStore then store = nil end

local NAMES = {"K","M","B","T","Qa","Qi","Sx","Sp","Oc","No","Dc","Ud","Dd","Td","Qad","Qid","Sxd","Spd","Ocd","Nod","Vg","Uvg","Dvg","Tvg","Qavg","Qivg","Sxvg","Spvg","Ocvg","Novg","Tg"}
local function short(n)
	n = math.floor(n)
	if n < 1000 then return tostring(n) end
	local e = math.floor(math.log10(n))
	local k = math.floor(e / 3)
	if k > #NAMES then return string.format("%.2fe%d", n / 10 ^ e, e) end
	local v = n / 10 ^ (3 * k)
	local txt = if v >= 100 then string.format("%d", v) else (string.format("%.1f", v):gsub("%.0$", ""))
	return txt .. NAMES[k]
end

local function format(n) return "$" .. short(n) end

local names = {}
local function nameOf(userId)
	if names[userId] then return names[userId] end
	local player = Players:GetPlayerByUserId(userId)
	local ok, name = pcall(function() return player and player.Name or Players:GetNameFromUserIdAsync(userId) end)
	names[userId] = if ok and name then name else "Player"
	return names[userId]
end

local function cashOf(player)
	local stats = player:FindFirstChild("leaderstats")
	local cash = stats and stats:FindFirstChild("Cash")
	return cash and cash.Value or 0
end

local function refresh()
	local entries
	if store then
		for _, player in Players:GetPlayers() do
			pcall(function() store:SetAsync(player.UserId, math.floor(cashOf(player))) end)
		end
		local ok, pages = pcall(function() return store:GetSortedAsync(false, 10) end)
		if ok then
			entries = {}
			for _, item in pages:GetCurrentPage() do
				table.insert(entries, {UserId = tonumber(item.key), Cash = item.value})
			end
		end
	end
	if not entries then
		entries = {}
		for _, player in Players:GetPlayers() do
			table.insert(entries, {UserId = player.UserId, Cash = cashOf(player)})
		end
		table.sort(entries, function(a, b) return a.Cash > b.Cash end)
	end
	for i = 1, 10 do
		local row = rows:FindFirstChild("Row" .. i)
		local entry = entries[i]
		if row then
			row.Visible = entry ~= nil
			if entry then
				row.PlayerName.Text = nameOf(entry.UserId)
				row.Cash.Text = format(entry.Cash)
			end
		end
	end
end

while true do
	refresh()
	task.wait(setting("RefreshSeconds", 10))
end
