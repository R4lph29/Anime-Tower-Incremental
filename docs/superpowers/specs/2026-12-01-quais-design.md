# Les Quais sous péage : design de la zone 1

Statut : brouillon, en attente de validation.
Portée : la première zone du monde 1 uniquement (6 étages, boss Capitaine Ronce).

## Intention

Le joueur monte la tour marche par marche en payant avec l'argent. Chaque zone
ouvre une boucle de jeu différente autour d'un cœur commun (argent, ressource
de zone, améliorations, boss). Cette zone sert de prototype : elle doit être
jouable de bout en bout avant qu'on touche aux zones suivantes.

## Objectifs

- Une zone complète en environ 1 h 10 pour un joueur gratuit (speedrun ~12 h
  pour le monde, 10 zones).
- Chaque étage a un rôle clair et ne dépasse pas les autres.
- Les améliorations gardent un intérêt jusqu'à la fin de la zone : chaque
  bouton a un nombre de niveaux fini et un « AU MAXIMUM ».

## Hors périmètre (lots suivants)

Marchands, rebirth, titres globaux, boutique Robux, salles de collection
autres que celle des Quais, sauvegarde, zones 2 à 10. La sauvegarde est juste
après ce lot ; sans elle une partie est perdue en quittant.

## Contraintes

- Nombres au format `BigNum` (`src/shared/Core/BigNum.luau`) : ils montent jusqu'à
  des milliards de milliards.
- Le code est écrit en Luau, testé en pur Lua via `lune run test`, les règles
  dans `src/shared/Core` sans moteur Roblox.
- Le monde 1 part de zéro à chaque rebirth (lot ultérieur).

## Approches considérées

1. **Tout dans une seule fenêtre de tycoon** : rejeté, ça ne donne pas de
   boucle de jeu distincte par étage et le joueur reste assis.
2. **Un jeu différent par étage, sans lien entre eux** : rejeté, la ressource
   de zone n'aurait aucun usage et le temps de zone explose.
3. **Six étages qui s'enchaînent, chacun avec une boucle propre et une seule
   ressource qui remonte vers l'argent** : retenu. C'est ce que demande la
   description du monde.

## Structure de la zone

| # | Salle | Boucle | Payé avec | Donne |
|---|---|---|---|---|
| 1 | Le Registre | Trois boutons de l'argent | Argent | Rendement, fréquence, vitesse de déplacement (plafond ×2) |
| 2 | La Cale | AFK : un coffre à la fois | Gratuit | Un peu d'argent, un tirage de contrebande |
| 3 | Les Caisses | Courir ramasser les caisses au sol | Jetons de quai | Jetons, multiplicateur d'argent |
| 4 | L'Arbre | Acheter des cases reliées | Jetons ou argent | Bonus fixes |
| 5 | Les Titres | Roulette, deux boutons de chance et vitesse | Argent | Titres rares à multiplicateur |
| 6 | Le Boss | Esquiver et frapper Capitaine Ronce | Rien | Accès à la zone suivante |

### Étage 1 : Le Registre

- **Rendement** : chaque gain est plus gros. Niveaux finis.
- **Fréquence** : l'intervalle entre deux gains passe de 1 s à 0,9 s, 0,8 s…
  Plancher à 0,2 s pour éviter un gain par image.
- **Vitesse de déplacement** : plafond ×2.
- Ce sont ces trois boutons qui sont dépassés au passage à la zone suivante.

### Étage 2 : La Cale (AFK)

- Le joueur ouvre un coffre à la fois. Chaque coffre rapporte un peu d'argent
  et tire une contrebande au hasard.
- Chaque contrebande a une rareté, de « commune » à « 1 sur 1 M ».
- Chaque exemplaire trouvé fait monter un multiplicateur (argent ou chance),
  jusqu'à un maximum par objet (ex. 50/50).
- Le perso peut rester AFK ici : la boucle ne demande aucune action.

### Étage 3 : Les Caisses (la boucle de mouvement)

- Des caisses apparaissent au sol. Le joueur court les ramasser.
- Un panneau à trois boutons, payé en Jetons de quai :
  - **Valeur des caisses** : plus de Jetons par caisse ;
  - **Apparition** : les caisses arrivent plus vite ;
  - **Boost d'argent** : multiplicateur d'argent (plafond ×7 au départ).
- Les Jetons gagnés ici paient les améliorations de cet étage et le boost.

### Étage 4 : L'Arbre

- Un arbre de cases reliées ; une case n'est achetable que si sa voisine
  est achetée.
- Effets : ×1,5 puis ×2 d'argent, plus de coffres à la Cale, plus de caisses
  au sol, une meilleure chance de contrebande, une portée de ramassage plus
  grande.
- Achat en Jetons ou en argent (à arbitrer au simulateur).

### Étage 5 : Les Titres

- Une roulette de titres, avec des chances du type 1 sur 400 ou 1 sur 600.
- Deux boutons : **chance** (×4 au maximum au départ) et **vitesse de
  roulement** (0,8 s au plus rapide au départ). Payés en argent.
- Un titre donne un multiplicateur d'argent. Garder les titres reste une
  décision du lot marchands/rebirth, hors périmètre.

### Étage 6 : Le Boss, Capitaine Ronce

- Trois vies au départ. Si le joueur est touché trois fois, il recommence le
  combat.
- Attaques au sol (cercles et rectangles rouges) à esquiver.
- Les PV du boss se calculent à partir du revenu maximum atteignable dans la
  zone : environ 30 s de revenu.
- Coup d'épée : dégâts liés à l'argent par seconde. Joueur au maximum : environ
  15 % des PV par coup, donc 7 coups.
- Le boss reste battable sans être au maximum, seulement plus long.

## Économie

- L'argent paie les marches et la plupart des améliorations.
- La ressource de zone (Jetons de quai) paie les améliorations de l'étage 3 et
  de l'étage 4 (en partie).
- Les trois boutons de l'étage 1 se paient en argent. C'est mon choix : sans
  Jetons, le joueur n'a rien à dépenser au début.
- Les prix sont réglés par un simulateur, pour que chaque bouton reste
  rentable jusqu'à la fin de la zone.

## Cibles de test

- Une zone complète en environ 1 h 10 pour un joueur gratuit.
- Au moins un bouton rentable à chaque moment de la zone.
- Le boss tombé en 7 coups au maximum, 30 s de revenu.

## Décisions prises seul (à corriger)

- Les caisses sont l'étage de mouvement, la cale est l'étage AFK.
- Les noms, icônes, objets et décor sont originaux.
- Les nombres de niveaux (30, 12, 30, ×7) sont un point de départ.

## Laissé au constructeur

- Les prix exacts et les courbes de coût.
- Le tirage de contrebande : chances, nombre de raretés.
- L'implémentation de l'arbre, le placement des cases.
- Le comportement exact du boss (positions des attaques, délais).

## Questions ouvertes

- Les étages 4 et 5 se paient-ils avec la même ressource que le 3 ?
- Le joueur choisit-il sa cible sur l'arbre, ou l'arbre se remplit-il seul ?
