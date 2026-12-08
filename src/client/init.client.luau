--!strict
-- [COMMUN] Point d'entrée unique du client. Ne pas ajouter d'autre LocalScript : créer un
-- ModuleScript dans client/UI (ou un nouveau dossier de rôle ajouté à FOLDER_ORDER).
-- Même principe que le serveur : init() pour tous, puis start() dans un thread séparé.

local FOLDER_ORDER = { "UI" }

type Controller = {
	init: (() -> ())?,
	start: (() -> ())?,
}

local controllers: { Controller } = {}

for _, folderName in FOLDER_ORDER do
	local folder = script:FindFirstChild(folderName)
	if not folder then
		continue
	end
	for _, child in folder:GetChildren() do
		if child:IsA("ModuleScript") then
			table.insert(controllers, (require :: any)(child))
		end
	end
end

for _, controller in controllers do
	if controller.init then
		controller.init()
	end
end

for _, controller in controllers do
	local start = controller.start
	if start then
		task.spawn(start)
	end
end
