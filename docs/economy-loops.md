# Boucles de jeu, zones et rebirth de boucle : comment fait le jeu de référence, et ce qu'on en fait (2026-12-08)

Session Économie. Sources : le menu Téléportation du jeu de référence (`docs/reference/jungle-sim/22` à `32`), les salles de boucle (`50`, `99` à `102`), l'écran de rebirth de zone (`85`), les rebirths de boucle (`docs/reference/ref-rebirth-game-loop/01` à `04`), et l'analyse déjà faite dans `docs/reference/game-structure.md`. On reprend la logique, jamais les noms ni l'art.

Mots : chez eux « fossiles » = chez nous « coffres » (la salle des coffres) ; leur boucle de la zone 1 (les vers) = nos caisses ; leur boucle de la zone 2 (le chariot minier, le charbon) = nos incubateurs (les reliques).

## 1. Ce que montre le menu Téléportation

Chaque zone est une tranche de profondeur (chez nous : de hauteur de tour) avec 6 ou 7 salles, et finit toujours par un boss.

| Zone | Salles, dans l'ordre |
|---|---|
| 1 Terre (0-110 m) | Surface, Améliorations, Fossiles de terre, **Vers (boucle)**, Arbre, Titres, Boss |
| 2 Pierre (110-240 m) | Fossiles de pierre, **Chariot minier (boucle)**, Fossiles profonds, Poste d'échange, Améliorations spéciales, Boss |
| 3 Nid (240-360 m) | Fossiles, **Nurserie (boucle)**, Arbre II, Fossiles, Titres, Boss |
| 4 Lac (360-520 m) | Fossiles, **Ponton de pêche (boucle)**, Arbre, Fossiles, Améliorations spéciales II, Boss |
| 5 Glace (520-660 m) | Fossiles, Poste d'échange II, **Sanctuaire (boucle, rebirth des perles de la zone 4)**, Fossiles, Titres III, Boss |

