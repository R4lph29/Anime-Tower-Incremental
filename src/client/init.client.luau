--!strict
-- Anime Tower Incremental - client entry point.
-- Boots Knit (Controllers). Keep this file to the boot only; logic lives in Controllers.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Knit = require(ReplicatedStorage.Packages.Knit)

local controllers = script:FindFirstChild("Controllers")
if controllers then
	Knit.AddControllers(controllers)
end

Knit.Start()
	:andThen(function()
		-- BUILD STAMP - see the note in the server boot.
		print("[Anime Tower] Client started - BUILD socle")
	end)
	:catch(warn)
