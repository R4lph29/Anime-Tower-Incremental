--!strict
-- Les Quais, client: the money HUD, against the right edge, always visible.
-- Its look is the screen MoneyHud built by the roblox-ui skill
-- (ui/MoneyHud.json -> QuaisUi/Screens/MoneyHud.model.json, mounted by
-- QuaisUi/Screen): the green money bar with the game's note sticking out of
-- its left end and the amount on its right, the "+X/s" pill hanging on its
-- bottom edge and, under them, the jetons pill (only when QuaisView.hud gives
-- jetons: inside the zone, once the Caisses are unlocked). Money (rule 69): the
-- banknote, the amount and the money per second are ONE group (MoneyGroup):
-- each money gain bounces the three together (batched over POP_WINDOW seconds,
-- so passive income does not spam), with no "+amount" float by it (rule 77:
-- the "+X/s" pill already says how much comes in). The jetons
-- counter is separate: it has its own bounce and "+amount" float, played each
-- time a crate is collected (:CrateCollected(), from QuaisWorldController).
-- This controller only writes the labels the screen ships as
-- "<unbound>": Amount, Rate and JetonsText. The buttons that open the
-- windows are the left menu (QuaisMenuController).
--
-- Rule 97: the whole block (money, "+X/s", jetons) sits in a dock with a
-- small white triangle on its left; a click slides the block off the right
-- edge (only the triangle stays), a second click brings it back
-- (QuaisUi/Drawer). The bounce and the pops keep playing inside the dock.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Knit = require(ReplicatedStorage.Packages.Knit)
local QuaisView = require(ReplicatedStorage.Shared.Core.QuaisView)
local QuaisText = require(ReplicatedStorage.Shared.Config.QuaisText)
local Gui = require(script.Parent.Parent.QuaisUi.Gui)
local Screen = require(script.Parent.Parent.QuaisUi.Screen)
local Motion = require(script.Parent.Parent.QuaisUi.Motion)
local Drawer = require(script.Parent.Parent.QuaisUi.Drawer)
local GainPop = require(ReplicatedStorage.Shared.Core.GainPop)
local BigNum = require(ReplicatedStorage.Shared.Core.BigNum)
local Zone2View = require(ReplicatedStorage.Shared.Core.Zone2View)
local Stud = require(script.Parent.Parent.QuaisUi.Stud)

local T = QuaisText.ui

-- the image of the money icon (the banknote): ONE constant, so that the asset
-- can be swapped for the banknote with the owner's logo once it is uploaded
local MONEY_ICON = if Gui.MONEY_ASSET then `rbxassetid://{Gui.MONEY_ASSET}` else ""
-- the money gains are shown together every this many seconds
local POP_WINDOW = 0.5
-- the colour of the jetons' "+amount" pop, gold
local JETON_POP = Color3.fromRGB(255, 210, 90)
-- zone 2's relics pill (under the jetons pill): a copy of it, sand-gold outline
local RELIC_ICON = "Currency/Crystal/Crystal Yellow Outline"
local RELIC_STROKE = Color3.fromRGB(120, 78, 20)
local RELIC_GAP = 6 -- px under the jetons pill

local QuaisHudController = Knit.CreateController({
	Name = "QuaisHudController",
})

