# Zone 2 : Helion Sands (design)

Auteur : Game design, 2026-12-09.
Les chiffres viennent d'Économie : `docs/economy-loops.md` §4 à 7 et `src/shared/Config/Zone2Tuning.luau`. Ce document dit **à quoi ressemble et comment se joue** chaque salle. Il ne change aucun prix.

Concepts : `ui/concepts/zone2/`. Référence de style : le concept des incubateurs du propriétaire, `docs/reference/zone2-incubators/01_concept_gpt.webp`.

## 1. L'histoire en une phrase
Un royaume du soleil, bâti en grès doré, est tenu en secret par un contrebandier. Il cache ses trésors dans les sables et tient une salle de jeu au sommet de la tour. En montant, le joueur déterre ses coffres, puis finit par l'affronter.

- Aucun nom, personnage ou lieu d'Alabasta ou de One Piece. On reprend seulement l'ambiance (désert, soleil, Égypte, méchant contrebandier).
- La « salle de jeu » est un décor : des dés et des cartes dorés. **Aucun jeu d'argent**, aucune mise en Robux, aucune machine à sous.
- Le texte du jeu est en anglais. Les noms ci-dessous en anglais sont des propositions.

## 2. La direction artistique
Elle suit le concept du propriétaire : du grès chaud, du bleu lapis, du laiton doré et une lumière de lanterne.

| Rôle | Couleur |
|---|---|
| Dominante | grès #E2B86A, ombré #B9783F |
| Accent | lapis-sarcelle #1F7A78 (frises, carreaux, symboles) |
| Métal | laiton et or #D4A537 |
| Lumière | chaude #FFCF82 ; or vif #FFD45A seulement sur les contours lumineux |
| Interactif | plaque ronde rouge #E0322B (relancer un incubateur), toujours au sol |

Motifs (les nôtres, pas ceux d'une œuvre) :
- le disque solaire ailé ;
- un symbole de soleil à 8 rayons ;
- le scarabée ;
- la frise de triangles lapis et or ;
- le palmier stylisé.

Règles qui ne changent pas (direction du décor de la zone 1) :
- un seul motif par surface, posé sur la grille du monde, sans raccord visible ;
- un soubassement de 4 studs, des pilastres tous les 12 à 16 studs, une frise en haut ;
- les plafonds ne sont jamais nus ;
- les couleurs vives vont sur ce qui se touche, jamais sur les grands murs ;
- le décor ne touche jamais la boîte d'une marche.

## 3. Les escaliers et la tour
- **Marches** : même forme et même taille qu'en zone 1 (16,8 studs de large après l'agrandissement de 20 %). Une surface et un contour, comme demandé :
  - dessus en carreaux lapis-sarcelle #1F7A78 ;
  - côtés en grès #D9B47A ;
  - contour or lumineux #FFD45A (le rôle des LED bleues de la zone 1).

  On garde la logique de la zone 1 (dessus coloré, côtés clairs, contour qui brille) : le joueur sent tout de suite qu'il est dans une nouvelle zone.
- **Paliers** : le même dalage, avec un disque solaire incrusté au centre.
- **Murs de la tour** : des blocs de grès alignés sur la grille, une bande lumineuse dorée à chaque palier (comme les bandes LED de la zone 1) et une frise lapis à triangles.
- **Décor des murs**, par groupes, entre les pilastres :
  - des bannières lapis au disque ailé ;
  - des lanternes de laiton ;
  - des niches avec une jarre ou une statuette de chat assis ;
  - des bas-reliefs de scarabées ;
  - le « vivant » semé au hasard (le rôle des coquillages de la zone 1) : des touffes de sable qui coule des joints, de petits cactus et des fissures.
- **Portes des salles** : un cadre de grès avec deux colonnes papyrus et un disque solaire ailé au-dessus. Le cadre s'aligne sur le palier (règle 33).
- **Palier 143 (sans salle)** : une fenêtre ouverte sur les dunes au coucher du soleil, avec un banc. C'est la pause de la montée.

