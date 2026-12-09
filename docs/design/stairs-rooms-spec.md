# Spec : marches +20 %, portes et salles recentrées, couleurs du thème (zone 1)

Session Game design, 2026-12-08. Écrite pour la session qui travaille dans Studio (HUD). Les règles du propriétaire sont dans `docs/reference/rules-inbox/game-design.md` (2026-12-08).

## 0. Ce que veut le propriétaire

Il a rejoué le jeu de référence et pris trois captures (2026-12-08). Leur sens :

- **Les marches de la référence sont très grandes.** On agrandit les nôtres de 20 % en longueur. Il avait d'abord dit 10 %, puis il a corrigé à 20 %.
- **Les portes ne font pas toute la largeur du palier.** Sur la capture 3, l'entrée est plus étroite que la plaque du palier devant elle, mais la salle est centrée dessus. On garde donc des portes plus étroites que le palier. Par contre, **la porte et la salle doivent être recentrées** sur le milieu du nouveau palier.
- **La taille des salles peut rester la même** : seule leur position change.
- **Les marches doivent jouer sur plusieurs couleurs du thème.** Les références :
  - capture 1 : marches miel et jaune avec une arête brun foncé, sur des murs en alvéoles orange ;
  - captures 2 et 3 : dessus brun en pavés, bord vert vif, feuillage.

  Chez nous, tout est bleu et indigo. Le côté maritime est bon, mais ça rend mal.

**Captures à copier** (règle 3) dans `docs/reference/jungle-sim/` avec les numéros suivants (103, 104, 105), et une ligne pour chacune dans `README.md`. Les fichiers sont dans `C:\Users\ralph\AppData\Local\Temp\claude\ed52844a3c1e4c60\827160c1-91f5-4345-9f7a-02fcf5cd6234\images\` : `1.webp` (escalier miel), `2.webp` (escalier jungle), `3.webp` (porte et palier jungle). Il faut les copier tôt, car le dossier Temp peut être vidé.

## 1. État actuel (mesuré dans le code)

- `tools/studio/stairs_187.luau` : les marches et les paliers font **14 studs de large**. Un palier fait 14 x 14, avec son coin côté mur fixe. Une marche fait environ 5,6 studs de profondeur. Une volée de 11 marches correspond à un côté de la tour.
- `tools/studio/stairs_reference_look.luau` (règle 31, round 11) donne le style actuel :
  - dessus de marche indigo `#3D3880`, côtés `#2F2B64`, palier `#34306E` ;
  - bande turquoise `#2ED6C8` au nez de la marche, néon `#39FFE8` côté puits ;
  - piliers en calcaire `#D8C9A3` ;
  - montée de 2,25 studs par marche, FLIGHT = 44.
- `tools/studio/entries_14x16.luau` : les entrées des salles font **14 x 16**. Le bord côté coin est fixe et l'ouverture s'élargit loin du coin.
- `src/shared/Config/QuaisWorldLayout.luau`, `realRooms` : centre, taille et `doorFace` de chaque salle, mesurés par raycast. À remesurer après le changement.
- La règle de chute (`QuaisService`, `Core/QuaisFall`) et `StepsClient` lisent les boîtes des modèles `Marche_###` sous `ReplicatedStorage.StairParts`.

## 2. Ce qu'il faut faire

### 2.1 Marches et paliers : +20 % en longueur

| | Avant | Après |
|---|---|---|
| Largeur d'une marche (sa longueur, du mur vers le puits) | 14 | **16,8** |
| Palier | 14 x 14 | **16,8 x 16,8** |
| Profondeur d'une marche | environ 5,6 | ce qui reste du côté entre deux paliers, réparti sur les 10 marches de la volée |
| Montée | 2,25 | **2,25** (on ne la change pas) |

Règles de construction :

