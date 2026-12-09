--!strict
-- The little logic of the Quais client that is not "map a view table to GUI
-- objects": the Ready() retry delays, the keyed-list diff that decides which
-- GUI rows to add or remove, the pending-request guard, the expected level of
-- a Buy click, which rows get a button (and which text and colour the wide
-- button of a panel column shows), and the sanitised crate and attack
-- lists of the world. Pure, no Roblox service, no engine type; tested in
-- tests/QuaisClientLogic.spec.luau. It decides no rule of the game: states,
-- texts and `canBuy` come from QuaisView, the server decides everything.
-- selene: allow(incorrect_standard_library_use)
local QuaisText = require("../Config/QuaisText")

export type Key = string | number

export type Diff = {
	same: boolean, -- the same keys in the same order
	added: { Key }, -- keys of `new` not in `old`, in `new` order
	removed: { Key }, -- keys of `old` not in `new`, in `old` order
}

-- A set of the requests waiting for their answer.
export type Pending = { [Key]: boolean }

export type RowControl = {
	button: boolean, -- draw a buy button
	enabled: boolean, -- the button can be clicked
	text: string, -- the button's text, or the state shown instead of a button
}

export type ColorKey = "button" | "maxed" | "disabled"

export type ButtonLook = {
	text: string, -- the text of the column's wide button
	enabled: boolean, -- the button can be clicked
	colorKey: ColorKey, -- "button": the green Gui theme, else the grey one
}

export type Crate = { id: number, golden: boolean, x: number, y: number, z: number }

export type Attack = {
	id: number,
	shape: "circle" | "rect",
	x: number,
	z: number,
	radius: number, -- circle only (0 for a rect)
	sizeX: number, -- rect only (0 for a circle)
	sizeZ: number,
	yaw: number,
}

export type BossPose = {
	x: number,
	z: number,
	toX: number, -- the end of the saw's dash, the jump's landing spot (else x, z)
	toZ: number,
	dirX: number,
	dirZ: number,
	clip: string,
	clipTime: number,
	hidden: boolean,
}

local RETRY_FIRST = 2 -- seconds before the first retry of Ready()
local RETRY_MAX = 10 -- seconds, the longest wait between two tries

local QuaisClientLogic = {}

QuaisClientLogic.RETRY_FIRST = RETRY_FIRST
QuaisClientLogic.RETRY_MAX = RETRY_MAX

local function isFinite(value: any): boolean
	return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

local function isKey(value: any): boolean
	return type(value) == "string" or isFinite(value)
end

--- How long to wait before try number `attempt + 1` of Ready(), after try
--- `attempt` (1, 2, ...) failed or timed out: 2 s, 4 s, 8 s, then 10 s.
function QuaisClientLogic.retryDelay(attempt: any): number
	local n = if isFinite(attempt) then math.max(1, math.floor(attempt)) else 1
	if n > 8 then
		return RETRY_MAX
	end
	return math.min(RETRY_MAX, RETRY_FIRST * 2 ^ (n - 1))
end

--- The keys of a list: `list[i][field]`, skipping entries that are not
--- tables, keys that are neither a string nor a finite number, and repeats.
function QuaisClientLogic.keys(list: any, field: string): { Key }
	local out: { Key } = {}
	local seen: { [Key]: boolean } = {}
	if type(list) ~= "table" then
		return out
	end
	for _, entry in list do
		if type(entry) == "table" then
			local key = entry[field]
			if isKey(key) and not seen[key] then
				seen[key] = true
				table.insert(out, key)
			end
		end
	end
	return out
end

--- What changes between the keys drawn (`old`) and the keys to draw (`new`).
function QuaisClientLogic.diff(old: { Key }, new: { Key }): Diff
	local oldSet: { [Key]: boolean } = {}
	local newSet: { [Key]: boolean } = {}
	for _, key in old do
		oldSet[key] = true
	end
	for _, key in new do
		newSet[key] = true
	end
	local same = #old == #new
	if same then
		for i, key in old do
			if new[i] ~= key then
				same = false
				break
			end
		end
	end
	local added: { Key } = {}
	for _, key in new do
		if not oldSet[key] then
			table.insert(added, key)
		end
	end
	local removed: { Key } = {}
	for _, key in old do
		if not newSet[key] then
			table.insert(removed, key)
		end
	end
	return { same = same, added = added, removed = removed }
end

--- Marks `key` as waiting for its answer; false (and nothing changes) when
--- it already is: the click must be ignored.
function QuaisClientLogic.tryStart(pending: Pending, key: Key): boolean
	if pending[key] then
		return false
	end
	pending[key] = true
	return true