## 4. Les salles

Chaque salle a sa forme propre (règle 54). Les tailles exactes viendront avec la spec de construction, une fois les concepts validés.

### 4.1 Palier 99 : Coffres des sables (« Sand Vault »)
- **Forme** : une fouille ronde creusée dans le sable, en gradins, avec un échafaudage en bois, des cordes et des colonnes à moitié enterrées.
- **Jeu** : la zone de fouille au centre, en contrebas. On y retrouve le geste de la salle des coffres de la zone 1, avec le prix fixe de 80 M par coup. Le registre des objets est gravé sur une stèle au bord.
- **Pourquoi** : la première salle de la zone donne un gain rapide (vers la minute 6) et montre tout de suite le monde nouveau.

### 4.2 Palier 110 : Incubateurs (« Sandstorm Incubators »)
- **Forme** : une grande salle à colonnes, longue, avec une verrière étroite au plafond. C'est la salle principale (65 % du temps de la zone) : elle doit être grande, lisible et belle.
- **Jeu** :
  - 6 incubateurs de verre et de laiton, 3 de chaque côté d'une allée centrale ;
  - chacun a sa plaque ronde rouge **au sol** (on marche dessus, pas de bouton à cliquer) ;
  - la tornade de sable dure 15 s, puis l'objet (1, 2 ou 5 reliques) apparaît et reste dans la machine ;
  - le tableau des 3 améliorations est au fond, face à l'entrée : valeur des reliques, vitesse, multiplicateur d'argent ;
  - les machines verrouillées sont sous une bâche, avec leur prix au-dessus.
- **Premier gain** : la 1re machine est déjà prête à l'ouverture. Le joueur marche sur la plaque et gagne ses premières reliques à la seconde même.

