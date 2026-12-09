# Smugglers' Den (étage « Chests ») : design

Date : 2026-12-02. Statut : à valider.

> **Changement du 2026-12-02** : l'action du Smugglers' Den n'est plus une
> fouille à la pelle. Le personnage se tient dans le carré et **frappe un coffre
> flottant au marteau, en boucle**. Tout le jeu est en **anglais** : les textes
> vus par le joueur sont donnés ici en anglais, ce document reste en français.
>
> **Noms du 2026-12-03** : l'étage de zone 1 s'appelle « Smugglers' Den » et la
> mécanique « Chests » (un nom de genre, comme « Fossils » dans le jeu de
> référence). Le panneau de l'étage s'intitule « Smuggler Chests ».

## Noms en jeu (anglais)

| Quoi | Texte en jeu | Id dans le code |
|---|---|---|
| La mécanique | Chests | module `Chests.luau`, `strike` (un coup) |
| L'étage (zone 1) | Smugglers' Den | salle `den`, définition `QuaisTuning.SmugglersDen` (id `quais`) |
| Le titre de l'étage | Smuggler Chests, sous-titre « Chests » | `QuaisText.ui.chests.names` |
| Le coffre | Smuggler's Chest | |
| Le panneau du butin | Smuggler's Loot | `QuaisView.lootBoard` |
| L'index | Chest Index | `QuaisView.chestIndex` |
| L'argent par coup | « %s money per hit » | `moneyPerStrike` |
| Le compteur | « %s chests broken » | `strikes` |

Dans le code, l'étage a l'id de salle `den`, ses règles sont dans le module
`Chests.luau` et sa définition est `QuaisTuning.SmugglersDen` ; tout ce que le
joueur lit est en anglais.

## Intention

