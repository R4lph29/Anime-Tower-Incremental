# Passation : où on en est (2026-12-04)

Document pour reprendre le projet (Les Quais, branche `feature/design-quais`) sans l'historique de conversation.

## 1. Lire d'abord, dans cet ordre
1. `docs/reference/RULES.md` : toutes les règles (1 à 112). C'est la source. Chaque correction du propriétaire y est ajoutée le jour même.
2. `docs/titles-progression.md` : équilibrage des titres (zones, échelle des chances, bonus, index de chance +2,5 % par titre).
3. Ce fichier pour l'état courant.

Fiches de mémoire de travail (hors dépôt, dans le profil Claude du propriétaire) : elles reprennent les préférences de travail. Les règles importantes sont déjà dans RULES.md.

## 2. Règles de travail (rappel)
- Langue : répondre au propriétaire en français, simple. Les textes du jeu sont en anglais.
- Git : ne jamais pousser, ne jamais toucher à `main`, ne commiter que sur demande explicite. Garder le travail non commité du propriétaire.
- Studio : une sauvegarde (`save_place`) demande un accord à chaque fois. Dernière sauvegarde : v333. Ne jamais arrêter une partie (Play) lancée par le propriétaire.
- Uploads (images, icônes, modèles) : seulement après accord en chat (règle 48).
- Ne pas toucher à `work/`, ni à `studio-snapshot/` (lecture seule), ni aux fichiers du boss (`BossPattern.luau`, `RonceAnim.luau`, `RonceClips.luau`).
- Ne jamais dire « the Den » au propriétaire : dire « la salle des coffres ».
- Gates avant de dire « fini » : `rojo build default.project.json -o "$TEMP/b.rbxl"`, `lune run test`, `selene src`, `stylua --check src tests`.
- Le test « titres vitesse is useful » est rouge depuis longtemps (`tests/QuaisSim.spec.luau`). Il est connu et attend une décision (voir section 4).

## 3. État des chantiers

### Bouton boost (règle 107, 108, 112)
- Fait : bouton x2 en bas à droite, bandeau « X just boosted the whole server x2! », minuteur, tableau Top Boosters, confettis dorés, commande DevBoost (Studio seulement).
- Règle 112 : le x2 touche seulement les multiplicateurs principaux (argent, monnaies, chance). Il ne touche pas au gain fixe d'un coup de coffre (`Income.moneyPerStrike`), ni aux coûts.
- Vérifié : specs passent (669). Captures dans `docs/reference/checks/boost_*.jpg`.
- Reste : créer le produit Robux à 99 (l'id va dans `QuaisTuning.ServerBoost.productId`, actuellement 0 = « Coming soon »), uploader `ui/icons/raw/server_boost.png` (accord requis).
- Points ouverts : `HUDServer` du kit peut aussi traiter les achats (un seul traitement ProcessReceipt doit exister) ; le kit tient son propre argent (`PlayerData_v1`) et peut entrer en conflit avec `leaderstats.Cash`.

### Fenêtres Titres, Index, Téléport (règles 110, 111)
- Reconstruites en Stud UI, captures dans `docs/reference/checks/win_*.jpg`.
- Logique pure : `src/shared/Core/QuaisWindows.luau` (+ `tests/QuaisWindows.spec.luau`).
- Carte partagée : `src/client/QuaisUi/WindowCard.luau`.
- Couches Codex branchées (module `src/client/QuaisUi/Layers.luau`) : bouton Roll, filtres, cartes, case « n/N found », cartes de lieu, Go, cadenas. Captures `docs/reference/checks/layers_*.jpg`.
- Écarts connus : Roll vert (le concept est doré) ; cartes plus sombres que le concept ; cadre de fenêtre et bandeau encore du kit ; icône Index encore le diamant du kit ; clics non testés en Play ; aucun titre débloqué dans le profil de test.
- Hauteur en mètres : 0,28 m par stud, valeurs 8, 15, 29, 36, 49, 56 m. La liste des joueurs (règle 109) doit utiliser la même fonction.
- Chance de l'index des titres (règle 105, +2,5 % par titre trouvé) : pas encore codée, emplacement réservé.

### Couches et icônes d'interface
- Couches (fond transparent) : `ui/concepts/layers2/` (14 fichiers). Ids uploadés dans `ui/concepts/layers2/asset_ids.json`.
- Couches anciennes sur fond blanc : `ui/concepts/layers/` (6 fichiers, dont `index_header_icon.png` = les bijoux, à détourer).
- Icônes déjà sur Roblox (ids dans `src/client/QuaisUi/Icons.luau`) : frequence, vitesse, titresChance, titresVitesse, valeur, apparition. Billet déjà uploadé.
- En attente d'upload (accord requis) : `ui/icons/raw/shop_basket.png` (panier de la boutique, fond transparent), `ui/icons/raw/index_jewels.png` (bijoux de l'Index, fond transparent, détouré), `chest_more_loot.png`, `chest_faster_hits.png`, `chest_luck.png`, `server_boost.png`.
- Ne pas remettre d'icône Codex au hasard : les règles 28, 38, 39 et 98 demandent une icône par bouton, du bon style.
- Le bouton Boutique garde le panier ChatGPT (règle 106). L'icône Index n'est pas un coffre (règle 106).

