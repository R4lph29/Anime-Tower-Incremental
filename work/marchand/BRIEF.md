# Marchand du désert (salle 132, zone 2 Helion Sands)

Brief du propriétaire, 2026-12-09. Image de référence : `ui/concepts/zone2/05_room132_bazaar.png` (le marchand encapuchonné derrière le comptoir central).

MY CREATURE: A mysterious hooded desert merchant with a completely shadowed face, two glowing golden eyes, a dark midnight-purple robe with intricate golden embroidery, and a calm, enigmatic presence.

## Style
Premium BLOCKY / VOXEL COLLECTIBLE FIGURINE: chunky geometric shapes, carefully bevelled edges, flat readable surfaces, subtle square-pattern textures, layered clothing from individual pieces, thin dark outlines for the presentation render, Roblox-compatible proportions, strong identity at gameplay distance. Mysterious, wealthy, intelligent, trustworthy.

## Scale (1 Blender unit = 1 stud)
Total height incl. hood 5.5; overall width ~3.2; hood width ~2, hood height ~1.8; compact body, broad sleeves, slightly oversized hood, short sturdy legs hidden under the robe. Temporary 5-stud avatar beside him for scale.

## Palette
Main robe #29243D · Secondary fabric #403452 · Hood shadows #191629 · Face interior #080710 · Golden embroidery #DCA64C · Polished gold #FFD477 · Turquoise gems #28B9AD · Glowing eyes #FFDC68 · Leather #65432F · Dark gloves #211B2C

## Steps
1. Grey blockout first: tapered robe, torso/shoulders, oversized hood, deep recessed face opening, wide sleeves, small gloved hands, lower robe + hidden boots. Silhouette = large pointed hood + compact gently widening robe + two hands slightly forward. Relaxed posture, elbows slightly bent (welcoming / resting on a counter). Render front, side, 3/4 with the 5-stud avatar; fix proportions.
2. Hood (highest priority): pointed crown leaning back, broad opening shaped like a softened pointed arch, thick fabric rim, layered folds at the neck, deep interior cavity, continuous gold trim along the opening plus a second thin inner trim. Real thickness, complete back. Not a cube with a roof.
3. Face: almost black recessed face; only two small narrow angled golden eyes, warm yellow emissive centre, orange-gold edge, subtle glow inside the hood; calm, observant. No skin, mouth, nose, brows, teeth. Visible at distance and in bright light; glow controlled.
4. Robe: dark inner tunic, outer midnight-purple robe, wide folded lapels, overlapping front panels, thick lower hem, broad ceremonial sleeves, gold cuff borders, layered shoulder fabric; widens toward the feet. Geometric Egyptian-inspired embroidery (diamonds, triangles, steps) concentrated on chest, cuffs, lower hem; big dark areas stay quiet.
5. Chest emblem: two intersecting gold diamonds, small turquoise gem centre, thin symmetric gold lines, hanging geometric pendant. Readable above a shop counter.
6. Hands: small chunky dark gloves from wide sleeves, block fingers + separate thumb, thin gold bracelets at the cuffs, hands empty.
7. Belt: dark leather belt partly under the outer robe, small leather coin pouch, polished gold buckle, two small gold coins, small turquoise clasp. Compact, attached.
8. Lower body: layered robe to the ankles, dark leather boots with slightly raised toes, gold edge details, both soles exactly at Z = 0.
9. Materials: fabric with subtle low-contrast square-on-square texture, consistent density; gold in three tones (dark bronze, warm mid, pale highlight) with narrow bevels; faceted turquoise gems; eyes in their own emissive material.
10. Presentation (separate collection): muted dark purple background, small octagonal sandstone base with thin gold border and subtle turquoise geometric decor, warm upper-left key, soft fill, gentle rim on the hood, thin dark outlines, orthographic 3/4 camera.
11. Roblox: groups Hood, Face, Eyes, Torso, Robe, LeftArm, RightArm, LeftHand, RightHand, Belt, Accessories, Boots; movable parts separated for idle animation; 5,000-10,000 tris; applied transforms, correct normals, clean geometry, consistent UV scale, nothing floating, no coplanar overlaps, no gaps; origin between the feet at ground level.
12. Validation on the actual renders: hood convincing from every angle, eyes visible at gameplay distance, approachable + mysterious, chest emblem visible above a counter, ~5.5 studs, both feet grounded, readable at thumbnail size, GLB keeps materials and geometry. Fix problems before finishing.

## Deliverables (in this folder)
Desert_Merchant.blend, Desert_Merchant.glb, Desert_Merchant_Front.png, Desert_Merchant_ThreeQuarter.png, Desert_Merchant_Back.png, Desert_Merchant_CloseUp.png, Desert_Merchant_ScaleComparison.png. Presentation base, cameras, lights and comparison avatar in a separate collection; GLB exports only the merchant.
