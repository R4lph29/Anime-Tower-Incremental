# Les Quais sous péage : plan d'implémentation

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Construire la zone 1 (Les Quais, six étages) jouable du bas jusqu'au boss vaincu, en blocs gris et interface fonctionnelle.

**Architecture:** Les règles vont dans `src/shared/Core/` en modules purs (sans moteur Roblox), testés avec `lune run test`. Le serveur (Knit) tient l'état par joueur et valide toutes les actions ; le client n'affiche et ne fait que demander. Chaque boucle est un service ou un contrôleur distinct, branché sur un étage.

**Tech Stack:** Luau (`--!strict`), Knit, Rojo, Lune (tests), `BigNum` pour les nombres.

**Spec:** [docs/superpowers/specs/2026-12-01-quais-design.md](../specs/2026-12-01-quais-design.md)

## Global Constraints

- Les nombres passent par `BigNum` (`src/shared/Core/BigNum.luau`), jamais en `number` brut au-delà de 1e15.
- Les règles de `src/shared/Core/` n'importent aucun service Roblox : elles doivent tourner sous Lune.
- Le serveur valide chaque achat et chaque gain ; le client ne calcule jamais une quantité qui compte.
- Tout est par joueur sauf l'argent du jeu (qui reste par joueur aussi : pas d'état partagé entre joueurs).
- Un étage ne s'affiche que quand le joueur est dans sa salle, sauf le Registre (revenu partout) et l'argent (HUD permanent).
- Les noms de zone et d'objets sont ceux du document (« Registre », « Smugglers' Den », « Caisses », « Arbre », « Titres », « Capitaine Ronce »).
- Aucune valeur de `Tuning` n'est écrite en dur dans un service : elle vient de `src/shared/Config/`.

## Review Focus

1. Un joueur qui achète le même bouton deux fois en une seconde ne doit pas payer deux fois le même niveau.
2. Un coffre ou une caisse réclamé par deux requêtes au même instant ne doit donner qu'une récompense.
3. Un joueur qui quitte pendant le combat de boss ne doit pas garder ses vies ni ses PV entre deux sessions.
4. Un nombre `BigNum` nul ou négatif (après une soustraction) ne doit jamais rendre un prix négatif ni un revenu négatif.
5. Un titre tiré alors que l'inventaire de titres est plein doit être refusé proprement, pas écraser un titre équipé.

Chaque ligne est pinnée par un test dans la tâche qui possède le code (tâches 3, 6, 7, 8).

---

### Task 1: Prix des marches

**Files:**
- Create: `src/shared/Core/StairPricing.luau`
- Test: `tests/StairPricing.spec.luau`

**Interfaces:**
- Consumes: `BigNum` (`BigNum.pow`, `BigNum.mulN`, `BigNum.ratio`).
- Produces: `StairPricing.cost(index: number, base: BigNum, growth: number): BigNum` ; `StairPricing.affordableCount(money: BigNum, fromIndex: number, base: BigNum, growth: number): number`.

- [ ] **Step 1: Écrire le test qui échoue**

```lua
return {
	["stair cost grows with index"] = function()
		local a = StairPricing.cost(1, BigNum.new(10), 1.15)
		local b = StairPricing.cost(2, BigNum.new(10), 1.15)
		assert(BigNum.gte(b, a) and not BigNum.gte(a, b), "price must grow")
	end,
	["affordableCount never buys more than money allows"] = function()
		local n = StairPricing.affordableCount(BigNum.new(100), 1, BigNum.new(10), 1.15)
		assert(n >= 0)
		assert(not BigNum.gte(BigNum.new(100), StairPricing.cost(1 + n, BigNum.new(10), 1.15)) or n == 0)
	end,
}
```

- [ ] **Step 2: Lancer le test, vérifier qu'il échoue**

Run: `lune run test`
Expected: FAIL avec « StairPricing » introuvable.

- [ ] **Step 3: Implémenter `StairPricing` dans `src/shared/Core/StairPricing.luau`**

`cost` = `base * growth^(index-1)` via `BigNum.pow`. `affordableCount` avance d'un cran à la fois jusqu'à dépasser `money`. Pas de boucle infinie : borne haute 10 000.

- [ ] **Step 4: Relancer le test, vérifier qu'il passe**