end

--- The answer of `key` came back (or failed): it can be asked again.
function QuaisClientLogic.finish(pending: Pending, key: Key)
	pending[key] = nil
end

--- The `expectedLevel` of a Buy click on `buttonId`: the snapshot's level of
--- that button plus one. Nil when the snapshot has no sound whole level.
function QuaisClientLogic.expectedLevel(snap: any, buttonId: any): number?
	if type(snap) ~= "table" or type(snap.buttons) ~= "table" or type(buttonId) ~= "string" then
		return nil
	end
	local button = snap.buttons[buttonId]
	if type(button) ~= "table" then
		return nil
	end
	local level = button.level
	if not isFinite(level) or level < 0 or level ~= math.floor(level) then
		return nil
	end
	return level + 1
end

--- How a panel row (QuaisView.Row) is drawn: only rows of kind "button" get
--- a buy button, enabled from `canBuy`; "node" and "info" rows never get one
--- (tree nodes are bought by walking onto their tile), they show their state.
function QuaisClientLogic.rowControl(row: any): RowControl
	local state = if type(row) == "table" then row.state else nil
	local text = (QuaisText.states :: any)[state]
	if type(text) ~= "string" then
		text = ""
	end
	if type(row) == "table" and row.kind == "button" then
		return { button = true, enabled = row.canBuy == true, text = text }
	end
	return { button = false, enabled = false, text = text }
end

--- The price of a row as written on its column ("51M argent"), "" when none.
function QuaisClientLogic.priceText(row: any): string
	if type(row) ~= "table" or type(row.price) ~= "string" then
		return ""
	end
	local currency = if type(row.currency) == "string" then row.currency else ""
	local text = string.format(QuaisText.ui.price, row.price, currency)
	text = string.gsub(text, "^%s+", "")
	text = string.gsub(text, "%s+$", "")
	return text
end

--- The small "MAX" button beside the price button of a purchasable column:
--- lit while the price button can buy (canBuy), grey otherwise.
function QuaisClientLogic.buyMaxButton(row: any): ButtonLook
	if type(row) == "table" and row.state == "buy" and row.canBuy == true then
		return { text = QuaisText.ui.buyMax, enabled = true, colorKey = "button" }
	end
	return { text = QuaisText.ui.buyMax, enabled = false, colorKey = "disabled" }
end

--- The gold "Maximum" button of a purchasable column: lit while canBuy.
function QuaisClientLogic.maximumButton(row: any): ButtonLook
	if type(row) == "table" and row.state == "buy" and row.canBuy == true then
		return { text = QuaisText.ui.maximum, enabled = true, colorKey = "button" }
	end
	return { text = QuaisText.ui.maximum, enabled = false, colorKey = "disabled" }
end

--- The wide button at the bottom of a purchasable column of the room panel
--- (a row of kind "button"): "AU MAXIMUM" in grey at the max level, the
--- price in green while `canBuy`, otherwise the state ("Pas assez",
--- "Verrouillé") in grey. `colorKey` picks the button's look: "button" is
--- the green Gui theme, "maxed" and "disabled" the grey one.
function QuaisClientLogic.buyButton(row: any): ButtonLook
	if type(row) ~= "table" then
		return { text = "", enabled = false, colorKey = "disabled" }
	end
	if row.state == "maxed" then
		return { text = QuaisText.ui.maxed, enabled = false, colorKey = "maxed" }
	end
	local function priceText(): string
		local price = if type(row.price) == "string" then row.price else ""
		local currency = if type(row.currency) == "string" then row.currency else ""
		local text = string.format(QuaisText.ui.price, price, currency)
		text = string.gsub(text, "^%s+", "")
		text = string.gsub(text, "%s+$", "")
		return text
	end
	if row.state == "buy" and row.canBuy == true then
		return { text = priceText(), enabled = true, colorKey = "button" }
	end
	if row.state == "poor" then
		-- the price stays readable on the grey button: the player sees what
		-- the next level costs before having the money
		local text = priceText()
		if text == "" then
			text = QuaisText.states.poor
		end
		return { text = text, enabled = false, colorKey = "disabled" }
	end
	local text = (QuaisText.states :: any)[row.state]
	if type(text) ~= "string" or row.state == "buy" or row.state == "info" then
		-- "buy" without canBuy is a broken row: never a green button
		text = ""
	end
	return { text = text, enabled = false, colorKey = "disabled" }
end

