# Anime Tower Incremental

Jeu Roblox incrémental. Le code vit dans ce dépôt (dossier `src/`) et arrive dans Roblox Studio grâce à **Rojo**.
La carte et les modèles se font toujours dans Studio et se sauvegardent dans le fichier de place (`.rbxl`), pas dans Git.

## 1. Installer les outils (une seule fois, sur Windows)

1. Installe [Git](https://git-scm.com/download/win) et [Claude Code](https://claude.com/claude-code).
2. Installe **Rokit**, le gestionnaire d'outils Roblox : télécharge le fichier Windows sur
   [la page des versions](https://github.com/rojo-rbx/rokit/releases), décompresse-le, puis dans PowerShell, depuis ce dossier :
   ```powershell
   .\rokit.exe self-install
   ```
   Ferme et rouvre PowerShell.
3. Récupère le projet et ses outils (Rojo, StyLua, Selene) :
   ```powershell
   cd C:\Roblox
   git clone https://github.com/R4lph29/Anime-Tower-Incremental.git anime-tower
   cd anime-tower
   rokit install
   rojo plugin install
   ```
   La dernière commande ajoute le plugin Rojo dans Roblox Studio.

## 2. Voir le jeu dans Studio

```powershell
cd C:\Roblox\anime-tower
rojo serve
```

Ouvre ta place dans Roblox Studio, onglet **Plugins** → **Rojo** → **Connect**. Le code de `src/` apparaît dans
`ReplicatedStorage`, `ServerScriptService`, `StarterPlayerScripts` et `ServerStorage`. Chaque fichier modifié est mis à jour tout seul.
Lance **Play** : tu dois voir tes pièces monter et un bouton pour acheter du revenu.

Pour sauvegarder les données en test, active dans Studio : **Game Settings** → **Security** → **Enable Studio Access to API Services**.

## 3. Lancer les 6 agents en parallèle

Chaque agent a sa copie du projet (un *worktree*) et sa branche. Ils ne se marchent pas dessus.
Depuis le dossier principal, crée les 6 worktrees une fois :

```powershell
cd C:\Roblox\anime-tower
git worktree add ..\att-equilibrage -b role/equilibrage
git worktree add ..\att-ui           -b role/ui
git worktree add ..\att-gameplay     -b role/gameplay
git worktree add ..\att-donnees      -b role/donnees
git worktree add ..\att-monetisation -b role/monetisation
git worktree add ..\att-tests        -b role/tests
```

Ensuite, ouvre un terminal par agent :

```powershell
cd C:\Roblox\att-ui
claude
```

Et donne-lui son rôle en premier message, par exemple :

> Tu es l'agent **UI**. Lis CLAUDE.md, ne modifie que tes dossiers, et quand une fonctionnalité est prête, ouvre une PR depuis ta branche.

| Agent | Dossier | Ce qu'il touche |
| --- | --- | --- |
| Équilibrage | `att-equilibrage` | `src/shared/Balance/` : prix, gains, courbes |
| UI | `att-ui` | `src/client/UI/` : interface, boutons, effets |
| Gameplay | `att-gameplay` | `src/server/Gameplay/` : tours, progression, règles |
| Sauvegarde / données | `att-donnees` | `src/server/Data/` : DataStore, profils joueurs |
| Monétisation | `att-monetisation` | `src/server/Monetization/`, `src/shared/Monetization/` : Robux, game passes |
| Tests / corrections | `att-tests` | `tests/` et petites corrections partout |

Les fichiers communs (types, liste des remotes, scripts de démarrage) sont listés dans [CLAUDE.md](CLAUDE.md) :
on les change rarement, en petit commit à part.

## 4. Rassembler le travail

1. Chaque agent ouvre une **PR** sur GitHub depuis sa branche. Tu la relis et tu la fusionnes dans `main`.
2. Pour que les autres agents récupèrent les nouveautés, demande-leur : *« mets-toi à jour avec main »*
   (ils font `git fetch origin` puis `git rebase origin/main`).
3. Pour tester le tout, mets le dossier principal à jour et relance Rojo :
   ```powershell
   cd C:\Roblox\anime-tower
   git pull
   rojo serve
   ```

Astuce : pour tester le travail d'un seul agent avant fusion, lance `rojo serve` dans son dossier (`att-ui` par exemple).
Un seul `rojo serve` à la fois sur le port par défaut ; sinon ajoute `--port 34873`.

## 5. Lancer les tests

Dans Studio, en mode **Play**, colle dans la barre de commande (onglet **View** → **Command Bar**) :

```lua
require(game.ServerStorage.Tests.Runner).run()
```

## Structure

```text
default.project.json      correspondance dossiers → Studio (Rojo)
src/shared/               ReplicatedStorage.Shared (lu par serveur et client)
  Balance/                  chiffres et formules       [Équilibrage]
  Monetization/             ID des produits Robux      [Monétisation]
  Util/                     fonctions pures            [commun]
  Types.luau, Remotes.luau  types et remotes           [commun]
src/server/               ServerScriptService.Server
  init.server.luau          démarrage du serveur       [commun]
  Net.luau                  création des remotes       [commun]
  Data/                     sauvegarde                 [Sauvegarde]
  Gameplay/                 règles du jeu              [Gameplay]
  Monetization/             achats                     [Monétisation]
src/client/               StarterPlayerScripts.Client
  init.client.luau          démarrage du client        [commun]
  UI/                       interface                  [UI]
tests/                    ServerStorage.Tests          [Tests]
```
