# Smugglers' Den, étage « Chests » : plan d'implémentation

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

> **Changement du 2026-12-02** : l'action n'est plus une fouille à la pelle. Le personnage se tient dans le carré et frappe un coffre flottant au marteau, en boucle. Tout le jeu est en anglais : chaque texte vu par le joueur est en anglais. Dans le code, `dig*` est devenu `strike*` (commit de renommage après les Tasks 1 à 3).
>
> **Noms du 2026-12-03** : l'étage de zone 1 s'appelle « Smugglers' Den » (id de salle `den`) et la mécanique « Chests » (module `Chests.luau`, définition `QuaisTuning.SmugglersDen`, types `ChestsDef` et `ChestItem`). Ce plan et son design ont été renommés `2026-12-02-smugglers-den-plan.md` et `2026-12-02-smugglers-den-design.md` ; les Tasks faites avant le renommage sont décrites ici avec les noms d'aujourd'hui.

**Goal:** Remplacer les coffres passifs de l'étage 2 par un coffre flottant que le personnage frappe tout seul au marteau dans un carré, avec 10 objets à taux, plafonds, version Shiny et multiplicateurs sur l'argent, les jetons et la chance des Titres, joués dans la vraie salle de la tour, sur un modèle réutilisable par les étages Chests des autres zones.

**Architecture:** Toute la règle est pure et testée en headless : une **définition** d'étage Chests (données, `ChestsDef`) lue par `Chests.luau` (tirage, compte, multiplicateurs), branchée dans `QuaisSession.tick` à la place de `openChests` et dans `Income`. Le serveur sait si le joueur est dans le carré (boîte de `QuaisWorld`, même chemin que `roomAt`). Le client ne fait que montrer : panneau, index, coffre flottant, animation de marteau, objet qui jaillit du coffre, à partir de l'instantané.

**Tech Stack:** Luau `--!strict`, Knit, Rojo, tests `lune run test`, `selene src`, `stylua --check src tests tools lune`, `rojo build -o build.rbxlx`, simulateur `lune run sim`, Studio MCP pour mesurer et vérifier.

**Spec:** `docs/superpowers/specs/2026-12-02-smugglers-den-design.md`

## Global Constraints

