--!strict
-- [COMMUN] Point d'entrée unique du serveur. Ne pas ajouter d'autre Script : créer un ModuleScript
-- dans le dossier de son rôle (Data, Gameplay, Monetization). Il sera chargé automatiquement.
--
-- Chaque module peut exposer :
--   init()  : préparation rapide (connexions, remotes). Appelé pour TOUS les modules d'abord.
--   start() : boucles et travail long. Appelé ensuite, chacun dans son propre thread.

local Net = require(script.Net)

-- Ordre de chargement : les données d'abord, puis le reste.
local FOLDER_ORDER = { "Data", "Gameplay", "Monetization" }

type System = {
	init: (() -> ())?,
	start: (() -> ())?,
}

local systems: { { name: string, module: System } } = {}

for _, folderName in FOLDER_ORDER do
	local folder = script:FindFirstChild(folderName)
	if not folder then
		continue
	end
	for _, child in folder:GetChildren() do
		if child:IsA("ModuleScript") then
			table.insert(systems, { name = folderName .. "/" .. child.Name, module = (require :: any)(child) })
		end
	end
end

Net.init()

for _, entry in systems do
	if entry.module.init then
		entry.module.init()
	end
end

for _, entry in systems do
	local start = entry.module.start
	if start then
		task.spawn(start)
	end
end

print(`[Server] {#systems} système(s) démarré(s)`)
