# Task 6 report: client of the Smugglers' Den chest floor

(Written inside the worktree because the sandbox refused writes to the main checkout path; copy it to `.superpowers/sdd/2026-12-02-smugglers-den-plan/task-6-report.md` there. Not committed.)

Worktree: C:/Users/ralph/Projects/Roblox-Games/Anime-Tower-Incremental/.claude/worktrees/agent-a958991697af18662
Branch: worktree-agent-a958991697af18662 (reset onto feature/design-quais 5c58b7b; the worktree had started on the initial commit). Commit: 89efeaa.
Gates: lune run test 447 passed 0 failed; selene src 0/0/0; stylua --check ok; rojo build ok (untracked, gitignored Packages/ copied from the main checkout to build); roblox-ui verify_ui 0 fail 0 warn; verify_labels: all 36 dynamic labels referenced.

## Files
- src/client/Controllers/QuaisChestsController.luau (new): loot board, chest, hammer, finds.
- src/shared/Core/QuaisStrike.luau (new) + tests/QuaisStrike.spec.luau (new, 14 tests): pure timing.
- ui/LootBoard.json, ui/mockups/LootBoard.png, src/client/QuaisUi/Screens/LootBoard.model.json (new): roblox-ui screen. ui/quais.theme.json: palette gained board, slot, amber (MoneyHud unchanged; file reserialised, noisy diff).
- src/client/QuaisUi/Screen.luau: Screen.mountSurface(name, trove, part, face).
- src/client/Controllers/QuaisIndexController.luau: new cards.
- src/client/Controllers/QuaisPanelController.luau: room "den" no longer shows the sign (the loot board replaces it).
- src/shared/Config/QuaisText.luau: ui.chests.shinyFind = "Shiny %s".
Not touched: QuaisTuning, Pricing, StepConfig, simulator, work/, studio-snapshot/, .claude/, tools/critic/, graphify-out/. No Studio, no upload, no ForgeGUI.

## How it works
- Loot board: LootBoard screen built with roblox-ui (dark glass board, amber title band, dark slots, green money band; 1120x640 = the 14x8 stud board). Every label ships <unbound>: LootTitle, Strikes, MoneyPerHit, and per row i=1..10 Name/State/Odds (two columns of five). Screen.mountSurface clones the screen content into a SurfaceGui (Front face, CanvasSize 1120x640, Adornee Den.BoardSupport_den) in PlayerGui. Written from QuaisView.lootBoard at each snapshot (names in rarity colour, MAX in green, counter pill pulses via Gui.proc). No progress bar.
- Chest: Model of Parts (body, lid, two iron bands, gold lock, keyhole, name billboard "Smuggler's Chest", warm PointLight) at Den.ChestAnchor, local only. Floats, turns slowly, shakes (decaying offset and roll) 0.32 s after each impact, ParticleEmitter (engine sparkle texture, no upload) emits 18 sparks at the impact.
- Hammer (the Hammer table in the controller is the one swap point): prop of three Parts (handle, head, band) welded to RightHand; the arm is swung by changing C0 of RightShoulder and RightElbow (C0 instead of Transform so the Animator cannot overwrite it). Beats from QuaisStrike.pose: wind-up 0-0.4 (arm overhead), strike 0.4-0.5 (fast, ease-in), recover 0.5-1; impact at phase 0.5. The character also turns to face the chest while the loop runs (AutoRotate off, restored). R15 only; otherwise a silent no-op.
- Strike clock: the loop runs free on the client with period = strikeInterval / tree strikeSpeed (QuaisStrike.period(snap), same rule as the server). When smugglersDen.strikes rises, serverStrike nudges the phase (never backwards, at most 50% speed change) so the client impact converges onto the server's counted strike (tested). Leaving the square: the swing in progress finishes smoothly with no effect, then the arm rests and the prop goes.
- Finds: a new lastFinds.seq (the first snapshot only learns the seq) spawns a neon ball plus a billboard name (rarity colour; "Shiny X" gold and bigger when shiny) that rises 3.2 studs out of the chest in 0.3 s, then flies 1.1 s to the board and fades (QuaisStrike.pop).
- Index (QuaisIndexController, code-built window kept): one card per item: name in rarity colour, odds, bonuses line ("???" until found), a count bar over the cap with "7/30" / "MAX 30/30" (gold at MAX) and the Shiny line. That bar is the index's cap bar; no strike progress bar exists anywhere.

