--!strict
-- The CARAVAN BAZAAR's window (rule 96): zone 2's merchant (landing 132),
-- whose stock restocks every 5 minutes (Zone2Tuning.Merchant). Built from the
-- Stud UI kit's shop window (example 01, archetype "product list"): a pink
-- header, the restock countdown in a pill on the header seam, a list of the
-- kit's product cards, one per item: name, rarity, what a level gives, level,
-- and a green cash button with its price (grey when the money does not pay
-- it, "Out of stock" or MAX). A click sends BuyBazaar(id); the server checks
-- the room, the stock and the money.
--
-- It opens from the server's "Trade" prompts (Workspace.Quais.Bazaar,
-- Trade_merchant and Trade_<id>, attribute `Bazaar`), never from the HUD. A
-- sign over QuaisWorld.zone2Spot("countdown") shows the countdown in the room.
--
-- Five of the kit's images are not shared with this experience (the pink
-- header texture, the basket, the Robux coin, the rarity panels, the stud
-- tile): the window uses the kit's procedural stand-ins.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Knit = require(ReplicatedStorage.Packages.Knit)
local QuaisText = require(ReplicatedStorage.Shared.Config.QuaisText)
local QuaisWorld = require(ReplicatedStorage.Shared.Core.QuaisWorld)
local Zone2View = require(ReplicatedStorage.Shared.Core.Zone2View)
local Stud = require(script.Parent.Parent.QuaisUi.Stud)

local B = QuaisText.zone2.bazaar
local UI = Stud.UI
local Motion = Stud.Motion

local WAIT = 30 -- seconds to wait for the server's bazaar
local SIGN_HEIGHT = 3 -- studs over the countdown spot
local SIGN_DISTANCE = 90
local ICONS: { [string]: string } = {
	fortune = "Currency/Coin/Golden Coin 1st Outline",
	poussiere = "Currency/Diamond/Golden Diamond 1st Outline",
	flair = "Main/Magnifying Glass/Magnifying Glass 1st Outline",
	vent = "Nature/Cloud/Cloud 1st Outline",
	mirage = "Main/Star/Purple Star 1st Outline",
	oasis = "Item/Potion/Blue Potion 1st Outline",
}

local QuaisMerchantController = Knit.CreateController({
	Name = "QuaisMerchantController",
})

type Card = { id: string, frame: Frame, level: TextLabel, button: GuiButton }

type Window = { menu: Stud.Menu, pill: any, list: ScrollingFrame, cards: { Card } }

local window: Window? = nil
local quais: any = nil

local function icon(path: string?): string
	if path == nil then
		return ""
	end
	local ok, id = pcall(Stud.icon, path)
	return if ok and type(id) == "string" then id else ""
end

local function pillText(pill: any): TextLabel?
	local label = pill:FindFirstChild("Texte", true)
	return if label and label:IsA("TextLabel") then label else nil
end

