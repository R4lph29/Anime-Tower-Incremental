--!strict
-- The icon of each purchasable button of the room panel.
--
-- First choice, `ASSET_IDS`: an uploaded image per button id (the user's icon
-- pack, to be uploaded later; empty until then, never an invented id). When
-- a button has one, its entry's `assetId` is set and the panel shows an
-- ImageLabel of "rbxassetid://<assetId>".
--
-- Otherwise a placeholder: each id names a kit icon to CLONE at runtime
-- (QuaisUi/Kit.icon), because the kit's menu icons are sprites sharing one
-- image:
--   "money"     the banknote of the kit's money block (UIPack.Root.HUD.Frame.ImageLabel)
--   "Teleport", "Spin", "Inventory"  the icon of that button of UIPack.Root.HUD.Menu
-- `fallback` is the RGB of the plain square drawn when the kit is absent.
-- Pure data (no Roblox type), so tests/QuaisClientLogic.spec.luau checks
-- that every button of QuaisRequests.BUTTONS has an entry.

export type Source = "money" | "Teleport" | "Spin" | "Inventory"

-- `pending`: the name of an icon asked for (ui/icons/requests.md) and not
-- uploaded yet; the old kit sprite does not fit, so nothing is drawn until an
-- asset id is set.
export type Entry = { source: Source, fallback: { number }, assetId: number?, pending: string? }

-- button id -> uploaded image asset id (a whole number), read first
local ASSET_IDS: { [string]: number } = {
	frequence = 116117393660027, -- the stopwatch
	vitesse = 82349409688755, -- the winged shoes
	titresChance = 122269732124682, -- the clover
	titresVitesse = 71236602727224, -- the dice
	valeur = 107690710507648, -- the crate spilling coins (Crate Value)
	apparition = 134647189828183, -- the dropping crate (Spawn)
}

local Icons: { [string]: Entry } = {
	-- registre
	rendement = { source = "money", fallback = { 90, 200, 90 } },
	frequence = { source = "Teleport", fallback = { 80, 160, 230 } },
	vitesse = { source = "Spin", fallback = { 240, 190, 60 } },
	-- caisses
	valeur = { source = "money", fallback = { 90, 200, 90 } },
	apparition = { source = "Teleport", fallback = { 80, 160, 230 } },
	boost = { source = "money", fallback = { 90, 200, 90 } },
	-- titres
	titresChance = { source = "Inventory", fallback = { 200, 110, 230 } },
	titresVitesse = { source = "Teleport", fallback = { 80, 160, 230 } },
}

for id, entry in Icons do
	local assetId = ASSET_IDS[id]
	if type(assetId) == "number" and assetId >= 1 and assetId == math.floor(assetId) then
		entry.assetId = assetId
	end
end

return Icons
