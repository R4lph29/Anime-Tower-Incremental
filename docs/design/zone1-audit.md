# Audit de game design : zone 1, Les Quais

Session Game design, 2026-12-08. Skills chargés : `roblox-game-design` (boucle, FTUE, économie, anti-grind) et `roblox-player-psychology` (première minute, récompenses, raisons de revenir).

## 0. Sur quoi repose cet audit

- **Règles et références lues :** `docs/reference/RULES.md` (règles 1 à 123), `docs/HANDOFF.md`, `docs/titles-progression.md`, `docs/reference/SOURCES.md`, `docs/reference/game-structure.md`, `docs/reference/README.md`, `docs/reference/ref-rebirth-game-loop/README.md` et `docs/superpowers/specs/2026-12-03-zone2-gate.md`.
- **Code lu, sans rien modifier :** `QuaisTuning.luau`, `QuaisText.luau` (panneaux guides, recap du rebirth), `QuaisSession.luau` (nouvelle partie, tick, marches) et les services serveur.
- **Chiffres :** le simulateur a été lancé le 2026-12-08 sur l'état actuel du dossier, avec `lune run sim` et les graines 0 à 9. Son joueur achète toujours ce qui rapporte le plus. Un vrai joueur, surtout un enfant, ira plus lentement. Il faut donc lire les durées comme des **minimums**.
- **Pas de test en Play :** je n'ai pas eu accès à Studio. Ce qu'on voit à l'écran (flèches, clarté des panneaux, téléphone) reste **à vérifier en Play**. C'est marqué « à vérifier » dans le texte.

### Les chiffres clés (simulateur, médiane des 10 graines)

| Moment | Première vie | Deuxième vie (après 1 rebirth) |
|---|---|---|
| Ledger ouvert | 0,6 min | 0,2 min |
| The Smuggler's Chest (salle des coffres) | 5,3 min | 0,5 min |
| Crate Pier (caisses) | 30,9 min | 5,2 min |
| Upgrade Tree (arbre) | 43,7 min | 6,2 min |
| Titles | 66,9 min | 12,2 min |
| Boss (Captain Bramble) | 70,3 min | 14,2 min |
| Boss battu | **69,1 min** (57,9 à 76,5) | **14,5 min** (12,2 à 15,4) |

Autres chiffres :
- la plus longue période sans aucun achat dure 8,3 min ;
- il manque 30 s de revenu pour payer le premier rebirth (2,5 milliards) quand le boss tombe ;
- après le boss, au rebirth suivant, la porte de la zone 2 affiche « Coming soon ».

---

## 1. La première session, minute par minute

Ce que vit un nouveau joueur aujourd'hui, d'après le code et le simulateur.