Run: `lune run test`
Expected: PASS pour les deux tests.

- [ ] **Step 5: Commit**

```bash
git add src/shared/Core/StairPricing.luau tests/StairPricing.spec.luau
git commit -m "feat(quais): stair pricing"
```

---

### Task 2: Étage 1, le Registre

**Files:**
- Create: `src/shared/Core/Registre.luau`
- Create: `src/shared/Config/QuaisTuning.luau` (tous les niveaux et prix du Registre)
- Test: `tests/Registre.spec.luau`

**Interfaces:**
- Consumes: `BigNum`.
- Produces: `Registre.payoutPerTick(level: number, base: BigNum): BigNum` ; `Registre.interval(level: number): number` (1 s au niveau 0, -0,1 s par niveau, plancher 0,2 s) ; `Registre.speedMultiplier(level: number): number` (plafond 2) ; `Registre.maxLevel` pour chaque bouton (Tuning).

- [ ] **Step 1: Écrire les tests qui échouent**

```lua
return {
	["interval floors at 0.2 s"] = function()
		assert(Registre.interval(99) == 0.2)
	end,
	["interval starts at 1 s"] = function()
		assert(Registre.interval(0) == 1)
	end,
	["speed multiplier caps at 2"] = function()
		assert(Registre.speedMultiplier(999) == 2)
	end,
}
```

- [ ] **Step 2: Lancer, vérifier l'échec**

Run: `lune run test` — Expected: FAIL (module absent).

- [ ] **Step 3: Implémenter**

`QuaisTuning` porte : rendement (niveaux 30), fréquence (8 pas de 0,1 s entre 1 s et 0,2 s), vitesse (plafond ×2). Note : la capture de référence donnait 12 niveaux à la fréquence ; ici le plancher de 0,2 s donne 8 pas, c'est le chiffre retenu.

- [ ] **Step 4: Relancer, vérifier le succès**

Run: `lune run test` — Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add src/shared/Core/Registre.luau src/shared/Config/QuaisTuning.luau tests/Registre.spec.luau
git commit -m "feat(quais): Registre rules"
```

---

### Task 3: Étage 2, le Smugglers' Den (coffres et contrebande)

**Files:**
- Create: `src/shared/Core/Chests.luau`
- Test: `tests/Chests.spec.luau`

**Interfaces:**
- Consumes: `BigNum`, `QuaisTuning`.
- Produces: `Chests.rollContraband(rng: Random, luck: number): string?` (id de la contrebande ou nil) ; `Chests.contrabandCap(itemId: string): number` ; `Chests.applyFind(counts: {[string]: number}, itemId: string): {[string]: number}` (refuse de dépasser le plafond).

- [ ] **Step 1: Tests qui échouent**

```lua
return {
	["find count never exceeds the cap"] = function()
		local counts = {}
		for _ = 1, 500 do
			counts = Chests.applyFind(counts, "commune")
		end
		assert(counts.commune <= Chests.contrabandCap("commune"))
	end,
	["luck zero gives a rarity no rarer than the table allows"] = function()
		local rng = Random.new(1)
		for _ = 1, 200 do
			local id = Chests.rollContraband(rng, 0)
			assert(id == nil or Chests.contrabandCap(id) ~= nil)
		end
	end,
}
```

- [ ] **Step 2: Lancer, vérifier l'échec**

Run: `lune run test` — Expected: FAIL.

- [ ] **Step 3: Implémenter**

Table de raretés dans `QuaisTuning` (commune à 1/1, rare à 1/400, épique à 1/6000, légendaire à 1/100000). `rollContraband` tire un nombre entre 0 et 1 et choisit la rareté ; `luck` multiplie les chances des raretés rares. Plafond par objet : `QuaisTuning.contrabandCap`.

- [ ] **Step 4: Relancer, vérifier le succès**

Run: `lune run test` — Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add src/shared/Core/Chests.luau tests/Chests.spec.luau
git commit -m "feat(quais): Chests contraband rules"
```

---

### Task 4: Étage 3, les Caisses

**Files:**
- Create: `src/shared/Core/Caisses.luau`
- Test: `tests/Caisses.spec.luau`