### Roll de titres
- Question ouverte : baisser le prix de la vitesse de roulement des titres (test rouge, voir section 4).

## 4. Décisions en attente du propriétaire
1. Uploader les icônes en attente (panier, bijoux, trois icônes de coffre, icône du boost).
2. Baisser le prix de la vitesse de roulement des titres ? (test « titres vitesse is useful » rouge)
3. Créer le produit Robux à 99 et donner son id.
4. Traiter ou non les achats déjà gérés par le kit `HUDServer`, et le conflit `leaderstats.Cash`.
5. Refaire le bouton Roll en doré et éclaircir les cartes (couches).
6. Sauvegarder Studio (v333 est la dernière) : accord à donner.
7. Musiques : la génération ForgeGUI demande un plan payant ; le propriétaire doit en choisir une piste.

## 5. Problèmes techniques connus
- Modules en double dans Studio : deux connexions Rojo ouvertes. Fermer une connexion avant la prochaine sauvegarde, sinon les doublons sont enregistrés.
- L'upload d'images passe par un petit serveur local temporaire (`python -m http.server` sur 127.0.0.1) : l'outil n'accepte que des adresses http. Le serveur doit être arrêté après usage.
- `Target is closed` à l'upload : Studio était probablement occupé. Vérifier l'état avec `get_studio_state` avant de réessayer.
- Codex image : utiliser des chemins absolus `C:/...` (pas `/c/...`), et `tail` plutôt que `grep` sur la sortie.
- Les fichiers `.luau` utilisent des tabulations : vérifier avec `cat -A` avant une modification.

## 6. Fichiers de travail utiles
- Briefs des agents : `.superpowers/sdd/2026-12-04-review-fixes/` (chest6, boost, windows).
- Captures de contrôle : `docs/reference/checks/`.
- Concepts validés : `ui/concepts/titles_window.png`, `chest_index_window_v2.png`, `teleport_window_v2.png`.
- Références : `docs/reference/titles-world1/`, `docs/reference/shop-world1/`, `docs/reference/shop-world2/`, `docs/reference/jungle-sim/`.
- Ne pas commiter : `.claude/`, `tools/critic/`, `graphify-out/`, `assets/`, `.superpowers/`, `docs/superpowers/specs/2026-12-02-boucle-critique-design.md`.

## 7. Mise à jour du 2026-12-05 (fin de session du 2026-12-04)

- **Sauvegarde Studio :** version 355 (la précédente était v333). Pas de commit : 163 fichiers modifiés non commités sur `feature/design-quais`.
- **Doublons Studio :** les deux connexions Rojo ont créé des modules en double (dont `Rule`, `FindsHeadBand`, `Spare` sur le panneau Bonuses). Ils ont pu être sauvegardés en v355. À faire en premier : fermer une connexion Rojo, reconnecter, retirer les doublons, resauvegarder.
- **Icônes uploadées et branchées :** panier (Shop), bijoux (Index, menu et en-tête de fenêtre), trois icônes de salle des coffres (More Loot, Faster Hits, Chest Luck), icône boost. Ids : `ui/icons/raw/asset_ids.json`, `src/client/QuaisUi/Icons.luau`, `QuaisBoostController`, `QuaisMenuController` (`SHOP_ICON`).
- **Couches de fenêtres uploadées et branchées :** `src/client/QuaisUi/Layers.luau`.
- **Images des six lieux uploadées :** `Layers.PLACE_PICTURES` (registre, den, caisses, arbre, titres, boss). Sources dans `ui/places/`.
- **Règles 113 à 119 ajoutées** dans `docs/reference/RULES.md` :
  - 113 : pas de son sur les clics ou survols des boutons d'interface, sons plus bas, son de butin seulement pour un objet nouveau ;
  - 114 : titre non possédé = « ??? » sans bonus ;
  - 115 : bandeau noir du boss retiré ;
  - 116 : toutes les lanternes allumées ;
  - 117 : panneaux de butin et de bonus refaits sur les références fossiles ;
  - 118 : « Den » n'existe pas : « The Smuggler's Chest » ;
  - 119 : Téléport par zones, « ??? » tant que le lieu n'est pas atteint, défilement vertical.
