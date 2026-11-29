--!strict
-- Anime Tower Incremental - server entry point.
-- Boots Knit (Services). Keep this file to the boot only; logic lives in Services.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Knit = require(ReplicatedStorage.Packages.Knit)

local services = script:FindFirstChild("Services")
if services then
	Knit.AddServices(services)
end

Knit.Start()
	:andThen(function()
		-- BUILD STAMP. If this line is not in Output on Play, Studio is not running
		-- the code on disk: check that the Rojo plugin is connected and syncing.
		print("[Anime Tower] Server started - BUILD socle")
	end)
	:catch(warn)
