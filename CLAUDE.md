# Anime Tower Incremental : règles pour les agents

Jeu Roblox incrémental, code en Luau, synchronisé dans Studio avec Rojo (`default.project.json`).
Plusieurs agents travaillent en même temps, chacun dans son propre worktree Git et sur sa propre branche.
Réponds et écris les commentaires en français.

## Ton rôle et tes dossiers

Au début de la session, l'utilisateur te dit quel est ton rôle. Tu ne modifies que les dossiers de ton rôle.

| Rôle | Branche | Dossiers à toi |
| --- | --- | --- |
| Équilibrage | `role/equilibrage` | `src/shared/Balance/` |
| UI | `role/ui` | `src/client/UI/` |
| Gameplay | `role/gameplay` | `src/server/Gameplay/` |
| Sauvegarde / données | `role/donnees` | `src/server/Data/` |
| Monétisation | `role/monetisation` | `src/server/Monetization/`, `src/shared/Monetization/` |
| Tests / corrections | `role/tests` | `tests/` (et corrections ponctuelles ailleurs, voir plus bas) |

Fichiers **communs** (à tout le monde, donc à personne) :
`src/shared/Types.luau`, `src/shared/Remotes.luau`, `src/shared/Util/`, `src/server/init.server.luau`,
`src/server/Net.luau`, `src/client/init.client.luau`, `default.project.json`, `rokit.toml`, `stylua.toml`,
`selene.toml`, `CLAUDE.md`, `README.md`.

- Si tu dois changer un fichier commun : changement minimal, dans un commit à part dont le message commence par `[COMMUN]`, et dis-le dans la description de la PR.
- Si tu as besoin d'un changement dans le dossier d'un autre rôle : ne le fais pas. Écris ce qu'il faut dans la description de ta PR (section « Demandes aux autres rôles ») ou dis-le à l'utilisateur.
- Rôle Tests / corrections : tu peux corriger un bug ailleurs, en petit commit séparé `[FIX] dossier : description`, sans réécrire le reste du fichier.

## Où va le code

| Code | Dossier |
| --- | --- |
| Logique qui décide (argent, achats, progression) | `src/server/<Rôle>/`, toujours côté serveur |
| Affichage, effets, clics du joueur | `src/client/UI/` |
| Chiffres et formules d'équilibrage | `src/shared/Balance/` |
| Fonctions pures utiles des deux côtés | `src/shared/Util/` |
| Types partagés | `src/shared/Types.luau` |
| Noms des RemoteEvents | `src/shared/Remotes.luau` |
| Tests | `tests/Nom.spec.luau` |

Correspondance Rojo :
`src/shared` → `ReplicatedStorage.Shared`, `src/server` → `ServerScriptService.Server`,
`src/client` → `StarterPlayer.StarterPlayerScripts.Client`, `tests` → `ServerStorage.Tests`.

## Règles de code

- Chaque fichier commence par `--!strict` et un commentaire `-- [RÔLE] ce que fait le fichier`.
- Un seul `Script` (`src/server/init.server.luau`) et un seul `LocalScript` (`src/client/init.client.luau`). Tout le reste est un ModuleScript (`.luau`).
- Un nouveau système = un ModuleScript dans le dossier de ton rôle, qui expose `init()` (préparation rapide) et/ou `start()` (boucles). Il est chargé automatiquement. Exemple complet à copier : `src/server/Gameplay/Income.luau`.
- Le serveur décide de tout. Le client affiche et envoie des demandes. Chaque remote reçu est validé côté serveur (types, valeurs, droit de le faire). Passer par `Net.on(...)`.
- Pas de `_G` ni de `shared` : toujours `require` explicite.
- Les données du joueur passent par `PlayerData.get(player)`. Seul le rôle Sauvegarde touche à `DataStoreService`.
- `MarketplaceService.ProcessReceipt` n'est défini que dans `src/server/Monetization/`.
- Les chiffres (prix, gains, temps) vont dans `src/shared/Balance/`, pas en dur dans le gameplay ou l'UI.
- Formatage : `stylua src tests` si l'outil est installé (tabulations, 120 colonnes). Lint : `selene src tests`.

## Git

- Travaille uniquement sur ta branche `role/...`, dans ton worktree. Jamais de commit direct sur `main`, jamais de `push --force` sur `main`.
- Petits commits clairs en français.
- Avant d'ouvrir une PR : `git fetch origin` puis `git rebase origin/main`, et règle les conflits sans écraser le travail des autres.
- Une PR par fonctionnalité, avec : ce qui change, comment le tester dans Studio, et les demandes aux autres rôles.
- Les tests se lancent dans Studio (barre de commande, en Play) : `require(game.ServerStorage.Tests.Runner).run()`.
