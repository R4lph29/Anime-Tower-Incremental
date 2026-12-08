--!strict
-- [COMMUN] Types partagés entre serveur et client.
-- Modifier en petit commit séparé et le signaler dans la PR (plusieurs rôles en dépendent).

export type PlayerProfile = {
	version: number, -- version du format de sauvegarde (voir server/Data/PlayerData)
	coins: number,
	incomeLevel: number,
}

return {}