- Le côté mur de chaque marche et de chaque palier reste en place. On grandit **vers le puits**, comme `stairs_187.luau` l'a fait de 11,4 à 14.
- Le coin mur d'un palier reste fixe.
- Avant de bâtir, mesurer le vide du puits central qui restera. Si le puits devient trop étroit pour voir l'escalier d'en haut, s'arrêter et le dire avec le chiffre mesuré. Ne pas tricher sur la largeur.
- Garder chaque `Marche_###`, son `Idx`, son `Need` et ses parts. Seule la géométrie change. Le décor posé sur le coin intérieur d'un palier (poteaux, lanternes, piliers) suit ce coin.
- La règle de chute lit le dessus et l'empreinte de chaque marche. Après le changement, vérifier en Play qu'on tient toujours sur une marche et qu'une chute remet au bon endroit (tolérances 1,5 / 7 dans `QuaisTuning.Stairs.fall`).
- Règles toujours valables :
  - 59 et 79 : un seul bloc par marche, la bande cyan sur l'arête, le néon sur l'arête ;
  - 70 : pas de double épaisseur ;
  - 40 : chaque bande est à au moins 0,05 de la surface ;
  - 57 : les murs sont finis partout.
- Le script doit pouvoir se rejouer : il repart d'une copie de sauvegarde, comme `stairs_187.luau` (StairParts_170). Une nouvelle sauvegarde, par exemple `StairParts_14`, est faite avant la première exécution. Un seul pas d'annulation.

### 2.2 Portes : centrées sur le palier

- Les entrées restent **plus étroites que le palier** (choix du propriétaire, capture 3). On garde 14 x 16.
- Le **milieu** de l'entrée passe sur le **milieu du nouveau palier**. Comme le coin mur du palier est fixe et que le palier passe de 14 à 16,8, son milieu s'éloigne du coin de 1,4 stud. On décale donc chaque ouverture de 1,4 stud le long du mur, en s'éloignant du coin. Il reste alors 1,4 stud de mur de chaque côté de l'entrée.
- Ce qui bouge avec l'ouverture (même liste que `entries_14x16.luau`) :
  - les morceaux de mur de la tour à côté et au-dessus ;
  - Seuil, Dessus du passage, Retour du seuil ;
  - les deux Montant ;
  - l'Enseigne ;
  - la porte du jeu (`QuaisDoorController`) et le panneau de prix.
- Règles 57 et 60 : le mur se referme proprement des deux côtés de l'entrée, sans trou ni morceau qui s'arrête court.

### 2.3 Salles : recentrées, même taille

