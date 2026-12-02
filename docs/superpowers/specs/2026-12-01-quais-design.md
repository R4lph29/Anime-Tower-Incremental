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

Marchands, rebirth, boutique Robux, sauvegarde, téléportation entre salles,
zones 2 à 10, décor, effets et sons finis. La sauvegarde est juste après ce
lot ; sans elle une partie est perdue en quittant.

La salle de collection de la zone, c'est le Smugglers' Den (étage 2) : il fait partie
de ce lot.

## Niveau de finition de ce lot

Blocs gris et interface fonctionnelle. La zone doit se jouer du bas jusqu'au
boss vaincu ; l'habillage vient dans un lot à part.

## La tour et les marches

- L'escalier monte le long des murs de la salle de la tour (`work/map/`).
  Chaque marche s'achète une par une, en argent, et le prix monte à chaque
  marche.
- Une salle s'ouvre quand le joueur atteint son palier. Pour entrer chez le
  boss, il faut avoir payé toutes les marches jusqu'à son palier.
- Le joueur peut redescendre librement dans les salles déjà atteintes.
- Le nombre de marches entre deux paliers et la courbe des prix sont réglés
  au simulateur. Un compteur affiche la hauteur atteinte.

## Par joueur ou partagé (mon choix)

Tout est par joueur : son argent, ses Jetons, ses marches, ses caisses au sol
(un joueur ne voit et ne ramasse que les siennes) et son combat de boss. Les
joueurs se voient dans la tour mais ne se gênent pas. Le serveur décide de
tout ; le client ne fait qu'afficher et demander.

## Ce que le joueur garde en changeant de zone

L'argent est commun à tout le jeu et continue de s'accumuler. Les Jetons de
quai et les améliorations des étages 1 à 4 appartiennent aux Quais : ils ne
sont pas remis à zéro, mais la zone suivante se joue à la puissance de 10
au-dessus, donc ils ne pèsent plus. L'état se range donc par zone, sauf
l'argent et les titres.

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
| 2 | Le Smugglers' Den | AFK : un coffre à la fois | Gratuit | Un peu d'argent, un tirage de contrebande |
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

### Étage 2 : Le Smugglers' Den (AFK)

- Le joueur ouvre un coffre à la fois. Chaque coffre rapporte un peu d'argent
  et tire une contrebande au hasard.
- Chaque contrebande a une rareté : 1 sur 4, 1 sur 10, 1 sur 100, 1 sur 1 000,
  etc. La rareté s'affiche à côté de chaque objet.
- Chaque exemplaire trouvé fait monter le buff de son objet (argent ou
  chance), jusqu'à un maximum par objet (ex. 50/50).
- Le perso peut rester AFK ici : la boucle ne demande aucune action.
- **Chest Index** (voir section dédiée) : les objets y sont classés par
  niveau d'étage Chests, avec leur buff. Un objet découvert montre son buff ; un objet
  manquant reste visible pour que le joueur sache ce qui lui manque.

### Étage 3 : Les Caisses (la boucle de mouvement)

- Des caisses apparaissent au sol. Le joueur court les ramasser.
- Un panneau à trois boutons, payé en Jetons de quai :
  - **Valeur des caisses** : plus de Jetons par caisse ;
  - **Apparition** : les caisses arrivent plus vite ;
  - **Boost d'argent** : multiplicateur d'argent (plafond ×7 au départ).
- Point de départ des niveaux, repris de la référence et à régler : 30 pour
  la valeur, 12 pour l'apparition (jusqu'à 0,3 s), 30 pour le boost (×7).
- Les Jetons gagnés ici paient les améliorations de cet étage et le boost.
- Il y a un nombre maximum de caisses au sol en même temps ; l'arbre
  l'augmente, ainsi que la portée de ramassage et la part de caisses dorées.

### Étage 4 : L'Arbre

- Un arbre de cases reliées ; une case n'est achetable que si sa voisine
  est achetée.
- Effets : ×1,5 puis ×2 d'argent, plus de coffres au Smugglers' Den, plus de caisses
  au sol, une meilleure chance de contrebande, une portée de ramassage plus
  grande.
- Le joueur choisit lui-même la case qu'il achète, en marchant dessus.
- Chaque case a son prix dans une seule monnaie : Jetons pour les cases qui
  touchent aux caisses et au Smugglers' Den, argent pour les cases « plus d'argent »
  (mon choix, à régler au simulateur).