- **Fenêtres :** Titres, Index et Téléport refaites et vues en capture (`docs/reference/checks/v3_*.jpg`).
- **Décor :** panneaux et lanternes faits (`v3_loot_board.jpg`, `v3_bonus_board.jpg`, `v3_lanterns.jpg`). Le titre du panneau de butin est « Smuggler's Chest Loot » : la règle 10 dit encore « Smuggler's Loot ». À confirmer.
- **Sons :** plus de son sur les boutons de nos menus (`StudMotion`, `Sfx`), volumes divisés par deux, son de butin pour un objet nouveau (`QuaisFinds`). **Reste :** le script `MainHUD.HUDController` du kit dans le place joue encore ses propres sons de clic. Solution : mettre `SoundsEnabled = false` sur ce script dans Studio. Pas fait, l'accord du propriétaire est demandé.
- **Tests :** 679 passent, un rouge connu (« titres vitesse is useful »).
- **Décisions ouvertes :** couper les sons du kit ; confirmer le titre du panneau de butin ; prix de la vitesse des titres ; produit Robux 99 ; traitement des achats par `HUDServer` du kit ; `leaderstats.Cash` ; lieux non vérifiés en jeu (aucun lieu atteint dans le profil de test).

## 8. Mise à jour du 2026-12-08 : reprise à zéro de la conversation

Lire ce fichier + `docs/reference/RULES.md` (1 à 119) + `docs/reference/SOURCES.md` suffit pour reprendre. Inutile de relire l'ancienne conversation.

### Organisation en cours : quatre sessions en parallèle (même dossier, vue divisée)
| Session | Rôle | Fichiers à elle seule |
|---|---|---|
| Gameloop | boucles de jeu côté serveur | `src/shared/Core/` (Caisses, Arbre, BossFight, BossReference, TitleReel, Titres, QuaisWorld, QuaisSession, QuaisServerLogic, QuaisRequests, QuaisFinds, ChestBoard), `src/server/Services/` + leurs specs |
| Économie | prix, gains, équilibrage | `QuaisTuning.luau`, `Income.luau`, `docs/titles-progression.md`, `docs/economy-zone1.md` + specs Income, QuaisTuning, QuaisSim, ServerBoost |
| Game design | audit de la zone 1 (documents seulement) | `docs/design/` |
| HUD | interface, Studio, Rojo, Play | tout `src/client/`, `QuaisText.luau`, `ui/` + specs client |

- Règles nouvelles : chaque session écrit dans `docs/reference/rules-inbox/<session>.md`. La session principale les reporte dans `RULES.md`.
- **Une seule session utilise Studio, Rojo serve et Play : HUD.** Deux connexions Rojo créent des modules en double.
- Aucune session ne commite, ne pousse ni ne change de branche.

### État vérifié (2026-12-08)
- Gates : `rojo build` OK, `stylua` OK, `lune run test` 680 passent et 1 échec connu, `selene` 1 avertissement (`QuaisChestsController.luau:501`, fichier HUD).
- Dernière sauvegarde Studio : v355. Pas de commit (environ 163 fichiers modifiés au propriétaire).

### Erreurs et points ouverts
1. Test rouge « titres vitesse is useful » (`tests/QuaisSim.spec.luau`) : décision de prix à prendre avec le propriétaire (session Économie).
2. Modules en double dans Studio (Rule, FindsHeadBand, Spare, WindowCard, QuaisWindows), peut-être déjà sauvegardés en v355 ; sous-titre du panneau de bonus brouillé en Play (session HUD).
3. Sons du kit : `SoundsEnabled = false` sur `MainHUD.HUDController`, en attente d'accord.
4. Titre du panneau de butin : « Smuggler's Chest Loot » ou « Smuggler's Loot » (règle 10) : à confirmer.
5. Produit Robux du boost : `QuaisTuning.ServerBoost.productId = 0`.
6. `HUDServer` du kit (ProcessReceipt) et `leaderstats.Cash` : conflits possibles, non traités.
7. Non vérifié en jeu : titres possédés, lieux atteints, clics Go / équiper.
8. Le client Knit ne démarre parfois pas en Play lancé par le MCP : tester en Play normal.

### Sur quoi avancer (ordre conseillé)
1. HUD : nettoyer les doublons Studio, resauvegarder (avec accord).
2. Économie : trancher le test rouge, puis tableau d'équilibrage de la zone 1.
3. Game design : audit zone 1, puis répartir ses propositions aux autres sessions.
4. Gameloop : états des lieux faits, attend le premier point choisi par le propriétaire.
5. Ensuite : rebirth, puis zone 2 (verrou x10), après les jeux de chaque étage.