- Textes en jeu en anglais. Mécanique : « Chests ». Étage : « Smugglers' Den ». Titre de l'étage : « Smuggler Chests » (sous-titre « Chests »). Coffre : « Smuggler's Chest ». Titre du panneau du butin : « Smuggler's Loot ». Index : « Chest Index ». Argent : « %s money per hit ». Compteur : « %s chests broken ».
- 10 objets pour le Smugglers' Den de zone 1, ids et noms : `nail` Bent Nail, `rope` Frayed Rope, `salt` Salt Crystal, `hook` Rusty Hook, `compass` Cracked Compass, `spyglass` Brass Spyglass, `spice` Spice Tin, `ring` Captain's Ring, `map` Treasure Map, `pearl` Midnight Pearl. Taux de départ 1, 5, 20, 80, 300, 1000, 5000, 25000, 100000, 1000000 ; plafonds 50, 40, 30, 25, 20, 15, 10, 6, 4, 3 (provisoires, simulateur).
- Un coup (`strike`) dure environ 1 s : élan, frappe, retour. À l'impact le coffre tremble, lâche des étincelles, et l'objet trouvé jaillit du coffre. Pas de barre de progression, nulle part.
- Monnaies touchées : `money`, `jetons`, `luck` (chance des Titres). Total par monnaie = 1 + somme des bonus ; bonus d'un objet = `bonus × min(compte, plafond) / plafond`.
- Un objet au MAX est sauté au tirage ; si tout est au MAX, le coup ne donne que de l'argent.
- Chance des Titres = `min(4, bouton) × Chests.multipliers(...).luck` (le plafond 4 reste sur le bouton seul).
- Le Smugglers' Den n'a pas de monnaie propre. Pas de sauvegarde (le jeu n'en a pas encore).
- Le kit est décoratif : ne pas ajouter ses mécaniques ; ne jamais supprimer ni modifier les scripts du kit ou de la place (StepsClient, UIPackClient…) sans décision de l'utilisateur.
- Ne pas toucher `work/`, `studio-snapshot/` (lecture seule), ni les fichiers non suivis qui ne sont pas les nôtres (`.claude/`, `tools/critic/`, `docs/superpowers/specs/2026-12-02-boucle-critique-design.md`).
- Interface dans le style `stud-ui-clean-roblox`, construite avec l'outil `roblox-ui` quand c'est un écran, et avec ForgeGUI (`generation_gui`) aussi (vérifier ses crédits avant : épuisés jusqu'au 2026-12-11).
- Salles et carré construits avec les skills de carte (`roblox-map`, et les skills Studio `rk-plan`, `rk-blockout`, `rk-kit`…), jamais à la main. Chaque sous-agent de Task 4 ou 6 charge ces skills avant de commencer.
- Commits locaux seulement, jamais sur `main`, rien de poussé. Sauvegarde de la place Studio seulement avec l'accord de l'utilisateur, à chaque fois. Tout upload d'asset Roblox (animation) seulement avec son accord.
- Commits finis par `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.
- Objectifs d'économie inchangés : ≥ 1 M/s à l'arrivée au boss (10 graines), ≥ 10 M/s zone max après un rebirth.

## Review Focus

1. Joueur qui sort du carré au milieu d'un intervalle puis revient : pas de coup gratuit, l'horloge repart de zéro (test Task 3).
2. Tous les objets au MAX : le coup paie l'argent, ne trouve rien, ne boucle pas, les Shiny continuent (test Task 2).
3. Chance hostile (0, négative, NaN, énorme) : tirage valide, jamais un objet au-delà de son plafond (test Task 2).
4. Shiny d'un objet jamais trouvé : impossible (test Task 2).
5. Téléport ou mort dans le carré : les coups s'arrêtent le tick suivant, l'animation de marteau s'arrête côté client (tests Task 3 et vérification Task 7).

---

### Task 1: Définition du Smugglers' Den (données et textes) — fait (b2bd160, puis renommage)

**Files:**
- Modify: `src/shared/Config/QuaisTuning.luau` (remplacer l'ancienne liste `contraband` ; retirer de `Income` l'intervalle et la part d'argent des anciens coffres passifs et `contrabandBonusPerFind`)
- Modify: `src/shared/Config/QuaisText.luau` (noms des 10 objets, textes du panneau et de l'index)
- Test: `tests/QuaisTuning.spec.luau` (créer si absent)

**Interfaces:**
- Produces: type `ChestItem = { id: string, oneIn: number, cap: number, bonus: { money: number?, jetons: number?, luck: number? } }` ; type `ChestsDef = { id: string, strikeInterval: number, moneyFraction: number, items: { ChestItem }, shiny: { oneIn: number, factor: number } }` ; `QuaisTuning.SmugglersDen: ChestsDef` (id `"quais"`). Textes : `QuaisText.chestItems[id] = string`, `QuaisText.ui.chests.*`.

- [x] **Step 1: Tests** : 10 objets, ids uniques, `oneIn` strictement croissant en partant de 1, plafonds > 0 décroissants, chaque objet a au moins un bonus > 0, le bonus total au MAX croît avec la rareté pour `money`, `strikeInterval > 0`, `shiny.oneIn > 1`, `shiny.factor > 1`, chaque id a un nom dans `QuaisText.chestItems`.
- [x] **Step 2:** `lune run test`, voir échouer.
- [x] **Step 3:** Écrire la définition (valeurs de la Global Constraints, bonus de départ du tableau du design, `strikeInterval = 1`, `moneyFraction = 0.5`, `shiny = { oneIn = 200, factor = 2 }`) et les textes.
- [x] **Step 4:** `lune run test` : les nouveaux tests passent ; les anciens tests qui lisent `contraband` cassent, c'est attendu, Task 2 et 3 les remplacent. Noter la liste dans le rapport.
- [x] **Step 5: Commit** — b2bd160 (définition de zone 1, 10 objets).

### Task 2: Règles pures du coup — fait (6c1bc7c, puis renommage)

**Files:**
- Modify: `src/shared/Core/Chests.luau` (réécrit)
- Test: `tests/Chests.spec.luau` (réécrit)

**Interfaces:**
- Consumes: `ChestsDef` (Task 1).
- Produces:
  - `export type Finds = { counts: { [string]: number }, shiny: { [string]: number } }`
  - `Chests.rollStrike(def: ChestsDef, rng: Rng, luck: number, finds: Finds): string?` : du plus rare au plus commun, saute les objets au plafond, probabilité `min(1, luck / oneIn)` (luck ≤ 0 ou NaN = 1) ; `nil` si tout est au MAX.
  - `Chests.rollShiny(def, rng, finds): { string }` : pour chaque objet trouvé au moins une fois et dont le Shiny n'est pas au plafond, chance `1 / shiny.oneIn`.
  - `Chests.applyFind(def, finds, id, shiny: boolean): Finds` : copie, plafonnée, ids inconnus ignorés.
  - `Chests.multipliers(def, finds): { money: number, jetons: number, luck: number }` : 1 + somme des bonus (Shiny = bonus × `shiny.factor`), comptes négatifs ou NaN = 0.
  - `Chests.maxed(def, finds): number` (objets au MAX) pour la vue.
  - `Chests.strikeInterval(def, speed): number` : `def.strikeInterval / speed`.

- [x] **Step 1: Tests** : jamais au-delà du plafond sur 10 000 tirages ; objet au MAX jamais tiré et le suivant plus commun le remplace ; tout au MAX → `nil` ; chance 0, -5, NaN = chance 1 ; plus de chance → plus de rares ; Shiny jamais pour un objet à 0 ; `applyFind` ne modifie pas l'entrée ; `multipliers` : vide = {1,1,1}, un objet au MAX = 1 + son bonus, moitié = 1 + bonus/2, comptes hostiles (négatif, NaN, énorme) bornés.
- [x] **Step 2:** voir échouer. **Step 3:** implémenter. **Step 4:** voir passer.
- [x] **Step 5: Commit** — 6c1bc7c (tirage du coup, tirage Shiny et multiplicateurs).

### Task 3: Session et revenus — fait (cb33294, puis renommage)

**Files:**
- Modify: `src/shared/Core/QuaisSession.luau` (`openChests` → `strike`, `chestClock` → `strikeClock`, état `smugglersDen: Finds` + `strikes: number`, champ `striking: boolean`, `QuaisSession.setStriking(s, on)`, instantané)
- Modify: `src/shared/Core/Income.luau` (`moneyMultiplier` lit `Chests.multipliers(...).money` ; `jetonsPerSecond` et le gain de jetons par caisse lisent `.jetons` ; `perSecond` dans la salle `den` = argent par coup / `strikeInterval` seulement quand `striking`)
- Modify: `src/shared/Core/Titres.luau` ou l'appel dans `doRoll` (chance = `min(4, bouton) × .luck`), et `roll.luck` de l'instantané
- Modify: `src/shared/Config/ArbreLayout.luau` (`plus_coffres_1` → effet `strikeSpeed` mul 1.25 ; `chance_contrebande_1` → `strikeLuck` mul 1.5) et `src/shared/Config/QuaisText.luau` (leurs noms : « Strike Speed », « Strike Luck »)
- Modify: `src/shared/Core/BossReference.luau` et `QuaisTuning.Boss.reference` (comptes atteignables du Smugglers' Den, `reference.smugglersDen`)
- Test: `tests/QuaisSession.spec.luau`, `tests/Income.spec.luau`, `tests/Arbre.spec.luau`, `tests/Titres.spec.luau`

**Interfaces:**
- Consumes: Task 2.
- Produces: instantané `snap.smugglersDen = { name, striking: boolean, strikes: number, moneyPerStrike: number, items: { { id, oneIn, count, cap, shiny, shinyCap } }, lastFinds: { seq: number, id: string, shiny: boolean }?, mult: { money, jetons, luck } }`. `QuaisSession.setStriking(s, on: boolean)`.

- [x] **Step 1: Tests** : pas de coup hors du carré même dans la salle ; un coup par `strikeInterval` (÷ `strikeSpeed`) dans le carré ; sortir puis revenir remet l'horloge à 0 ; changer de salle coupe `striking` ; l'argent par coup suit `moneyFraction × payout du Registre × moneyMultiplier` ; un objet trouvé monte `snap.smugglersDen.items` et `lastFinds.seq` ; multiplicateurs des coffres money, jetons (par caisse et par seconde) et luck (au-delà de 4) appliqués ; `Income.perSecond` égale l'argent mesuré dans le carré ; les tests de l'ancien chemin (coffres passifs, contrebande) sont réécrits sur les coups.
- [x] **Step 2:** voir échouer. **Step 3:** implémenter (réutiliser `Chests.luau`, aucune règle dupliquée). **Step 4:** `lune run test` tout vert.
- [x] **Step 5: Commit** — cb33294 (les coups dans la session, multiplicateurs sur l'argent, les jetons et la chance).

### Task 4: La vraie salle, le carré et le coffre (monde)

**Files:**
- Modify: `src/shared/Config/QuaisWorldLayout.luau` (`realRooms.den`, `strikeSquares.den = { center, size }`, `chests.den = { center }` pour le coffre flottant au-dessus du carré, `signs.den` dans la vraie salle, `boards.den` pour le panneau)
- Modify: `src/shared/Core/QuaisWorld.luau` (`QuaisWorld.strikeSquareAt(p): string?`)
- Modify: `src/server/Services/QuaisWorldService.luau` (plus de dalle grise, de `Sortir_den` ni de prompt pour le Smugglers' Den ; construit le carré : marquage au sol, bordure, l'ancre du coffre flottant, et le support du panneau)
- Test: `tests/QuaisWorld.spec.luau`, `tests/QuaisServerLogic.spec.luau`

**Interfaces:**
- Produces: `QuaisWorld.strikeSquareAt(p: Pos): string?` (id de la salle, `den`), `QuaisWorldLayout.boards.den: { center, facing, size }`, `QuaisWorldLayout.chests.den: { center }`.

- [ ] **Step 1: Mesurer dans Studio** (Edit, `execute_luau` en lecture) la salle derrière la porte du Smugglers' Den (porte au centre 5024.268, 295.333, -128.048) : sol, murs, hauteur, place libre pour un carré d'environ 12 × 12, la hauteur libre au-dessus pour le coffre flottant (à portée de marteau, vers 4 studs du sol) et un mur pour le panneau. Noter les mesures dans le rapport.
- [ ] **Step 2: Tests** : `roomAt` renvoie `den` dans la vraie salle ; `strikeSquareAt` vrai au centre du carré, faux à 1 stud dehors et dans le reste de la salle ; la porte du Smugglers' Den fait entrer à pied (plus de téléport vers x 12090) ; le carré est dans la salle ; le coffre est au-dessus du carré.
- [ ] **Step 3:** voir échouer. **Step 4:** implémenter ; `QuaisServerLogic.step` appelle `QuaisSession.setStriking(s, QuaisWorld.strikeSquareAt(pos) ~= nil)`. **Step 5:** voir passer.
- [ ] **Step 6: Commit** — `feat(den): the Smugglers' Den in its real tower room, with its square and its chest`.

### Task 5: Vue et textes (panneau et index) — fait

**Files:**
- Modify: `src/shared/Core/QuaisView.luau` (lignes du panneau de la salle → `QuaisView.lootBoard(snap)` ; `QuaisView.chestIndex(snap)` avec bonus et Shiny ; `roomPercent` sur les nouveaux comptes)
- Test: `tests/QuaisView.spec.luau`, `tests/QuaisClientLogic.spec.luau`

**Interfaces:**
- Produces: `QuaisView.lootBoard(snap): { title, strikes: string, rows: { { name, odds: string, state: string, maxed: boolean, color } }, moneyPerStrike: string }?` ; `QuaisView.chestIndex(snap): { { name, odds, progress: string, bonuses: { string }, maxed, shiny: string } }`.

- [x] **Step 1: Tests** : titre « Smuggler's Loot » ; 10 lignes dans l'ordre ; « 1/20 », « 1/1K », « 1/1M » ; commun affiché « Common » ; « 7/30 » puis « MAX » ; « 5.2K chests broken » ; « 1.2K money per hit » ; index : bonus en texte (« Money x1.5 ») et ligne « Shiny » ; objet jamais trouvé caché comme aujourd'hui ; pas d'instantané → `nil`.
- [x] **Step 2–4:** échouer, implémenter, passer.
- [x] **Step 5: Commit** — 57f351f (vues du panneau et de l'index).

### Task 6: Client (panneau, index, coffre, marteau, objet qui jaillit)

**Files:**
- Create: `src/client/Controllers/QuaisChestsController.luau` (panneau SurfaceGui sur `boards.den` ; coffre flottant sur `chests.den` : rotation lente et flottement ; animation de marteau quand `snap.smugglersDen.striking` ; à chaque coup le coffre tremble et lâche des étincelles ; objet qui jaillit du coffre à chaque nouveau `lastFinds.seq`)
- Modify: `src/client/Controllers/QuaisIndexController.luau` (cartes : nom, taux, bonus, barre MAX x/y, Shiny)
- Modify: `src/client/Controllers/QuaisPanelController.luau` (le Smugglers' Den n'utilise plus les lignes des anciens coffres)
- Create si besoin: `ui/LootBoard.json` (+ modèle construit par `roblox-ui`)

- [ ] **Step 1: Animation de marteau** : en faire une R15 en boucle d'environ 1 s, en trois temps (élan, frappe, retour), l'impact au moment où le coup compte (agent `roblox-asset-anim` ou `generate_animation` de Studio) ; **demander l'accord de l'utilisateur avant tout upload** ; en attendant, le marteau (outil ou pièce soudée à la main) se balance par un tween côté client, que l'animation remplacera.
- [ ] **Step 2:** Coffre flottant, panneau et index construits et branchés ; pas de barre de progression ; `selene`, `stylua`, `rojo build` verts.
- [ ] **Step 3: Vérifier en Play** (Studio MCP) : entrer dans le carré → le marteau frappe, le coffre tremble et étincelle, « chests broken » monte ; sortir → arrêt ; un objet trouvé jaillit du coffre à l'impact et monte au panneau ; captures d'écran.
- [ ] **Step 4: Commit** — `feat(den): chest, hammer, board and index cards on the client`.

### Task 7: Simulateur, réglage, contrat

**Files:**
- Modify: `tools/sim_quais/simulate.luau` (coffres passifs → coups ; multiplicateurs des coffres money, jetons, luck ; temps passé dans le carré), `lune/sim.luau`
- Modify: `src/shared/Config/QuaisTuning.luau` (taux, plafonds, bonus, `strikeInterval`, `moneyFraction`, Shiny, `Boss.reference`) et le journal en fin de fichier
- Modify: `docs/quais-client-contract.md` (instantané `smugglersDen`)
- Test: `tests/QuaisSim.spec.luau`

- [ ] **Step 1:** Porter les coups dans le simulateur (réutiliser `Chests.luau`, pas de copie de règles).
- [ ] **Step 2:** `lune run sim` ; régler jusqu'à : ≥ 1 M/s au boss sur les 10 graines, ≥ 10 M/s zone max après un rebirth, ~12 min dans le Smugglers' Den au premier passage, au moins les 5 premiers objets au MAX avant le boss, les 3 derniers rares pour les retours.
- [ ] **Step 3:** Noter le run dans le journal de `QuaisTuning` ; mettre à jour le contrat.
- [ ] **Step 4:** `lune run test`, `selene src`, `stylua --check src tests tools lune`, `rojo build -o build.rbxlx` verts.
- [ ] **Step 5: Commit** — `tune(den): strike numbers from the simulator`.

## Vérification

- Les quatre gates vertes et `lune run sim` dans les objectifs.
- En Play (Studio) : porte du Smugglers' Den → vraie salle à pied ; carré : marteau, coffre qui tremble, « chests broken » qui monte, objets qui jaillissent du coffre, panneau à jour ; sortir : arrêt ; index : cartes et MAX ; multiplicateurs visibles sur l'argent par seconde et les jetons ; pas de barre de progression ; captures d'écran à chaque étape.
- Rien poussé ; place sauvegardée seulement avec l'accord de l'utilisateur.
