--!strict
-- The MERCHANT's window (rule 96): the trading-post merchant of zone 2 (rule 9,
-- docs/reference/game-structure.md "Trading post / merchant", references
-- 35-37), whose stock restocks every 5 minutes. Built from the Stud UI kit's
-- shop window (example 01, archetype "product list"): a pink header, a pill on
-- the header seam, a list of the kit's product cards.
--
-- NOT part of zone 1: nothing in the zone 1 HUD opens it, and the window is
-- only built on the first :Open() (zone 2's merchant will call it). The
-- game's Shop button opens the kit's base shop instead (QuaisShopController).
-- The restock timer and the real stock come with zone 2.
--
-- Five of the kit's images are not shared with this experience ("User is not
-- authorized to access Asset" in Play: the pink header texture 108268925256584,
-- the basket 120530633952826, the Robux coin 83084350609799, the rarity panels,
-- the stud tile 140544932962041). Until the user shares or re-uploads them,
-- the window uses the kit's own procedural stand-ins: the "pink" stud header
-- with a tilted shopping bag from the icon library, a rarity-coloured stud
-- panel behind each product icon, and the library's Robux icon.
--
-- The products are PLACEHOLDERS: their purple Robux buttons show a price but
-- are inert. A click plays the kit's refusal feedback and says "Coming soon!".
-- No purchase prompt, no server call.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Knit = require(ReplicatedStorage.Packages.Knit)
local QuaisText = require(ReplicatedStorage.Shared.Config.QuaisText)
local Stud = require(script.Parent.Parent.QuaisUi.Stud)

local S = QuaisText.ui.merchant
local UI = Stud.UI
local Motion = Stud.Motion

-- placeholders: name, rarity, description, Robux price shown, icon path
local PRODUCTS = {
	{
		"Double Money",
		"Legendary",
		"Every money income\nx2, for good.",
		199,
		"Currency/Cash/Green Cash 1st Outline",
	},
	{
		"Lucky Charm",
		"Epic",
		"Title rolls and chests\nget x1.5 luck.",
		149,
		"Nature/Clover/Clover 1st Outline",
	},
	{
		"Crate Magnet",
		"Rare",
		"Pick up crates from\nmuch further away.",
		99,
		"Item/Magnet/Magnet 1st Outline",
	},
	{
		"Golden Hammer",
		"Mythic",
		"Chest hits come\ntwice as fast.",
		249,
		"Item/Hammer/Hammer 1st Outline",
	},
	{
		"Jeton Crate",
		"Uncommon",
		"A crate of jetons\nfor the pier.",
		49,
		"Item/Box/Golden Box 1st Outline",
	},
}

local QuaisMerchantController = Knit.CreateController({
	Name = "QuaisMerchantController",
})

local menu: Stud.Menu? = nil

local function build(): Stud.Menu
	local quais = Knit.GetController("QuaisController")
	local trove = quais.Trove

	local m = Stud.menu("MenuMarchand", 12, {
		Size = Vector2.new(662, 448),
		Title = S.title,
		Header = "pink", -- the kit's shop header colour, drawn (its texture is not shared)
		Icon = Stud.icon("Main/Shopping Bag/Red Shopping Bag 1st Outline"),
	})
	trove:Add(m.gui)
	local win = m.win

	-- the header sticker sways like the kit's shop basket
	if win.Icone then
		Motion.Sway(win.Icone, 3, 1.6)
	end
	UI.Pill(win.Fenetre, S.pill, {
		Width = 260,
		Height = 30,
		Position = UDim2.new(0.5, 0, 0, win.HeaderHeight),
		ZIndex = 20,
	})

	local list = UI.ScrollList(win.Corps, {
		Size = UDim2.fromOffset(648, 358),
		Position = UDim2.fromOffset(4, 4),
		Padding = 9,
		PadTop = 18,
		PadLeft = 13,
	})
	for i, p in PRODUCTS do
		local card = UI.ProductCard(list, {
			Name = `Carte_{i}`,
			LayoutOrder = i,
			Title = p[1],
			Rarity = p[2],
			Description = p[3],
			Stock = S.stock,
			Robux = p[4],
			Icon = Stud.icon(p[5]),
			Product = `Produit_{i}`,
		})
		-- the rarity panel image is not shared: a stud panel of the rarity's colours
		local panel = card:FindFirstChild("Panneau")
		if panel and panel:IsA("GuiObject") then
			local rarity = UI.Rarities[p[2]] or UI.Rarities.Common
			UI.StudPanel(card, {
				Name = "PanneauRarete",
				Size = panel.Size,
				Position = panel.Position,
				Gradient = rarity.tab.fond,
				ZIndex = 3,
			})
			panel:Destroy()
		end
		local coin = card:FindFirstChild("Piece", true)
		if coin and coin:IsA("ImageLabel") then
			coin.Image = UI.Assets.RobuxIcon
		end
		-- the Robux button alone sits where the cash button goes (no cash price)
		local robux = card:FindFirstChild("AchatRobux")
		if robux and robux:IsA("GuiButton") then
			robux.Position = UDim2.fromOffset(617 - 85, 168 - 34)
			Stud.bind(robux, m, function()
				Motion.Play(m.sounds, "Refus")
				Motion.Shake(robux)
				Motion.Float(robux, S.soon, UI.Colors.FloatWarn)
				quais:ShowToast(S.soon)
			end)
		end
	end
	return m
end

--- Opens or closes the merchant's window (built on the first call).
function QuaisMerchantController:Toggle()
	if menu == nil then
		menu = build()
	end
	local m = menu :: Stud.Menu
	m.motion.Toggle()
end

return QuaisMerchantController
