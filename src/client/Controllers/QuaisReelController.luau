--!strict
-- Les Quais, client: the roll HUD of the titres room (reference 39), a screen
-- built with the roblox-ui skill (ui/RollHud.json -> Screens/RollHud.model.json).
-- It shows by itself while the player stands in the titres room (the roll
-- circle: RollTitle is only taken there) and hides when he leaves: no world
-- panel, no menu. Top: the "Title luck" slider, x1 up to the player's whole
-- luck (TitleLuck); the choice is sent as SetTitleLuck when the server has it.
-- Middle: the title reel, a strip of cards (name + "1 in N", rarity-coloured
-- border) under a yellow pointer. RollTitle is sent as before and the server
-- alone decides the title; the strip scrolls fast, slows down and stops on it
-- (TitleReel). The server rolls ONE title per request, so there is one reel;
-- three reels come only once a roll answers three titles. Buttons "Roll" and
-- "Auto: On/Off" (SetAutoRoll), footer "<price> money per roll". Bottom left:
-- "Last title" and its name, big, in its rarity colour.
-- API: `:Roll()` (also `:Open()`) rolls once; `:HoldNotice(text)` keeps a
-- new-title notice back until the reel stops.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Knit = require(ReplicatedStorage.Packages.Knit)
local QuaisView = require(ReplicatedStorage.Shared.Core.QuaisView)
local QuaisText = require(ReplicatedStorage.Shared.Config.QuaisText)
local TitleReel = require(ReplicatedStorage.Shared.Core.TitleReel)
local TitleLuck = require(ReplicatedStorage.Shared.Core.TitleLuck)
local Gui = require(script.Parent.Parent.QuaisUi.Gui)
local Screen = require(script.Parent.Parent.QuaisUi.Screen)

local H = QuaisText.rollHud
local CARD_W, GAP = 170, 8
local STEP = CARD_W + GAP
local CARD_H = 130
local TITLES_PER_ROLL = 1 -- what one RollTitle gives today (the reference gives 3)

local function tbl(value: any): { [any]: any }
	return if type(value) == "table" then value else {}
end

local QuaisReelController = Knit.CreateController({
	Name = "QuaisReelController",
})

local rollNow: (() -> ())? = nil
local holdNotice: ((text: string) -> boolean)? = nil

local function color3(c: QuaisView.Color): Color3
	return Color3.fromRGB(c.r, c.g, c.b)
end

--- Rolls once (the server refuses it outside the titres or before the
--- cooldown: the toast says why).
function QuaisReelController:Roll()
	if rollNow then
		rollNow()
	end
end

--- The Titles window's "Roll" button: the HUD is already there, so it rolls.
function QuaisReelController:Open()
	self:Roll()
end

--- Keeps a new-title notice back while the reel spins, so it does not spoil the
--- result: true when it was kept (it shows after the stop if the HUD is hidden,
--- else the reel and "Last title" say it).
function QuaisReelController:HoldNotice(text: string): boolean
	return holdNotice ~= nil and holdNotice(text)
end

