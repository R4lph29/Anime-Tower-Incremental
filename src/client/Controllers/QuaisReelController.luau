--!strict
-- Les Quais, client: the roll HUD of the titres room (reference 39), a screen
-- built with the roblox-ui skill (ui/RollHud.json -> Screens/RollHud.model.json).
-- It shows by itself while the player stands in the roll circle
-- (snapshot.roll.inCircle) and hides when he leaves: no world
-- panel, no menu. Top: the "Title luck" slider, x1 up to the player's whole
-- luck (TitleLuck); the choice is sent as SetTitleLuck on release and the slider starts at
-- roll.chosenLuck.
-- Middle: the title reel, a strip of cards (name in its rarity look,
-- TitleLook (rule 84), + "1 in N", a border in the rarity gradient) under a
-- yellow pointer. RollTitle is sent as before and the server
-- alone decides the title; the strip scrolls fast, slows down and stops on it
-- (TitleReel). A roll gives `snapshot.roll.titlesPerRoll` titles (1; 3 with the
-- merchant upgrade): one reel per title, each with its pointer, and the window
-- grows with them. Buttons "Roll" and
-- "Auto: On/Off" (SetAutoRoll), footer "<price> money per roll".
-- The last title rolled is shown IN THE WORLD, over the middle of the roll
-- circle (rule 81): a BillboardGui on an attachment at the layout's circle
-- centre, "Last title", the name big in its rarity look and its rarity and
-- odds; the screen's own "Last title" corner tag stays hidden.
-- API: `:Roll()` (also `:Open()`) rolls once.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Knit = require(ReplicatedStorage.Packages.Knit)
local QuaisView = require(ReplicatedStorage.Shared.Core.QuaisView)
local QuaisText = require(ReplicatedStorage.Shared.Config.QuaisText)
local QuaisWorld = require(ReplicatedStorage.Shared.Core.QuaisWorld)
local QuaisWorldLayout = require(ReplicatedStorage.Shared.Config.QuaisWorldLayout)
local TitleReel = require(ReplicatedStorage.Shared.Core.TitleReel)
local TitleLuck = require(ReplicatedStorage.Shared.Core.TitleLuck)
local Gui = require(script.Parent.Parent.QuaisUi.Gui)
local RollHudArt = require(script.Parent.Parent.QuaisUi.RollHudArt)
local Screen = require(script.Parent.Parent.QuaisUi.Screen)
local Motion = require(script.Parent.Parent.QuaisUi.Motion)
local Sfx = require(script.Parent.Parent.QuaisUi.Sfx)
local TitleLook = require(script.Parent.Parent.QuaisUi.TitleLook)

local H = QuaisText.rollHud
local CARD_W, GAP = 126, 10
local STEP = CARD_W + GAP
local CARD_H = 84
local MAX_REELS = 3
local OUTLINE_DARK = Color3.fromRGB(14, 18, 26) -- the last title sign's text outline

local function tbl(value: any): { [any]: any }
	return if type(value) == "table" then value else {}
end

local QuaisReelController = Knit.CreateController({
	Name = "QuaisReelController",
})

