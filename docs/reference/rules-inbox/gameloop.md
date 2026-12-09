# Règles du propriétaire : session Gameloop

Les règles que le propriétaire donne à la session Gameloop arrivent ici, datées, avant d'être recopiées dans `docs/reference/RULES.md`.

Format : `- AAAA-MM-JJ : la règle, en une ou deux phrases (source : message du propriétaire).`

## Règles reçues

- 2026-12-08 : Zone 2 (désert) a une boucle de jeu à 6 incubateurs (concept `docs/reference/zone2-incubators/01_concept_gpt.webp`). Le premier est débloqué en achetant la porte de la salle ; les 5 suivants s'achètent un par un, de plus en plus cher (prix : session Économie). (source : message du propriétaire)
- 2026-12-08 : Un incubateur fait une tornade de sable d'environ 15 secondes, puis révèle un objet parmi 3 : 1 relique (le plus courant), 2 reliques (plus rare), 5 reliques (le plus rare). La monnaie de la boucle s'appelle les reliques. (source : message du propriétaire)
- 2026-12-08 : Pour relancer un incubateur, le joueur marche sur une plaque ronde au sol, rouge, près de la machine (pas un bouton à cliquer). (source : message du propriétaire)
- 2026-12-08 : Les 3 améliorations de la boucle (règle 50) : valeur des reliques (multiplicateur), vitesse de recherche, multiplicateur d'argent. (source : message du propriétaire)
- 2026-12-08 : Tout se paie en reliques : les incubateurs 2 à 6 et les 3 améliorations. Le but des reliques est de monter le multiplicateur d'argent, pour payer les marches de la zone 2. (source : message du propriétaire)
- 2026-12-08 : Chaque incubateur a sa propre plaque. La tornade continue quand le joueur est hors de la salle. L'objet révélé reste dans la machine ; les reliques sont gagnées quand le joueur marche sur la plaque, ce qui relance la machine. (source : propositions validées par le propriétaire)
- 2026-12-08 : Au rebirth, la chance et la vitesse des titres (boutons achetés) sont remises à zéro et se rachètent avec l'argent. Les titres possédés et leurs bonus restent. Cela remplace la lecture de la règle 102 (« permanentes ») pour ces deux boutons ; la règle 102 est à reformuler par la session principale. (source : message du propriétaire)
- 2026-12-08 : Les titres ont une liste de lignes de bonus : l'argent d'abord, puis une petite ligne de jetons (de x1,3 à x9,7, voir docs/design/titles-rebalance.md section 8). Le propriétaire m'a dit de suivre les références (titles-world1), qui montrent une ligne d'argent et une à deux petites lignes de ressource, avec le total dans l'en-tête. Code : `Titres.lines`, `lines` dans QuaisTuning. (source : message du propriétaire)

---
**Tout ce qui précède est reporté dans RULES.md (règles 124 à 137) le 2026-12-09.** Ajouter les nouvelles règles sous cette ligne.
- 2026-12-09 : Un seul rebirth par zone. Le rebirth de la zone 1 (portail de Ronce) n'est possible que si le joueur n'a fait aucun rebirth. Le rebirth 2 se fait dans l'abside du Souverain des Dunes (palier 176) : il faut avoir battu le Souverain, et il coûte Zone2Tuning.Rebirth.price. Il remet à zéro les zones 1 et 2. Restent : les titres, le compteur de rebirths, les améliorations spéciales. Gains : argent ×10, caisses ×3, reliques ×3 par rebirth après le premier. Code : `QuaisSession.rebirth2`. (source : session Économie, d'après les règles 8, 15, 16, 67, 85 et 129)
- 2026-12-09 : Keep Zone 1 (garderZone1), au rebirth 2, garde toute la zone 1 sauf l'argent : les marches et leurs portes, les améliorations des salles, les trouvailles de la salle des coffres, l'arbre, les jetons, la chance et la vitesse des titres. Confirmé par le propriétaire : sans Keep Zone 1, la chance et la vitesse des titres repartent à zéro au rebirth. (source : session Économie, correction du propriétaire)
- 2026-12-09 : Le marchand de la zone 2 (palier 132) vend 6 objets, payés en argent, chacun à son propre emplacement. Il y a un réassort toutes les restockSeconds ; un objet acheté sort du stock jusqu'au réassort suivant. Un prompt « Trade » sur le marchand et sur chaque emplacement ouvre la fenêtre. Code : `Core/Bazaar`. (source : session Game design)
