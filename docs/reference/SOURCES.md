# Références et skills utilisés (état du 2026-12-05)

Liste pour savoir ce qui existe déjà. Les chemins sont relatifs à la racine du projet.

## 1. Références visuelles (images du propriétaire, ou faites à partir de ses captures)

| Dossier | Contenu | Usage |
|---|---|---|
| `docs/reference/jungle-sim/` (102 fichiers) | Pages de fossiles 04 à 12, cartes d'index 13 à 15, barres de monnaie 16, niveaux 17 à 21, téléport par zone 22 à 32, améliorations 33 et 34, boutique 35 à 37, titres 38 à 47, et autres | Fossiles et panneaux de butin (règle 117), index (111), téléport (119), titres |
| `docs/reference/titles-world1/` (13 fichiers + README) | Inventaire des titres du monde 1 (5 zones, haut et bas), salles d'amélioration des titres | Conception des titres (`docs/titles-progression.md`) |
| `docs/reference/shop-world1/` (7 + README) | Boutique du monde 1 | Référence de la boutique |
| `docs/reference/shop-world2/` (5 + README) | Boutique du monde 2 (pets) | Système de pets du monde 2, pas encore conçu |
| `docs/reference/ref-rebirth-game-loop/` (4 fichiers + README) | Fusion du noyau, rituels de l’âme, éveil des perles, conversion des larves | Références de rebirth et de conversion propres aux boucles de ressources (règles 51–52) |
| `docs/reference/boss/` (8 fichiers) | Références du boss | Boss |
| `docs/reference/stairs/` (5 fichiers) | Références d'escaliers | Escaliers |
| `docs/reference/checks/` (213 fichiers) | Nos captures de contrôle en Play (win_*, v3_*, layers_*, boost_*, chest6_*, etc.) | Vérifier chaque écran |
| `ui/concepts/` (7 fichiers) | Concepts validés : `titles_window.png`, `chest_index_window_v2.png`, `teleport_window_v2.png`, `roll_hud_concept.png`, feuille `layers_sheet.png` | Cibles des fenêtres |
| `ui/concepts/layers/` (6) et `ui/concepts/layers2/` (14) | Couches Codex sur fond blanc (6) et transparentes (14), `asset_ids.json` | Couches uploadées (Layers.luau) |
| `ui/mockups/` (6) | Maquettes : GuideSign, LootBoard, MoneyHud, RollHud, TitlesIndex, TitlesUpgrades | Anciennes maquettes |
| `ui/icons/raw/` (13) | Icônes Codex : billet, jeton, chest_*, clover, dice, crate_spawn, crate_value, server_boost, shop_basket, index_jewels | Icônes (`asset_ids.json`) |
| `ui/places/` (6) | Images des lieux pour le Téléport (registre, den, caisses, arbre, titres, boss) | Uploadées, `Layers.PLACE_PICTURES` |

Références de style à ne jamais copier : noms, personnages et illustrations du jeu de référence. Nos noms et notre art restent les nôtres.

## 2. Skills utilisés pour la conception

**Interface et Roblox (Claude Code, skills installés) :**
- `stud-ui-clean-roblox` : kit Stud UI (boutons 3D, fenêtres, cartes, sunbursts, couleurs par sens) ; fichiers `StudUI.luau`, `StudMotion.luau`, `Stud.luau`.
- `roblox-ui` : construction d'interfaces depuis une spec, vérification de mise en page (`verify_ui`).
- `roblox-gui` : boutons tactiles, lisibilité sur téléphone.
- `roblox-code` : code Luau, modules purs avec specs, quatre gates (rojo, lune, selene, stylua).
- `roblox-studio-mcp` : travail dans Studio (scripts, captures, Play).
- `roblox-collaboration-mode` : chargé en premier pour toute tâche Roblox.
- `roblox-lighting` : lanternes, lumières, reflets.
- `roblox-monetization` : achats, produits développeur, ProcessReceipt (boost).
- `roblox-security` : contrôle des données côté serveur, remotes.
- `roblox-data` : sauvegardes, DataStore (boosters, leaderboards).
- `roblox-map` : cartes et zones (référence pour la carte du jeu).
- `roblox-sfx` : choix et vérification des sons.
- `roblox-texture-gen`, `roblox-3d-model`, `roblox-animation` : textures, modèles 3D, animations (pour les props).
- `roblox-game-design`, `roblox-player-psychology`, `roblox-growth-design` : économie et progression.
- `create-roblox-game` : cadre du projet complet (recherche, design, code, art, playtest).
- `codex-image:generate` et `codex-image:status` : génération d'images (icônes, couches, lieux) via Codex CLI.
- `superpowers:*` (brainstorming, writing-plans, subagent-driven-development, verification-before-completion, systematic-debugging) : méthode de travail et vérification avant de dire « fini ».
- `fwjelaa:fwjelaa-worldbuilding` et `fwjelaa:make-map` : conception de monde et de cartes (lecture seulement).
- `quality-score` : grille de notation de la qualité des mondes.

**Blender et modèles (pour les props du décor) :** `blender-image-to-3d`, `game-asset-modeling`, `reference-modeling`, `uv-guided-texturing`, `environment-artist`, `use-3d-software`.

**Documents :** `docx`, `pdf`, `xlsx`, `pptx` (si besoin d'exporter), `dataviz` (graphiques).

## 3. Règles et mémoire

- Règles du projet : `docs/reference/RULES.md` (1 à 119).
- Passation : `docs/HANDOFF.md`.
- Économie des titres : `docs/titles-progression.md`.
- Mémoire de travail du propriétaire : dossier `.claude` de son profil (hors dépôt).
