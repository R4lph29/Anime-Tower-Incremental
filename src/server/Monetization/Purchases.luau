--!strict
-- [MONÉTISATION] Achats Robux : Developer Products (ProcessReceipt) et Game Passes.
-- Les ID sont dans Shared/Monetization/Products. Règles à respecter :
--   * MarketplaceService.ProcessReceipt ne doit être défini qu'ICI, une seule fois dans tout le jeu.
--   * Ne renvoyer PurchaseGranted qu'après avoir réellement donné l'objet et sécurisé la sauvegarde.
--   * Ne jamais faire confiance au client pour dire « j'ai acheté ».

local Purchases = {}

function Purchases.init()
	-- Rien pour l'instant : aucun produit n'est encore créé.
end

return Purchases