local rollNow: (() -> ())? = nil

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
	local window = find("Window") :: Frame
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
	screen.Enabled = false
	local autoArt = RollHudArt.mount(window, find("LuckBar") :: Frame, rollButton, autoButton)

	-- The HUD is shown at H.scale of its drawing (rule 65: it was too big), by
	-- the "Pop" UIScale of the stud-ui motion, which also bounces it open (0.86
	-- to its scale, 0.32 s Back Out); its buttons have the kit's hover and
	-- press. The screen's "Last title" tag is not used (rule 81: the circle
	-- shows it).
	Motion.popScale(hud).Scale = H.scale
	last.Visible = false
	Motion.bindButton(rollButton, 1.05)
	Motion.bindButton(autoButton, 1.05)
	local wasIn = false

	-- one reel per title of a roll: a clipped viewport, a moving strip, a pointer
	type Reel = { viewport: Frame, pointer: Frame, strip: Frame, art: ImageLabel }
	local reels: { Reel } = {}
	for i = 1, MAX_REELS do
		local viewport = find(`Reel{i}`) :: Frame
		viewport.ClipsDescendants = true
		local strip: Frame = Gui.make("Frame", {
			Name = "Strip",
			BackgroundTransparency = 1,
			Position = UDim2.new(0.5, 0, 0.5, -CARD_H / 2),
			Size = UDim2.new(0, 0, 0, CARD_H),
		}, viewport)
		local pointer = find(`Pointer{i}`) :: Frame
		local art = RollHudArt.reel(window, viewport, pointer, i)
		table.insert(reels, { viewport = viewport, pointer = pointer, strip = strip, art = art })
	end
	local reelCount = 1
	local function showReels(count: number)
		reelCount = math.clamp(count, 1, MAX_REELS)
		for i, reel in reels do
			reel.viewport.Visible = i <= reelCount
			reel.pointer.Visible = i <= reelCount
			reel.art.Visible = i <= reelCount
		end
		-- the window is as high as its reels; the buttons and the footer hang
		-- from its bottom
		local height = RollHudArt.TOP + reelCount * RollHudArt.REEL + RollHudArt.BOTTOM
		hud.Size = UDim2.fromOffset(RollHudArt.WIDTH, height)
	end

	-- Luck slider ------------------------------------------------------------------

	local luckMax = 1
	local luckChoice: number? = nil -- a choice not answered yet (nil: the server's)
	local luckChosen = 1 -- roll.chosenLuck, the luck the server uses
	local dragging = false

	local function luckNow(): number
		return TitleLuck.clamp(luckChoice or luckChosen, luckMax)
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
			-- the server clamps and keeps the choice (SetTitleLuck); the slider
			-- follows roll.chosenLuck again once it answered
			quais:Request("SetTitleLuck", function()
				luckChoice = nil
				drawLuck()
			end, "SetTitleLuck", luckNow())
		end
	end)

	-- Reel -------------------------------------------------------------------------

	local rolling = false
	local spin: RBXScriptConnection? = nil
	local cardsById: { [string]: QuaisView.ReelCard } = {}
	local autoSeen: number? = nil -- the snapshot's titles.autoRolls last seen

	-- The last title over the middle of the roll circle (rule 81): sized in
	-- studs, so it reads as a sign of the room, lit by nothing (its colours
	-- stay true), hidden by the walls, high enough to clear a character
	-- standing on the centre and the roll HUD at the foot of the screen.
	local circle = QuaisWorld.rollCircle()
	local over = QuaisWorldLayout.rollCircle.lastTitle
	local anchor = Instance.new("Attachment")
	anchor.Name = "QuaisLastTitle"
	anchor.Position = Vector3.new(circle.center.x, circle.center.y + over.height, circle.center.z)
	anchor.Parent = Workspace.Terrain
	trove:Add(anchor)
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	local sign: BillboardGui = trove:Add(Gui.make("BillboardGui", {
		Name = "QuaisLastTitle",
		Adornee = anchor,
		Size = UDim2.fromScale(over.width, over.width * 0.3),
		LightInfluence = 0,
		AlwaysOnTop = false,
		MaxDistance = over.maxDistance,
		ResetOnSpawn = false,
	}, playerGui))
	local function signLine(name: string, top: number, height: number, color: Color3): TextLabel
		local label = Gui.label(sign, {
			Name = name,
			FontFace = Gui.font,
			TextScaled = true,
			TextWrapped = false,
			TextColor3 = color,
			TextXAlignment = Enum.TextXAlignment.Center,
			Position = UDim2.fromScale(0, top),
			Size = UDim2.fromScale(1, height),
		})
		Gui.textStroke(label, 3, OUTLINE_DARK)
		return label
	end
	signLine("Heading", 0, 0.28, Color3.new(1, 1, 1)).Text = H.lastTitle
	local signName = signLine("Name", 0.27, 0.5, Color3.fromRGB(200, 200, 200))
	local signRarity = signLine("Rarity", 0.77, 0.23, Color3.fromRGB(200, 200, 200))
	signName.Text = H.none
	signRarity.Text = ""

	local shownLast: string? = nil
	local function setLast(card: QuaisView.ReelCard)
		shownLast = card.id
		Gui.setText(lastName, card.name)
		TitleLook.apply(lastName, card.rarity, { keepFont = true })
		Gui.setText(signName, card.name)
		TitleLook.apply(signName, card.rarity)
		-- "Rare  -  1 in 600"; a common title's odds read "Common": said once
		Gui.setText(
			signRarity,
			if card.odds == card.rarity
				then card.rarity
				else string.format(H.lastRarity, card.rarity, card.odds)
		)
		TitleLook.apply(signRarity, card.rarity, { still = true })
		Gui.proc(signName, 1.2)
	end
	Gui.setText(lastName, H.none)

	local function release()
		rolling = false
	end

	local function buildStrip(strip: Frame, ids: { string })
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
			RollHudArt.card(frame, color3(card.color))
			local name = Gui.label(frame, {
				Size = UDim2.new(1, -22, 0, 45),
				Position = UDim2.fromOffset(11, 8),
				TextXAlignment = Enum.TextXAlignment.Center,
				Text = card.name,
				TextWrapped = true,
				ZIndex = 2,
			})
			Gui.scaleText(name, 22, 1)
			Gui.textStroke(name, 2)
			TitleLook.apply(name, card.rarity)
			local odds = Gui.label(frame, {
				Size = UDim2.new(1, -20, 0, 23),
				Position = UDim2.fromOffset(10, 57),
				ZIndex = 2,
				TextXAlignment = Enum.TextXAlignment.Center,
				TextColor3 = Color3.new(1, 1, 1),
				Text = card.odds,
				TextWrapped = false,
			})
			Gui.scaleText(odds, 16, 1)
			Gui.textStroke(odds, 2)
		end
	end

	local function place(strip: Frame, position: number)
		-- card `position` (1 = first) centred under the pointer
		local x = -((position - 1) * STEP + CARD_W / 2)
		strip.Position = UDim2.new(0.5, x, 0.5, -CARD_H / 2)
	end

	local function finish(card: QuaisView.ReelCard)
		release()
		setLast(card)
	end

	-- plays one reel per title id (the first reels; at most reelCount), the
	-- result shows once the last one stops
	local function play(titleIds: { string }, duration: number?)
		local view = QuaisView.reel(quais:GetSnapshot())
		local pool: { TitleReel.PoolEntry } = {}
		cardsById = {}
		for _, card in view.cards do
			cardsById[card.id] = card
			table.insert(pool, { id = card.id, oneIn = card.oneIn })
		end
		local running: { { reel: Reel, plan: TitleReel.Plan, id: string, last: number, done: boolean } } =
			{}
		for i, id in titleIds do
			local reel = reels[i]
			local plan = if reel then TitleReel.plan(pool, id, Random.new(), duration) else nil
			if reel and plan then
				buildStrip(reel.strip, plan.cards)
				place(reel.strip, 1)
				table.insert(running, { reel = reel, plan = plan, id = id, last = 1, done = false })
			end
		end
		if #running == 0 then
			release()
			return
		end
		local started = os.clock()
		if spin then
			spin:Disconnect()
		end
		local connection: RBXScriptConnection
		connection = RunService.RenderStepped:Connect(function()
			local t = os.clock() - started
			local allDone = true
			for _, item in running do
				local here = TitleReel.position(item.plan, t)
				place(item.reel.strip, here)
				if TitleReel.ticks(item.last, here) > 0 then
					Gui.proc(item.reel.pointer, 1.3) -- one pulse per frame with a card passing
					Sfx.tick()
				end
				item.last = here
				item.done = TitleReel.done(item.plan, t)
				allDone = allDone and item.done
			end
			if allDone then
				connection:Disconnect()
				spin = nil
				local shown = cardsById[running[#running].id]
				Sfx.play("ReelStop", 0.5)
				if shown then
					Sfx.rarity(shown.rarity)
				end
				finish(shown)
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
			-- one title, or the list of a multi-title roll
			local ids: { string } = {}
			if type(extra) == "string" then
				ids = { extra }
			elseif type(extra) == "table" then
				for _, id in extra do
					if type(id) == "string" then
						table.insert(ids, id)
					end
				end
			end
			if ok and #ids > 0 then
				play(ids)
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

	-- Every automatic roll animates while the HUD is up and idle, including duplicates.
	local function animateAuto(snap: any)
		local titles = tbl(tbl(snap).titles)
		local autoIds, seen = TitleReel.autoRolled(autoSeen, titles)
		autoSeen = seen
		if #autoIds > 0 and screen.Enabled and not rolling then
			for _, card in QuaisView.reel(snap).cards do
				cardsById[card.id] = card
			end
			rolling = true
			play(autoIds, TitleReel.AUTO_DURATION)
		end
	end

	local function render(snap: any)
		animateAuto(snap)
		local view = QuaisView.reel(snap)
		screen.Enabled = view.inCircle
		luckMax = TitleLuck.max(view.luck)
		luckChosen = view.chosenLuck
		-- the last title rolled, auto rolls included (titles.last)
		if view.last ~= nil and view.last ~= shownLast and not rolling then
			local card = cardsById[view.last]
			if card == nil then
				for _, c in view.cards do
					cardsById[c.id] = c
				end
				card = cardsById[view.last]
			end
			if card then
				setLast(card)
			end
		end
		if not dragging then
			drawLuck()
		end
		Gui.setText(rollLabel, if rolling then H.rolling else H.roll)
		local on = view.canRoll and not rolling
		rollButton.Active = on
		rollButton.AutoButtonColor = false
		rollLabel.TextTransparency = if on then 0 else 0.45
		Gui.setText(autoLabel, string.format(H.auto, if view.autoRoll then H.autoOn else H.autoOff))
		RollHudArt.paintAuto(autoArt, view.autoRoll)
		Gui.setText(
			footer,
			string.format(
				if view.titlesPerRoll == 1 then H.footer else H.footerMany,
				view.price,
				view.titlesPerRoll
			)
		)
		if not rolling and view.titlesPerRoll ~= reelCount then
			showReels(view.titlesPerRoll)
		end
		if view.inCircle and not wasIn then
			Motion.popOpen(hud, H.scale)
		end
		wasIn = view.inCircle
		hud.Visible = view.inCircle
	end

	-- the first strips show every title once, so a reel is never empty
	do
		local view = QuaisView.reel(quais:GetSnapshot())
		local ids: { string } = {}
		for _, card in view.cards do
			cardsById[card.id] = card
			table.insert(ids, card.id)
		end
		for _, reel in reels do
			buildStrip(reel.strip, ids)
			place(reel.strip, math.min(3, #ids))
		end
		showReels(view.titlesPerRoll)
	end
	render(quais:GetSnapshot())
	trove:Connect(quais.Changed, render)
end

return QuaisReelController