--- The rows of a panel split in two, order kept: the purchasable ones drawn
--- as columns (rowControl(row).button) and the others drawn as plain lines.
function QuaisClientLogic.splitRows(rows: any): { columns: { any }, lines: { any } }
	local columns, lines = {}, {}
	if type(rows) ~= "table" then
		return { columns = columns, lines = lines }
	end
	for _, row in rows do
		if type(row) == "table" then
			if QuaisClientLogic.rowControl(row).button then
				table.insert(columns, row)
			else
				table.insert(lines, row)
			end
		end
	end
	return { columns = columns, lines = lines }
end

--- Whether any teleport entry carries the red "!".
function QuaisClientLogic.anyAlert(entries: any): boolean
	if type(entries) ~= "table" then
		return false
	end
	for _, entry in entries do
		if type(entry) == "table" and entry.alert == true then
			return true
		end
	end
	return false
end

--- The crates of `snap.world.crates` that can be drawn: a whole id >= 1 and a
--- finite position; a repeated id keeps its first entry.
function QuaisClientLogic.crates(snap: any): { Crate }
	local out: { Crate } = {}
	local world = if type(snap) == "table" then snap.world else nil
	local list = if type(world) == "table" then world.crates else nil
	if type(list) ~= "table" then
		return out
	end
	local seen: { [number]: boolean } = {}
	for _, c in list do
		if
			type(c) == "table"
			and isFinite(c.id)
			and c.id >= 1
			and c.id == math.floor(c.id)
			and not seen[c.id]
			and isFinite(c.x)
			and isFinite(c.y)
			and isFinite(c.z)
		then
			seen[c.id] = true
			table.insert(out, { id = c.id, golden = c.golden == true, x = c.x, y = c.y, z = c.z })
		end
	end
	return out
end

--- Ronce as `snap.world.boss` gives him, nil out of a fight or when broken:
--- where he stands on the boss floor, the unit vector he faces, the clip of
--- his model ("marche", "arret" or a pattern) and the seconds into it, and
--- whether he is up in the air (not to be drawn).
function QuaisClientLogic.boss(snap: any): BossPose?
	local world = if type(snap) == "table" then snap.world else nil
	local b = if type(world) == "table" then world.boss else nil
	if type(b) ~= "table" or not isFinite(b.x) or not isFinite(b.z) then
		return nil
	end
	local dx = if isFinite(b.dirX) then b.dirX else 1
	local dz = if isFinite(b.dirZ) then b.dirZ else 0
	local len = math.sqrt(dx * dx + dz * dz)
	if len < 1e-6 then
		dx, dz, len = 1, 0, 1
	end
	return {
		x = b.x,
		z = b.z,
		toX = if isFinite(b.toX) then b.toX else b.x,
		toZ = if isFinite(b.toZ) then b.toZ else b.z,
		dirX = dx / len,
		dirZ = dz / len,
		clip = if type(b.clip) == "string" then b.clip else "arret",
		clipTime = if isFinite(b.clipTime) then math.max(0, b.clipTime) else 0,
		hidden = b.hidden == true,
	}
end

--- The boss attacks of `snap.world.attacks` that can be drawn: a circle with
--- a positive radius or a rect with positive sizes, at a finite spot; a
--- repeated id keeps its first entry.
function QuaisClientLogic.attacks(snap: any): { Attack }
	local out: { Attack } = {}
	local world = if type(snap) == "table" then snap.world else nil
	local list = if type(world) == "table" then world.attacks else nil
	if type(list) ~= "table" then
		return out
	end
	local seen: { [number]: boolean } = {}
	for _, a in list do
		if
			type(a) ~= "table"
			or not isFinite(a.id)
			or seen[a.id]
			or not isFinite(a.x)
			or not isFinite(a.z)
		then
			continue
		end
		if a.shape == "circle" and isFinite(a.radius) and a.radius > 0 then
			seen[a.id] = true
			table.insert(out, {
				id = a.id,
				shape = "circle",
				x = a.x,
				z = a.z,
				radius = a.radius,
				sizeX = 0,
				sizeZ = 0,
				yaw = 0,
			})
		elseif
			a.shape == "rect"
			and isFinite(a.sizeX)
			and a.sizeX > 0
			and isFinite(a.sizeZ)
			and a.sizeZ > 0
		then
			seen[a.id] = true
			table.insert(out, {
				id = a.id,
				shape = "rect",
				x = a.x,
				z = a.z,
				radius = 0,
				sizeX = a.sizeX,
				sizeZ = a.sizeZ,
				yaw = if isFinite(a.yaw) then a.yaw else 0,
			})
		end
	end
	return out
end

return QuaisClientLogic