### Étage 5 : Les Titres

- Une roulette de titres, avec des chances du type 1 sur 400 ou 1 sur 600.
- Deux boutons : **chance** (×4 au maximum au départ) et **vitesse de
  roulement** (0,8 s au plus rapide au départ). Payés en argent.
- Un titre donne des multiplicateurs (argent, Jetons, vitesse de ramassage).
- Le joueur garde tous les titres tirés dans son inventaire et en équipe 2 ;
  seuls les titres équipés comptent. L'inventaire permet de choisir le titre
  qu'on équipe, parmi ceux qu'on a obtenus.
- Un tirage automatique peut être activé.

### Étage 6 : Le Boss, Capitaine Ronce

- Trois vies au départ. Si le joueur est touché trois fois, il recommence le
  combat.
- Attaques au sol (cercles et rectangles rouges) à esquiver.
- Les PV du boss se calculent à partir du revenu maximum atteignable dans la
  zone : environ 30 s de revenu.
- Coup d'épée : dégâts liés à l'argent par seconde. Joueur au maximum : environ
  15 % des PV par coup, donc 7 coups.
- Le boss reste battable sans être au maximum, seulement plus long. Les PV
  sont fixes pour la zone ; les dégâts suivent le revenu actuel du joueur,
  avec un plancher de 2 % des PV par coup (50 coups au pire, mon choix).
- La cadence des coups et le rythme des attaques du boss sont laissés au
  constructeur ; les 30 s de revenu servent à fixer les PV, pas la durée du
  combat.

## Économie

- L'argent paie les marches et la plupart des améliorations.
- La ressource de zone (Jetons de quai) paie les améliorations de l'étage 3 et
  de l'étage 4 (en partie).
- Les trois boutons de l'étage 1 se paient en argent. C'est mon choix : sans
  Jetons, le joueur n'a rien à dépenser au début.
- Les prix sont réglés par un simulateur, pour que chaque bouton reste
  rentable jusqu'à la fin de la zone.
- Tous les multiplicateurs d'argent se multiplient entre eux : Registre,
  contrebande, boost des caisses, arbre, titres équipés (mon choix).
- La « chance » de la contrebande et la « chance » des titres sont deux
  valeurs séparées.

## Où tournent les boucles (décidé le 2026-12-01)

- Le revenu du Registre tombe partout, y compris dans l'escalier.
- Le Smugglers' Den n'ouvre des coffres que si le joueur est dans la salle.
- Les caisses n'apparaissent que si le joueur est dans leur salle.
- La roulette ne tourne que si le joueur est dans la salle des Titres.

## Cibles de test

- La cible de 1 h 10 est celle d'un joueur gratuit qui joue bien, du premier
  pas dans la zone au boss vaincu, sans attendre d'être au maximum. Le
  simulateur joue avec la règle « acheter ce qui rembourse le plus vite ».
- Une zone complète en environ 1 h 10 pour un joueur gratuit.
- Au moins un bouton rentable à chaque moment de la zone.
- Le boss tombé en 7 coups au maximum, 30 s de revenu.

## Décisions prises seul (à corriger)

- Les caisses sont l'étage de mouvement, le Smugglers' Den est l'étage AFK.
- Les noms, icônes, objets et décor sont originaux.
- Les nombres de niveaux (30, 12, 30, ×7) sont un point de départ.

## Laissé au constructeur

- Les prix exacts et les courbes de coût.
- Le tirage de contrebande : chances, nombre de raretés.
- L'implémentation de l'arbre, le placement des cases.
- Le comportement exact du boss (positions des attaques, délais).

## Affichage (HUD)

- En haut à droite, comme sur la capture : l'argent avec son gain par seconde.
- En dessous, la monnaie de la zone (Jetons de quai) avec sa barre, **affichée
  seulement quand le joueur est dans la zone des Quais**. Hors de la zone, elle
  disparaît du HUD.
- La monnaie de chaque zone a donc son propre affichage, qui n'apparaît qu'en
  zone.
- **Le panneau de la salle est un panneau posé dans la salle** (décidé le
  2026-12-03 : « Je veux que ça soit un panneau posé dans le jeu au lieu de
  ça ») et non une fenêtre à l'écran : un grand tableau sombre debout dans
  chaque salle (au Registre, contre le mur de gauche), avec l'argent en haut,
  le titre de la salle, puis les colonnes « Acheter », les lignes et la
  roulette, lisibles dans le monde et cliqués à la souris ou au doigt. Il ne
  se ferme pas. La police et le style sont ceux du kit d'interface.

