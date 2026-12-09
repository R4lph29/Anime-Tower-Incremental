--!strict
-- Les Quais: the finds of the Smugglers' Den, as the toasts at the bottom
-- right of the screen. Pure: no Roblox, no clock of its own (the caller gives
-- `now`, in seconds).
--
--  * `diff` compares the item counts of a snapshot with the previous ones:
--    every increase is a find, however many arrive in one snapshot. The first
--    snapshot (no previous counts) only learns them: no find of before.
--  * the toast stack: `push` merges a find into the toast of the same item
--    while it still shows (the number adds up, the total is refreshed, the
--    fade restarts), keeps at most MAX_TOASTS (the oldest is dropped), and
--    `step` removes the toasts that are over. `alpha` is the fade.

export type Seen = { count: number, shiny: number }
export type Find = { id: string, n: number, count: number, shiny: boolean }
export type Toast = {
	id: string,
	n: number, -- the number received (summed while the toast shows)
	count: number, -- the total owned now
	shiny: boolean,
	born: number, -- when it was shown or last updated
}
export type Stack = { toasts: { Toast } } -- the oldest first

local QuaisFinds = {}

QuaisFinds.MAX_TOASTS = 9
QuaisFinds.LIFE = 4 -- seconds on screen at full opacity
QuaisFinds.FADE = 0.4 -- seconds of the fade after that

local function whole(value: any): number
	if type(value) == "number" and value == value and value > -math.huge and value < math.huge then
		return math.max(0, math.floor(value + 1e-9))
	end
	return 0
end

-- `shiny` is a count of shinies in the snapshot; a boolean is read as 0 or 1
local function shinyOf(value: any): number
	if value == true then
		return 1
	end
	return whole(value)
end

--- What the items of a snapshot hold: { [id] = { count, shiny } }.
function QuaisFinds.seen(items: any): { [string]: Seen }
	local out: { [string]: Seen } = {}
	if type(items) ~= "table" then
		return out
	end
	for _, item in items do
		if type(item) == "table" and type(item.id) == "string" then
			out[item.id] = { count = whole(item.count), shiny = shinyOf(item.shiny) }
		end
	end
	return out
end

--- The finds between the previous counts (`nil` for the first snapshot) and
--- the `items` of the new snapshot (`den.items`), in item order, and the
--- counts to keep for the next call. An item is a find when its count rose
--- (`n` is the rise) or its shiny appeared; an item not seen before holds 0.
function QuaisFinds.diff(prev: { [string]: Seen }?, items: any): ({ Find }, { [string]: Seen })
	local now = QuaisFinds.seen(items)
	local finds: { Find } = {}
	if prev == nil or type(items) ~= "table" then
		return finds, now
	end
	for _, item in items do
		if type(item) == "table" and type(item.id) == "string" then
			local id = item.id :: string
			local was = prev[id] or { count = 0, shiny = 0 }
			local is = now[id]
			local n = is.count - was.count
			local shiny = is.shiny > was.shiny
			if n > 0 or shiny then
				table.insert(
					finds,
					{ id = id, n = math.max(0, n), count = is.count, shiny = shiny }
				)
			end
		end
	end
	return finds, now
end

--- True when `find` is the first time the item is held (nothing before this
--- find): only then does the loot sound play.
function QuaisFinds.isNew(find: Find): boolean
	return find.count - find.n <= 0
end

function QuaisFinds.newStack(): Stack
	return { toasts = {} }
end

--- Shows `find` at `now`: into the toast of the same item if there is one,
--- else as a new toast, the oldest going when there would be more than
--- MAX_TOASTS. Returns the toast.
function QuaisFinds.push(stack: Stack, find: Find, now: number): Toast
	for _, toast in stack.toasts do
		if toast.id == find.id then
			toast.n += find.n
			toast.count = find.count
			toast.shiny = toast.shiny or find.shiny
			toast.born = now
			return toast
		end
	end
	local toast: Toast =
		{ id = find.id, n = find.n, count = find.count, shiny = find.shiny, born = now }
	table.insert(stack.toasts, toast)
	while #stack.toasts > QuaisFinds.MAX_TOASTS do
		table.remove(stack.toasts, 1)
	end
	return toast
end

--- 1 while the toast lives, then 0..1 over the fade; 0 once it is over.
function QuaisFinds.alpha(toast: Toast, now: number): number
	local age = now - toast.born
	if age <= QuaisFinds.LIFE then
		return 1
	end
	return math.clamp(1 - (age - QuaisFinds.LIFE) / QuaisFinds.FADE, 0, 1)
end

--- Removes the toasts that are over at `now`; returns them.
function QuaisFinds.step(stack: Stack, now: number): { Toast }
	local gone: { Toast } = {}
	for i = #stack.toasts, 1, -1 do
		local toast = stack.toasts[i]
		if now - toast.born >= QuaisFinds.LIFE + QuaisFinds.FADE then
			table.remove(stack.toasts, i)
			table.insert(gone, toast)
		end
	end
	return gone
end

return QuaisFinds