| Temps | Ce qui se passe | Effet sur le joueur | Risque |
|---|---|---|---|
| 0 à 5 s | Il apparaît sur l'île de départ (4 panneaux de classement, la tour devant). L'argent est à 0 et monte tout seul de 10 par seconde. | Il est tout de suite dans le monde : pas de logo ni de cinématique. C'est bien. | Rien ne lui dit encore quoi faire. Il n'y a pas de panneau guide sur l'île. *À vérifier en Play :* voit-on la première marche à acheter, et comment l'acheter ? |
| 5 à 30 s | Il achète les marches 1 à 11, une par une (10, 11, 12… soit 170 en tout). Le HUD affiche « Step x / 88 » et « Ledger: N more steps ». | Chaque marche est une petite récompense : l'effort est payé tout de suite. | Acheter une marche n'est pas un geste de jeu évident. Sans flèche ni marche qui brille, un enfant de 7 ans ne comprend pas. |
| 30 à 40 s | Il ouvre la porte du Ledger (100) et entre. Panneau guide : « Stand in the Ledger and your money grows by itself ». | La première salle arrive vite : la règle des 30 à 45 s est tenue. | Le guide dit faux : l'argent monte partout, pas seulement dans le Ledger. Le joueur risque de croire qu'il doit y rester. |
| 0,6 à 5 min | Il achète Yield, Frequency et Speed, environ 27 niveaux, soit un toutes les 10 s. Le premier coûte 25. | C'est la rafale d'achats du début : la boucle incrémentale se comprend. | Les trois boutons ne se voient pas grandir (pas de chiffre qui saute, pas d'effet). *À vérifier en Play.* |
| 5,3 min | Il ouvre la salle des coffres. Le coffre se frappe tout seul dans le carré. Les objets tombent : Nail à chaque coup, Rope en 4 s, Salt en 10 s, Hook en 25 s, Compass en 45 s. | **Premier vrai « aha »** : du hasard, des objets nouveaux, un son pour chaque nouveauté (règle 113). | Aucun. C'est le meilleur moment de la première session. |
| 5 à 31 min | Il reste dans la salle des coffres et entre au Ledger acheter (25 niveaux, soit environ 1 par minute). Le Spyglass tombe vers 4 min, le Spice vers 17 min. Les améliorations de la salle commencent à 60 000. | Le joueur sait qu'il « farme ». | **Premier désert : 25 min sans nouvelle salle.** Les découvertes s'arrêtent au bout d'environ 5 min dans la salle. Ensuite, les compteurs montent seulement jusqu'à leur maximum. |
| 31 à 44 min | Crate Pier : il ramasse des caisses en marchant dessus, gagne des jetons et achète Crate Value, Spawn et Money Boost. | Il apprend un deuxième verbe, actif : bon changement de rythme. | Aucun majeur. La monnaie des jetons apparaît enfin (il y a déjà deux monnaies). |
| 44 à 67 min | Il entre dans l'Upgrade Tree (7 plaques), puis il économise 625 M pour la volée 5 et 50 M pour la porte des titres. | L'arbre apporte un vrai choix. | **Deuxième désert : 23 min sans nouvelle salle.** C'est le mur le plus long de la zone. Le joueur ne fait qu'attendre. |
| 67 à 70 min | Il découvre Titles : environ 96 tirages à 4 M chacun, et le titre s'affiche au-dessus de sa tête. | Ici arrive le fantasme « anime » : identité, rareté, se montrer aux autres. | **Il arrive en dernier, à la 67e minute.** La plupart des joueurs ne le verront jamais dans leur première session. |
| 70 à 71 min | Boss : il appuie sur Fight, a 3 vies, et chaque coup fait son argent/s. Environ 28 coups. | C'est un pic d'émotion, avec une clé à gagner. | Il est dur, et le propriétaire le veut ainsi (règle 76). On peut réessayer sans limite : c'est bien. |
| environ 71 min | Il ouvre la porte du rebirth (gratuite), lit le panneau récapitulatif et paie 2,5 milliards (encore environ 30 s de revenu). | La fin est nette (règle du pic et de la fin). | Rien à dire ici. |
| 71 à 85 min | Deuxième vie : tout s'ouvre en 14 min grâce à l'argent x10. | Sensation de puissance, comme prévu par la règle 17. | À la fin : « Coming soon ». **Plus rien à faire de nouveau.** |

### Le point le plus grave

**Il n'y a pas de sauvegarde des joueurs.** J'ai vérifié : `QuaisService` ne fait que retirer la session quand le joueur part, et seul le boost serveur utilise un DataStore. Le code de `Daily.luau` le dit aussi : « no DataStore yet ».

Un joueur qui quitte à la 20e minute perd tout. Il ne reviendra pas une deuxième fois. Tant que ce point reste ouvert, aucun autre réglage ne peut améliorer la rétention au jour 1 (J1).

---

## 2. Les objectifs : court, moyen et long terme

| Horizon | Ce qui existe | Ce qui manque |
|---|---|---|
| **Court terme** (secondes à minutes) | Marche suivante (HUD « Step x / 88 »), « N more steps » jusqu'à la salle suivante, prix du bouton suivant, nouvel objet dans la salle des coffres, caisse à ramasser, prochaine plaque de l'arbre. | Le temps restant jusqu'à l'objectif (« ~3 min »). Une flèche ou une marche qui brille au début. Un retour qui se voit sur chaque niveau acheté. |
| **Moyen terme** (une session) | Ouvrir les 6 salles, monter les améliorations au max, battre le boss, payer le rebirth. | Des étapes dans les deux déserts (min 5 à 31 et 44 à 67). Les titres trop tard. Pas de quête ni d'objectif de session (« trouve un Spyglass », « ramasse 50 caisses »). |
| **Long terme** (des jours) | Collection des titres (18, jusqu'à 1 sur 25 M). Index de la salle des coffres (Pearl à 1 sur 150 000, versions brillantes 1 sur 1 500). Rebirths répétés (x10 chacun, chance du coffre jusqu'à x3). Top Boosters du mois. Classements sur l'île. Récompense quotidienne. | **La sauvegarde** : sans elle, le long terme n'existe pas. La série de jours qui survit à une reconnexion. Une raison de revenir demain (gains hors ligne, rendez-vous). La zone 2. |

### Le long terme est faible à cause des titres

Les valeurs des titres sont encore des brouillons (le code le dit : « placeholders »). Elles ne suivent pas `docs/titles-progression.md` :

- **La force ne suit pas la rareté.**
  - Cordier (1 sur 4) donne x1,05 d'argent, moins que Docker, le titre commun (x1,1).
  - Gardien du Phare (1 sur 12 000) donne x1,3 jetons, moins que Capitaine de Port (1 sur 5 000), qui donne x2,5.
- **Le plafond est bas.** Le titre le plus rare (1 sur 25 M) donne x5 d'argent. Le document de progression vise environ x32 au sommet.
- **Il manque la ligne d'argent.** Selon le document, chaque titre porte d'abord une ligne d'argent. Ici, la moitié des titres n'ont que des jetons.

Le guide de la salle dit « Rarer titles give bigger boosts » : aujourd'hui, ce n'est pas vrai. Or c'est la plus grande chasse du jeu. Si un titre rare ne rapporte presque rien, le joueur n'a pas envie de chasser.

---

## 3. Les moments de récompense

Classés du plus fort au plus faible, avec ce qui les sert déjà.

| Moment | Quand | Ce qui existe | À renforcer |
|---|---|---|---|
| Boss battu et clé gagnée | min 70 | Arène, barre de vie, chiffres de dégâts | Un moment qu'on aurait envie de filmer : explosion, ralenti, la clé qui vole vers le joueur. *À vérifier en Play.* |
| Titre rare obtenu | min 67 et après | Roulette, son, dégradé de rareté, titre au-dessus de la tête vu par tous | Plus d'effet selon la rareté : à partir d'Epic, une annonce au serveur (« X a obtenu Y, 1 sur 12 000 »). |
| Rebirth | min 71 | Panneau récapitulatif, argent x10 | Un écran qui montre le multiplicateur grandir (x1 → x10) ; le nombre de rebirths visible dans la liste des joueurs. |
| Nouvel objet dans la salle des coffres | min 5 à 10, puis rarement | Son pour un objet nouveau, liste des objets trouvés | Un objet brillant (1 sur 1 500) doit être un vrai événement : son et éclat différents. |
| Salle ouverte | 6 fois | La porte s'ouvre | Une petite fanfare et le nom de la salle en grand à l'entrée. |
| Boost serveur acheté | à tout moment | Bandeau rouge, confettis dorés | Rien : c'est déjà complet (règles 107 et 108). |
| Gain d'argent et de jetons | sans arrêt | Petits sauts du compteur (règles 63, 69 et 77) | C'est bien. Garder de la retenue : trop d'effets usent la récompense. |
| Niveau de bouton acheté | environ 200 fois | Le prix change | Le gain doit se voir : « +15 % » qui saute, le chiffre qui grossit. *À vérifier en Play.* |
| Récompense quotidienne, jour 7 | J7 | Fenêtre du kit, jour 7 plus gros | Perdue à chaque reconnexion (pas de sauvegarde). |

Les récompenses sont bien variées : fixe (Ledger), hasard sur le nombre d'actions (coffres, titres), temps fixe (quotidien) et événement aléatoire (boost d'un autre joueur). Ce qui manque, ce sont des récompenses **au milieu des deux déserts**.

