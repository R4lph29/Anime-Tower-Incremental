--!strict
-- [COMMUN] Petites fonctions pures utilisables côté serveur et client.

local Format = {}

local SUFFIXES = { "", "K", "M", "B", "T", "Qa", "Qi", "Sx", "Sp", "Oc", "No", "Dc" }

-- 1234 -> "1.23K", 5600000 -> "5.6M"
function Format.number(value: number): string
	local sign = if value < 0 then "-" else ""
	local n = math.abs(value)
	local index = 1
	while n >= 1000 and index < #SUFFIXES do
		n /= 1000
		index += 1
	end
	if index == 1 then
		return sign .. tostring(math.floor(n))
	end
	local text = string.format("%.2f", n):gsub("%.?0+$", "")
	return sign .. text .. SUFFIXES[index]
end

return Format