function QuaisReelController:KnitStart()
	local quais = Knit.GetController("QuaisController")
	local trove = quais.Trove

	local screen = Screen.mount("RollHud", trove)
	if screen == nil then
		return
	end
	local function find(name: string): Instance
		local found = screen:FindFirstChild(name, true)
		assert(found, `RollHud has no {name}`)
		return found
	end
	local hud = find("Hud") :: Frame
	local last = find("LastTitle") :: Frame
	local viewport = find("Reel1") :: Frame
	local pointer = find("Pointer1") :: Frame
	local footer = find("Footer") :: TextLabel
	local lastName = find("LastName") :: TextLabel
	local luckValue = find("LuckValue") :: TextLabel
	local luckTrack = find("LuckTrack") :: Frame
	local luckFill = find("LuckFill") :: Frame
	local luckKnob = find("LuckKnob") :: Frame
	local rollButton = find("RollButton") :: TextButton
	local autoButton = find("AutoButton") :: TextButton
	local rollLabel = rollButton:FindFirstChild("Label") :: TextLabel
	local autoLabel = autoButton:FindFirstChild("Label") :: TextLabel
	viewport.ClipsDescendants = true
	screen.Enabled = false

	local strip: Frame = Gui.make("Frame", {
		Name = "Strip",
		BackgroundTransparency = 1,
		Position = UDim2.new(0.5, 0, 0.5, -CARD_H / 2),
		Size = UDim2.new(0, 0, 0, CARD_H),
	}, viewport)

	-- Luck slider ------------------------------------------------------------------

	local luckMax = 1
	local luckChoice: number? = nil -- nil: the whole luck
	local dragging = false

	local function luckNow(): number
		return TitleLuck.clamp(luckChoice, luckMax)
	end

	local function drawLuck()
		local fraction = TitleLuck.fraction(luckNow(), luckMax)
		luckFill.Size = UDim2.new(fraction, 0, 1, 0)
		luckKnob.Position = UDim2.new(fraction, 0, 0.5, 0)
		Gui.setText(luckValue, TitleLuck.text(luckNow()))
	end

	local function setFromPointer(x: number)
		local width = luckTrack.AbsoluteSize.X
		if width <= 0 then
			return
		end
		local fraction = (x - luckTrack.AbsolutePosition.X) / width
		luckChoice = TitleLuck.value(fraction, luckMax)
		drawLuck()
	end

	-- a taller invisible hit area over the thin track
	local hit: TextButton = Gui.make("TextButton", {
		Name = "LuckHit",
		BackgroundTransparency = 1,
		Text = "",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, 0),
		Size = UDim2.new(1, 24, 0, 52),
		ZIndex = 20,
	}, luckTrack)
	trove:Connect(hit.InputBegan, function(input: InputObject)
		if
			input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch
		then
			dragging = true
			setFromPointer(input.Position.X)
		end
	end)
	trove:Connect(UserInputService.InputChanged, function(input: InputObject)
		if
			dragging
			and (
				input.UserInputType == Enum.UserInputType.MouseMovement
				or input.UserInputType == Enum.UserInputType.Touch
			)
		then
			setFromPointer(input.Position.X)
		end
	end)
	trove:Connect(UserInputService.InputEnded, function(input: InputObject)
		if
			dragging
			and (
				input.UserInputType == Enum.UserInputType.MouseButton1
				or input.UserInputType == Enum.UserInputType.Touch
			)
		then
			dragging = false
			-- the server validates the choice (SetTitleLuck); until it has the
			-- method the slider only shows the choice
			local service: any = Knit.GetService("QuaisService")
			if service.SetTitleLuck ~= nil then
				quais:Request("SetTitleLuck", nil, "SetTitleLuck", luckNow())
			end
		end
	end)

	-- Reel -------------------------------------------------------------------------

	local rolling = false
	-- a new-title notice that came while the reel spins waits for its stop
	local heldNotices: { string } = {}
	local spin: RBXScriptConnection? = nil
	local cardsById: { [string]: QuaisView.ReelCard } = {}
	-- titles owned at the last snapshot (nil: none seen yet); a title the manual
	-- roll just played is not played again when the snapshot shows it
	local ownedBefore: { string }? = nil
	local playedByRoll: { [string]: boolean } = {}

	local function setLast(card: QuaisView.ReelCard)
		Gui.setText(lastName, card.name)
		lastName.TextColor3 = color3(card.color)
		Gui.proc(lastName, 1.2)
	end
	Gui.setText(lastName, H.none)

	local function release()
		rolling = false
		local held = heldNotices
		heldNotices = {}
		-- the open HUD already shows the won title; a hidden one says it
		if not screen.Enabled then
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
			Gui.corner(frame, 12)
			Gui.stroke(frame, color3(card.color), 3)
			local name = Gui.label(frame, {
				Size = UDim2.new(1, -12, 0.58, 0),
				Position = UDim2.new(0, 6, 0, 8),
				TextXAlignment = Enum.TextXAlignment.Center,
				TextColor3 = color3(card.color),
				Text = card.name,
				TextWrapped = true,
			})
			Gui.scaleText(name, 24, 12)
			Gui.textStroke(name, 3)
			local odds = Gui.label(frame, {
				Size = UDim2.new(1, -12, 0.28, 0),
				Position = UDim2.new(0, 6, 0.64, 0),
				TextXAlignment = Enum.TextXAlignment.Center,
				TextColor3 = Gui.colors.muted,
				Text = card.odds,
			})
			Gui.scaleText(odds, 18, 11)
		end
	end

	local function place(position: number)
		-- card `position` (1 = first) centred under the pointer
		local x = -((position - 1) * STEP + CARD_W / 2)
		strip.Position = UDim2.new(0.5, x, 0.5, -CARD_H / 2)
	end

	local function finish(card: QuaisView.ReelCard)
		release()
		setLast(card)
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
		local started = os.clock()
		local lastIndex = 1
		if spin then
			spin:Disconnect()
		end
		local connection: RBXScriptConnection
		connection = RunService.RenderStepped:Connect(function()
			local t = os.clock() - started
			local here = TitleReel.position(plan, t)
			place(here)
			if TitleReel.ticks(lastIndex, here) > 0 then
				Gui.proc(pointer, 1.3) -- one pulse per frame with a card passing
			end
			lastIndex = here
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
		Gui.setText(rollLabel, H.rolling)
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

	trove:Connect(rollButton.MouseButton1Click, function()
		if rollNow then
			rollNow()
		end
	end)
	trove:Connect(autoButton.MouseButton1Click, function()
		local view = QuaisView.reel(quais:GetSnapshot())
		quais:Request("SetAutoRoll", nil, "SetAutoRoll", not view.autoRoll)
	end)

	-- what an auto roll won: a 1 s reel if the HUD is up and idle, else a line in
	-- the finds feed at the bottom right
	local function announceAuto(snap: any)
		local owned = tbl(snap).titles
		local list = if type(owned) == "table" then owned.owned else nil
		for _, id in TitleReel.newTitles(ownedBefore, list) do
			if playedByRoll[id] then
				playedByRoll[id] = nil
			else
				for _, c in QuaisView.reel(snap).cards do
					cardsById[c.id] = c
				end
				local card = cardsById[id]
				if screen.Enabled and not rolling then
					rolling = true
					play(id, TitleReel.AUTO_DURATION)
				elseif card then
					setLast(card)
					Knit.GetController("QuaisChestsController"):ShowLine(
						`title:{id}`,
						string.format(H.autoLine, card.name),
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
		screen.Enabled = view.inTitres
		luckMax = TitleLuck.max(view.luck)
		if not dragging then
			drawLuck()
		end
		Gui.setText(rollLabel, if rolling then H.rolling else H.roll)
		local on = view.canRoll and not rolling
		rollButton.Active = on
		rollButton.AutoButtonColor = false
		rollLabel.TextTransparency = if on then 0 else 0.45
		Gui.setText(autoLabel, view.auto)
		Gui.setText(
			footer,
			string.format(
				if TITLES_PER_ROLL == 1 then H.footer else H.footerMany,
				view.price,
				TITLES_PER_ROLL
			)
		)
		hud.Visible = view.inTitres
		last.Visible = view.inTitres
	end

	-- the first strip shows every title once, so the reel is never empty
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