---

## 4. Où le joueur risque de décrocher

Classé par gravité.

1. **Il quitte le jeu, à n'importe quel moment.** Il perd tout. Il ne revient pas. *(Pas de sauvegarde.)*
2. **Les 60 premières secondes.**
   - Acheter des marches n'est pas un geste que le joueur connaît, et l'île n'a aucun guide.
   - S'il ne trouve pas comment acheter la première marche en 10 s, il part.
   - *À vérifier en Play avec un nouveau profil :* filmer quelqu'un qui découvre le jeu, sans l'aider.
3. **Minutes 10 à 31, dans la salle des coffres.** Les découvertes s'arrêtent vers la 10e minute, puis le joueur attend 20 min devant un coffre qui tape tout seul. Pour un jeu de poche, c'est le moment classique où on lâche.
4. **Minutes 44 à 67, de l'arbre aux titres.**
   - 23 min d'attente pour payer 675 M.
   - Le simulateur, qui achète parfaitement, a besoin de 23 min. Un vrai joueur en mettra plus.
5. **La 85e minute, « Coming soon ».** Le joueur a tout fini et il n'y a pas de suite. Il reste seulement les rebirths répétés et la chasse aux titres, qui manque de force (section 2).
6. **Le lendemain.** Rien ne le rappelle : pas de gains hors ligne, pas d'écran de retour, la série quotidienne est perdue, et pas de minuteur précis (« coffre prêt dans 3 h 12 »).
7. **Petites confusions de texte.**
   - Le guide du Ledger dit « Stand in the Ledger » : faux, l'argent monte partout.
   - Le guide des titres dit « Equip your best titles » : faux, on porte un seul titre (règle 84).
   - Ce même guide dit « Rarer titles give bigger boosts » : faux avec les valeurs actuelles.

