# Équilibrage de la zone 1, Les Quais (2026-12-08)

Relevé fait avec le simulateur (`tools/sim_quais/simulate.luau`, joueur gratuit, politique « achat le plus rentable », 10 graines) sur les prix de `src/shared/Config/QuaisTuning.luau` et `ArbreLayout.luau` à cette date. Aucun boost serveur, aucun ami, aucun achat Robux.

Les nombres : K = mille, M = million, B = milliard.

## 1. Les escaliers et les portes

Chaque volée mène au palier d'une salle. On paie la volée en entier, puis la porte.

| Salle | Marches | 1re marche | Dernière marche | Volée entière | Porte | Total cumulé |
|---|---|---|---|---|---|---|
| Registre | 1 à 11 | 10 | 22 | 170 | 100 | 270 |
| Salle des coffres | 12 à 22 | 125 | 147 | 1,49K | 2,5K | 4,26K |
| Caisses | 23 à 44 | 3K | 325K | 1,61M | 90K | 1,71M |
| Arbre | 45 à 55 | 330K | 402K | 4,01M | 3,5M | 9,22M |
| Titres | 56 à 77 | 12M | 54,8M | 625M | 50M | 685M |
| Boss | 78 à 88 | 110M | 134M | 1,34B | 150M | 2,17B |

Après le boss : rebirth 1 = 2,5B, rebirth 2 = 25B (x10 à chaque fois). Première marche de la zone 2 = 1,34B (la dernière marche de la zone 1 x10).

## 2. Les boutons de chaque salle

| Salle | Bouton | Niveaux | 1er niveau | Dernier niveau | Tout acheter |
|---|---|---|---|---|---|
| Registre | Rendement | 55 | 25 | 1,13B | 4,06B |
| Registre | Fréquence | 40 | 25 | 1,15B | 3,15B |
| Registre | Vitesse de marche | 10 | 25 | 230M | 277M |
| Salle des coffres | More Loot | 2 | 150K | 75M | 75,2M |
| Salle des coffres | Faster Hits | 6 | 60K | 31,5M | 44,1M |
| Salle des coffres | Chest Luck | 10 | 60K | 47,7M | 90,9M |
| Caisses (jetons) | Crate Value | 30 | 15 | 4,96M | 14M jetons |
| Caisses (jetons) | Spawn | 12 | 9 | 612K | 962K jetons |
| Caisses (jetons) | Boost | 30 | 42 | 348K | 1,3M jetons |
| Arbre | 12 plaques | 1 chacune | | | 25,4M argent + 151K jetons |
| Titres | Chance | 20 | 32K | 55M | 169M |
| Titres | Vitesse | 8 | 4K | 1,68M | 2,9M |
| Titres | Un tirage | | | | 4M |

Un coup de coffre rapporte toujours 100 (règle 83). Le boss a 733M de vie (30 secondes du revenu de référence).

## 3. Le temps pour atteindre chaque salle

Minutes depuis le début de la partie. « Revenu » = l'argent par seconde du Registre au moment où le joueur achète le palier.

| Salle | Arrivée (min, médiane, max) | Revenu à l'arrivée (médiane) | Temps depuis la salle d'avant |
|---|---|---|---|
| Registre | 0,6 / 0,6 / 0,6 | 10/s | 0,6 min |
| Salle des coffres | 5,3 / 5,3 / 5,3 | 80/s | 4,7 min |
| Caisses | 25,0 / 29,1 / 30,9 | 5,95K/s | **23,8 min** |
| Arbre | 34,7 / 40,3 / 44,0 | 68,8K/s | 11,2 min |
| Titres | 54,0 / 63,5 / 68,8 | 8,78M/s | **23,2 min** |
| Boss | 57,5 / 68,8 / 76,2 | 36,5M/s | **5,3 min** |

- Boss battu : 57,9 / **69,1** / 76,5 minutes (cible 62 à 78 sur la médiane : tenue). Toujours au premier essai.
- Argent en main à la mort du boss : 1,56B (médiane). Le rebirth à 2,5B se paie en moins de 30 secondes de plus.
- Deuxième vie (après un rebirth, argent x10) : 12,2 / **14,5** / 15,4 minutes. C'est bien la course rapide voulue (règle 17).
- Titres possédés au boss : 7,5 sur 18 (médiane), 66 tirages.

## 4. Ce qui va bien
- Le temps total (69 min) et la deuxième vie (14,5 min, moins de la moitié) tiennent leurs cibles.
- Chaque bouton a encore de l'intérêt, sauf la vitesse des titres (voir point 5.1).
- Le rebirth est payé au boss sans le donner : 8 graines sur 10 doivent encore attendre un peu.
- Les prix montent de façon exponentielle, de 10 à 1,34B sur 88 marches : x10 environ toutes les 9 marches.