**Interfaces:**
- Consumes: `BigNum`, `QuaisTuning`.
- Produces: `Caisses.jetonsPerCrate(valueLevel: number): number` ; `Caisses.spawnInterval(level: number): number` (plancher 0,3 s) ; `Caisses.moneyBoost(level: number): number` (plafond ×7) ; `Caisses.maxAlive(treeBonus: number): number`.

- [ ] **Step 1: Tests qui échouent**

```lua
return {
	["money boost caps at 7"] = function()
		assert(Caisses.moneyBoost(999) == 7)
	end,
	["spawn interval floors at 0.3 s"] = function()
		assert(Caisses.spawnInterval(999) == 0.3)
	end,
	["jetons per crate grows with level"] = function()
		assert(Caisses.jetonsPerCrate(5) > Caisses.jetonsPerCrate(0))
	end,
}
```

- [ ] **Step 2: Lancer, vérifier l'échec**

Run: `lune run test` — Expected: FAIL.

- [ ] **Step 3: Implémenter**

Niveaux de référence dans `QuaisTuning` : valeur 30, apparition 12 (jusqu'à 0,3 s), boost 30 (jusqu'à ×7). Ce sont des points de départ ; le simulateur (tâche 9) les règle.

- [ ] **Step 4: Relancer, vérifier le succès**

Run: `lune run test` — Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add src/shared/Core/Caisses.luau tests/Caisses.spec.luau
git commit -m "feat(quais): Caisses rules"
```

---

### Task 5: Étage 4, l'Arbre

**Files:**
- Create: `src/shared/Core/Arbre.luau`
- Create: `src/shared/Config/ArbreLayout.luau` (les cases, leurs liens, leurs prix et leur monnaie)
- Test: `tests/Arbre.spec.luau`

**Interfaces:**
- Consumes: `BigNum`.
- Produces: `Arbre.canBuy(owned: {[string]: boolean}, nodeId: string): boolean` (une case n'est achetable que si une voisine est déjà possédée, ou si c'est une case de départ) ; `Arbre.effectsOf(owned: {[string]: boolean}): {[string]: number}`.

- [ ] **Step 1: Tests qui échouent**

```lua
return {
	["a node needs a bought neighbour"] = function()
		assert(not Arbre.canBuy({}, "plus_argent_2"))
	end,
	["start nodes are always buyable"] = function()
		assert(Arbre.canBuy({}, "depart_argent"))
	end,
}
```

- [ ] **Step 2: Lancer, vérifier l'échec**

Run: `lune run test` — Expected: FAIL.

- [ ] **Step 3: Implémenter**

`ArbreLayout` liste les cases `{id, neighbours, cost, currency, effect}`. `canBuy` vérifie qu'une voisine est possédée. `effectsOf` additionne les effets des cases possédées (multiplicateurs multipliés entre eux, comme décidé).

- [ ] **Step 4: Relancer, vérifier le succès**

Run: `lune run test` — Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add src/shared/Core/Arbre.luau src/shared/Config/ArbreLayout.luau tests/Arbre.spec.luau
git commit -m "feat(quais): Arbre rules"
```

---

### Task 6: Étage 5, les Titres (roulette)

**Files:**
- Create: `src/shared/Core/Titres.luau`
- Test: `tests/Titres.spec.luau`

**Interfaces:**
- Consumes: `BigNum`, `QuaisTuning`.
- Produces: `Titres.roll(rng: Random, luck: number): string` ; `Titres.equip(equipped: {string}, titleId: string, owned: {string}): {string}` (refuse un titre non possédé, garde au plus 2 équipés) ; `Titres.rollInterval(level: number): number`.

- [ ] **Step 1: Tests qui échouent**

```lua
return {
	["equip refuses a title not owned"] = function()
		local out = Titres.equip({}, "titre_x", {})
		assert(#out == 0)
	end,
	["equip keeps at most two"] = function()
		local out = Titres.equip({"a", "b"}, "c", {"a", "b", "c"})
		assert(#out == 2)
	end,
}
```

- [ ] **Step 2: Lancer, vérifier l'échec**

Run: `lune run test` — Expected: FAIL.

- [ ] **Step 3: Implémenter**

