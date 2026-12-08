--!strict
-- [TESTS / CORRECTIONS] Mini lanceur de tests, sans dépendance.
-- Lancer dans Studio (barre de commande, en mode Play ou Run) :
--   require(game.ServerStorage.Tests.Runner).run()
--
-- Chaque fichier `Quelquechose.spec.luau` de ce dossier renvoie une table { ["nom du test"] = function() ... end }.
-- Un test échoue s'il lève une erreur (utiliser assert ou error).

local Runner = {}

function Runner.run(): (number, number)
	local passed, failed = 0, 0
	for _, module in (script.Parent :: Instance):GetDescendants() do
		if not (module:IsA("ModuleScript") and module.Name:match("%.spec$")) then
			continue
		end
		local ok, cases = pcall(require, module)
		if not ok or typeof(cases) ~= "table" then
			failed += 1
			warn(`[Tests] {module.Name} : impossible de charger le fichier ({cases})`)
			continue
		end
		for name, case in cases :: { [string]: () -> () } do
			local success, err = pcall(case)
			if success then
				passed += 1
			else
				failed += 1
				warn(`[Tests] ÉCHEC {module.Name} > {name} : {err}`)
			end
		end
	end
	print(`[Tests] {passed} réussi(s), {failed} échoué(s)`)
	return passed, failed
end

return Runner
