# Zone 2 : construire les salles 99 et 110 (spec)

Auteur : Game design, 2026-12-09.

- **Pour** : Gameloop (cerveau, plaques, carré) et la session qui construit dans Studio.
- **Concepts validés par le propriétaire** : `ui/concepts/zone2/02_room99_sand_vault.png` et `03_room110_incubators.png`.
- **Design** : `docs/design/zone2-helion-sands.md` §4.1 et §4.2.
- **Chiffres** : Économie (`docs/economy-loops.md` §4 à 7).

On construit comme en zone 1 : la salle est bâtie dans Studio derrière la porte de son palier, puis mesurée par rayons, puis reportée dans le layout (`realRooms`, `strikeSquares`, `doors`). Les positions monde ci-dessous sont donc des **cibles**. Ce qui fait foi, c'est la mesure après construction.

## 0. Le repère de la salle (le même pour les deux)
- **Origine** : le milieu du seuil de la porte (le Seuil), sur le dessus du sol de la salle.
- **`along`** : vers l'intérieur de la salle, l'inverse de `facing` de la porte.
- **`across`** : à droite du joueur qui entre.
- **`y`** : vers le haut.
- La salle est tournée avec la tour (1,86°), comme toutes les salles de la zone 1. Le carrelage du sol suit ce repère.
- La porte fait 14 × 16, centrée sur son palier (règle 33, `docs/design/stairs-rooms-spec.md`). Les marches passent à 16,8 de large : la porte se décale de 1,4 stud avec le palier, la salle suit.

## 1. Où sont les portes
Une volée fait 44 marches. Les paliers 99 et 110 sont donc au même coin que 55 et 66, 88 marches plus haut. Cela fait **+198 studs** en y depuis la zone 1, avant l'agrandissement des marches.

