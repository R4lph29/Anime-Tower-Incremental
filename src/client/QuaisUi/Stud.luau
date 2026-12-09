--!strict
-- Les Quais, client: the door to the Stud UI kit (rule 94). The kit's three
-- modules are vendored next to this file (StudUI, StudMotion, CheckUIIcons,
-- from the stud-ui-clean-roblox skill) and are --!nonstrict as the kit ships
-- them; this module is the one place our --!strict code reaches them, and it
-- types them as `any` so their loose tables never leak a type error.
--
-- `Stud.menu` builds one kit menu the way the kit's example 06 wires it: its
-- own ScreenGui ("Sons" folder with the kit's sounds, "Basculer" event), a
-- kit Window, StudMotion.Window (bounce open, blur 18, FOV +8, the other
-- screens hidden while it is open, X / Escape / gamepad B close, one menu at a
-- time), the X bound. Content is built by the caller through `Stud.UI`.
--
-- Asset access (seen in Play, 2026-12-04): the kit's CheckUIIcons library and
-- its sunburst load; its own textures do NOT ("User is not authorized to access
-- Asset"): studs 140544932962041, shop header 108268925256584, basket
-- 120530633952826, Robux coin 83084350609799 and the eight rarity panels. The
-- stud tile is only one layer of the buttons and headers (they still read as
-- 3D without it); the merchant's window uses the kit's own stand-ins for the
-- others. The game's Shop is not a kit menu (rule 99): it is
-- the place's own MainHUD.ShopMenu, see QuaisShopController.
local Players = game:GetService("Players")

local Stud = {}

local openHooks: { () -> () } = {}
local motions: { any } = {} -- every StudMotion.Window wired here

Stud.UI = require(script.Parent.StudUI) :: any
Stud.Motion = require(script.Parent.StudMotion) :: any
Stud.Icons = require(script.Parent.CheckUIIcons) :: any

export type Menu = {
	gui: ScreenGui,
	win: any, -- UI.Window's table: Fenetre, Entete, Corps, Fermer, Titre, Icone, WindowScale
	sounds: Folder,
	motion: any, -- StudMotion.Window's table: Open, Close, Toggle, IsOpen
}

--- An icon of the kit's library by its catalog path ("Item/Crown/Crown 1st
--- Outline"); "" (and the kit's warning) when the path is unknown.
function Stud.icon(path: string): string
	return Stud.Icons.Get(path)
end

--- One kit menu (see the header). `options` go to UI.Window (Size, Title,
--- Header, Icon, Position, TitleWidth...); `displayOrder` above QuaisHUD (5).
function Stud.menu(name: string, displayOrder: number, options: { [string]: any }): Menu
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	local old = playerGui:FindFirstChild(name)
	if old then
		old:Destroy()
	end
	local gui = Stud.UI.ScreenGui(name, displayOrder, { Parent = playerGui })
	local win = Stud.UI.Window(gui, options)
	return Stud.wire(gui, win)
end

--- The runtime wiring of a kit menu already built (by `Stud.menu` or by a
--- port of a kit example builder): its sounds and StudMotion.Window, as the
--- kit's example 06 does it.
function Stud.wire(gui: ScreenGui, win: any): Menu
	local sounds = Stud.Motion.CreateSounds(gui:WaitForChild("Sons"))
	local motion = Stud.Motion.Window(gui, win.Fenetre, {
		OnOpen = function()
			for _, hook in openHooks do
				task.spawn(hook)
			end
		end,
	})
	table.insert(motions, motion)
	return { gui = gui, win = win, sounds = sounds, motion = motion }
end

--- Closes the kit menu that is open, if any (one kit menu at a time).
function Stud.closeOpen()
	Stud.Motion.CloseOpen()
end

--- True while a kit menu shows (the old shop waits for none to be open
--- before it gives the other screens back, QuaisShopController).
function Stud.anyOpen(): boolean
	for _, motion in motions do
		if motion.IsOpen then
			return true
		end
	end
	return false
end

--- `hook` runs each time a kit menu opens.
function Stud.onMenuOpen(hook: () -> ())
	table.insert(openHooks, hook)
end

--- Hover / press / release (and the kit's sounds) on a kit button; `onClick`
--- on Activated.
function Stud.bind(button: GuiButton, menu: Menu, onClick: (() -> ())?)
	Stud.Motion.BindButton(
		button,
		if button:FindFirstChild("Face") then 1.05 else 1.06,
		menu.sounds,
		onClick
	)
end

return Stud