### Ce qui marche bien (à garder)

- Le joueur apparaît dans le monde et entre dans la première salle à 37 s.
- La boucle des trois boutons du Ledger forme une rafale au début, puis butte sur un mur : c'est voulu (règles 91 et 91b).
- L'objectif suivant est toujours affiché dans le HUD.
- Les salles alternent un geste passif (coffres) et un geste actif (caisses).
- Le boss est dur mais on peut le réessayer sans limite.
- La deuxième vie est un sprint de 14 min.
- La partie sociale : titre au-dessus de la tête, bonus d'amis, boost serveur, liste des joueurs avec la hauteur.

---

## 5. Ce qui manque avant la zone 2

**Obligatoire :**
1. La sauvegarde des joueurs. Il faut tout garder : argent, marches, portes, niveaux, jetons, arbre, objets trouvés, titres possédés et porté, nombre de rebirths, série quotidienne.
2. Le verrou de la zone 2 : la marche 89 refusée sans rebirth (`docs/superpowers/specs/2026-12-03-zone2-gate.md`, écrit mais pas construit).
3. Des mesures (AnalyticsService) sur le parcours d'un nouveau joueur. Sans elles, on ne saura pas où les vrais joueurs partent. Aujourd'hui, aucun appel à AnalyticsService n'existe.
4. Les deux déserts réglés (sections 1 et 4). Sinon, la zone 2 reprend le même rythme.

**Fortement conseillé :**
5. Une raison de revenir le lendemain : gains hors ligne et écran de retour, série quotidienne sauvegardée.
6. Les valeurs des titres alignées sur `docs/titles-progression.md`, et le bonus de l'index des titres (+2,5 % par titre trouvé, règle 105, pas encore codé).
7. Le test rouge « titres vitesse is useful » : décider du prix de la vitesse des titres (décision ouverte dans le HANDOFF).

**Plus tard (déjà prévu par les règles) :**
8. Le stand Robux de chaque salle (règle 26) et les produits du Shop. Pour l'instant, rien n'est achetable sauf le boost, qui n'a pas encore son id de produit.
9. Le rebirth de la boucle des caisses (règle 51), un objectif d'environ 50 min. Il prolonge la zone 1 et pourra se brancher sur les améliorations spéciales de la zone 2 (règles 8 et 52).

---

## 6. Propositions classées par impact

L'impact est estimé sur la rétention du premier jour (J1) et de la première semaine (J7). « Session » dit qui la ferait.

