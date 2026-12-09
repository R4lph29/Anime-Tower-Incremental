--!strict
-- Les Quais, client: the dev panel, for testing in Studio ONLY. A small "DEV"
-- button at the top left, under the Roblox menu, opens a stack of buttons:
-- "+1T" (QuaisService:DevGiveMoney), "Unlock all" (DevUnlockAll), "Beat boss"
-- (DevBeatBoss), "Boost x2" (ServerBoostService:DevBoost) and the "Speed x3" toggle (the local Humanoid's WalkSpeed, 48
-- instead of 16, set again after a respawn). Nothing is created unless
-- RunService:IsStudio(); the server refuses these requests outside Studio
-- anyway.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Knit = require(ReplicatedStorage.Packages.Knit)
local DevSpeed = require(ReplicatedStorage.Shared.Core.DevSpeed)
local QuaisText = require(ReplicatedStorage.Shared.Config.QuaisText)
local Gui = require(script.Parent.Parent.QuaisUi.Gui)

local T = QuaisText.dev

local QuaisDevController = Knit.CreateController({
	Name = "QuaisDevController",
})

function QuaisDevController:KnitStart()
	if not RunService:IsStudio() then
		return
	end
	local quais = Knit.GetController("QuaisController")
	local trove = quais.Trove

	local panel: Frame = Gui.make("Frame", {
		Name = "DevPanel",
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 12, 0, 56),
		Size = UDim2.fromOffset(120, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
	}, quais.Root)
	trove:Add(panel)
	Gui.listLayout(panel, 4)

	local stack: Frame = Gui.make("Frame", {
		Name = "Stack",
		LayoutOrder = 2,
		BackgroundTransparency = 1,
		Size = UDim2.fromOffset(120, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Visible = false,
	}, panel)
	Gui.listLayout(stack, 4)

	local function button(parent: Instance, order: number, text: string, onClick: () -> (), theme)
		local b = Gui.button(parent, text, onClick, {
			LayoutOrder = order,
			Size = UDim2.fromOffset(if parent == panel then 64 else 120, 28),
		}, theme)
		Gui.scaleText(b, 15, 10)
		return b
	end

	button(panel, 1, T.button, function()
		stack.Visible = not stack.Visible
	end, "glass")
	button(stack, 1, T.money, function()
		quais:Request("DevGiveMoney", nil, "DevGiveMoney")
	end, "cash")
	button(stack, 2, T.unlock, function()
		quais:Request("DevUnlockAll", nil, "DevUnlockAll")
	end, "cash")
	button(stack, 3, T.boss, function()
		quais:Request("DevBeatBoss", nil, "DevBeatBoss")
	end, "red")
	-- one server boost, as a purchase gives it (ServerBoostService:DevBoost)
	button(stack, 5, T.boost, function()
		local ok, err = pcall(function()
			Knit.GetService("ServerBoostService"):DevBoost():catch(warn)
		end)
		if not ok then
			warn(`[Quais] DevBoost failed: {err}`)
		end
	end, "gold")

	-- the speed toggle: reapplied after a respawn (the new Humanoid is at 16)
	local fast = false
	local function apply()
		local character = Players.LocalPlayer.Character
		local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
		if humanoid and DevSpeed.needsSet(humanoid.WalkSpeed, fast) then
			humanoid.WalkSpeed = DevSpeed.walkSpeed(fast)
		end
	end
	local speed: TextButton
	speed = button(stack, 4, T.speedOff, function()
		fast = not fast
		Gui.setText(speed, if fast then T.speedOn else T.speedOff)
		apply()
	end, "gold")
	trove:Connect(Players.LocalPlayer.CharacterAdded, function(character: Model)
		task.defer(function()
			if fast and character.Parent then
				apply()
			end
		end)
	end)
end

return QuaisDevController
