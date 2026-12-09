# Zone 2 Helion Sands : plan d'envoi vers Roblox

Auteur : Game design, 2026-12-09. Le propriétaire a dit « prépare l'envoi ». Ce plan prépare, il n'envoie rien. L'envoi réel attend un « oui, envoie » explicite.

Précédent : les textures de la zone 1 ont été envoyées le 2026-12-03 avec l'accord du propriétaire (`assets/textures/quais/asset_ids.json`). On suit la même méthode : color, normal, roughness, une ligne par texture.

## 1. Textures (12 matériaux, version Studio)
À envoyer : la version `_color_studio.png` (pas la version concept), plus `_normal.png` et `_roughness.png`.

| Matériau | Dossier | Fichiers à envoyer |
|---|---|---|
| SandstoneBlockHelion | assets/textures/helion/SandstoneBlockHelion | color_studio, normal, roughness |
| SandstoneFriezeHelion | …/SandstoneFriezeHelion | color_studio, normal, roughness |
| LapisTileHelion | …/LapisTileHelion | color_studio, normal, roughness |
| SandstoneSideHelion | …/SandstoneSideHelion | color_studio, normal, roughness |
| PaverSandHelion | …/PaverSandHelion | color_studio, normal, roughness |
| SandFloorHelion | …/SandFloorHelion | color_studio, normal, roughness |
| StripedClothHelion | …/StripedClothHelion | color_studio, normal, roughness |
| GoldTrimHelion | …/GoldTrimHelion | color_studio, normal, roughness (metalness optionnel, non prévu) |
| TombStoneHelion | …/TombStoneHelion | color_studio, normal, roughness |
| HelionStairTread | …/HelionStairTread | color_studio, normal, roughness |
| HelionStairRiser | …/HelionStairRiser | color_studio, normal, roughness |
| HelionStairLanding | …/HelionStairLanding | color_studio, normal, roughness |

Le soleil du palier (`HelionStairLanding_sundisk_studio.png`, fond transparent) est une image à part : à envoyer comme Decal, seulement si le propriétaire le veut sur les paliers.

Avant l'envoi : mesurer un mur dans Studio contre un panneau blanc, comme pour la zone 1 (`docs/reference/decor-direction.md` §3). Ajuster les deux constantes du script de grade si l'écart est trop grand.

## 2. Objets (atlas partagés, un par kit)
Un atlas par kit, donc **trois** images à envoyer, pas un fichier par objet :
- `assets/models/helion_decor/atlas/HelionDecor_atlas_studio.png` (15 objets) ;
- `assets/models/helion_rooms/atlas/HelionRooms_atlas_studio.png` (12 objets) ;
- `assets/models/helion_play/atlas/HelionPlay_atlas_studio.png` (5 objets).

Les maillages (`.fbx`, `.glb`) ne sont pas envoyés comme textures : ils s'insèrent dans Studio à la taille du `manifest.json`. Pour un envoi de modèle, on attend la décision de l'équipe Studio (HUD).

## 3. Ce qui n'est pas dans l'envoi
- les versions concept (`_color.png`, `_tile3x3.png`, `sheet.png`) : aperçus locaux ;
- `_unused/` (la stèle supprimée) ;
- les rendus et les rapports de build.

## 4. Points à valider avant l'envoi
1. Le propriétaire dit « oui, envoie » pour les textures et les trois atlas.
2. Mesure d'un mur dans Studio (voir §1), à faire par HUD.
3. Les ids obtenus sont notés dans `assets/textures/helion/asset_ids.json`, sur le modèle de la zone 1, avec la date.

Rien n'est envoyé à Roblox avant le oui du propriétaire dans le chat.