| # | Proposition | Pourquoi | Session |
|---|---|---|---|
| 1 | **Sauvegarder la progression des joueurs** (ProfileStore ou DataStore avec verrou de session) : tout l'état de `QuaisSession`, plus les rebirths et la série quotidienne. | Sans elle, J1 est presque nul : un joueur qui revient repart de zéro. | **Gameloop** (côté serveur) |
| 2 | **Guider les 60 premières secondes.** Une flèche ou un faisceau vers la prochaine marche à acheter, puis vers la porte du Ledger. Seule la chose à faire brille. Le HUD est réduit au début (menu de gauche et boost cachés jusqu'au Ledger). | Règles de la première minute : un seul objectif, une seule chose qui brille. Un enfant doit comprendre sans lire. | **HUD** |
| 3 | **Combler les deux déserts** en réglant les volées 3 et 5. Cible : une nouvelle salle toutes les 10 à 12 min environ (caisses vers min 18, titres vers min 50), sans changer la place des salles (règle 5). Ensuite, revérifier les specs du simulateur. | Ce sont les deux plus longues périodes sans nouveauté (25 et 23 min). C'est là que le joueur décroche. | **Économie** |
| 4 | **Les titres plus tôt dans l'esprit du joueur.** Un tirage gratuit offert à l'entrée du Ledger (un titre commun au-dessus de la tête dès la 1re minute), et la salle des titres montrée de loin (panneau « Titles: 77 m »). **À décider par le propriétaire** : cela touche l'ordre de découverte. | Le joueur possède tôt quelque chose à lui, et il voit le fantasme anime avant la 67e minute. | **Gameloop** (tirage offert) et **HUD** (affichage) |
| 5 | **Revoir les valeurs des titres** d'après `docs/titles-progression.md` : la force suit la rareté, une ligne d'argent d'abord, environ x1,7 pour le commun et x30 au sommet. Coder aussi le bonus de l'index (+2,5 % par titre trouvé). | La plus grande chasse du jeu doit valoir la peine, sinon il n'y a pas de long terme. | **Économie** |
| 6 | **Gains hors ligne du Ledger**, plafonnés (par exemple 50 % du revenu, 8 h au plus), et un écran de retour « Pendant ton absence : +X ». | Le Ledger paie déjà partout. Le joueur trouve un cadeau en revenant, ce qui aide J1 et J7. Il faut garder le jeu actif nettement meilleur. | **Économie** (taux), **HUD** (écran), **Gameloop** (serveur) |
| 7 | **Objectif suivant avec temps estimé** dans le HUD (« Crate Pier : 12 steps · ~3 min »), et une barre qui se remplit. | L'effort accélère quand le but paraît proche. Le temps estimé rend aussi les déserts supportables. | **HUD** |
| 8 | **Mesurer le parcours** avec des étapes (AnalyticsService) : arrivée, 1re marche, Ledger, 1er achat, salle des coffres, 1er objet, Crate Pier, arbre, Titles, Fight, boss battu, rebirth, retour J1. | Pour trouver où les vrais joueurs partent, au lieu de deviner. | **Gameloop** |
| 9 | **Petits objectifs dans les déserts.** Des étapes de collection dans la salle des coffres (« 5/10 objets trouvés » avec une récompense à 5 et à 7), un objet brillant fêté comme un événement, une quête de session côté caisses. | Couper l'attente en morceaux, chacun avec une récompense visible. C'est la règle anti-grind. | **Gameloop** (récompenses) et **HUD** (affichage) |
| 10 | **Série quotidienne sauvegardée**, avec un jour pardonné et un minuteur précis (« Next reward in 4h 32m »). | Une série cassée fait partir le joueur. Un minuteur précis crée un rendez-vous. | **Gameloop** (dépend de 1) et **HUD** |
| 11 | **Corriger trois textes des guides.** Le Ledger : l'argent monte partout. Les titres : on en porte un seul. La phrase sur les titres rares : la garder seulement si la proposition 5 est faite. | Un texte faux casse la confiance et fait croire à un bug. | **HUD** |
| 12 | **Fêter les grands moments.** Annonce au serveur pour un titre Epic ou plus rare, et pour un objet brillant. Écran du rebirth avec le multiplicateur qui grandit. Fin du boss plus spectaculaire. | Les pics d'émotion font les souvenirs (règle du pic et de la fin) et les extraits à partager (Moments). | **HUD** |
| 13 | **Après la deuxième vie :** le panneau « Coming soon » montre un aperçu de la zone 2 et une chasse à suivre (« Titles 9/18 · Chest Index 7/10 · Rebirth 2 »). | Le joueur garde un but en attendant la zone 2. | **HUD** |
| 14 | **Rebirth de la boucle des caisses** (règle 51, 5 niveaux, x2 à x32 sur les caisses, plus un bonus hors de la boucle). | Un objectif à moyen terme qui allonge la zone 1. Il prépare les améliorations spéciales de la zone 2. | **Gameloop** et **Économie** |
| 15 | **Premier achat Robux bon marché et utile** (par exemple 19 à 49 Robux, un boost personnel ou un saut de mur), placé au moment du mur, pas dans les 30 premières secondes. **À décider par le propriétaire** (règle 26). | Le jeu doit rester amusant sans payer. Un premier achat petit et utile augmente le nombre de payeurs. | **Économie** |

### Ordre conseillé

1. D'abord 1 (sauvegarde), 2 (guidage) et 8 (mesures) : ils ne changent pas l'équilibrage.
2. Ensuite 3 et 5 (Économie), puis un nouveau passage du simulateur.
3. Puis 6, 7, 9 et 10 pour J7.
4. Le reste (11 à 15) quand la zone 2 avance.

Pour la 4 et la 15, il faut la décision du propriétaire avant de commencer.