- Chaque salle (registre 11, salle des coffres 22, caisses 44, arbre 55, titres 77, boss 88) se décale pour que **son axe d'entrée passe par le milieu de son entrée**. C'est donc le milieu du nouveau palier.
- La taille ne change pas. On déplace la salle entière (murs, sol, plafond, décor, panneaux, zones de jeu) du même vecteur.
- La salle de rebirth, derrière le boss, suit la salle du boss.
- Les zones de jeu suivent :
  - le carré de frappe et le coffre de la salle des coffres ;
  - le ponton et les caisses ;
  - le cercle des titres ;
  - l'arène du boss.

  Leurs coordonnées sont dans `QuaisWorldLayout.luau` (`realRooms`, la zone des caisses, le carré, le coffre, l'arène). Les mettre à jour avec les nouvelles mesures par raycast, comme le disent les commentaires de ce fichier. Les tests (`lune run test`) doivent rester verts.
- Si une salle déplacée touche un autre étage, la tour ou une autre salle, ne pas forcer. Mesurer, s'arrêter et dire au propriétaire de combien elle dépasse.
- Règle 33 : la hauteur libre des salles ne change pas.

### 2.4 Couleurs des marches : plusieurs couleurs du thème maritime

Les références n'utilisent jamais une seule teinte. On voit :

- un dessus chaud et clair (miel, brun clair) ;
- une arête bien contrastée (brun foncé, vert vif) ;
- des côtés plus sombres que le dessus ;
- un motif sur le dessus (alvéoles, pavés).

Palette proposée pour les Quais (thème port et bois de quai), à valider sur une volée test :

| Pièce | Couleur | Matière |
|---|---|---|
| Dessus de marche | bois de pont chaud `#B8844E` | `WoodPlanksQuaiDeck` (planches de 1 stud, joints sombres) |
| Côtés et contremarche | sable calcaire `#D8C9A3`, un ton plus sombre `#BFAE86` | `LimestoneBlockQuai` |
| Arête du nez | turquoise `#2ED6C8` (à garder : le propriétaire aime le néon) | SmoothPlastic, néon `#39FFE8` côté puits |
| Palier | dalle corail `#D9785B` avec bordure turquoise | `PavementQuaiSand` teintée |
| Piliers | calcaire `#D8C9A3`, anneau néon | inchangé |

Le bleu des murs de la tour reste : le propriétaire l'aime. Les marches deviennent chaudes, en contraste avec ces murs, comme l'escalier miel devant les alvéoles orange.

- **Règle 49 (couleurs étalonnées) :** l'éclairage du place sature et réchauffe tout. Comparer une capture Studio avec ces valeurs et corriger la couleur, pas l'éclairage.
- **Volée test d'abord :** marches 1 à 11 (`FROM..TO`, comme le round 11). Faire une capture et la montrer au propriétaire avant de passer à 1..88.

### 2.6 Correction du propriétaire sur la variante A (2026-12-08, remplace les couleurs de A)

Il garde la forme et la disposition de A, mais change les couleurs :

| Pièce | Couleur |
|---|---|
| Dessus (à la place du bois) | **le bleu des anciennes marches**, indigo `#3D3880` |
| Contremarche et côtés | **beige** calcaire `#D9C4A0` |
| Contour de la lèvre | **bleu clair** `#8FD3F4` (plus de turquoise) |
| Palier | même dessus bleu, même contour bleu clair |

Les couleurs sont à corriger sur une capture Studio (règle 49). Le néon turquoise côté puits (règle 59) : à décider sur la capture de la volée test. S'il jure avec le bleu clair, le passer en bleu clair aussi.

### 2.5 Concept des marches (Codex image, 2026-12-08)

Le propriétaire a demandé un concept simple, dans notre thème (quai, bois, calcaire, mer) : une couleur de dessus, un contremarche plus sombre, et **un contour bien contrasté sur la lèvre de la marche**. Image : `ui/concepts/stairs/stairs-concept-sheet.png`, quatre variantes (A à D), une volée de 5 marches et un palier chacune.

| | Dessus | Contremarche | Contour (lèvre) |
|---|---|---|---|
| A | bois de pont miel `#C9803A` | calcaire sable `#D9C4A0` | turquoise `#2ED6C8` |
| B | calcaire clair `#F0D9A8` | corail `#E8694A` | bleu marine `#1E2A6B` |
| C | bois vert-de-gris `#2E9A88` | corde / sable `#C9AD7E` | jaune `#F2D01C` |
| D | miel doré `#E8A52E` | brun foncé `#7A4A2C` | vert mer `#2FBF71` |

- La volée test (1..11) se fait dans la variante **choisie par le propriétaire**. Choix du propriétaire (2026-12-08) : variante A. Raison : la plus proche de la palette de la section 2.4, avec le turquoise du thème).
- Ces couleurs sont lues sur l'image : à corriger sur une capture Studio (règle 49, l'éclairage sature et réchauffe).
- Les marches restent des blocs simples (règle 70), sans motif fin : c'est ce que montre le concept.
- Ne pas refaire les marches à partir des textures des sols et des murs : le propriétaire veut un contour et une surface bien distincts, comme sur le concept.

## 3. Ordre de travail

1. Copier les trois captures de référence (section 0).
2. Volée test 1..11 : largeur 16,8, nouvelles couleurs. Capture de dessus et de côté.
3. Montrer la capture au propriétaire et attendre son accord.
4. Toutes les marches 1..88. Puis les entrées (2.2). Puis les salles (2.3). Puis `QuaisWorldLayout.luau` remesuré.
5. Gates : `rojo build`, `lune run test`, `selene src`, `stylua --check src tests`.
6. Vérifier en Play :
   - monter de 0 à 88 ;
   - entrer dans chaque salle ;
   - les caisses apparaissent bien sur le ponton ;
   - la frappe du coffre se lance dans le carré ;
   - le boss démarre ;
   - une chute remet sur la bonne marche ;
   - rien ne clignote (`tools/studio/zfight_scan.luau`).
7. Sauvegarder Studio seulement avec l'accord du propriétaire (règle 12), et jamais pendant qu'il joue.
