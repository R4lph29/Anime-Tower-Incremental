# Icon requests (rule 28: never reuse an old icon that does not fit)

Each icon below is wanted for a screen of the titres room. Generate with the
`codex-image:generate` skill, one image per icon, square 1024 x 1024, transparent
background, saved as `ui/icons/raw/<name>.png`. Uploading to Roblox needs the
user's OK each time; until then the screens leave the icon hidden (placeholder
name = file name, listed in `Screen.ICONS` in `src/client/QuaisUi/Screen.luau`).

Shared style words, put them in every prompt: glossy cartoon mobile-game HUD icon,
chunky rounded shapes, thick dark outline, bright saturated colours, soft top-left
highlight, small sparkle stars, flat soft shadow underneath, centred, no text, no
background, no frame, transparent background, 1024 x 1024.

## clover  (Title Upgrades: the Luck column, `ui/TitlesUpgrades.json` icon `LuckIcon`)

```
Glossy cartoon mobile-game HUD icon of a bright green four-leaf clover, four
heart-shaped leaves with lighter green highlights and a short curved stem, chunky
rounded shapes, thick dark green outline, soft top-left highlight, two small white
sparkle stars near the leaves, flat soft shadow underneath, centred, no text, no
frame, transparent background, 1024 x 1024.
```

## dice  (Title Upgrades: the Roll Speed column, icon `SpeedIcon`)

```
Glossy cartoon mobile-game HUD icon of a white six-sided die tilted three quarters
view with dark blue pips, rounded cube corners, three short yellow speed lines
trailing behind it on the left to say it is rolling fast, chunky rounded shapes,
thick dark outline, soft top-left highlight, small white sparkle stars, flat soft
shadow underneath, centred, no text, no frame, transparent background, 1024 x 1024.
```

## Not needed yet

The roll HUD, the index board and the guide signs use no icon. The old kit sprites
still drawn for the Luck and Roll Speed buttons on the room sign (`Icons.luau`:
`titresChance` = Inventory sprite, `titresVitesse` = Teleport sprite) do not fit:
they are replaced by `clover` and `dice` once those exist.

## billet  (the money icon everywhere, rule 69)

Made 2026-12-04 with `codex-image:generate`, references `assets/ui/currency/user_logo.png`
(the user's logo) and `ui/icons/raw/jeton.png` (style). Uploaded at 512 x 512 with the
user's OK: `rbxassetid://102342598217268`, set as `Gui.MONEY_ASSET`.