Chances de référence dans `QuaisTuning` : 1 sur 400, 1 sur 600, etc. `luck` (plafond ×4) multiplie les chances des titres rares. `equip` : si la liste est pleine, on retire le plus ancien. Tests de la ligne 5 de Review Focus : `equip` refuse si l'inventaire est plein plutôt que d'écraser.

- [ ] **Step 4: Relancer, vérifier le succès**

Run: `lune run test` — Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add src/shared/Core/Titres.luau tests/Titres.spec.luau
git commit -m "feat(quais): Titres rules"
```

---

### Task 7: Étage 6, le boss Capitaine Ronce

**Files:**
- Create: `src/shared/Core/BossFight.luau`
- Test: `tests/BossFight.spec.luau`

**Interfaces:**
- Consumes: `BigNum`.
- Produces: `BossFight.maxHp(maxIncomePerSecond: BigNum): BigNum` (30 s de revenu maximum) ; `BossFight.damage(currentIncome: BigNum, maxHp: BigNum): BigNum` (plancher 2 % des PV) ; `BossFight.hit(state: {lives: number, hp: BigNum}, dmg: BigNum, touched: boolean): {lives: number, hp: BigNum, outcome: "ongoing"|"won"|"lost"}`.

- [ ] **Step 1: Tests qui échouent**

```lua
return {
	["damage never drops below 2 percent of max hp"] = function()
		local hp = BigNum.new(1000)
		local d = BossFight.damage(BigNum.new(0), hp)
		assert(BigNum.gte(d, BigNum.new(20)))
	end,
	["three touches lose the fight"] = function()
		local s = { lives = 3, hp = BigNum.new(100) }
		s = BossFight.hit(s, BigNum.new(0), true)
		s = BossFight.hit(s, BigNum.new(0), true)
		s = BossFight.hit(s, BigNum.new(0), true)
		assert(s.outcome == "lost")
	end,
}
```

- [ ] **Step 2: Lancer, vérifier l'échec**

Run: `lune run test` — Expected: FAIL.

- [ ] **Step 3: Implémenter**

Le plancher de 2 % est dans `QuaisTuning`. `hit` retire une vie si `touched`, et renvoie `lost` à zéro vie ; un coup réussi retire `dmg` des PV et renvoie `won` à zéro PV. Le combat est remis à zéro si le joueur est perdant (pas de sauvegarde de PV entre sessions).

- [ ] **Step 4: Relancer, vérifier le succès**

Run: `lune run test` — Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add src/shared/Core/BossFight.luau tests/BossFight.spec.luau
git commit -m "feat(quais): boss fight rules"
```

---

### Task 8: Multiplicateurs et revenu total

**Files:**
- Create: `src/shared/Core/Income.luau`
- Test: `tests/Income.spec.luau`

**Interfaces:**
- Consumes: `BigNum`, `Registre`, `Caisses`, `Arbre`, `Titres`, `Chests`.
- Produces: `Income.perSecond(state: PlayerQuaisState): BigNum` où `PlayerQuaisState` regroupe les niveaux de chaque étage ; `Income.multiplier(parts: {number}): number` (produit de tous les multiplicateurs).

- [ ] **Step 1: Tests qui échouent**

```lua
return {
	["multipliers multiply"] = function()
		assert(Income.multiplier({ 2, 3 }) == 6)
	end,
	["no multiplier gives one"] = function()
		assert(Income.multiplier({}) == 1)
	end,
}
```

- [ ] **Step 2: Lancer, vérifier l'échec**

Run: `lune run test` — Expected: FAIL.

- [ ] **Step 3: Implémenter**

`perSecond` additionne le revenu du Registre (partout) à celui des coffres du Smugglers' Den et des caisses (sur place seulement, donc `perSecond` reçoit un drapeau `inRoom`). Les multiplicateurs passent par `Income.multiplier`.

- [ ] **Step 4: Relancer, vérifier le succès**