## Raccord au jeu existant (décidé le 2026-12-02)

La place Studio contient déjà une tour jouable. Les Quais se branchent dessus ;
ce qui suit remplace ce que les sections plus haut disent de l'escalier.

- **Un seul argent** : l'argent de la tour (les marches et la porte achetées
  dans le jeu de l'utilisateur). Les Quais le lisent et le dépensent, ils n'en
  créent pas un second. Le revenu fixe de 10 par seconde est remplacé par le
  revenu des Quais.
- **Le kit d'interface ne fournit que l'apparence** (icônes, animations) : sa
  mécanique n'entre pas dans le jeu. Pas de rebirth, pas d'arbre de
  compétences, pas d'épées, pas de bouton Income, pas de boutique, pas
  d'échanges, pas de passes Robux, pas de roue ni de quêtes quotidiennes, pas
  de classement venant du kit. Ce qui existe déjà dans `UIPackServer` pour ces
  systèmes reste hors du jeu des Quais (la suppression dans Studio demande la
  décision de l'utilisateur).
- **Un seul escalier** : les 170 marches de la tour, achetées une par une avec
  le script existant. L'escalier gris de 25 marches disparaît.
- **Paliers des salles** (mon choix, à corriger) : Registre à la marche 10,
  Smugglers' Den 50, Caisses 90, Arbre 130, Titres 150, Boss 170.
- **Entrée des salles** (mon choix, à corriger) : une porte sur le palier
  envoie dans une salle grise construite à l'écart, comme la porte d'entrée de
  la tour.
- **Le Registre se joue dans le vrai premier étage** (décidé le 2026-12-03,
  après un playtest : « Faut que tu mettes le jeu dans le premier étage ») :
  la salle du Registre est l'atelier décoré de la tour, derrière la grille que
  le script `AccesAtelierArlong` ouvre une fois la porte achetée (`BuyDoor`).
  Le joueur y entre à pied par la grille : pas de salle grise ni de prompt
  « Entrer » / « Sortir » pour le Registre. Les cinq autres salles restent
  grises tant que leurs vrais étages ne sont pas décorés.
- Les prix des marches sont réglés de nouveau au simulateur sur 170 marches,
  avec la même cible de 1 h 10.

## Chest Index (décidé le 2026-12-02)

- Une fenêtre par zone, avec les objets de l'étage Chests de cette zone, classés par
  niveau d'étage Chests comme sur la capture des fossiles (« Fossiles de terre »,
  « Fossiles de pierre », etc.).
- Chaque carte montre : le nom, la rareté (« 1 sur 20 »), et le buff
  (« Argent : 15x » ou « Chance : 1.6x »), plus la barre de progression jusqu'à
  son maximum (« MAX 50/50 »).
- Un objet non trouvé s'affiche comme une carte grisée avec sa rareté, pour
  que le joueur voie ce qui lui manque.
- L'index ne contient aucun bouton de boutique ni de quête : il sert seulement
  à voir les buffs et les manques.
- Pour cette lot, l'index est une vue de l'état des buffs du Smugglers' Den ; la
  partie graphique (icônes, couleurs) vient dans le lot d'habillage.

## Téléportation (décidé le 2026-12-02)

- Une fenêtre liste les salles, par couche : La surface, Améliorations, Vers,
  Fossiles, Titres, Boss, etc. Chaque entrée indique son pourcentage (« 100 %
  terminé »).
- Le joueur peut se téléporter devant une salle dès qu'il a acheté la porte qui
  y mène. Une salle verrouillée n'est pas cliquable. Pour le Registre, « devant »
  est le palier de la marche 10, devant la grille de l'atelier : jamais à
  travers elle.
- Un point d'exclamation rouge apparaît sur l'étage (ou sur sa salle) dès que
  le joueur peut acheter une amélioration là-bas.
- Le point d'exclamation est un signal visuel : il ne change ni les prix ni les
  règles.

## Hors conception : interface du kit

Les captures d'interface du kit (boutons de boost, fenêtres fossiles,
téléportation) servent de référence de présentation. Elles ne décident d'aucune
mécanique : la conception ci-dessus reste celle des Quais.

## Questions ouvertes

Les trois « mon choix » de la section « Raccord au jeu existant » attendent une
confirmation.
