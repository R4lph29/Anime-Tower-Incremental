# Boucle de critique : conception courte

**But.** Donner l'exigence visuelle une fois, puis laisser tourner : Claude fait une
version, un critique qui ne voit que la capture la note sur 10 et donne 3 défauts,
Claude les corrige, jusqu'à 7/10 ou 10 tours.

**Décidé par l'utilisateur.** Le critique est ChatGPT. La boucle tourne dans Claude
Code.

## Approches considérées

| Voie | Compromis |
|---|---|
| **Codex en ligne de commande** (retenue) | Automatique à chaque tour, réponse dans un fichier. Dépend de l'appli Codex installée et connectée. |
| chatgpt.com piloté dans Chrome | Lent et fragile (téléversement dans la page à chaque tour). |
| Collage à la main | L'utilisateur doit intervenir à chaque tour. |

## Pièces

- `tools/critic/critic-prompt.md` : le prompt du critique, plus une ligne `NOTES`
  finale pour remplir le tableau.
- `tools/critic/critic.py` : copie la capture dans un dossier temporaire vide,
  appelle `codex exec` en lecture seule, sans la configuration de l'utilisateur
  (donc sans accès à Roblox Studio), écrit `critique_vN.md` et `notes.md`.
- `.claude/skills/boucle-critique/SKILL.md` : la commande `/boucle-critique` et les
  règles de la boucle (cadrage fixe, 3 défauts seulement, arrêt).
- `work/critic/<essai>/` : exigence, cadrage, captures, critiques, notes.

## Choix de Claude

- Capture par `screen_capture` de Roblox Studio à la place de Playwright (le jeu
  n'est pas une page web).
- Script en Python : le prompt passe par l'entrée standard, sans souci de
  guillemets ni d'accents sous Windows.

## Limite connue

La lecture seule de Codex empêche d'écrire, pas de lire le disque. Le critique est
lancé dans un dossier vide et son prompt lui interdit toute commande, mais rien ne
l'en empêche techniquement.