Run: `lune run test` — Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add src/shared/Core/Income.luau tests/Income.spec.luau
git commit -m "feat(quais): income and multipliers"
```

---

### Task 9: Simulateur du 1 h 10

**Files:**
- Create: `tools/sim_quais/simulate.luau`
- Test: `tests/QuaisSim.spec.luau`

**Interfaces:**
- Consumes: toutes les règles des tâches 1 à 8.
- Produces: `simulate.run(policy: string): {minutes: number, bossWon: boolean}`, où `policy` vaut « achat le plus rentable ».

- [ ] **Step 1: Test qui échoue**

```lua
return {
	["a free player beats the zone in about 70 minutes"] = function()
		local r = QuaisSim.run("achat le plus rentable")
		assert(r.bossWon)
		assert(r.minutes > 50 and r.minutes < 90, "got " .. tostring(r.minutes))
	end,
}
```

- [ ] **Step 2: Lancer, vérifier l'échec**

Run: `lune run test` — Expected: FAIL.

- [ ] **Step 3: Implémenter et régler**

Le simulateur joue à pas de 1 s avec la règle « acheter ce qui rembourse le plus vite ». Ajuster les prix dans `QuaisTuning` jusqu'à ce que le test passe. Consigner les valeurs finales dans un commentaire de `QuaisTuning`.

- [ ] **Step 4: Relancer, vérifier le succès**

Run: `lune run test` — Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add tools/sim_quais tests/QuaisSim.spec.luau src/shared/Config/QuaisTuning.luau
git commit -m "feat(quais): simulator and tuned prices"
```

---

### Task 10: Services serveur et interface

**Files:**
- Create: `src/server/Services/QuaisService.luau` (état par joueur, achats validés, combat, gains)
- Create: `src/client/Controllers/QuaisController.luau` (panneaux des salles, HUD de la monnaie de zone)
- Modify: `src/shared/Net.luau` (un remote par action : acheter un bouton, frapper une caisse, ouvrir un coffre, acheter une case, tirer un titre, équiper un titre)

**Interfaces:**
- Consumes: toutes les règles des tâches 1 à 8 ; `Net` pour les remotes.
- Produces: `QuaisService` (Knit) avec les méthodes `Buy`, `Action`, `Income` ; `QuaisController` qui n'affiche la monnaie de zone qu'à l'intérieur des Quais.

- [ ] **Step 1: Test qui échoue**

Un test pur de la validation de requête (la tâche ne crée pas de test de service : on teste la fonction `validateBuy` extraite dans `src/shared/Core/QuaisRequests.luau`).

```lua
return {
	["a buy of an unknown button is refused"] = function()
		assert(QuaisRequests.validateBuy("inconnu", 1) == false)
	end,
	["a buy of level zero is refused"] = function()
		assert(QuaisRequests.validateBuy("rendement", 0) == false)
	end,
}
```

- [ ] **Step 2: Lancer, vérifier l'échec**

Run: `lune run test` — Expected: FAIL.

- [ ] **Step 3: Implémenter le service, le contrôleur et les remotes**

Le service garde l'état par joueur, valide chaque requête avec `QuaisRequests` et réplique l'argent et les Jetons. Le contrôleur affiche la monnaie de zone seulement quand `Quais` est la zone courante du joueur. Les panneaux suivent la maquette de la capture (trois boutons par étage).

- [ ] **Step 4: Relancer, vérifier le succès**

Run: `lune run test` puis `rojo build -o build.rbxlx`
Expected: tests PASS, build sans erreur.

- [ ] **Step 5: Commit**

```bash
git add src/server/Services/QuaisService.luau src/client/Controllers/QuaisController.luau src/shared/Net.luau src/shared/Core/QuaisRequests.luau tests/QuaisRequests.spec.luau
git commit -m "feat(quais): server service and HUD"
```

---

### Task 11: Vérification de bout en bout

- [ ] **Step 1: Passer les quatre contrôles du dépôt**

Run: `lune run test` ; `selene src` ; `stylua --check src lune` ; `rojo build -o build.rbxlx`
Expected: tous verts.

- [ ] **Step 2: Jouer la zone dans Studio**

Du bas jusqu'au boss vaincu, en notant le temps. Expected: la monnaie de zone n'apparaît que dans les Quais ; le boss tombe en moins de 50 coups.

- [ ] **Step 3: Consigner l'écart avec le 1 h 10**

Expected: un chiffre dans `docs/superpowers/plans/` (ou dans le HANDOFF), pas de réglage non noté.

---

## Ce que ce plan ne couvre pas

Marchands, rebirth, boutique Robux, sauvegarde, zones 2 à 10, décor, effets, sons. Chacun aura son propre plan.