### Pourquoi le développeur a fait ça
1. **Une boucle neuve par zone, tôt dans la zone.** En zone 2, la boucle est la 2e salle, juste après la première salle des coffres. Le joueur a tout de suite une nouvelle chose à faire et une nouvelle monnaie qui monte vite.
2. **La boucle sert à payer la zone.** Ses 3 améliorations sont toujours : la valeur de la ressource, sa vitesse, et un multiplicateur d'argent. Le multiplicateur d'argent est le vrai but : c'est lui qui paie les marches de la zone. Sur le chariot minier, le multiplicateur d'argent va jusqu'à **x807,79 en 30 niveaux, soit exactement 1,25 par niveau**. Sur les vers, **x51,19 en 15 niveaux, soit 1,3 par niveau**. Les améliorations multiplient à chaque niveau, elles n'ajoutent pas un pas fixe.
3. **Deux salles de coffres par zone**, une tôt et une plus rare plus tard. Les objets des coffres donnent aussi des bonus aux ressources des boucles d'avant (une carte de coffre affiche « Charbon x1 261 », « Vers x631 »). Les vieilles boucles restent utiles.
4. **Le rebirth de zone multiplie toutes les monnaies**, pas seulement l'argent (écran 85, rebirth 6 : argent x100 Md, vers x6, charbon x4, poissons x4, âmes x15, chance de titre x5,06...). Chez nous : argent x10 et caisses x3 par rebirth (règle 15), et ce sera pareil pour les reliques.
5. **Une seule salle « méta » par zone en plus** (arbre, titres, poste d'échange ou améliorations spéciales), en alternance, pour que chaque zone soit différente.

## 2. Les deux sortes de rebirth de boucle

| | Conversion (les larves, zone 1, écran 04 et 101) | Paliers (perles, rituels, fusion, écrans 01 à 03) |
|---|---|---|
| Où | Dans la salle de la boucle, à côté des améliorations | Dans la salle de la boucle (rituels, fusion) ou **dans la zone suivante** (le ponton de pêche est en zone 4, l'éveil des perles en zone 5) |
| Ce qu'on donne | Toute la ressource et les 3 améliorations | Toute la ressource et les 3 améliorations |
| Ce qu'on gagne | Une **deuxième monnaie** (les larves), avec un aperçu du gain avant de valider (« Larves : 15,5 Sp (+5,30 Sx) ») | Un **niveau permanent**, 5 au plus. Chaque niveau donne x2 ressource, et ils se cumulent : x2, x4, x8, x16, x32 |
| En plus | La deuxième monnaie a ses propres améliorations | Chaque niveau ajoute un bonus hors de la boucle : automatisation (récolte n'importe où à 25 %, puis à 100 %), améliorations gardées au prochain niveau, x1,5 ou x2 argent, x1,5 chance des coffres, x2 chance de titre |
| Robux | Un stand « x2 vers pour toujours » à 99 | Pareil, un stand par salle |

Le tableau des paliers affiche toujours : le titre, la phrase « Chaque niveau donne x2 ..., et ils se cumulent ! », les 5 lignes (nom, état, bonus, multiplicateur), et à côté un panneau d'action : ce qu'on perd, le niveau n/5, le bouton.

Toutes les boucles n'en ont pas : le chariot minier n'a pas de rebirth.

### La zone 10 de la référence, expliquée par le propriétaire (2026-12-09)
- **Deux boucles** : le minage, et la fonderie (« The Foundry »).
- **Le minage** : on mine, et les ressources gagnées servent à améliorer les ressources et à monter les escaliers.
- **Enchantement de la pioche** : une amélioration de la pioche du minage, pour miner plus vite. Rien à voir avec les fossiles (nos coffres).
- **La fusion du noyau** : le rebirth de la fonderie, en paliers x2, x4, x8 (la sorte « paliers » ci-dessus).
- **L'échange du noyau** : le dernier marchand du jeu.

## 3. Le marchand de la référence (écrans 35 à 37, 52, 19)
- Une fenêtre « Marchand » avec un compte à rebours : il se réapprovisionne toutes les 5 minutes, au hasard (règle 9). Un message prévient tout le serveur, avec un bouton Téléportation.
- Une ligne par objet, rangées par rareté (Commun, Peu commun, Épique, Légendaire, Mythique, Divin). Chaque objet : une icône, un nom, l'effet par niveau, le niveau n/max ou MAX, le prix en argent, « En rupture de stock ».
- Les effets : +20 % d'argent par niveau, +20 % de la ressource de la boucle, +10 % de chance des coffres, +10 % de chance de la boucle, puis aux raretés hautes +30 % et +50 % sur deux choses à la fois. Le Divin donne +50 % de chance de titre par niveau, et s'achète aussi en Robux (499).
- Il en existe deux, en zone 2 et en zone 5 : chacun vend pour sa zone.

## 4. Le plan de la zone 2 (proposition)

Zone 2, marches 89 à 176. **Nom arrêté (Game design, 2026-12-09) : Helion Sands** (secours : Sunspire Kingdom). Thème : royaume du désert solaire d'inspiration égyptienne, avec un méchant contrebandier qui tient une salle de jeu (aucun argent réel ni Robux). Pas de nom d'Alabasta ni de One Piece. Le texte du jeu reste en anglais. Les noms français ci-dessous sont ceux du plan ; les identifiants du code (`sables`, `incubateurs`, `profonds`…) ne changent pas. Un palier toutes les 11 marches ; une salle seulement sur un palier (règle 5). **Six salles, boss compris, comme la zone 2 de la référence** (propriétaire, 2026-12-09 : la Stèle du soleil est supprimée).

| # | Salle | Palier | Ce qu'elle apporte |
|---|---|---|---|
| 1 | **Coffres des sables** (salle des coffres de la zone 2) | 99 | Nouveaux objets, un prix fixe par coup plus grand (règle 83), un multiplicateur d'argent et de reliques |
| 2 | **Incubateurs** (la boucle, les reliques) | 110 | Le multiplicateur d'argent qui paie la zone |
| | (palier 121 : pas de salle) | 121 | Une pause dans la montée. L'arbre de la zone 2 est dans la salle de l'arbre de la zone 1 (partie désert, ouverte dès le rebirth) |
| 4 | **Marchand** | 132 | Objets au hasard toutes les 5 minutes, payés en argent |
| | (palier 143 : pas de salle) | 143 | Une pause dans la montée, comme la marche 33 de la zone 1 |
| 5 | **Coffres profonds** (deuxième salle des coffres, objets plus rares) | 154 | Un deuxième multiplicateur, plus fort, pour la fin de zone |
| 6 | **Améliorations spéciales** | 165 | Agit sur la zone 1 seulement (règle 8) : garder des choses de la zone 1 au rebirth, ramasser les caisses tout seul. Pas de rebirth des caisses (propriétaire, 2026-12-09) |
| 7 | **Boss** + salle du rebirth | 176 | Le boss de la zone 2, puis le rebirth 2 |

Pas de titres en zone 2 : ils reviennent en zone 3, comme dans la référence. Les titres de la zone 1 gardent leur effet.

## 5. L'économie de toute la zone 2

### 5.1 Les monnaies et ce qu'elles achètent
| Monnaie | D'où elle vient | Ce qu'elle achète |
|---|---|---|
| Argent | Registre (partout), coups de coffre | Marches, portes, améliorations des deux salles des coffres, plaques d'argent de l'arbre, marchand, améliorations spéciales, rebirth |
| Jetons (zone 1) | Caisses de la zone 1 | Ce qu'ils achetaient en zone 1 |
| Reliques (zone 2) | Incubateurs | Les incubateurs 2 à 6, les 3 améliorations de la salle, les plaques de reliques de l'arbre |

Chaque monnaie a une raison de monter jusqu'au bout. Les reliques ne paient pas les marches : elles paient ce qui fait monter l'argent.

### 5.2 La chaîne des multiplicateurs d'argent
Le joueur arrive en zone 2 après le rebirth 1 (argent x10). Il refait d'abord la zone 1 en 9 minutes environ, puis monte. Au pied de la zone 2, son revenu est d'environ 640 M/s (le revenu maximum de la zone 1, x10).

| Source | Au boss de la zone 2 (1er passage) | Au maximum (passages suivants) |
|---|---|---|
| Rebirth 1 | x10 | x10 par rebirth |
| Incubateurs, multiplicateur d'argent | x64 (simulé, niveau 18) | x1 000 |
| Coffres des sables + coffres profonds | x31 (simulé) | environ x100 |
| Arbre de la zone 2 (dans la salle de la zone 1) | x9 (simulé, toutes les plaques) | x9 |
| Marchand | x2,5 (simulé) | environ x10 |
| Titres de la zone 1 (un porté) | jusqu'à x31 | jusqu'à x31 |

En tout, le revenu monte de **640 M/s au pied de la zone à 28 000 Md/s au boss** (2,8e13, simulé le 2026-12-09), soit à peu près **x5 toutes les 10 minutes**. La zone 1 fait le même genre de montée (de 10/s à 100 M/s).

### 5.3 Le rythme : une salle toutes les 10 minutes environ (simulé)
La zone 1 a deux longues attentes de 24 minutes (voir `docs/economy-zone1.md`). Pour la zone 2, le rythme est plus régulier. Les chiffres viennent du simulateur de la zone 2 (`tools/sim_zone2`, 10 parties, médiane), avec les prix de `src/shared/Config/Zone2Tuning.luau`.

| Salle | Palier | Arrivée (min) | Revenu à l'arrivée |
|---|---|---|---|
| Coffres des sables | 99 | 6,0 | 720 M/s |
| Incubateurs | 110 | 14,0 | 4,4 Md/s |
| Marchand | 132 | 28,0 | 22 Md/s |
| Coffres profonds | 154 | 43,5 | 220 Md/s |
| Améliorations spéciales | 165 | 54,5 | 1 700 Md/s |
| Boss | 176 | 67,2 | 28 000 Md/s |

- **Boss battu à 68 minutes** (médiane ; de 55 à 72 minutes selon la partie), au premier combat dans les 10 parties, en 19 coups environ (25 au plus).
- **Rebirth 2** : 1,16 million de Md (la marche 177), payé dès le boss battu (7 secondes au plus).
- La première marche de la zone 2 reste la dernière marche de la zone 1 x10 (3,66 Md). Chaque volée commence au-dessus de la dernière marche et de la porte d'avant, comme en zone 1.
- Le joueur passe **65 % de la zone aux incubateurs**, 12 % dans les deux salles des coffres. En zone 1, les Caisses prennent 46 %.

### 5.4 Les prix fixes et les objets de chaque salle
- **Coffres des sables** : un coup vaut un montant fixe pour toujours (règle 83). **80 M par coup** : 11 % du revenu à l'ouverture, comme l'exemple de la règle 83 (8 Md par coup pour 100 Md/s). 10 objets de 1 sur 1 à 1 sur 500 000, qui donnent de l'argent et des reliques.
- **Coffres profonds** : **25 Md par coup** (11 % du revenu à l'ouverture). 10 objets plus rares (1 sur 5 à 1 sur 10 M), qui donnent de l'argent, des reliques et de la chance de titre.
- **Marchand** : prix en argent, environ 1 minute et demie de revenu à son arrivée pour un objet commun (3 000 Md), x3 par niveau, de 3 à 5 niveaux. Effets : +20 % d'argent, +20 % de reliques, +10 % de chance des coffres, +10 % de chance de titre, puis +50 % sur deux effets pour les objets légendaires et plus.
- **Arbre II** : 11 plaques, 3 branches (argent, reliques, coffres), l'argent et les reliques en alternance (règle 7). Plaque de départ 500 Md ; plaques de reliques de 200 à 20 000 ; plaques d'argent de 2 000 à 30 000 Md. Toutes achetées avant le boss.
- **Boss 2** : ses points de vie suivent la même règle que le boss 1 (30 secondes du revenu de référence de la zone).
- **Rebirth 2** : le prix de la marche suivante (177), comme le rebirth 1. Il donne de nouveau argent x10, caisses x3, et reliques x3.

### 5.5 Sans rebirth, la zone 2 est beaucoup plus lente (règle 16)
Simulé : sans le rebirth 1, le revenu au pied de la zone 2 est 10 fois plus bas. La première salle arrive à **60 minutes au lieu de 6**, et le boss à **2 h 30 au lieu de 66 minutes**. L'écart se réduit en route, parce que les multiplicateurs de la zone 2 montent pareil avec ou sans rebirth. C'est donc surtout le début de la zone qui fait barrage : une heure sans rien de nouveau.

## 6. Les incubateurs : des chiffres qui grossissent (version 2)

Remarque du propriétaire : la première version (incubateurs de 5 à 250 reliques) était beaucoup trop petite. Les reliques doivent grossir vite, avec les multiplicateurs qui s'enchaînent : la valeur des reliques, le nombre d'incubateurs, la vitesse, puis l'arbre II, le marchand et les objets des coffres.

| Réglage | Proposé |
|---|---|
| Objet révélé | 1 / 2 / 5 reliques à 70 / 25 / 5 % (règle du propriétaire), avant la valeur |
| Incubateurs 2 à 6 | **6, 60, 1 200, 20 000, 350 000** (x10 à x20 à chaque fois) |
| Valeur des reliques | **x1,25 par niveau, 30 niveaux** (x800 au max, comme la valeur du charbon de la référence). 1er niveau 3, prix x1,7 par niveau |
| Vitesse de la tornade | **+15 % par niveau, 10 niveaux** (15 s → 6 s). 1er niveau 15, prix x3,5, total 1,7 M |
| Multiplicateur d'argent | **x1,26 par niveau, 30 niveaux** (x1 000 au max). 1er niveau 8, prix x1,8 |
| Bonus de reliques venus d'ailleurs | Arbre II, marchand et objets des coffres : environ x20 au boss |

Ce que donne le modèle de la salle (le joueur y passe 46 % de son temps, comme dans les Caisses de la zone 1 ; minutes depuis l'ouverture de la salle) :

| Minute | Reliques par seconde | Achats |
|---|---|---|
| 4 | 0,1 | 2e incubateur |
| 10 | 0,3 | Valeur niveau 5 |
| 17 | 1 | 3e incubateur |
| 20 | 2 | |
| 30 | 9 | |
| 33 | 15 | Argent niveau 10 (x10) |
| 34 | 15 | 4e incubateur (1 200) |
| 40 | 42 | |
| 52 | 200 | Argent niveau 15 (x32) |
| 54 | 230 | 5e incubateur (20 000) |
| 60 | 550 | |
| 70 | 1 400 | Argent niveau 19 (x81), valeur 23/30, vitesse 8/10 |

- Les prix montent de 6 à des dizaines de millions de reliques. Les derniers niveaux sont pour les passages suivants, quand les reliques sont x3 à chaque rebirth.
- **Premier gain tout de suite (règles 23 et 35) :** la première tornade dure 15 s, donc le joueur gagne ses premières reliques avant 30 s. Je propose en plus que le premier incubateur soit déjà prêt à l'ouverture de la salle : le joueur marche sur la plaque et gagne ses premières reliques à la seconde même.
- Le 6e incubateur (350 000) arrive juste après le premier passage. Rien n'est au MAX dans le premier passage.
- Le tableau ci-dessus est le modèle de la salle seule. Dans le simulateur de la zone entière, au boss : 5 incubateurs sur 6, valeur 21/30, vitesse 8/10, argent 18/30 (x64), reliques x4 900. Rien n'est au MAX : le reste est pour les passages suivants.

## 7. La salle des améliorations spéciales (palier 165)

Décision du propriétaire (2026-12-09) : pas de rebirth des caisses. Chaque rebirth remet toutes les zones à zéro. Après le rebirth 2, le joueur repart devant la salle du boss de la zone 1 pour regrimper la zone 2, mais ses caisses et ses améliorations de la zone 1 seraient perdues. Ça n'a pas de sens quand on va vers la zone 3. La salle sert donc à protéger la zone 1 et à la garder utile. Elle n'agit que sur la zone 1 (règle 8).

| Amélioration | Prix | Effet |
|---|---|---|
| **Garder la zone 1** | 1 million de Md, une fois (environ le prix du rebirth 2) | À partir du rebirth suivant, toute la zone 1 reste : niveaux, caisses, objets, arbre, titres |
| **Ramassage automatique** | 200 000 Md, puis 2 millions de Md | Les caisses de la zone 1 se ramassent seules, où que soit le joueur : 25 %, puis 50 % de ce que donne la salle des Caisses. Dans la salle, c'est toujours 100 % : elle garde son utilité |
| **Grand boost des caisses** | En argent : 100 000 Md au 1er niveau, x1,35 par niveau, 20 niveaux (116 millions de Md en tout) | Le boost d'argent des caisses continue au-delà de son maximum de la zone 1 (x7) : **x1,19 par niveau, x32 au maximum** |

Toute la salle se paie avec l'argent de base, jamais en jetons ni en reliques (propriétaire, 2026-12-09). Les jetons ne servent qu'à la zone 1 : une fois ses boutons au maximum, ils n'achètent plus rien, et c'est voulu. Les monnaies qui grandissent d'un rebirth à l'autre et servent à monter les escaliers viendront avec les rebirths de boucle des zones 4, 5, 6 et plus.

Pourquoi le grand boost : quand la zone 1 est gardée, plus rien n'y monte. Le grand boost lui donne encore un multiplicateur pour la zone 2, comparable à une de ses salles (coffres x28, incubateurs x64), et il **se termine** (propriétaire, 2026-12-09 : un multiplicateur jamais fini laisse le joueur insatisfait).

Ce que ça donne (estimation, le simulateur ne joue pas le passage après le rebirth 2) : au premier passage, l'argent va d'abord à la volée du boss. Juste après le boss, 2 minutes de revenu (23 000 Md/s) paient les 8 premiers niveaux (x4). Après le rebirth 2, avec un revenu au moins 10 fois plus haut, il finit les 20 niveaux (x32) en une quinzaine de minutes.

- Dans le premier passage, la salle ouvre à 56 minutes, 10 minutes avant le boss. Le joueur achète le ramassage à 25 %, puis « Garder la zone 1 » juste après le boss, avant le rebirth 2 (environ 45 secondes de revenu au boss).
- Ces chiffres sont un calcul, pas le simulateur : le simulateur ne joue que le premier passage. Les prix sont dans `Zone2Tuning.Speciales`.

## 8. À décider par le propriétaire
0. Thème réglé : Helion Sands, six salles (la Stèle est supprimée). Reste ouvert : le marchand comme boss. `WorldConfig.luau` porte déjà le nom Helion Sands.
1. Le plan des 7 salles de la zone 2 (section 4) : ordre, arbre II à la place des titres, palier 143 sans salle.
2. Le rythme visé : une salle toutes les 10 minutes, 70 minutes pour la zone (section 5.3).
3. Les prix des incubateurs, version 2 (section 6).
4. La salle des améliorations spéciales (section 7) : « Garder la zone 1 », le ramassage automatique à 25 % puis 50 %, et le grand boost des caisses jusqu'à x33. La chance et la vitesse de la salle des titres repartent à zéro au rebirth, sauf si le joueur a acheté « Garder la zone 1 » (propriétaire, 2026-12-09).
5. Les reliques x3 à chaque rebirth de zone, comme les caisses.

6. Sans rebirth, la zone 2 se fait quand même, en 2 h 30 au lieu de 66 minutes (section 5.5). Est-ce assez fermé, ou faut-il un vrai verrou (une porte de zone qui demande le rebirth) ?
7. Le joueur passe 65 % de la zone aux incubateurs : est-ce trop ?

Le simulateur est fait (`tools/sim_zone2`, tests dans `tests/Zone2Sim.spec.luau`), et les prix sont dans `src/shared/Config/Zone2Tuning.luau`. Le jeu ne lit pas encore ce fichier : les incubateurs du jeu ont encore leurs chiffres provisoires.
