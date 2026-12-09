# SFX candidates from the community pack

Source: `SFX (2).zip` (804 ogg, file names end with the Roblox asset id). Wired in code: reel tick and stop, title rarity reveals, chest hit, crate pickup, boss hit, boss victory (`src/client/QuaisUi/Sfx.luau`). Not wired yet: the calm loop, the boss attack warning, the footsteps and the doors.

Load test: client Play in the experience (place 115092615844409), `Sound` + `ContentProvider:PreloadAsync`, 60 ids tested, run twice for the failures. "no" = `IsLoaded` stayed false (id not usable by this experience: private, not authorized or removed). Length is `Sound.TimeLength` in seconds.
Rule of thumb seen in the results: nearly every 15-digit id (newer uploads, by the pack's authors) failed; 7 to 10 digit ids loaded.

## Skipped families

- Weapons_Guns (141): guns do not fit a pirate harbour incremental.
- Creatures_Voices (15): all screams and horror lines (FNAF, Springtrap, Mimic, "Hoax").
- "BBN", "SPRINGTRAP", "Ennard", "MIMIC", "Ori Death", "MElite", "KatDeath", "Mimic kill lines": FNAF Bite-by-Night style game audio, copyrighted or third-party game assets.
- Fortnite, Piggy, Poppy Playtime, Portal, Half-Life, CSGO, Deltarune, Undertale, TF2, Mario, SpongeBob, PVZ, Valorant, SAO, Re:Zero, Brawl Stars: copyrighted game or franchise audio.
- Alarms and countdown voice lines (minutes remaining, "10 seconds to win"), sci-fi plasma, laser, portal and teleport: wrong theme.

## UI

| Event | Id | Name | Folder | Len | Loads |
|---|---|---|---|---|---|
| Click | 88442833509532 | ui-simple-button-click | UI_Notifications | 0.03 | yes (too short, maybe a tick only) |
| Click | 6773548504 | light_click | UI_Notifications | 1.03 | yes (soft) |
| Click | 6042053626 | Button Click | UI_Notifications | 0.08 | yes |
| Click | 17779439639 | Audio_Click | UI_Notifications | - | no |
| Hover | 10066936758 | RBLX UI Hover 02 (SFX) | UI_Notifications | 0.10 | yes |
| Hover | 91262828207828 | inside_menu_hover | UI_Notifications | - | no |
| Hover | 129099308697279 | ButtonMouseEnter | UI_Notifications | - | no |
| Open | 6698736600 | Menu Open | UI_Notifications | 1.75 | yes |
| Open | 115916891254154 | ui_appear | UI_Notifications | 0.67 | yes |
| Open | 134434584830434 | inside_menu_window_pop_up | UI_Notifications | - | no |
| Close | 6698737249 | Menu Close | UI_Notifications | 1.31 | yes |
| Close | 137957059235157 | ui_dissapear | UI_Notifications | 1.05 | yes |
| Close | 84455342987526 | inside_menu_window_pop_up_close | UI_Notifications | - | no |
| Purchase | 7437419566 | Collecting-Money | UI_Notifications | 0.65 | yes (coins, fits the harbour) |
| Purchase | 3785105076 | ui-confirm1 | UI_Notifications | 0.45 | yes |
| Purchase | 104198313490477 | inside_menu_purchase | UI_Notifications | - | no |
| Error | 2865228231 | Error2 | UI_Notifications | 0.26 | yes |
| Error | 1388726556 | error | UI_Notifications | 0.20 | yes |

## Money, crates, daily

| Event | Id | Name | Folder | Len | Loads |
|---|---|---|---|---|---|
| Money gain | 3807887510 | money_pickup | UI_Notifications | 0.65 | yes |
| Money gain | 94186453192608 | pickupCoin (2) | UI_Notifications | - | no |
| Crate pick up / jetons | 4612375802 | pickup_collect | UI_Notifications | 1.57 | yes |
| Crate pick up / jetons | 88458298681974 | Item grab_equip 4 | UI_Notifications | 0.52 | yes (short, snappy) |
| Crate pick up / jetons | 9119668788 | Suction Pop 1 (SFX) | UI_Notifications | 0.61 | yes |
| Daily claim | 135426918846633 | Task Completed 1 | UI_Notifications | - | no |
| Daily claim | 17338158649 | Audio_BIGWINS | UI_Notifications | - | no |
| Daily claim | 135768348032616 | Power Orb Collect (1) | SciFi_Magic | - | no |
| Daily claim (fallback) | 9065783664 | power up sfx | SciFi_Magic | 2.77 | yes |

## Title roll and rarity (rising)

| Event | Id | Name | Folder | Len | Loads |
|---|---|---|---|---|---|
| Reel tick | 4621722813 | Time Tick | UI_Notifications | 0.16 | yes |
| Reel tick | 140038336899239 | defaulttick (1) | UI_Notifications | - | no |
| Reel stop | 4612384643 | ui_star_impact_1 | Combat_Impacts | 1.17 | yes |
| Reel stop | 1259155076 | Bell Impact | Combat_Impacts | 1.00 | yes (nautical bell, fits) |
| Common / Uncommon reveal | 4612386227 | ui_starbar_impact_2 | Combat_Impacts | 2.16 | yes |
| Rare reveal | 9119834423 | Synth Sparkle Tone High Pitch Tone Burst 7 | SciFi_Magic | 0.59 | yes |
| Epic reveal | 9116395085 | Magic Glows Soft Clusters Of Chiming Hits 5 | SciFi_Magic | 4.46 | yes |
| Legendary reveal | 18601481435 | orchestra-hit_120bpm | Combat_Impacts | 1.97 | yes |
| Cosmic reveal | 113313795928049 | Charge Up SFX | SciFi_Magic | 9.91 | yes (long, stop it early) |
| Rarity stings (alt) | 117173295385522, 124306736580115, 108682542795764 | Impact String 1, 2, 3 | Combat_Impacts | - | no (all three) |

Note: Impact Strings would have been a good rising ladder but fail.

## Chest and boss

| Event | Id | Name | Folder | Len | Loads |
|---|---|---|---|---|---|
| Chest hit (hammer) | 9116908179 | Metal Whomps Deep Pounding Impacts 10 | Combat_Impacts | 0.91 | yes |
| Chest hit | 3626698892 | Thud Sound Effect | Combat_Impacts | 0.93 | yes |
| Chest hit (light) | 9117969687 | Punch Kit Beefy Hit 2 | Combat_Impacts | 0.62 | yes |
| Chest find | 9116395085 | Magic Glows (see above) | SciFi_Magic | 4.46 | yes |
| Boss sword swing | 7171591581 | Sword Swing | Combat_Impacts | 1.35 | yes |
| Boss sword swing | 4571259077 | Swing | Combat_Impacts | 0.22 | yes |
| Sword hit | 86812684303392 | Sword Hit | Combat_Impacts | 0.88 | yes |
| Sword hit | 126175381632815 | AxeHit | Combat_Impacts | - | no |
| Boss hit / slam | 74149238738530 | Ground Slam Impact Shockwave | Combat_Impacts | 2.19 | yes |
| Boss hit / slam | 9125401975 | Boom Impact Deep Distant Thumping Hits | Combat_Impacts | 2.92 | yes |
| Attack warning | 3165700530 | Alert! Critical! Danger! Warning! Alarm! | UI_Notifications | 0.84 | yes |
| Attack warning (long, trim) | 858509063 | Dramatic Suspenseful Space Alarm SFX | UI_Notifications | 29.65 | yes (too long, sci-fi) |
| Win | 74216560469867 | Victory! | Music_Stingers | 3.06 | yes |
| Win | 83643468144269 | Victory | Music_Stingers | - | no |
| Lose | 86849988412241 | Death | Combat_Impacts | - | no |
| Lose | 89357795282783 | New DeathscreenFIX144fpsHQ | Combat_Impacts | - | no |

No lose sound loaded: use 74149238738530 (slam) or 9125401975 (boom) low-pitched as a fallback.

## Movement, doors

| Event | Id | Name | Folder | Len | Loads |
|---|---|---|---|---|---|
| Stairs / footstep (wood) | 7002935021 | Wood Footstep 8 | Movement_Vehicles | 0.68 | yes |
| Door (metal) | 9120370871 | Vehicle Door Bump Slamming Metal Door 2 | Movement_Vehicles | 1.39 | yes |

Other footstep and door ids were not tested (untested: 6563561285 Walk footstep 1, 6506537704 Floor Footsteps, 9125610263 Hydraulic Hatch).

## Ambience and calm loop

| Event | Id | Name | Folder | Len | Loads |
|---|---|---|---|---|---|
| Sea / harbour loop | 898059911 | Sea Ambience | Ambience_Background | 60.00 | yes |
| Harbour loop | 9112829678 | Marina Ambience 5 (SFX) | Ambience_Background | 62.01 | yes |
| Rain loop | 7127218501 | Light-Rain-Loop (actually loops) | Ambience_Background | 22.80 | yes |
| Calm zone loop | 135114201376747 | Ambient | Ambience_Background | - | no |
| Music stinger | 74216560469867 | Victory! | Music_Stingers | 3.06 | yes |

Untested calm loop options: 5808580737 Ambience, 6032562866 LoadingLoopQuiet, 179507208 Night Ambience. No real music loop was found loading; the pack's music is mostly jingles (Intro_Jingle 125960461947567 is a 15-digit id and likely fails).

## Existing ids in code (not from the pack)

`StudMotion.luau` already uses 6895079853 (UI Click, a pack file, not retested), 103866342467024, 109359226723492, 117813075686953, 1319346243.
