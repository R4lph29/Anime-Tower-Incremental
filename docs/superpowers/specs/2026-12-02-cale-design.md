# La Cale (étage de fouille) : design

Date : 2026-12-02. Statut : à valider.

## Intention

La Cale devient un **type d'étage** qui revient dans toutes les zones, une ou
deux fois par zone. Le mot « Cale » reste à chaque fois, avec un nom propre à la
zone (zone 1 : « La Cale »). Le joueur y **creuse tout seul tant qu'il reste dans
le carré de fouille**, et ramasse des objets cachés. Chaque objet ramassé plusieurs
fois monte un multiplicateur jusqu'à un maximum. Ces multiplicateurs touchent les
monnaies des autres jeux de la zone. C'est ce qui donne envie de revenir creuser.

Référence : un autre jeu Roblox de fouille de fossiles (captures du 2026-12-02).
On reprend la mécanique de genre (fouille automatique, liste d'objets à taux,
plafonds, multiplicateurs), pas son nom, ses objets, ses images ni son décor.

## Ce que le joueur vit

1. Il passe la porte de La Cale et descend dans la cale du bateau, sa vraie salle
   dans la tour (étage 2), pas une salle grise lointaine.
2. Au fond, un **carré de lest** : du sable et du gravier, entouré de caisses, de
   cordages et de lanternes. Les contrebandiers y cachaient leurs marchandises.
3. Il entre dans le carré : son personnage **creuse tout seul** avec une pelle
   (animation en boucle, éclats de sable). Il sort du carré : il s'arrête.
4. À chaque coup de pelle (une **fouille**) :
   - il gagne de l'argent (« X argent par fouille ») ;
   - un objet peut sortir du sable : on le voit jaillir au-dessus du trou, avec
     son nom, coloré selon sa rareté.
5. Sur un mur de la salle, un **panneau** liste les objets de cette Cale : nom,
   taux (« 1/20 »), compte et plafond, puis « MAX ». En bas : l'argent par
   fouille. En haut : le nombre total de fouilles.
6. L'**Index de la Cale** (menu de gauche) montre une carte par objet : nom,
   taux, bonus au maximum, barre « MAX x/y ».

## Les objets (zone 1, « La Cale », thème : lest de la cale)

10 objets, du plus commun au plus rare. Les taux, plafonds et bonus ci-dessous
sont un premier jet : le simulateur fixe les vrais chiffres.

| # | Objet | Taux | Plafond | Bonus au MAX |
|---|---|---|---|---|
| 1 | Clou rouillé | commun | 50 | Argent |
| 2 | Pièce de cuivre | 1/5 | 40 | Argent |
| 3 | Bouteille à message | 1/20 | 30 | Chance |
| 4 | Dent de requin | 1/80 | 25 | Argent |
| 5 | Boussole cassée | 1/300 | 20 | Jetons |
| 6 | Longue-vue | 1/1K | 15 | Argent, Jetons |
| 7 | Coffret d'épices | 1/5K | 10 | Argent, Chance |
| 8 | Boussole dorée | 1/25K | 6 | Argent, Jetons |
| 9 | Carte au trésor | 1/100K | 4 | Argent, Jetons, Chance |
| 10 | Perle noire | 1/1M | 3 | Argent, Jetons, Chance (le plus fort) |

## Règles

- **Fouille** : une fouille toutes les `digInterval` secondes tant que le joueur
  est dans le carré (vérifié par le serveur, à la position du personnage).
- **Tirage** : on part de l'objet le plus rare. Chaque objet sort avec la
  probabilité min(1, chance / taux). Le premier qui sort gagne. **Un objet déjà
  au MAX est sauté** : le tirage passe au suivant plus commun, pour que chaque
  objet puisse atteindre son maximum. Le commun sort à coup sûr s'il n'est pas
  au MAX. Si tout est au MAX, la fouille ne donne que de l'argent.
- **Même objet plusieurs fois** : chaque exemplaire compte, jusqu'au plafond.
- **Multiplicateur d'un objet** : il monte avec le compte, de rien à son bonus
  complet au MAX (linéaire : bonus × compte / plafond). Plus l'objet est rare,
  plus son bonus est grand.