### 4.3 Palier 121 : pas de salle
Le propriétaire a supprimé la Stèle du soleil (2026-12-09, message d'Économie). Helion Sands garde **6 salles**, comme la zone 2 de la référence. Le palier 121 est une pause dans la montée, comme le 143 (§4.5). L'arbre de la zone 2 reste au fond de la salle de l'arbre de la zone 1, dans une partie désert ouverte dès le rebirth.

Le concept `ui/concepts/zone2/04_room121_sun_stele.png` n'est plus utilisé. Pour le palier 121, on peut reprendre l'idée de la fenêtre sur les dunes (§3) avec une variante : un balcon, ou une niche avec un banc.

### 4.4 Palier 132 : Marchand (« Caravan Bazaar »)
- **Forme** : une cour de bazar couverte de toiles tendues (le plafond est en tissu rayé), avec des étals, des tapis et des jarres.
- **Jeu** :
  - le comptoir du marchand, au fond ;
  - un grand tableau de stock avec le compte à rebours des 5 minutes ;
  - les objets exposés sur les étals, de Common à Mythic, avec la couleur de leur rareté.
- **Le marchand** est un homme du contrebandier, en capuche, et il ne se bat pas. Le « marchand comme boss » reste à trancher par le propriétaire.

### 4.5 Palier 143 : pas de salle
La fenêtre sur les dunes (§3).

### 4.6 Palier 154 : Coffres profonds (« Sunken Tomb »)
- **Forme** : un escalier qui descend vers un caveau sombre, plus étroit, avec des sarcophages, des tas d'or et des torches. C'est le contraste avec la fouille lumineuse du palier 99.
- **Jeu** : la même mécanique que la salle des coffres, à 15 Md par coup et avec des objets plus rares. L'ambiance plus sombre dit au joueur « ici, c'est plus rare ».

### 4.7 Palier 165 : Améliorations spéciales (« Sun Observatory »)
- **Forme** : un balcon en demi-cercle au-dessus du désert, avec un grand astrolabe de laiton et une table de cartes.
- **Jeu** :
  - la carte montre les Quais de la zone 1 : c'est le lien visible avec ces améliorations, qui agissent sur la zone 1 ;
  - les boutons sur la table : garder la zone 1, ramassage automatique des caisses, grand boost des caisses.

### 4.8 Palier 176 : Boss et rebirth (« Sun Palace »)
- **Boss** :
  - la grande salle du contrebandier : une arène ronde sous un immense disque solaire en or ;
  - sur les murs, des dés et des cartes dorés (son « jeu ») ;
  - des piles de pièces et un trône.
  - Le boss reste à confirmer par le propriétaire : le contrebandier lui-même, ou le marchand démasqué ?
- **Rebirth** : derrière le trône, un autel du soleil avec un portail de lumière. Le rebirth 2 coûte le prix de la marche 177.

## 5. Les objets à modéliser (Blender)
Ils sont simples, massifs et propres, comme les objets des Quais, et ont des zones de couleur nettes.

| Objet | Taille (studs) | Où |
|---|---|---|
| `Incubator` (verre, laiton, socle) | 5 × 8 | 110 |
| `FloorPlate_Red` : grande dalle ronde et plate, on marche dessus (pas un bouton, règle du propriétaire) | 6 de diamètre × 0,3 | 110 |
| `SandTornado` (effet) | 3 × 5 | 110 |
| `UpgradeBoard_Sun` | 16 × 7 | 110 |
| `Column_Papyrus` | 2 × 12 | partout |
| `Banner_SunDisk` | 3 × 7 | tour, salles |
| `Lantern_Brass` (mur et suspendue) | 1,5 × 2,5 | partout |
| `Jar_Clay` (3 formes) | 1 à 2 | partout |
| `CatStatue` | 1,5 × 3 | niches |
| `ScarabRelief` | 3 × 3 | murs |
| `WingedSunDisk` | 8 × 2 | portes, fonds |
| `Scaffold_Wood` | 8 × 6 | 99 |
| `Chest_Sand` et `Sarcophagus` | 3 × 2 / 6 × 2 | 99, 154 |
| `GoldPile` (3 tailles) | 1 à 4 | 154, 176 |
| `MarketStall` et `Awning` | 6 × 5 | 132 |
| `Astrolabe` | 4 × 5 | 165 |
| `GoldenDice` et `CardFan` (décor) | 1 à 3 | 176 |
| `Throne_Sun` | 5 × 7 | 176 |
| `SandDrift` et `Cactus_Small` (vivant semé) | 1 à 3 | partout |

## 6. Les textures (MaterialVariants, 1024 px, qui se répètent sans raccord)
| Nom | Base | Usage |
|---|---|---|
| `SandstoneBlockHelion` | Limestone | murs de la tour et des salles |
| `SandstoneFriezeHelion` | Limestone | frise à triangles lapis et or |
| `LapisTileHelion` | Slate | dessus des marches, carreaux d'accent |
| `SandstoneSideHelion` | Limestone | côtés des marches |
| `PaverSandHelion` | Pavement | sols des salles |
| `SandFloorHelion` | Sand | fouille (99), dunes |
| `StripedClothHelion` | Fabric | toiles du bazar (132) |
| `GoldTrimHelion` | Metal | contours et laiton |
| `TombStoneHelion` | Slate | caveau (154), plus sombre |

Elles sont réglées pour Studio : plus claires et moins saturées que la cible (voir les mesures de la zone 1).

## 7. Ordre de travail
1. Concepts Codex : la tour et les escaliers, une image par salle, la planche d'objets, la planche de textures.
2. Validation par le propriétaire.
3. Blender (skills de modélisation) : objets et textures, en local. Rien n'est envoyé à Roblox sans l'accord du propriétaire.
4. Spec de construction (formes et tailles des salles) pour HUD et Gameloop.

## 8. Décisions qui attendent le propriétaire
- Le boss : le contrebandier, ou le marchand démasqué.
- Les couleurs des marches de la zone 2 (§3).
