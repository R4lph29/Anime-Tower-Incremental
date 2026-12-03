--!strict
-- Les Quais, client: the title upgrades panel of the titres room (reference
-- 40), fixed flat on the wall (a SurfaceGui) and built with the roblox-ui
-- skill (ui/TitlesUpgrades.json -> Screens/TitlesUpgrades.model.json).
-- "Title Upgrades" with two columns: Luck (level n/max, effect xN, price or
-- MAX) and Roll Speed (n/max, seconds, price or MAX), each with its icon (the
-- clover and the dice: Screen.ICONS, hidden until they are uploaded) and a
-- buy button (Buy(id, level + 1), as the room sign's buttons). Mounted on the
-- layout board `boards.titresUpgrades` (the part BoardSupport_titresUpgrades)
-- once the world has it; the room sign keeps the same two buttons meanwhile.
-- From QuaisView.titleUpgrades.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Knit = require(ReplicatedStorage.Packages.Knit)
local QuaisClientLogic = require(ReplicatedStorage.Shared.Core.QuaisClientLogic)
local QuaisView = require(ReplicatedStorage.Shared.Core.QuaisView)
local Gui = require(script.Parent.Parent.QuaisUi.Gui)
local Screen = require(script.Parent.Parent.QuaisUi.Screen)
local WallMount = require(script.Parent.Parent.QuaisUi.WallMount)

local BOARD_NAMES = { "BoardSupport_titresUpgrades", "Board_titresUpgrades" }

local QuaisTitleUpgradesController = Knit.CreateController({
	Name = "QuaisTitleUpgradesController",
})

function QuaisTitleUpgradesController:KnitStart()
	local quais = Knit.GetController("QuaisController")
	local trove = quais.Trove

	local surface: SurfaceGui? = nil
	local columns: { { prefix: string, upgrade: "luck" | "speed" } } = {
		{ prefix = "Luck", upgrade = "luck" },
		{ prefix = "Speed", upgrade = "speed" },
	}
	local ui: { [string]: Instance } = {}

	local function render(snap: any)
		if surface == nil then
			return
		end
		local view = QuaisView.titleUpgrades(snap)
		for _, column in columns do
			local data = view[column.upgrade]
			Gui.setText(ui[`{column.prefix}Level`] :: TextLabel, data.level)
			Gui.setText(ui[`{column.prefix}Effect`] :: TextLabel, data.effect)
			local look = QuaisClientLogic.buyButton(data.row)
			local button = ui[`{column.prefix}Buy`] :: TextButton
			local label = button:FindFirstChild("Label") :: TextLabel
			Gui.setText(label, look.text)
			label.TextTransparency = if look.enabled then 0 else 0.45
		end
	end

	local function mount(part: BasePart)
		if surface then
			surface:Destroy()
			surface = nil
		end
		local made = Screen.mountSurface("TitlesUpgrades", trove, part, Enum.NormalId.Front)
		if made == nil then
			return
		end
		made.MaxDistance = 160
		for _, column in columns do
			for _, name in { "Level", "Effect", "Buy" } do
				local found = made:FindFirstChild(`{column.prefix}{name}`, true)
				assert(found, `TitlesUpgrades has no {column.prefix}{name}`)
				ui[`{column.prefix}{name}`] = found
			end
			local id = if column.upgrade == "luck" then "titresChance" else "titresVitesse"
			local button = ui[`{column.prefix}Buy`] :: TextButton
			trove:Connect(button.MouseButton1Click, function()
				local level = QuaisClientLogic.expectedLevel(quais:GetSnapshot(), id)
				if level then
					quais:Request(`Buy:{id}`, nil, "Buy", id, level)
				end
			end)
		end
		surface = made
		render(quais:GetSnapshot())
	end

	trove:Add(WallMount.watch(BOARD_NAMES, mount))
	trove:Connect(quais.Changed, render)
end

return QuaisTitleUpgradesController