## 5. Ce qui ne va pas

### 5.1 La salle des titres ouvre trop tard (cause du test rouge)
La salle des titres ouvre 5 minutes avant le boss (entre 3 et 8 minutes selon la graine). Le joueur y reste de 20 secondes à 4 minutes. Les titres et leurs améliorations n'ont pas le temps de servir avant le boss.

La vitesse des titres est achetée en entier dès l'entrée, sur toutes les graines : ses 8 niveaux coûtent 2,9M, soit un tiers de seconde de revenu à ce moment (8,78M/s). **Baisser son prix ne change rien** : essayé de 4000 jusqu'à 1 au niveau 1, le test donne exactement les mêmes minutes (69,13 avec, 68,08 sans). Baisser le prix d'un tirage ne suffit pas non plus (écart de 0,1 minute au mieux).

Avec la vitesse, le joueur trouve bien plus de titres (7,5 contre 6 en médiane), mais ils arrivent trop tard pour accélérer le boss.

### 5.2 Les prix de la salle des titres sont trop bas pour sa hauteur
À l'entrée, le joueur gagne 8,78M/s. La vitesse coûte 2,9M en tout, la chance 169M en tout, un tirage 4M. Le reste de la tour suit la hauteur (règles 17 et 34) ; cette salle non.

### 5.3 Deux longues attentes
Entre la salle des coffres et les Caisses : 24 minutes. Entre l'Arbre et les Titres : 23 minutes. Puis seulement 5 minutes jusqu'au boss. Le rythme est inégal.

### 5.4 La porte de la zone 2 est faible
La première marche de la zone 2 coûte 3,66 Md (la dernière marche de la zone 1 x10). Sans rebirth, elle se paie vite : la marche seule ne fait pas barrage. Le simulateur de la zone 2 montre ce qui barre vraiment : sans rebirth, la première salle de la zone 2 arrive à 60 minutes au lieu de 6, et le boss à 2 h 30 au lieu de 66 minutes (voir `docs/economy-loops.md`, section 5.5). Faut-il un vrai verrou en plus ? C'est au propriétaire de le dire.

### 5.5 Rebirth et améliorations des titres (réglé : c'est un reset voulu)
Le propriétaire a confirmé : au rebirth, la chance et la vitesse des titres (boutons achetés) repartent à zéro et se rachètent avec l'argent. Les titres possédés et leurs bonus restent. Le code de `QuaisSession.rebirth` est donc juste.

Le simulateur (`carry` dans `tools/sim_quais/simulate.luau`) fait pareil : après un rebirth, il ne garde que les titres possédés et le titre porté. Les chiffres de la deuxième vie (section 3) datent d'avant ce changement et d'avant le nouveau tableau des titres : à refaire au prochain passage du simulateur.

### 5.6 Rendement et Fréquence atteignent MAX
Rendement est au MAX sur 8 graines sur 10, Fréquence sur 3 sur 10, toujours dans le dernier quart de la course (le test le permet). Le commentaire du Registre dit encore qu'aucun n'est au MAX au boss : il est faux.

## 6. Correction du test rouge (appliquée le 2026-12-08, accord du propriétaire)

Modifié dans `QuaisTuning.Stairs.flights` : marche 1 de la volée des Titres 12M → 4M, marche 1 de la volée du Boss 110M → 300M. Les tests passent : 681 sur 681.

Déplacer du prix de la volée des Titres vers la volée du Boss, pour que la salle des titres ouvre plus tôt. Rien d'autre ne change.

| | Avant | Après |
|---|---|---|
| 1re marche de la volée des Titres | 12M | 4M |
| Volée des Titres (22 marches) | 625M | 208M |
| 1re marche de la volée du Boss | 110M | 300M |
| Volée du Boss (11 marches) | 1,34B | 3,65B |
| Salle des titres ouverte à (médiane) | 63,5 min | 58,5 min |
| Temps dans la tour entre Titres et Boss | 5,3 min | 9,7 min |
| Boss battu à (médiane) | 69,1 min | 68,5 min |
| Revenu au boss (médiane) | 36,5M/s | 43,2M/s |
| Titres possédés au boss (médiane) | 7,5 | 8 |
| Test vitesse des titres (avec / sans) | 69,1 / 68,1 min : rouge | 68,5 / 69,3 min : vert |
| Deuxième vie (médiane) | 14,5 min | 15,9 min |
| Première marche de la zone 2 | 1,34B | 3,66B |

Les 33 tests du simulateur passent avec ces prix (vérifié sans changer de fichier).