| Salle | Palier | Porte (cible, monde) | `facing` | La salle s'étend |
|---|---|---|---|---|
| Coffres des sables | 99 | x 5024,268 ; y 394,333 ; z -128,048 (celle de l'arbre, +99) | (-0,0324 ; 0 ; 0,9995) | vers -z |
| Incubateurs | 110 | x 4947,083 ; y 419,083 ; z -123,546 (celle de la salle des coffres, +198) | (0,9995 ; 0 ; 0,0324) | vers -x |

Le sol de la salle 99 est donc vers y 386,3, celui de la salle 110 vers y 411,1.

Rien de connu ne gêne :
- la salle 99 reste au sud (z < -129) de l'arène du boss (z -92 à -4) ;
- la salle 110 reste à l'ouest, loin de la salle des titres (z -45 à 14).

La session qui construit vérifie le reste dans Studio : marches, plafonds et volumes au-dessus.

**Téléportation** : on arrive sur le palier de la salle (99 ou 110), devant sa porte, comme en zone 1. Une fois la porte achetée, on peut aussi arriver au point d'entrée de la salle (ci-dessous).

## 2. Salle 99 : Coffres des sables (« Sand Vault »)

**Forme** : une salle octogonale avec une fouille octogonale en contrebas au centre. Toutes les mesures sont intérieures, dans le repère §0.

| Élément | Mesure |
|---|---|
| Salle (octogone, côtés plats sur `along` et `across`) | 68 entre côtés plats, 26 de haut (sol à plafond) |
| Centre de la salle | `along` 34, `across` 0 |
| Terrasse tout autour | 8 de large, au niveau de la porte |
| Bord de la fouille (octogone) | 52 entre côtés plats |
| Descente | 2 marches de 1,125 de haut et 2 de profondeur, sur tout le tour |
| Fond de la fouille | 48 entre côtés plats, à **-2,25** sous la terrasse |
| Plafond | poutres en bois, 4 lanternes suspendues hors de la verticale du carré |

**Le carré de frappe** : le même geste qu'en zone 1, avec la même taille (32, règle de la salle des coffres).
- `center` : `along` 34, `across` 0, à 4 studs au-dessus du **fond de la fouille** (y = sol de la salle - 2,25 + 4).
- `size` : 32 × 8 × 32, côtés le long de `along` et `across`, posés sur les joints du carrelage du fond (comme en zone 1, règles 86 et 101).
- Le coffre flottant est au centre du carré, à 4 studs au-dessus du fond.
- Les coins du carré tiennent dans le fond de la fouille : le coin est à 22,6 du centre, le côté plat à 24.
- Rien ne doit se trouver dans le volume du carré.

**Autour** :
- l'échafaudage et le treuil sur la terrasse, au fond à gauche ;
- la plateforme en bois à droite ;
- les colonnes tombées et les jarres sur la terrasse.

Tout ce décor est sans collision (`CanCollide`, `CanTouch` et `CanQuery` à false) et reste hors de la descente.

**Registre** : la stèle lapis sur la terrasse, à droite de l'entrée (`along` 6, `across` +12), tournée vers la fouille.

**Point d'entrée** : `along` 4, `across` 0, sur la terrasse (`entryInset` = 4).

## 3. Salle 110 : Incubateurs (« Sandstorm Incubators »)

**Forme** : une longue salle à colonnes. C'est la salle principale de la zone : le joueur y passe 65 % de son temps.

| Élément | Mesure |
|---|---|
| Salle | 56 de large (`across` -28 à +28) × 84 de profondeur (`along` 0 à 84) |
| Hauteur | 26 ; une verrière de 10 de large au-dessus de l'allée, jusqu'à 32 |
| Allée centrale (bordure lapis) | `across` -6 à +6, sur toute la longueur |
| Colonnes papyrus (2 × 12) | `across` ±24, à `along` 12, 32, 52 et 72 |
| Tableau des améliorations (16 × 7) | contre le mur du fond (`along` 84), centré, bas à 4 du sol |

**Les 6 incubateurs et leurs dalles** :
- l'ordre va de l'entrée vers le fond, gauche puis droite : le joueur voit d'abord la machine 1, et les plus chères sont au fond ;
- chaque dalle rouge est une **grande dalle ronde et plate**, de rayon **3** (diamètre 6), au ras du sol ; le joueur marche dessus (règle du propriétaire) ;
- la zone de contact est un cylindre de rayon 3 et de 4 de haut au-dessus de la dalle.

| Machine | Prix (Économie) | Centre de la machine (`along`, `across`) | Centre de la dalle (`along`, `across`) |
|---|---|---|---|
| 1 | prête à l'ouverture | 22, -17 | 22, -10 |
| 2 | 6 reliques | 22, +17 | 22, +10 |
| 3 | 60 | 42, -17 | 42, -10 |
| 4 | 1 200 | 42, +17 | 42, +10 |
| 5 | 20 000 | 62, -17 | 62, -10 |
| 6 | 350 000 | 62, +17 | 62, +10 |

Pourquoi ces positions :
- la dalle est entre la machine et l'allée, et on la voit en arrivant par l'allée ;
- elle commence à 1 stud de l'allée (`across` 7 à 13) et à 1,5 stud du socle (5 de large, `across` 14,5 à 19,5) ;
- il reste 4,5 studs entre le socle et la colonne.

Une machine verrouillée est sous sa bâche, avec son prix au-dessus. Sa dalle reste visible, mais éteinte.

**Point d'entrée** : `along` 4, `across` 0, face au fond (`entryInset` = 4). Du point d'entrée, on voit les 6 machines et le tableau.

**Guide** : le panneau guide à droite de l'entrée (`along` 6, `across` +10), hors de l'allée.

**Lumière** : des lanternes de laiton aux colonnes, des deux côtés (règle 41), et la lumière chaude de la verrière. La lumière reste égale sur les machines.

## 4. Objets
Ils sont fabriqués dans Blender, en local, et rien n'est encore envoyé :
- les objets de jeu dans `assets/models/helion_play/` (incubateur, verre séparé, bâche, dalle, tornade, tableau) ;
- le décor dans `assets/models/helion_decor/` et `assets/models/helion_rooms/` ;
- les textures dans `assets/textures/helion/`.

Tout envoi vers Roblox attend l'accord du propriétaire.
