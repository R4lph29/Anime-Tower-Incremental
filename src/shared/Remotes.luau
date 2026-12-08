--!strict
-- [COMMUN] Liste unique des RemoteEvents du jeu.
-- Le serveur les crée au démarrage (server/Net.luau). Ajouter un remote = ajouter une ligne ici.

export type RemoteName = "BuyIncomeUpgrade"

local NAMES: { RemoteName } = {
	"BuyIncomeUpgrade", -- client -> serveur : acheter un niveau de revenu (aucun argument)
}

return NAMES
