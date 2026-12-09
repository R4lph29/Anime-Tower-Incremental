# Copie des scripts qui n'existent que dans Studio

Copie du 2026-12-02, prise dans la place « Tour d'anime incrémentale » sans rien y modifier.
Ce dossier n'est pas synchronisé par Rojo : il sert de sauvegarde et de référence.

## Copié (identique à l'octet près, vérifié par somme de contrôle)

| Fichier | Rôle |
|---|---|
| `ReplicatedStorage/Shared/Config/StepConfig.luau` | Prix des 170 marches |
| `ReplicatedStorage/Shared/Config/DoorConfig.luau` | Prix de la porte du premier étage |
| `ServerScriptService/PorteTour.server.luau` | Entrée dans la salle de la tour |
| `ServerScriptService/LeaderboardService.server.luau` | Classement de l'argent |
| `StarterPlayer/StarterPlayerScripts/StepsClient.client.luau` | Affichage et achat des marches |
| `StarterPlayer/StarterPlayerScripts/AccesAtelierArlong.client.luau` | Grille payante |

`StepConfig` et `DoorConfig` sont les deux seuls fichiers qu'une synchro Rojo effacerait
(ils vivent dans `ReplicatedStorage.Shared`, que Rojo gère).

## Pas encore copié

Environ 340 Ko de scripts, trop gros pour être recopiés à la main sans risque :
`ServerScriptService.UIPackServer` (783 lignes), `StarterPlayerScripts.UIPackClient`
(2276 lignes), `ReplicatedStorage.UIPack.Config`, les scripts de `StarterGui`
(MainHUD, Roll, AscensionHUD) et `ServerStorage.MapKit`.

Pour les récupérer exactement : dans Studio, Fichier > Enregistrer dans un fichier,
puis extraire les scripts du `.rbxl` avec Lune.