## To check in Play (after the merge; Studio is synced from the main checkout)
1. Step into the square: hammer in the right hand, three beats of about 1 s (0.8 s with strikeSpeed), character faces the chest. Eyeball the arm direction (shoulder rotation sign +forward/up is derived on paper) and the hammer orientation (extends along the arm, head across its end).
2. Chest shakes and sparks as "chests broken" climbs; impact visually within about a tenth of a second of the counter.
3. Leave the square: swing finishes, hammer vanishes, nothing else fires.
4. A found item pops out of the chest and flies to the board with its name; shiny variant.
5. Board readable from the floor, not mirrored (Front looks along the support's facing, as the signs), rows fit, MAX colouring. Screenshots.
6. Index: 10 cards scroll, bars fill, no clipped text at 340 px wide.
7. Sign_den no longer appears in the den; other rooms' signs unaffected.

## Concerns
- Everything visual is local to the player: others do not see the hammer, chest effects or pops (nothing replicated, by design).
- The find pop starts when the snapshot with the new seq arrives (up to 200 ms after the server strike); shake and sparks follow the nudged local clock, so a short offset is possible.
- Hammer geometry and joint axes could not be verified without Studio; if the arm bends the wrong way, flip the sign in QuaisStrike.SHOULDER / ELBOW.
- QuaisView.chestsRows and the Sign_den part remain (tests use them) but are no longer displayed.
- roblox-ui verify_labels flagged a label named Title next to a panel TitleBand (name-matching quirk), so the label is LootTitle.
- Warning lines in lune run test ("BuyStair failed ... compare number <= nil") are pre-existing session-test noise.

## Fix round 1

Changes:
1. Chest placement (critical): the old PivotTo put the body at base + offset - R*base (near the world origin). The model's WorldPivot is now the anchor (PrimaryPart no longer used) and moveChest does PivotTo(CFrame.new(anchor + offset) * CFrame.Angles(0, yaw, roll)), so it sits on ChestAnchor and turns about its own centre. The motion maths is the pure QuaisStrike.chestMotion(elapsed, sinceImpact) (offset, yaw, roll) with MAX_OFFSET.
2. Hammer.attach is no longer retried every frame on a character without the R15 joints: the failure is remembered per character with one warn; R6 is never retried, an R15 still loading once per second, a new character retries at once.
3. Late build after cleanup: a `stopped` flag set by the trove cleanup; the spawned thread returns after each WaitForChild if stopped, before building the chest or mounting the board (no leak).
4. onSnapshot is called once at start; the spawned thread only calls renderBoard once the board is mounted.
5. NaN period: QuaisStrike.step falls back to the default strikeInterval on a NaN period; QuaisStrike.period falls back on NaN, zero, negative or infinite.

Covering tests (tests/QuaisStrike.spec.luau): "the chest stays on its anchor and turns about its own centre" (offset within MAX_OFFSET < 1.5 studs over 2000 times x 4 impact ages, roll bounded, zero offset at rest), "a NaN period counts as the default period", plus the 14 earlier ones.

Commands run: stylua src tests tools lune, then stylua --check src tests tools lune: ok. selene src: 0 errors, 0 warnings, 0 parse errors. lune run test: 449 passed, 0 failed (QuaisStrike.spec: 16 tests, all PASS). rojo build -o build.rbxlx: built.
Not verifiable here: the engine side (WorldPivot placement, hammer retry) needs the Play check.
