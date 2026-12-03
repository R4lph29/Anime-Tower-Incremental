--!strict
-- Les Quais, client: the title roll as a reel. A window "Title Roll" with a
-- horizontal strip of title cards (name in its rarity colour, as on the loot
-- pages): RollTitle is sent as before and the server alone decides the title;
-- the answer carries it, and the strip scrolls fast, slows down and stops
-- exactly on that title (TitleReel: cards, landing card, curve; about 2.5 s),
-- each card passing the pointer pulses it, then the won title is highlighted
-- with its effect. The roll button shows its price; the auto-roll toggle is the
-- existing SetAutoRoll (auto rolls have no reel). Opened by `:Toggle()` /
-- `:Open()` (the Titres window's "Roll" button), or by `:Roll()`, which opens
-- the window and rolls (the Lancer button of the titres panel).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Knit = require(ReplicatedStorage.Packages.Knit)
local QuaisView = require(ReplicatedStorage.Shared.Core.QuaisView)
local QuaisText = require(ReplicatedStorage.Shared.Config.QuaisText)
local TitleReel = require(ReplicatedStorage.Shared.Core.TitleReel)
local Gui = require(script.Parent.Parent.QuaisUi.Gui)

local R = QuaisText.reel
local CARD_W, CARD_H, GAP = 150, 84, 8
local STEP = CARD_W + GAP
local VIEW_H = 108

local function tbl(value: any): { [any]: any }
	return if type(value) == "table" then value else {}
end

local QuaisReelController = Knit.CreateController({
	Name = "QuaisReelController",
})

local window: Gui.Window? = nil
local rollNow: (() -> ())? = nil
local holdNotice: ((text: string) -> boolean)? = nil

local function color3(c: QuaisView.Color): Color3
	return Color3.fromRGB(c.r, c.g, c.b)
end

--- Opens or closes the window.
function QuaisReelController:Toggle()
	if window then
		window:toggle()
	end
end

--- Opens the window.
function QuaisReelController:Open()
	if window then
		window:setOpen(true)
	end
end

--- Keeps a new-title notice back while the reel spins, so it does not spoil the
--- result: true when it was kept (it shows after the stop if the window is
--- closed, else the highlight says it).
function QuaisReelController:HoldNotice(text: string): boolean
	return holdNotice ~= nil and holdNotice(text)
end

--- Opens the window and rolls once (the server refuses it outside the titres or
--- before the cooldown: the toast says why).
function QuaisReelController:Roll()
	self:Open()
	if rollNow then
		rollNow()
	end
end

function QuaisReelController:KnitStart()
	local quais = Knit.GetController("QuaisController")
	local trove = quais.Trove

	local w = Gui.window(quais.Root, "TitleReel", R.title, {
		-- as high as its content: the title bar, the reel, the won line, the
		-- effect line, the buttons and the hint
		size = UDim2.new(0.5, 0, 0, 336),
		position = UDim2.new(0.5, 0, 0.5, 0),
		anchor = Vector2.new(0.5, 0.5),
		min = Vector2.new(360, 336),
		max = Vector2.new(660, 336),
	})
	window = w

	-- the reel: a clipped viewport, the moving strip, a gold pointer on the centre
	local stage = Gui.row(w.body, VIEW_H + 8)
	local viewport: Frame = Gui.make("Frame", {
		Name = "Viewport",
		BackgroundColor3 = Gui.colors.body,
		BorderSizePixel = 0,
		ClipsDescendants = true,
		Position = UDim2.new(0, 4, 0, 4),
		Size = UDim2.new(1, -8, 0, VIEW_H),
	}, stage)
	Gui.corner(viewport, 8)
	local strip: Frame = Gui.make("Frame", {
		Name = "Strip",
		BackgroundTransparency = 1,
		Position = UDim2.new(0.5, 0, 0, (VIEW_H - CARD_H) / 2),
		Size = UDim2.new(0, 0, 0, CARD_H),
	}, viewport)
	local pointer: Frame = Gui.make("Frame", {
		Name = "Pointer",
		BackgroundColor3 = Gui.colors.gold,
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 0),
		Size = UDim2.new(0, 4, 1, 0),
		ZIndex = 5,
	}, viewport)
	Gui.corner(pointer, 2)

	-- the won title: name, effect, odds
	local wonName = Gui.label(w.body, {
		LayoutOrder = 1,
		TextSize = 26,
		TextXAlignment = Enum.TextXAlignment.Center,
		Size = UDim2.new(1, 0, 0, 34),
		Text = "",
	})
	Gui.textStroke(wonName, 3.5)
	local wonEffect = Gui.label(w.body, {
		LayoutOrder = 2,
		TextSize = 18,
		FontFace = Gui.fontBold,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextColor3 = Gui.colors.pill,
		Size = UDim2.new(1, 0, 0, 24),
		Text = "",
	})
	Gui.textStroke(wonEffect, 3)

	local controls = Gui.row(w.body, 46)
	controls.LayoutOrder = 3
	local rollButton = Gui.button(controls, R.roll, function()
		if rollNow then
			rollNow()
		end
	end, {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 4, 0.5, 0),
		Size = UDim2.new(0.5, -8, 1, -8),
	})
	Gui.scaleText(rollButton, 20, 12)
	local autoButton = Gui.button(controls, "", function()
		local view = QuaisView.reel(quais:GetSnapshot())
		quais:Request("SetAutoRoll", nil, "SetAutoRoll", not view.autoRoll)
	end, {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -4, 0.5, 0),
		Size = UDim2.new(0.5, -8, 1, -8),
	})
	Gui.scaleText(autoButton, 18, 11)
	local hint = Gui.label(w.body, {
		LayoutOrder = 4,
		TextSize = 14,
		FontFace = Gui.fontBold,
		TextColor3 = Gui.colors.muted,
		TextXAlignment = Enum.TextXAlignment.Center,
		Size = UDim2.new(1, 0, 0, 20),
		Text = "",
	})

	local rolling = false
	-- a new-title notice that came while the reel spins waits for its stop
	local heldNotices: { string } = {}

	local function release()
		rolling = false
		local held = heldNotices
		heldNotices = {}
		-- the open window already shows the won title; a closed one says it
		if not w:isOpen() then
			for _, text in held do
				quais.Toast:Fire(text)
			end
		end
	end
	holdNotice = function(text: string): boolean
		if rolling then
			table.insert(heldNotices, text)
			return true
		end
		return false
	end
	local spin: RBXScriptConnection? = nil
	local cardsById: { [string]: QuaisView.ReelCard } = {}

	-- titles owned at the last snapshot (nil: none seen yet); a title the manual
	-- roll just played is not played again when the snapshot shows it
	local ownedBefore: { string }? = nil
	local playedByRoll: { [string]: boolean } = {}

	local function buildStrip(ids: { string })
		strip:ClearAllChildren()
		strip.Size = UDim2.new(0, #ids * STEP, 0, CARD_H)
		for i, id in ids do
			local card = cardsById[id]
			local frame: Frame = Gui.make("Frame", {
				Name = `Card{i}`,
				BackgroundColor3 = Gui.colors.row,
				BorderSizePixel = 0,
				Position = UDim2.new(0, (i - 1) * STEP, 0, 0),
				Size = UDim2.new(0, CARD_W, 1, 0),
			}, strip)
			Gui.corner(frame, 8)
			Gui.stroke(frame, color3(card.color), 2)
			local name = Gui.label(frame, {
				Size = UDim2.new(1, -8, 1, -8),
				Position = UDim2.new(0, 4, 0, 4),
				TextXAlignment = Enum.TextXAlignment.Center,
				TextColor3 = color3(card.color),
				Text = card.name,
				TextWrapped = true,
			})
			Gui.scaleText(name, 20, 11)
			Gui.textStroke(name, 3)
		end
	end

	local function place(position: number)
		-- card `position` (1 = first) centred under the pointer
		local x = -((position - 1) * STEP + CARD_W / 2)
		strip.Position = UDim2.new(0.5, x, 0, (VIEW_H - CARD_H) / 2)
	end

	local function finish(card: QuaisView.ReelCard)
		release()
		Gui.setText(wonName, `{R.won}: {card.name}`)
		wonName.TextColor3 = color3(card.color)
		Gui.setText(wonEffect, `{card.effect}  ·  {card.odds}`)
		Gui.proc(wonName, 1.25)
	end

	local function play(titleId: string, duration: number?)
		local view = QuaisView.reel(quais:GetSnapshot())
		local pool: { TitleReel.PoolEntry } = {}
		cardsById = {}
		for _, card in view.cards do
			cardsById[card.id] = card
			table.insert(pool, { id = card.id, oneIn = card.oneIn })
		end
		local plan = TitleReel.plan(pool, titleId, Random.new(), duration)
		if plan == nil then
			release()
			return
		end
		buildStrip(plan.cards)
		place(1)
		Gui.setText(wonName, R.rolling)
		wonName.TextColor3 = Gui.colors.muted
		Gui.setText(wonEffect, "")
		local started = os.clock()
		local last = 1
		if spin then
			spin:Disconnect()
		end
		local connection: RBXScriptConnection
		connection = RunService.RenderStepped:Connect(function()
			local t = os.clock() - started
			local here = TitleReel.position(plan, t)
			place(here)
			if TitleReel.ticks(last, here) > 0 then
				Gui.proc(pointer, 1.5) -- one pulse per frame with a card passing
			end
			last = here
			if TitleReel.done(plan, t) then
				connection:Disconnect()
				spin = nil
				finish(cardsById[titleId])
			end
		end)
		spin = connection
		trove:Add(connection)
	end

	rollNow = function()
		if rolling then
			return
		end
		rolling = true
		Gui.setText(rollButton, R.rolling)
		local sent = quais:Request("RollTitle", function(ok: boolean, _reason: string?, extra: any)
			if ok and type(extra) == "string" then
				playedByRoll[extra] = true
				play(extra)
			else
				release()
			end
		end, "RollTitle")
		if not sent then
			release()
		end
	end

	-- what an auto roll won: a 1 s reel if the window is open and idle, else a
	-- line in the finds feed at the bottom right
	local function announceAuto(snap: any)
		local owned = tbl(snap).titles
		local list = if type(owned) == "table" then owned.owned else nil
		for _, id in TitleReel.newTitles(ownedBefore, list) do
			if playedByRoll[id] then
				playedByRoll[id] = nil
			elseif w:isOpen() and not rolling then
				rolling = true
				play(id, TitleReel.AUTO_DURATION)
			else
				local card = cardsById[id]
				if card == nil then
					for _, c in QuaisView.reel(snap).cards do
						cardsById[c.id] = c
					end
					card = cardsById[id]
				end
				if card then
					Knit.GetController("QuaisChestsController"):ShowLine(
						`title:{id}`,
						string.format(R.autoLine, card.name),
						color3(card.color)
					)
				end
			end
		end
		ownedBefore = if type(list) == "table" then table.clone(list) else ownedBefore
	end

	local function render(snap: any)
		announceAuto(snap)
		local view = QuaisView.reel(snap)
		Gui.setText(rollButton, if rolling then R.rolling else `{R.roll}  ·  {view.price}`)
		Gui.setEnabled(rollButton, view.canRoll and not rolling)
		Gui.setText(autoButton, view.auto)
		Gui.setEnabled(autoButton, view.inTitres, if view.autoRoll then "cash" else "glass")
		Gui.setText(hint, if view.inTitres then "" else R.hint)
	end

	-- the first strip shows every title once, so the window is never empty
	do
		local view = QuaisView.reel(quais:GetSnapshot())
		local ids: { string } = {}
		for _, card in view.cards do
			cardsById[card.id] = card
			table.insert(ids, card.id)
		end
		buildStrip(ids)
		place(1)
	end
	render(quais:GetSnapshot())
	trove:Connect(quais.Changed, render)
end

return QuaisReelController
