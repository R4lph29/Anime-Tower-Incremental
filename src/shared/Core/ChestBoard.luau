--!strict
-- The chest room's two pages (The Smuggler's Chest, rules 10, 101, 117): what
-- each row says, pure, no Roblox service. QuaisView builds the views from it;
-- the pages themselves are ui/chest_pages.py (LootBoard, BonusBoard).
--
--  * The loot page has one row per chest item, at most MAX_LOOT_ROWS (the
--    page's ten rows): its state is "7/30" while it is being found, "MAX" at
--    its cap.
--  * The bonus page keeps only what matters (rule 117): the three totals the
--    items found give, Money/s first, then Luck, then Jetons. No tree lines,
--    no speed line: the tree's plates say what they give.

local ChestBoard = {}

ChestBoard.MAX_LOOT_ROWS = 10

--- The bonus lines, in the order the page shows them (keys of the finds'
--- multipliers, Chests.multipliers).
ChestBoard.BONUS_KEYS = table.freeze({ "money", "luck", "jetons" })

local EPS = 1e-9

local function finite(value: any): number?
	if type(value) ~= "number" or value ~= value or value == math.huge or value == -math.huge then
		return nil
	end
	return value
end

export type LootState = { maxed: boolean, count: number, cap: number }

--- The state of one item: its count clamped to [0, cap] (whole numbers; a
--- broken value counts as nothing) and whether it is at its cap. An item with
--- no cap is never MAX.
function ChestBoard.lootState(count: any, cap: any): LootState
	local c = math.max(0, math.floor((finite(cap) or 0) + EPS))
	local n = math.clamp(math.floor((finite(count) or 0) + EPS), 0, c)
	return { maxed = c > 0 and n >= c, count = n, cap = c }
end

--- The rows a page can show: the first MAX_LOOT_ROWS of `rows`, in order.
function ChestBoard.lootRows<T>(rows: { T }): { T }
	local out: { T } = {}
	for i, row in rows do
		if i > ChestBoard.MAX_LOOT_ROWS then
			break
		end
		out[i] = row
	end
	return out
end

--- 1.5 -> "1.5", 2 -> "2", 1.256 -> "1.26": two decimals at most, no
--- trailing zero. Below 1 (or broken) reads 1: a bonus never lowers.
function ChestBoard.multiplier(value: any): number
	local v = finite(value) or 1
	return if v < 1 then 1 else v
end

function ChestBoard.multText(value: number): string
	local text = string.format("%.2f", ChestBoard.multiplier(value))
	text = string.gsub(text, "0+$", "")
	text = string.gsub(text, "%.$", "")
	return text
end

export type BonusLine = { key: string, value: number, text: string, active: boolean }

--- The bonus page's lines from the finds' multipliers `mult` ({ money,
--- luck, jetons }, any of them missing or broken reads x1): always the three
--- of BONUS_KEYS, in that order; `active` when above x1.
function ChestBoard.bonusLines(mult: any): { BonusLine }
	local m = if type(mult) == "table" then mult else {}
	local out: { BonusLine } = {}
	for _, key in ChestBoard.BONUS_KEYS do
		local v = ChestBoard.multiplier(m[key])
		table.insert(out, {
			key = key,
			value = v,
			text = ChestBoard.multText(v),
			active = v > 1 + EPS,
		})
	end
	return out
end

return table.freeze(ChestBoard)