function QuaisHudController:KnitStart()
	local quais = Knit.GetController("QuaisController")
	local trove = quais.Trove

	local screen = Screen.mount("MoneyHud", trove)
	local hud = if screen then screen:FindFirstChild("Hud", true) else nil
	if hud == nil or not hud:IsA("GuiObject") then
		warn("[Quais] the money HUD is missing")
		return
	end
	-- the drawer's dock: the block on the right, the triangle on its left,
	-- where the screen placed the block
	local hudFrame = hud :: GuiObject
	local GAP = 16 -- the triangle to the block; also the clearance once slid out (the strokes and the bounce reach past the block)
	local blockWidth = hudFrame.Size.X.Offset
	local home = hudFrame.Position
	local dock: Frame = Gui.make("Frame", {
		Name = "MoneyDock",
		BackgroundTransparency = 1,
		AnchorPoint = hudFrame.AnchorPoint,
		Size = UDim2.fromOffset(blockWidth + GAP + Drawer.TRIANGLE.X, hudFrame.Size.Y.Offset),
	}, hudFrame.Parent)
	hudFrame.AnchorPoint = Vector2.new(1, 0)
	hudFrame.Position = UDim2.fromScale(1, 0)
	hudFrame.Parent = dock
	local triangle = Drawer.triangle(dock, {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.fromOffset(0, 25), -- level with the money bar
	})
	Drawer.attach(
		dock,
		triangle,
		home,
		-- closed: the block past the right edge, the triangle against it
		home + UDim2.fromOffset(blockWidth + GAP, 0),
		"right"
	)

	local function find(name: string): Instance
		local found = (hud :: GuiObject):FindFirstChild(name, true)
		assert(found, `MoneyHud has no {name}`)
		return found
	end
	local amount = find("Amount") :: TextLabel
	local rate = find("Rate") :: TextLabel
	local jetonsText = find("JetonsText") :: TextLabel
	local jetons = find("Jetons") :: GuiObject
	local moneyBar = find("Money") :: GuiObject

	-- zone 2's relics (Zone2View.relics): a copy of the jetons pill under it,
	-- its icon a yellow crystal; shown once zone 2 opens
	local relics = jetons:Clone()
	relics.Name = "Relics"
	relics.Position = jetons.Position + UDim2.fromOffset(0, jetons.Size.Y.Offset + RELIC_GAP)
	relics.Visible = false
	relics.Parent = jetons.Parent
	local relicsText = relics:FindFirstChild("JetonsText", true) :: TextLabel
	relicsText.Name = "RelicsText"
	local relicIcon = relics:FindFirstChild("JetonIcon", true)
	if relicIcon and relicIcon:IsA("ImageLabel") then
		relicIcon.Name = "RelicIcon"
		relicIcon.Image = Stud.icon(RELIC_ICON)
	end
	-- the face keeps the jetons pill's dark glass (the gold text reads on it);
	-- only its outline turns sand-gold
	local relicFace = relics:FindFirstChild("Face")
	local relicStroke = if relicFace then relicFace:FindFirstChildOfClass("UIStroke") else nil
	if relicStroke then
		relicStroke.Color = RELIC_STROKE
	end

	-- The money group (rule 69): the banknote, the amount and the per second
	-- pill move together under one wrapper, which bounces on each gain.
	local note = find("Note") :: ImageLabel
	local rateBox = find("PerSecond") :: GuiObject
	note.Image = MONEY_ICON
	note.Visible = MONEY_ICON ~= ""
	local group: Frame = Gui.make("Frame", {
		Name = "MoneyGroup",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 1),
	}, hud)
	for _, part in { moneyBar, note, rateBox } do
		part.Parent = group
	end

	-- one float "+amount" by a counter, left of it (the HUD hugs the right edge)
	local function floatBy(anchor: GuiObject, text: string, color: Color3)
		local at = anchor.Position
		Motion.float(
			hud :: GuiObject,
			text,
			color,
			UDim2.new(
				at.X.Scale,
				at.X.Offset - anchor.Size.X.Offset - 6,
				at.Y.Scale,
				at.Y.Offset + anchor.Size.Y.Offset / 2
			),
			Vector2.new(1, 0.5)
		)
	end

	local moneyPop = GainPop.new()
	local moneyScheduled = false
	local function showMoney()
		-- the bounce only: no "+amount" float by the banknote (rule 77)
		if GainPop.take(moneyPop, os.clock(), POP_WINDOW) then
			Gui.proc(group, 1.1)
		end
	end
	local function feedMoney(value: any)
		GainPop.feed(moneyPop, value, os.clock())
		if GainPop.waiting(moneyPop) and not moneyScheduled then
			moneyScheduled = true
			trove:Add(task.delay(GainPop.due(moneyPop, os.clock(), POP_WINDOW) + 0.02, function()
				moneyScheduled = false
				showMoney()
			end))
		end
	end

	-- the jetons: a bounce at once when a crate is collected, and the float of
	-- what the next snapshot shows as gained
	local jetonsPrev: any = nil
	local jetonsArmed = false
	local api: any = QuaisHudController
	api.CrateCollected = function(_self: any)
		jetonsArmed = true
		if jetons.Visible then
			Gui.proc(jetons, 1.18)
		end
	end
	local function feedJetons(value: any)
		local prev = jetonsPrev
		jetonsPrev = value
		if jetonsArmed and prev ~= nil and BigNum.cmp(value, prev) > 0 then
			jetonsArmed = false
			floatBy(jetons, `+{BigNum.format(BigNum.sub(value, prev))}`, JETON_POP)
			Gui.proc(jetons, 1.18)
		end
	end

	-- the small rebirth line, top centre, only once a rebirth is done
	local rebirthLine = Gui.label(quais.Root, {
		Name = "RebirthLine",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 8),
		Size = UDim2.fromOffset(320, 24),
		TextSize = 16,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextWrapped = false,
		TextColor3 = Gui.colors.gold,
		Visible = false,
	})
	Gui.textStroke(rebirthLine, 3)

	local function render(snap: any)
		local view = QuaisView.hud(snap)
		local amounts = QuaisView.amounts(snap)
		feedMoney(amounts.money)
		feedJetons(amounts.jetons)
		if view.rebirth then
			Gui.setText(rebirthLine, view.rebirth)
		end
		Gui.setVisible(rebirthLine, view.rebirth ~= nil)
		Gui.setText(amount, view.money)
		Gui.setText(rate, view.moneyPerSecond)
		if view.jetons then
			Gui.setText(
				jetonsText,
				string.format(T.jetons, view.jetons.text, view.jetons.perSecond)
			)
		end
		Gui.setVisible(jetons, view.jetons ~= nil)
		local relicLine = Zone2View.relics(snap)
		if relicLine then
			Gui.setText(relicsText, relicLine)
		end
		Gui.setVisible(relics, relicLine ~= nil)
	end

	render(quais:GetSnapshot())
	trove:Connect(quais.Changed, render)
end

return QuaisHudController