- **Total par monnaie** (mon choix) : les bonus des objets s'additionnent par
  monnaie, total = 1 + somme des bonus. L'addition garde l'économie réglable ;
  un produit exploserait les chiffres.
- **Monnaies touchées (zone 1)** : Argent (tous les revenus d'argent), Jetons
  (jetons des Caisses), Chance (chance de la roulette des Titres).
- **Brillant** : à chaque fouille, chaque objet déjà trouvé a aussi une petite
  chance de sortir en version **brillante**. Un brillant a son propre compte et
  son propre plafond, et son bonus vaut `shinyFactor` fois celui de l'objet
  normal. C'est la longue traîne après les MAX.
- **Argent par fouille** : une part du revenu du Registre (comme l'argent des
  coffres aujourd'hui), réglée au simulateur.
- **Améliorations existantes** : les nœuds de l'Arbre qui touchaient les coffres
  (« Plus de coffres », « Chance de contrebande ») deviennent « Vitesse de
  fouille » et « Chance de fouille ». Les titres qui donnent de la chance la
  donnent aussi ici.
- La Cale **n'a pas de monnaie à elle**.

## Un modèle réutilisable

Tout ce qui est propre à une Cale tient dans une **définition** : nom affiché,
liste d'objets (id, nom, taux, plafond, bonus par monnaie), intervalle de
fouille, argent par fouille, réglages du brillant. Le code (tirage, compte,
multiplicateurs, panneau, index, carré, animation) lit la définition. Ajouter
une Cale dans une autre zone = écrire une nouvelle définition et poser un carré.

## Ce qui disparaît

- Les coffres, le bouton « Tirer » et le bouton « Auto » de La Cale.
- Les quatre contrebandes actuelles (commune, rare, épique, légendaire). Le jeu
  ne sauvegarde encore rien entre deux parties : aucune conversion à faire.
- La salle grise lointaine de La Cale (le jeu se joue dans sa vraie salle).

## Chance et plafond des Titres

La chance de la roulette des Titres est plafonnée à ×4 par son bouton. Le bonus
« Chance » de la Cale s'applique **par-dessus** ce plafond (chance des Titres =
min(4, bouton) × bonus Cale), sinon il ne servirait à rien une fois le bouton au
maximum. Mon choix.

## Objectifs d'économie (inchangés)

- Au moins 1 M/s d'argent à l'arrivée au boss (simulateur, 10 graines).
- Zone refaite au max après un rebirth : au moins 10 M/s.
- Le temps passé dans La Cale reste du même ordre qu'aujourd'hui (environ
  12 minutes au premier passage), avec des retours pour monter les MAX.
- Les PV du boss tiennent compte de ce qu'un joueur peut atteindre dans la Cale.

## Hors sujet (pas maintenant)

- Le rebirth (son propre plan, après les étages).
- Les Cales des autres zones (seulement la définition de zone 1 ; le modèle les
  permettra).
- Une barre « Profondeur » en haut de l'écran, un classement, une boutique.
- Une monnaie propre à la Cale.

## Laissé au constructeur

- L'animation de pelle : une animation R15 en boucle, faite pour ce jeu
  (générée ou animée), jouée côté client seulement.
- La forme exacte du panneau et des cartes de l'index, dans le style d'interface
  du projet (skill `stud-ui-clean-roblox`, outil `roblox-ui`).
- Les chiffres finaux (taux, plafonds, bonus, intervalle, argent par fouille,
  brillant) : simulateur.

## Approches envisagées

1. **Refaire La Cale sur le moteur actuel** (retenue) : garder le tirage de
   `Cale.luau` et le chemin serveur → instantané → client, remplacer coffres et
   contrebandes par fouilles et objets, et sortir les données dans une
   définition. Moins de risques, les tests existants servent de base.
2. **Nouveau système de fouille à part**, l'ancienne Cale supprimée ensuite :
   plus propre sur le papier, mais tout est à refaire (session, sauvegarde,
   simulateur, vue) pour le même résultat.
3. **Seulement l'habillage** (carré, animation, panneau) sur les coffres actuels :
   rapide, mais sans les 10 objets, les MAX ni les multiplicateurs par monnaie,
   donc ce n'est pas ce que tu as demandé.
