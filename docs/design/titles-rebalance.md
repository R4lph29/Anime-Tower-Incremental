# Rééquilibrage des titres, zone 1 (Les Quais)

Session Game design, 2026-12-08. Ordre du propriétaire : « oui, rééquilibre les titres » à partir des références de bonus. Règle de `docs/titles-progression.md` : `bonus = commun × chances^a`, avec commun ×1,7 et a = 0,18 pour la zone 1 (sommet ×32 à 1 sur 10 M).

Je ne modifie pas le code. L'équilibrage relève de la session **Économie** : c'est elle qui touche `QuaisTuning.Titres`. Ce document donne les valeurs exactes à mettre.

## 1. Les chances : l'échelle des références

Les 18 titres de la zone 1 suivent l'échelle de `docs/titles-progression.md` (1, 4, 7, 12, 40, 80, 150, 500, 1K, 2K, 10K, 25K, 50K, 250K, 500K, 1M, 3M, 10M). Aujourd'hui, l'échelle va jusqu'à 1 sur 25 M, au-delà de la référence.

## 2. Le bonus d'argent : une courbe qui monte avec la rareté

Formule : `1,7 × chances^0,18`. Chaque titre rare vaut plus que le précédent, et le sommet est ×31.

## 3. La table (ordre de la liste actuelle, ids conservés)

| # | id | Rareté (nouvelle) | Chances (1 sur N) | Bonus d'argent |
|---|---|---|---|---|
| 1 | docker | Common | 1 | ×1,7 |
| 2 | cordier | Common | 4 | ×2,2 |
| 3 | mousse | Uncommon | 7 | ×2,4 |
| 4 | pecheur | Uncommon | 12 | ×2,7 |
| 5 | arrimeur | Uncommon | 40 | ×3,3 |
| 6 | sondeur | Rare | 80 | ×3,7 |
| 7 | calfat | Rare | 150 | ×4,2 |
| 8 | maitre_de_quai | Rare | 500 | ×5,2 |
| 9 | pilote | Epic | 1 000 | ×5,9 |
| 10 | capitaine_de_port | Epic | 2 000 | ×6,7 |
| 11 | gardien_du_phare | Epic | 10 000 | ×8,9 |
| 12 | maitre_contrebandier | Legendary | 25 000 | ×10,5 |
| 13 | chasseur_de_kraken | Legendary | 50 000 | ×11,9 |
| 14 | amiral_des_marees | Legendary | 250 000 | ×15,9 |
| 15 | souverain_des_mers | Mythic | 500 000 | ×18,0 |
| 16 | capitaine_fantome | Mythic | 1 000 000 | ×20,4 |
| 17 | oracle_de_la_perle | Divine | 3 000 000 | ×24,9 |
| 18 | leviathan_etoile | Cosmic | 10 000 000 | ×31 |

Avant, le titre le plus rare donnait ×5 et des titres rares donnaient ×1,05 à ×1,3. Maintenant, un titre rare vaut toujours plus qu'un commun.

## 4. Ce que cela change (à vérifier par la session Économie)

- **Ligne d'argent d'abord.** La règle veut une ligne d'argent sur chaque titre. Aujourd'hui, huit titres n'ont que des jetons (mousse, arrimeur, sondeur, pilote, capitaine_de_port, gardien_du_phare, chasseur_de_kraken, capitaine_fantome) et un seul a un bonus de vitesse (calfat). Le schéma (`effect`) ne porte qu'une ligne par titre. Pour une deuxième ligne (jetons, en petit), il faut changer le format : c'est une étape à part, à décider avec le propriétaire.
- **Le boss grandit.** `QuaisTuning.Boss.reference.titles` prend le titre le meilleur avec `oneIn ≤ 600`, soit `maitre_de_quai`. Il passe de ×2 à ×5,2. Les points de vie du boss suivent : le relancer dans le simulateur.
- **Le simulateur change.** La chance du tirage et l'argent du titre au sommet modifient beaucoup les durées. Le test « titres vitesse is useful » est déjà rouge : il faudra le réexaminer en même temps.
- **Pas d'effet sur la salle de chance.** La chance des titres (`ownedLuckStep = 0,005`) n'est pas touchée ici.
- **L'index de chance (+2,5 % par titre trouvé, règle 105)** reste à coder, comme avant.
- **Texte du guide.** « Rarer titles give bigger boosts » devient vrai : aucun changement de texte nécessaire.