local function build(): Window
	local trove = quais.Trove
	local view = Zone2View.bazaar(quais:GetSnapshot())

	local m = Stud.menu("MenuMarchand", 12, {
		Size = Vector2.new(662, 448),
		Title = B.title,
		Header = "pink", -- the kit's shop header colour, drawn (its texture is not shared)
		Icon = Stud.icon("Main/Shopping Bag/Red Shopping Bag 1st Outline"),
	})
	trove:Add(m.gui)
	local win = m.win

	-- the header sticker sways like the kit's shop basket
	if win.Icone then
		Motion.Sway(win.Icone, 3, 1.6)
	end
	local pill = UI.Pill(win.Fenetre, view.restock, {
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
	local cards: { Card } = {}
	for i, c in view.cards do
		local frame = UI.ProductCard(list, {
			Name = `Carte_{c.id}`,
			LayoutOrder = i,
			Title = c.name,
			Rarity = c.rarity,
			Description = c.effect,
			Stock = c.level,
			Price = c.price,
			Icon = icon(ICONS[c.id]),
			Product = c.id,
		})
		-- the rarity panel image is not shared: a stud panel of the rarity's colours
		local panel = frame:FindFirstChild("Panneau")
		if panel and panel:IsA("GuiObject") then
			local rarity = UI.Rarities[c.rarity] or UI.Rarities.Common
			UI.StudPanel(frame, {
				Name = "PanneauRarete",
				Size = panel.Size,
				Position = panel.Position,
				Gradient = rarity.tab.fond,
				ZIndex = 3,
			})
			panel:Destroy()
		end
		local level = frame:FindFirstChild("Stock")
		local button = frame:FindFirstChild("AchatArgent")
		assert(level and level:IsA("TextLabel"), "the kit's ProductCard has no Stock")
		assert(button and button:IsA("GuiButton"), "the kit's ProductCard has no AchatArgent")
		local id = c.id
		Stud.bind(button, m, function()
			quais:Request(`BuyBazaar:{id}`, nil, "BuyBazaar", id)
		end)
		table.insert(cards, { id = id, frame = frame, level = level, button = button })
	end
	return { menu = m, pill = pill, list = list, cards = cards }
end

local function render(snap: any)
	local w = window
	if w == nil then
		return
	end
	local view = Zone2View.bazaar(snap)
	local label = pillText(w.pill)
	if label then
		label.Text = view.restock
	end
	for i, card in w.cards do
		local c = view.cards[i]
		if c == nil or c.id ~= card.id then
			continue
		end
		card.level.Text = c.level
		UI.SetButtonText(card.button, c.price)
		UI.Recolor(card.button, if c.state == "buy" then "cash" else "gray")
		UI.SetDisabled(card.button, c.state ~= "buy")
	end
end

-- brings item `id`'s card into view (the prompt of its stall was used)
local function focus(id: string)
	local w = window
	if w == nil or id == "" then
		return
	end
	for _, card in w.cards do
		if card.id == id then
			local y = card.frame.AbsolutePosition.Y
				- w.list.AbsolutePosition.Y
				+ w.list.CanvasPosition.Y
			w.list.CanvasPosition = Vector2.new(0, math.max(0, y - 18))
		end
	end
end

--- Opens the bazaar's window (built on the first call), on item `id` if one
--- is given.
function QuaisMerchantController:Open(id: string?)
	if window == nil then
		window = build()
		render(quais:GetSnapshot())
	end
	local w = window :: Window
	w.menu.motion.Open()
	focus(id or "")
end

--- Opens or closes the bazaar's window.
function QuaisMerchantController:Toggle()
	if window == nil then
		self:Open()
		return
	end
	(window :: Window).menu.motion.Toggle()
end

-- the countdown sign over zone2Spot("countdown"), drawn by this client
local function buildSign(trove: any): TextLabel?
	local spot = QuaisWorld.zone2Spot("countdown")
	if spot == nil then
		return nil
	end
	local anchor = Instance.new("Part")
	anchor.Name = "QuaisBazaarCountdown"
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.Transparency = 1
	anchor.Size = Vector3.new(1, 1, 1)
	anchor.CFrame = CFrame.new(spot.x, spot.y + SIGN_HEIGHT, spot.z)
	anchor.Parent = Workspace
	trove:Add(anchor)
	local gui = Instance.new("BillboardGui")
	gui.Name = "Compte"
	gui.Adornee = anchor
	gui.Size = UDim2.fromOffset(320, 60)
	gui.LightInfluence = 0
	gui.MaxDistance = SIGN_DISTANCE
	gui.ResetOnSpawn = false
	gui.Parent = anchor
	return UI.Text(gui, "", {
		Name = "Texte",
		Size = UDim2.new(1, 0, 1, 0),
		Position = UDim2.new(0.5, 0, 0.5, 0),
		Max = 34,
		Thickness = 3,
	})
end

function QuaisMerchantController:KnitStart()
	quais = Knit.GetController("QuaisController")
	local trove = quais.Trove
	local stopped = false
	trove:Add(function()
		stopped = true
	end)

	local sign = buildSign(trove)
	local function renderAll(snap: any)
		render(snap)
		if sign then
			sign.Text = Zone2View.bazaar(snap).restockSign
		end
	end
	renderAll(quais:GetSnapshot())
	trove:Connect(quais.Changed, renderAll)

	-- the server's "Trade" prompts open the window on their item
	task.spawn(function()
		local quaisFolder = Workspace:WaitForChild("Quais", WAIT)
		local bazaar = if quaisFolder then quaisFolder:WaitForChild("Bazaar", WAIT) else nil
		if bazaar == nil or stopped then
			return
		end
		local function hook(item: Instance)
			if not item:IsA("ProximityPrompt") then
				return
			end
			local holder = item.Parent
			local id = if holder then holder:GetAttribute("Bazaar") else nil
			item.ActionText = B.trade
			trove:Connect(item.Triggered, function()
				self:Open(if type(id) == "string" then id else nil)
			end)
		end
		for _, item in bazaar:GetDescendants() do
			hook(item)
		end
		trove:Connect(bazaar.DescendantAdded, hook)
	end)
end

return QuaisMerchantController
