--!strict
-- The icon of each purchasable button of the room panel. Placeholders until
-- the user supplies real art: each id names a kit icon to CLONE at runtime
-- (QuaisUi/Kit.icon), never an asset id, because the kit's menu icons are
-- sprites sharing one image:
--   "money"     the banknote of the kit's money block (UIPack.Root.HUD.Frame.ImageLabel)
--   "Teleport", "Spin", "Inventory"  the icon of that button of UIPack.Root.HUD.Menu
-- `fallback` is the RGB of the plain square drawn when the kit is absent.
-- Pure data (no Roblox type), so tests/QuaisClientLogic.spec.luau checks
-- that every button of QuaisRequests.BUTTONS has an entry.

export type Source = "money" | "Teleport" | "Spin" | "Inventory"

export type Entry = { source: Source, fallback: { number } }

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

return Icons