## 5. Ce que je demande à Économie

1. Recopier la table de la section 3 dans `QuaisTuning.Titres` (ids, rareté, chances, bonus d'argent). Ne pas toucher aux prix de la roulette ni de la chance.
2. Relancer `lune run sim` (graines 0 à 9) et `lune run test`. Noter : le boss en minutes, les tirages, et le test « titres vitesse ».
3. Si la première vie s'allonge ou se raccourcit beaucoup, proposer de corriger `Titres.vitesse` ou `chance`, plutôt que les chances.
4. Me renvoyer le résultat pour que je mette à jour `docs/titles-progression.md` (la table de zone 1 est encore celle d'avant).

## 6. Décisions du propriétaire (2026-12-08)

- **Plan accepté :** la table de la section 3, le prix du rebirth revu (section 7), et la mise à jour des specs par les sessions qui en ont la charge.
- **Deuxième vie d'environ 9 min jusqu'au boss :** c'est bon, à peu près comme dans le jeu de référence.
- **Le rebirth ne coûte pas cher :** à peu près le prix de la marche suivante. On ne doit pas avoir à économiser.
- **Deuxième ligne de jetons :** le propriétaire n'a pas répondu. On part sur oui, en petit, comme dans les références (section 8). Elle se fait en deuxième étape, parce qu'elle demande de changer le format du titre.

## 7. Prix du rebirth : le prix de la marche suivante

- La marche suivante après la marche 88 se calcule comme la marche 89 de la dernière volée (`Pricing.stairCost(89, Stairs.flights)` = 110 M × 1,02^11). Elle coûte environ **137 M**. C'est la valeur proposée pour `Rebirth.price`. On la garde comme une donnée fixe (règle 34), pas comme une formule.
- Avec 103 M/s au boss, ce prix se paie en 1 à 2 secondes. Le vrai verrou du rebirth reste le boss : il faut sa clé (règle 67).
- `priceGrowth` : garder ×10, pour que chaque rebirth suivant coûte toujours environ une marche du revenu du moment (il suit l'argent ×10). Économie vérifie au simulateur.
- **Le test du simulateur « le premier rebirth n'est pas donné »** (au moins 8 graines sur 10 doivent encore épargner) va contre la règle du propriétaire. Le remplacer par : « le premier rebirth se paie en moins de 10 s de revenu après le boss, sur chaque graine ».

## 8. Deuxième ligne de jetons (deuxième étape)

Selon `docs/titles-progression.md`, la ligne secondaire reste petite à côté de l'argent : de ×1,1 à ×6, et jusqu'à ×10 au sommet. Formule : `jetons = 1,1 × chances^0,135`, à partir de 1 sur 4. Le commun n'a que la ligne d'argent.

| Chances | 4 | 7 | 12 | 40 | 80 | 150 | 500 | 1K | 2K | 10K | 25K | 50K | 250K | 500K | 1M | 3M | 10M |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| Jetons | ×1,3 | ×1,4 | ×1,5 | ×1,8 | ×2,0 | ×2,2 | ×2,5 | ×2,8 | ×3,1 | ×3,8 | ×4,3 | ×4,7 | ×5,9 | ×6,5 | ×7,1 | ×8,2 | ×9,7 |

Il faut changer le format : `effect` devient une liste de lignes (l'argent d'abord). Côté code, c'est le travail de **Gameloop** (`Titres`, `Income`, sessions). Côté affichage, c'est **HUD** : les cartes, le titre au-dessus de la tête, l'index. En attendant, la première étape ne met que la ligne d'argent sur chaque titre.

Le bonus de vitesse de ramassage du titre `calfat` disparaît (il devient un titre à argent comme les autres).