Les étages Chests sont un **type d'étage** qui revient dans toutes les zones,
une ou deux fois par zone. Chaque zone leur donne un nom propre (zone 1 :
« Smugglers' Den »). Le joueur y **frappe tout seul un coffre flottant tant
qu'il reste dans le carré**, et le coffre lâche des objets. Chaque objet ramassé
plusieurs fois monte un multiplicateur jusqu'à un maximum. Ces multiplicateurs
touchent les monnaies des autres jeux de la zone. C'est ce qui donne envie de
revenir frapper.

Référence : un autre jeu Roblox de collecte automatique à taux (captures du
2026-12-02). On reprend la mécanique de genre (action automatique, liste
d'objets à taux, plafonds, multiplicateurs), pas son nom, ses objets, ses images
ni son décor.

## Ce que le joueur vit

1. Il passe la porte du Smugglers' Den et descend dans le repaire des
   contrebandiers, sa vraie salle dans la tour (étage 2), pas une salle grise
   lointaine.
2. Au fond, un **carré** marqué au sol, entouré de caisses, de cordages et de
   lanternes. Au-dessus du carré flotte le **Smuggler's Chest**, le coffre des
   contrebandiers : il tourne lentement et monte et descend un peu.
3. Il entre dans le carré : son personnage **frappe le coffre au marteau, tout
   seul, en boucle**. Il sort du carré : il s'arrête.
4. Un coup dure environ 1 seconde, en trois temps : **élan** (le marteau part
   en arrière), **frappe** (il touche le coffre), **retour** (le personnage
   reprend sa pose). À l'impact :
   - le coffre **tremble** et lâche des **étincelles** ;
   - le joueur gagne de l'argent (« X money per hit ») ;
   - un objet peut **jaillir du coffre**, avec son nom, coloré selon sa rareté.
5. Sur un mur de la salle, un **panneau** intitulé « Smuggler's Loot » liste les
   objets du Smugglers' Den : nom, taux (« 1/20 », « Common » pour le plus
   commun), compte et plafond (« 7/30 »), puis « MAX ». En bas : l'argent par
   coup. En haut : le compteur « X chests broken ».
6. Le **Chest Index** (menu de gauche) montre une carte par objet : nom,
   taux, bonus au maximum (« Money x1.5 »), barre « MAX x/y », ligne « Shiny ».

Il n'y a **pas de barre de progression** : ni sur le coffre, ni en haut de
l'écran.

## Les objets (zone 1, « Smugglers' Den », thème : butin des contrebandiers)

10 objets, du plus commun au plus rare. Les taux, plafonds et bonus ci-dessous
sont un premier jet : le simulateur fixe les vrais chiffres.

| # | Objet (texte en jeu) | Id | Taux | Plafond | Bonus au MAX |
|---|---|---|---|---|---|
| 1 | Bent Nail | `nail` | commun | 50 | Argent |
| 2 | Frayed Rope | `rope` | 1/5 | 40 | Argent |
| 3 | Salt Crystal | `salt` | 1/20 | 30 | Chance |
| 4 | Rusty Hook | `hook` | 1/80 | 25 | Argent |
| 5 | Cracked Compass | `compass` | 1/300 | 20 | Jetons |
| 6 | Brass Spyglass | `spyglass` | 1/1K | 15 | Argent, Jetons |
| 7 | Spice Tin | `spice` | 1/5K | 10 | Argent, Chance |
| 8 | Captain's Ring | `ring` | 1/25K | 6 | Argent, Jetons |
| 9 | Treasure Map | `map` | 1/100K | 4 | Argent, Jetons, Chance |
| 10 | Midnight Pearl | `pearl` | 1/1M | 3 | Argent, Jetons, Chance (le plus fort) |

## Règles

- **Coup** : un coup toutes les `strikeInterval` secondes tant que le joueur
  est dans le carré (vérifié par le serveur, à la position du personnage).
- **Tirage** : à chaque coup, on part de l'objet le plus rare. Chaque objet sort
  avec la probabilité min(1, chance / taux). Le premier qui sort gagne. **Un
  objet déjà au MAX est sauté** : le tirage passe au suivant plus commun, pour
  que chaque objet puisse atteindre son maximum. Le commun sort à coup sûr s'il
  n'est pas au MAX. Si tout est au MAX, le coup ne donne que de l'argent.
- **Même objet plusieurs fois** : chaque exemplaire compte, jusqu'au plafond.
- **Multiplicateur d'un objet** : il monte avec le compte, de rien à son bonus
  complet au MAX (linéaire : bonus × compte / plafond). Plus l'objet est rare,
  plus son bonus est grand.
- **Total par monnaie** (mon choix) : les bonus des objets s'additionnent par
  monnaie, total = 1 + somme des bonus. L'addition garde l'économie réglable ;
  un produit exploserait les chiffres.
- **Monnaies touchées (zone 1)** : Argent (tous les revenus d'argent), Jetons
  (jetons des Caisses), Chance (chance de la roulette des Titres).
- **Shiny** : à chaque coup, chaque objet déjà trouvé a aussi une petite chance
  de sortir en version **Shiny** (brillante). Un Shiny a son propre compte et
  son propre plafond, et son bonus vaut `shinyFactor` fois celui de l'objet
  normal. C'est la longue traîne après les MAX.
- **Argent par coup** : une part du revenu du Registre (comme l'argent des
  coffres passifs d'avant), réglée au simulateur.
- **Améliorations existantes** : les nœuds de l'Arbre qui touchaient les anciens
  coffres passifs (« Plus de coffres », « Chance de contrebande ») deviennent
  « Strike Speed » (`strikeSpeed`) et « Strike Luck » (`strikeLuck`). Les titres
  qui donnent de la chance la donnent aussi ici.
- Le Smugglers' Den **n'a pas de monnaie à lui**.

## Un modèle réutilisable

Tout ce qui est propre à un étage Chests tient dans une **définition** (un
`ChestsDef`) : nom affiché, liste d'objets (id, nom, taux, plafond, bonus par
monnaie), intervalle entre deux coups, argent par coup, réglages du Shiny. Le
code (tirage, compte, multiplicateurs, panneau, index, carré, coffre, animation)
lit la définition. Ajouter un étage Chests dans une autre zone = écrire une
nouvelle définition et poser un carré avec son coffre.

## Ce qui disparaît

- Les coffres passifs, le bouton « Tirer » et le bouton « Auto » de l'ancien
  étage 2. (Le Smuggler's Chest n'est pas un de ces coffres : on ne l'ouvre pas,
  on le frappe.)
- Les quatre contrebandes actuelles (commune, rare, épique, légendaire). Le jeu
  ne sauvegarde encore rien entre deux parties : aucune conversion à faire.
- La salle grise lointaine de l'étage 2 (le jeu se joue dans sa vraie salle).
- La pelle, le sable et toute idée de fouille (première version de ce design).

## Chance et plafond des Titres

La chance de la roulette des Titres est plafonnée à ×4 par son bouton. Le bonus
« Chance » des coffres s'applique **par-dessus** ce plafond (chance des Titres =
min(4, bouton) × bonus Chance des coffres), sinon il ne servirait à rien une
fois le bouton au maximum. Mon choix.

## Objectifs d'économie (inchangés)

- Au moins 1 M/s d'argent à l'arrivée au boss (simulateur, 10 graines).
- Zone refaite au max après un rebirth : au moins 10 M/s.
- Le temps passé dans le Smugglers' Den reste du même ordre qu'aujourd'hui
  (environ 12 minutes au premier passage), avec des retours pour monter les MAX.
- Les PV du boss tiennent compte de ce qu'un joueur peut atteindre dans le
  Smugglers' Den.

## Hors sujet (pas maintenant)

- Le rebirth (son propre plan, après les étages).
- Les étages Chests des autres zones (seulement la définition de zone 1 ; le
  modèle les permettra).
- Une barre de progression, un classement, une boutique.
- Une monnaie propre au Smugglers' Den.

## Laissé au constructeur

- L'animation de marteau : une animation R15 en boucle d'environ 1 seconde
  (élan, frappe, retour), faite pour ce jeu (générée ou animée), jouée côté
  client seulement. L'impact de l'animation tombe au moment où le serveur compte
  le coup.
- Le coffre flottant : son modèle, son flottement, son tremblement et ses
  étincelles à l'impact, côté client.
- La forme exacte du panneau et des cartes de l'index, dans le style d'interface
  du projet (skill `stud-ui-clean-roblox`, outil `roblox-ui`).
- Les chiffres finaux (taux, plafonds, bonus, intervalle, argent par coup,
  Shiny) : simulateur.

## Approches envisagées

1. **Refaire l'étage 2 sur le moteur actuel** (retenue) : garder le tirage du
   module de l'étage (aujourd'hui `Chests.luau`) et le chemin serveur →
   instantané → client, remplacer coffres passifs et contrebandes par coups et
   objets, et sortir les données dans une définition. Moins de risques, les
   tests existants servent de base.
2. **Nouveau système à part**, l'ancien étage 2 supprimé ensuite : plus propre
   sur le papier, mais tout est à refaire (session, sauvegarde, simulateur, vue)
   pour le même résultat.
3. **Seulement l'habillage** (carré, coffre, animation, panneau) sur les coffres
   passifs actuels : rapide, mais sans les 10 objets, les MAX ni les
   multiplicateurs par monnaie, donc ce n'est pas ce que tu as demandé.
