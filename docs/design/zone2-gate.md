# Verrou de la zone 2 (mise à jour du 2026-12-08)

Ce document remplace les chiffres de `docs/superpowers/specs/2026-12-03-zone2-gate.md`. Ce document-là comptait sur un rebirth à 1,5 Md et sur une marche 88 à 134M. Les deux ont changé. La règle reste la même (règles 15 à 18).

## La règle
- Le rebirth donne l'argent ×10. Les prix d'une zone ne bougent pas avec les rebirths (règle 17).
- La zone 2 se ferme par son économie : sans le rebirth 1, toute la zone demande environ 10 fois plus de temps. Ses salles sont réglées sur le revenu d'un joueur qui a fait son rebirth (`docs/economy-loops.md`, section 5.5).
- Le serveur refuse aussi la marche 89 tant que `rebirths < 1`. La raison renvoyée est `"rebirth"`, avec le texte « Rebirth first to climb higher ». Ce refus passe avant la vérification de l'argent, pour qu'un joueur riche voie la vraie raison.

## Les chiffres actuels (session Économie, 2026-12-08)
| | Valeur |
|---|---|
| Marche 88 (dernière de la zone 1) | 366M |
| Rebirth 1 | **373M**, le prix de la marche suivante (règle du propriétaire du 2026-12-08). Donnée fixe, appliquée par Économie |
| Marche 89 (première de la zone 2) | **3,66 Md**, la marche 88 ×10 |
| Zone 2 entière | 7 salles, environ 70 min après le rebirth 1 (plan d'Économie) |

## Ce qui reste à construire, avec la zone 2
- Le refus `"rebirth"` dans `QuaisSession.buyStair` et ses specs, côté **Gameloop** :
  - la marche 89 est refusée à `rebirths = 0`, même avec l'argent ;
  - elle est acceptée à `rebirths = 1` ;
  - les prix ne bougent pas avec les rebirths.
- `needsRebirth` dans le snapshot. Le client montre une marche fantôme verrouillée, côté **HUD**.
- Les volées 89 à 176, réglées avec le simulateur de la zone 2, côté **Économie**.
- **Préalable :** la sauvegarde des joueurs. Sans elle, le rebirth et la zone 2 sont perdus à chaque départ (audit de la zone 1, proposition 1).
