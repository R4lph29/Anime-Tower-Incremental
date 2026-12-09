# Zone 2 : Helion Sands (design)

Auteur : Game design, 2026-12-09.
Les chiffres viennent d'Économie : `docs/economy-loops.md` §4 à 7 et `src/shared/Config/Zone2Tuning.luau`. Ce document dit **à quoi ressemble et comment se joue** chaque salle. Il ne change aucun prix.

Concepts : `ui/concepts/zone2/`. Référence de style : le concept des incubateurs du propriétaire, `docs/reference/zone2-incubators/01_concept_gpt.webp`.

## 1. L'histoire en une phrase
Un royaume du soleil, bâti en grès doré, est tenu par le Souverain des Dunes. Il cache ses trésors dans les sables et tient une salle de jeu au sommet de la tour. En montant, le joueur déterre ses coffres, puis finit par l'affronter.

- Aucun nom, personnage ou lieu d'Alabasta ou de One Piece. On reprend seulement l'ambiance (désert, soleil, Égypte, souverain des sables).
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
- **Le marchand** (« The Hooded Trader ») est un homme en capuche qui ne se bat pas. Son modèle est `work/marchand/Desert_Merchant.glb` ; il n'est pas encore envoyé sur Roblox. Il se tient sur `MerchantSpot`, derrière le comptoir, face à la porte. L'animation de salut viendra plus tard.
- **Comment on achète** (décision du 2026-12-09, pour le câblage) :
  - on achète dans la fenêtre du marchand qui existe déjà (règle 96), ouverte par un ProximityPrompt « Trade » sur le marchand ;
  - les 6 objets sont posés un par emplacement : 4 étals pour fortune, poussiere, flair et vent, et 2 présentoirs pour mirage et oasis, avec la couleur de leur rareté ;
  - un objet en stock est visible sur son emplacement ; un objet absent du stock est caché sous une toile. Le joueur voit le stock d'un coup d'œil en entrant ;
  - chaque étal a aussi un prompt « Trade » qui ouvre la même fenêtre ;
  - le tableau du fond affiche le compte à rebours du stock (`CountdownSpot`).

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
  - la grande salle du Souverain : une arène ronde sous un immense disque solaire en or ;
  - sur les murs, des dés et des cartes dorés (son « jeu ») ;
  - des piles de pièces et un trône.
- **Le boss est le Souverain des Dunes** (« Dune Sovereign »), validé par le propriétaire le 2026-12-09. Modèle `rbxassetid://89903351185835` (`work/souverain/`), posé sur `BossSpot_Souverain`, face à la porte. Ses couleurs de peau et de cheveux sont perdues à l'import dans Studio : à corriger avant le câblage final.
- **Le combat** est le même que celui du boss de la zone 1 : bouton Fight pour commencer, coups d'épée qui font l'argent par seconde, 3 vies, `touchChance`, et les chiffres de `Zone2Tuning.Boss`.
- **Ses attaques** viennent de `work/souverain/attacks.json` (24 images/s). Elles tournent dans cet ordre :
  1. `lame_des_dunes` : un cône de rayon 14 et de 50° de demi-angle, pointé sur le joueur.
  2. `sables_mouvants` : 3 cercles de rayon 3,6, l'un après l'autre.
  3. `plongee` : il passe sous le sable, un cercle de rayon 5 suit le joueur puis se fige, et il ressort au centre.
  4. `oeil_du_cyclone` : un anneau de 6,5 à 25,5 autour de lui. Le seul endroit sûr est près de lui.

  `plongee` enchaîne sur `oeil_du_cyclone` sans marche entre les deux. Entre les autres attaques, il marche lentement et garde ses distances. Les zones gardent les tailles du fichier, sans les 30 % de plus de Ronce : l'anneau x1,3 ferait 33 studs et dépasserait l'arène, qui a un rayon de 32.
- **Rebirth** (règle 67, comme en zone 1) :
  - avant la victoire, un voile de lumière ferme l'abside du trône ; battre le boss l'ouvre ;
  - le rebirth se fait avec un bouton payant sur un panneau à `RebirthSpot`, jamais en marchant dans le portail : un rebirth ne se fait pas par accident ;
  - à côté, le tableau récapitulatif (liste d'Économie, `docs/reference/rules-inbox/economie.md`) :
    - **You lose** : tout ce qui vient des zones 1 et 2 : argent, marches, améliorations, jetons, trouvailles des 3 salles de coffres, les 2 arbres, reliques, incubateurs, marchand, chance et vitesse des titres ;
    - **You keep** : les titres possédés et les améliorations spéciales. Avec « Keep Zone 1 », toute la zone 1 est gardée sauf l'argent, y compris la chance et la vitesse de la salle des titres, qui repartent à zéro sans cet achat (précision du propriétaire, 2026-12-09) ;
    - **You gain** : argent x10, caisses x3, reliques x3 ;
  - le rebirth 2 coûte le prix de la marche 177 (`Zone2Tuning.Rebirth.price`) ;
  - le portail de lumière derrière l'autel s'allume après le rebirth 2. Tant que la zone 3 n'existe pas, il affiche « Zone 3 - Coming soon » et ne téléporte nulle part.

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
- Les couleurs des marches de la zone 2 (§3).

## 9. Les noms du jeu (anglais) et les points de jeu des salles
Décisions du 2026-12-09 pour le câblage. Les ids sont ceux de `Zone2Tuning`.

**Salles** : 99 Sand Vault, 110 Sandstorm Incubators, 132 Caravan Bazaar, 154 Sunken Tomb, 165 Sun Observatory, 176 Sun Palace.

**Coffres des sables (99)** (titre du coffre : « Sand Chest ») : sable Sand Grain, tesson Pottery Shard, scarabee Scarab, dent Jackal Fang, amulette Amulet, masque Gold Mask, sceptre Sun Sceptre, urne Canopic Urn, carte Star Map, oeil Eye of Helion.

**Coffres profonds (154)** (titre du coffre : « Tomb Chest ») : os Old Bone, jarre Clay Jar, lame Bronze Blade, talisman Talisman, couronne Sunken Crown, idole Idol, sarcophage Sarcophagus, joyau Desert Jewel, astrolabe Astrolabe, coeur Heart of the Dunes.

Ces noms sont ceux de HUD (QuaisText), validés par Game design le 2026-12-09.

**Incubateurs (110)** : le tableau s'appelle « Incubator Upgrades ». Ses 3 améliorations sont value Relic Value, speed Storm Speed, money Money Boost.

**Améliorations spéciales (165)** : garderZone1 Keep Zone 1, ramassage Auto Pickup, grandBoost Grand Boost.

**Marchand (132)** : fortune Lucky Coin, poussiere Relic Dust, flair Treasure Nose, vent Desert Wind, mirage Mirage Lens, oasis Oasis Spring.

**Où sont les points de jeu** (repères posés dans Studio, `work/zone2_studio/rooms_layout.json`) :
- 99 et 154 : le registre des objets est sur la stèle « Registre » au bord de la fouille. Le coffre flottant est sur le repère « Coffre flottant », au-dessus du centre du carré de frappe, comme en zone 1 ; dans le caveau 154, il luit en violet.
- 110 : le tableau des améliorations est au fond, face à l'entrée (along 83,5, 16 x 7).
- 132 : MerchantSpot, CountdownSpot et les 6 emplacements d'objets (§4.4).
- 176 : BossSpot_Souverain, RebirthSpot (le panneau du bouton) et le portail derrière l'autel (§4.8).
