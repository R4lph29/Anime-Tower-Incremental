# Les Quais: client contract (server Task 10b, for the client Task 10c)

The server decides everything. The client shows the last snapshot and asks;
it never sends a position, a room, an amount or a time. Server side:
`src/server/Services/QuaisService.luau` (glue) over
`src/shared/Core/QuaisServerLogic.luau` and `QuaisSession.luau` (rules).

## Getting the service

```lua
local Knit = require(ReplicatedStorage.Packages.Knit)
local QuaisService = Knit.GetService("QuaisService") -- after Knit.Start()
```

The client boot calls `Knit.Start()` with the default options, so
`ServicePromises` is on: every method returns a Promise that resolves with the
values listed below (`:andThen(function(ok, reason, extra) ... end)`).

## Methods (RemoteFunctions)

Every method answers `(ok: boolean, reason: string?)`; `ok == true` means it
was done (reason is nil). Nothing is ever thrown back to the client. Checks run
in this order, and a refusal changes nothing:

1. rate limit, per player, all methods, door touches and prompts together: 20 per second,
   burst 30 (`QuaisTuning.Server`) -> `"rate_limited"` (the tower's `Action`
   remote has a bucket of its own, see below);
2. argument types and ranges (QuaisRequests) -> `"bad_request"` (also for an
   unknown method name);
3. reach checks done by the server from its own positions -> `"too_far"`;
4. the session's own answer, returned unchanged.

`"error"` means a server bug (logged there); treat it like a refusal.

| Method | Arguments | Refusal reasons (besides rate_limited, error) |
|---|---|---|
| `BuyStair()` | none | `max_level` (all 88 bought), `not_enough_money` |
| `BuyDoor(room)` | a room id | `bad_request` (not one of the six rooms), `locked` (the room's steps `QuaisTuning.Stairs.roomSteps` not owned yet), `not_enough_money` (price `QuaisTuning.Doors[room]`). An open door answers `ok` and charges nothing: a door is paid once. Bought from anywhere. |
| `Buy(button, expectedLevel)` | `button`: a button id (below); `expectedLevel`: whole number, `buttons[button].level + 1` | `bad_request` (unknown button, level not a whole number in 1..maxLevel), `wrong_room`, `max_level`, `stale_level` (level is not current + 1: a repeated click pays once), `not_enough_money`, `not_enough_jetons` |
| `BuyMax(button)` | a button id (below) | `bad_request` (unknown button), `wrong_room`, `max_level` (already at the max), `not_enough_money` / `not_enough_jetons` (only when not even one level is affordable). Buys as many levels as the money (or jetons) pays for, one by one at each level's own price; answers `ok` when at least one level was bought. The panel's "MAX" button sends it. |
| `BuyNode(nodeId)` | a node id of `ArbreLayout` (12 plates) | `bad_request`, `wrong_room` (not in the arbre), `too_far` (root part more than `QuaisWorldLayout.tree.buyRange` = 7 studs from that plate's centre), `already_owned`, `locked` (no owned neighbour), `not_enough_money`, `not_enough_jetons` |
| `CollectCrate(crateId)` | a crate id from `snapshot.world.crates` | `bad_request` (not a whole number >= 1), `wrong_room`, `no_crate` (gone: picked, or cleared by a room change), `too_far` (root part farther than the pickup range from the crate's server position) |
| `RollTitle()` | none | `wrong_room`, `cooldown`, `not_enough_money`. On success a third value is the LIST of the title ids drawn, `{string}`, in draw order: one id (`roll.titlesPerRoll` = 1), or three once the merchant's `tripleRoll` is bought, all for one `roll.price`. A Notice comes for each id drawn for the first time. |
| `SetAutoRoll(on)` | boolean | `bad_request` |
| `SetTitleLuck(value)` | a finite number | `bad_request` (not a finite number). Clamped by the server to 1..`roll.luck`; kept for the session and across a rebirth. Manual and automatic rolls use it (`roll.chosenLuck`). |
| `BuyMerchant(id)` | a merchant upgrade id (`QuaisTuning.Merchant`, today only `"tripleRoll"`) | `bad_request` (unknown id), `owned` (bought already), `not_enough_money` (price `merchant[id].price`). One-time, money only, bought from anywhere for now (there is no merchant place yet); kept across a rebirth. |
| `EquipTitle(titleId)` | a title id of `QuaisTuning.Titres.list` | `bad_request`, `not_owned`, `already_equipped`. ONE title is worn (rule 84): equipping another owned title REPLACES the worn one (no `full` any more). The worn title's id is written in the Player attribute `WornTitle` (`QuaisTuning.Titres.wornAttribute`, absent when none), which every client reads to draw it over the head |
| `UnequipTitle(titleId)` | a title id | `bad_request`, `not_equipped` |
| `StartBoss()` | none | `wrong_room`, `defeated` (beaten for good), `fighting`, `too_far` (in the boss room but not `QuaisWorldLayout.arena.startInset` inside the arena). The arena's Fight button sends it (rule 76): no fight ever starts on its own, and after a loss it can be sent again at once |
| (no `BossHit`) | | Since rule 76 the sword hits: a Tool the server gives in the boss room. Its `Activated` / `Deactivated` feed `QuaisServerLogic.swordInput`; the server swings once per `QuaisTuning.Boss.hitInterval` at most (a click once, held repeatedly), hits only within `hitRange` (12 studs from `QuaisWorld.bossCenter()`) and deals the money per second. A `BossHit` request is answered `bad_request` |
| `Teleport(room)` | a room id | `bad_request` (not one of the six rooms), `no_character`, `fighting` (a boss fight is on), `locked` (`teleport[room]` is false: the room's steps or its door are missing; one rule, `QuaisSession.canTeleport`). On success the server moves the character onto that room's tower landing (`QuaisWorld.landing(room)`); only `(ok, reason)` come back, never a position. |
| `Ready()` | none | none of its own. Tells the server the client listens: answers `(true)`, delivers the queued notices, then sends one snapshot at once. Calling it again is harmless (one more snapshot). See "The ready handshake" below. |
| `ClaimDaily()` | none | `bad_request` (any argument: the client never sends a time), `cooldown` (the 24 h since the last claim are not over, counted on the server's `os.time()`). On success a third value is the day claimed (1..7); the day's money and jetons are added (`daily.rewards[day]`). A claim 48 h or more after the last one restarts at day 1; after day 7 the calendar restarts. Kept in the session only (no DataStore yet): lost on rejoin, kept across a rebirth. Rule 95, `Core/Daily`. |

Button ids: `rendement`, `frequence`, `vitesse` (registre, money);
`valeur`, `apparition`, `boost` (caisses, jetons); `titresChance`,
`titresVitesse` (titres, money). A button is bought only in its room.

The pickup range is `QuaisTuning.Caisses.basePickupRange` (8) plus the tree's
`pickupRange` bonus (+1.5 with `portee_ramassage_1`), 3D from the character's
HumanoidRootPart to the crate's centre. The client may show a crate as
"in reach" with the same numbers, but the server decides.

There is no remote for the room: the server reads the HumanoidRootPart every
frame and the room is the `QuaisWorld.roomAt` of it, if unlocked
(`snapshot.room`). A room is unlocked when its steps are owned AND its door is
open (`BuyDoor`; a free door, price 0, must still be bought). Standing in a
room not reached yet, or behind a shut door, counts as walking (standing in
the real registre room while its door is shut too). The tower's stairs and
landings are in the zone but in no room (walking).

The skill tree is a set of 12 walk-on plates on the floor of the arbre room
(`Workspace.Quais.Arbre`, one anchored Part per node named by the node id with
the attribute `NodeId`, plus `<id>_Rim` and flat `Walk<n>` strips). Stepping on
a plate (server `Touched`) runs the same checks as `BuyNode(nodeId)` through
`QuaisService:BuyNodeFor`, **with no answer to the client**: a refusal is
silent and the next snapshot (`tree.owned`, `money`, `jetons`) is the feedback.
The plates carry a `SurfaceGui` "Face" on their top face with three empty
TextLabels (`Name`, `Effect`, `Price`); `QuaisWorldController` fills them from
`QuaisView.plate(snap, nodeId)` and colours the `_Rim` (green owned, gold
buyable now, grey locked or too poor). One start plate, three branches (Chest,
Money, Crates); each plate costs exactly one currency, alternating money and
jetons along a branch.

Title effects: `pickupSpeedMult` (the title `calfat`, "vitesse de
ramassage") has **no gameplay effect in this lot**: crates are collected
instantly on request. The client must not show it as an active bonus (show
the title, but not a pickup-speed effect). `moneyMult` and `jetonsMult` do
apply.

Players do not collide with each other (all character parts are in the
collision group `QuaisPlayers`, which does not collide with itself).

### `DevUnlockAll()`: STUDIO ONLY (test helper)

**Studio only. Never call it from game code.** It answers `(false, "refused")` on
any server where `RunService:IsStudio()` is false, so a live server can never
run it. In a Studio Play session it makes the session own all 88 stairs, opens
every door and gives a large amount of money (1e15) and jetons (1e9): nothing
else (no upgrade level, no tree node, no item). The den (and every other room)
can then be entered on foot at once. Pure rule: `QuaisServerLogic.devUnlockAll`.
From a client script:

```lua
local Knit = require(game.ReplicatedStorage.Packages.Knit)
local service = Knit.GetService("QuaisService")
print(service:DevUnlockAll()) --> true (Studio) / false, "refused" (live)
```

### `DevGiveMoney()`: STUDIO ONLY (test helper)

**Studio only. Never call it from game code.** Refused like `DevUnlockAll`
(`(false, "refused")` wherever `RunService:IsStudio()` is false). Each call adds
1e12 money (`QuaisServerLogic.DEV_GIVE_MONEY`) and 1e9 jetons
(`DEV_GIVE_JETONS`) to the session: nothing else. Answers `true`, or
`(false, "error")` before the player's session exists. Pure rule:
`QuaisServerLogic.devGiveMoney`.

### `DevBeatBoss()`: STUDIO ONLY (test helper)

**Studio only. Never call it from game code.** Refused like `DevUnlockAll`.
This run's boss is beaten, as if the last hit had landed: a fight on ends, the
restart delay of a lost one is cleared, `boss.defeated` is true in the next
snapshot, so `rebirth.doorOpen` is true and the rebirth can be tried (with its
price in hand). No reward, no money. Answers `true`, or `(false, "error")`
before the player's session exists. Pure rule: `QuaisServerLogic.devBeatBoss`.

```lua
print(service:DevGiveMoney()) --> true (Studio) / false, "refused" (live)
print(service:DevBeatBoss()) --> true (Studio) / false, "refused" (live)
```

## Signals

### The ready handshake

The server fires `Snapshot` and `Notice` only to a client that called
`Ready()`. A client connects its two signals first, then calls
`QuaisService:Ready()`; nothing is fired at it before that, so a late client
never receives a backlog. The first snapshot arrives right after `Ready()`
(fired in the same call), then every 0.2 s.

Notices produced before `Ready()` (refused prompts, titles drawn, fights won
or lost) are not lost: they wait in the session's queue and are delivered
right after `Ready()`, oldest first. The queue keeps the 50 newest
(`QuaisServerLogic.NOTICE_QUEUE`); older ones are dropped, so a client that
never calls `Ready()` cannot grow it forever.

Everything else runs whether the client is ready or not: the session (income,
tower), the methods, the prompts, Teleport, and the player attributes `Cash`,
`Steps`, `DoorOpen` and `leaderstats.Cash` (the Studio stair scripts read
them).

### `Snapshot` (server -> client, 5 Hz)

`QuaisService.Snapshot:Connect(function(snap) ... end)`. The first one arrives
right after `Ready()` (see above). Plain data: strings, finite numbers, booleans, arrays
and string-keyed tables. A field marked "absent" is nil, not `false`.

Number parts: a big number is sent as `{ m, e, text }` meaning `m x 10^e`
with `1 <= m < 10`, or `m = 0, e = 0` for zero (`BigNum` format, so
`BigNum.gte(a, b)` works on it directly); `text` is the formatted string for
display only. Jetons values also carry `amount`, the exact plain number.

**Compare prices with the exact fields, never with `text`:** money with
`BigNum.gte(snap.money, price)`, jetons with `snap.jetons.amount >=
price.amount`. A maxed price is `{ m = 0, e = 0, text = "MAX" }`: check
`maxed` first.

| Field | Type | Meaning |
|---|---|---|
| `money` | parts | money held |
| `jetons` | parts + `amount` | Jetons de quai held |
| `incomePerSecond` | parts | money per second in the current room |
| `jetonsPerSecond` | parts | jetons per second (estimate) in the current room |
| `stairs.count` | number | stairs bought (0..88) |
| `stairs.total` | number | 88 |
| `stairs.maxed` | boolean | all bought |
| `stairs.price` | parts | price of the next stair (MAX when maxed) |
| `room` | string, absent while walking | the server's room: `registre`, `den`, `caisses`, `arbre`, `titres`, `boss` |
| `walking` | boolean | true when `room` is absent (on the stairs, outside, locked room, no character) |
| `unlockedRooms` | {string} | rooms reached (steps owned and door open), bottom to top |
| `nextRoom` | string, absent when all open | the next room to unlock |
| `stairsToNextRoom` | number | stairs still to buy for it (0 when all open, or when only its door is left to buy) |
| `doors[room]` | boolean | for each of the six rooms: its door is open |
| `doorPrices[room]` | parts | money price of each room's door (paid once) |
| `teleport[room]` | boolean | the room can be teleported to: its door is open (spec, "Téléportation"); a locked room is not clickable |
| `canUpgrade[room]` | boolean | for each of the six rooms: the room is unlocked and the player can afford right now at least one purchase that belongs to it (a level of one of its buttons, or a buyable tree node for the arbre); drives the red "!" of the teleport window. Always false for `den` and `boss` (nothing to buy there). Doors, stairs and roulette rolls do not count. A visual cue only |
| `buttons[id]` | table | for each of the eight button ids: |
| `.level`, `.maxLevel` | number | current level, cap |
| `.maxed` | boolean | at the cap |
| `.currency` | `"argent"` or `"jetons"` | what it costs |
| `.room` | string | where it can be bought |
| `.price` | parts (+ `amount` for jetons) | price of the next level (MAX when maxed) |
| `roll.price` | parts | money per roll |
| `roll.cooldown` | number | seconds before the next roll |
| `roll.interval` | number | seconds between rolls |
| `roll.luck` | number | the player's whole roulette luck: min(4, the Chance button) x the chests' luck x (1 + `QuaisTuning.Titres.ownedLuckStep` (0.02) x titles owned) x the friends bonus (1 + 0.05 x `friends.count`). The top of the luck slider |
| `roll.chosenLuck` | number | the luck the rolls use: `SetTitleLuck`'s value clamped to 1..`roll.luck`, or `roll.luck` until one is chosen |
| `roll.titlesPerRoll` | number | titles one roll gives: 1, or 3 with the merchant's `tripleRoll` |
| `roll.inCircle` | boolean | the player stands in the titres' roll circle (`QuaisWorld.rollCircle()`, radius 8, floor to 8 studs over it). For the HUD only: `RollTitle` is still checked by room |
| `autoRoll` | boolean | automatic roll on (rolls only in the titres) |
| `friends.count` | number | friends of the player in this server that count (0..`friends.max`), counted by the server with `Player:IsFriendsWith` (rule 95); there is no client method to set it |
| `friends.max` | number | 5 (`QuaisTuning.Friends.max`) |
| `friends.percent` | number | the luck bonus in whole percent, 5 per friend (0..25). It multiplies `roll.luck` and `smugglersDen.strikeLuck` (rule 95b) |
| `daily.day` | number | the day (1..7) the next `ClaimDaily` gives |
| `daily.ready` | boolean | it can be claimed now |
| `daily.readyIn` | number | seconds before it can (0 when ready) |
| `daily.claimed` | number | days already claimed in the calendar shown (0..7) |
| `daily.rewards[d]` | `{ money = parts, jetons = parts + amount }` | what day d pays NOW: the Registre's money per second x `QuaisTuning.Daily.minutes[d]` x 60 (2, 3, 4, 5, 6, 8, 20 minutes), at least 100; the crates pier's jetons per second over the same time, at least 10 |
| `smugglersDen.name` | string | the Chests floor's display name (`QuaisText.ui.chests.names`) |
| `smugglersDen.striking` | boolean | the player is in the den and the server says he stands in the strike square: the strikes run (one per `strikeInterval` / the tree's `strikeSpeed`) |
| `smugglersDen.strikes` | number | strikes done in all ("chests broken") |
| `smugglersDen.moneyPerStrike` | number | money of one strike now: the den's fixed `QuaisTuning.SmugglersDen.moneyPerStrike` (100) x the tree's money plates x the items' money bonus x the rebirths (rule 34, round 12: the Registre, the Caisses boost and the titles never raise it) |
| `smugglersDen.items` | {`{ id, oneIn, count, cap, shiny, shinyCap }`} | the ten items from the most common to the rarest; counts whole and within the cap |
| `smugglersDen.lastFinds` | `{ seq, id, shiny }`, absent until a strike finds something | the last find; `seq` increases at every find, so a client plays one effect per new `seq` |
| `smugglersDen.mult` | `{ money, jetons, luck }` | the multipliers the finds give (`1 + the sum of the bonuses`); the money and jetons ones are in `incomePerSecond` and `jetonsPerSecond`, the luck one in `roll.luck` |
| `tree.owned` | {string} | owned node ids |
| `tree.buyable` | {string} | node ids buyable now (linked to an owned one) |
| `tree.prices[nodeId]` | parts + `currency` (+ `amount` for jetons) | price of each node |
| `titles.owned` | {string} | titles ever drawn |
| `titles.equipped` | {string} | the worn title: at most one (rule 84; an older list of two keeps its first, `Titres.worn`) |
| `titles.rolls` | `{ [titleId]: number }` | how many times each title was drawn (absent ids: never). Kept across a rebirth |
| `titles.autoRolls` | number | automatic rolls made so far: when it moves, the roll HUD plays a short reel of `titles.lastAuto` (rule 74), duplicates included. Kept across a rebirth |
| `titles.lastAuto` | {string} | the titles of the last automatic roll (empty before the first) |
| `titles.last` | string or absent | the last title drawn (absent before the first roll). Kept across a rebirth |
| `merchant[id]` | `{ owned, price }` | each merchant upgrade (`tripleRoll`): bought or not, and its money price (parts) |
| `crates` | {`{ id, golden }`} | the session's alive crates (use `world.crates`, which has positions) |
| `boss.active` | boolean | a fight is on |
| `boss.hpFraction` | number 0..1 | boss hp left |
| `boss.lives` | number | player lives left (3 out of a fight) |
| `boss.defeated` | boolean | beaten for good |
| `boss.hitCooldown` | number | seconds before the next sword hit |
| `world.inZone` | boolean | character inside the tower room of the Studio place (`QuaisWorld.tower()`) or inside one of its rooms (some lie partly outside that box) (show the jetons HUD only then, spec "Affichage") |
| `world.crates` | {`{ id, golden, x, y, z }`} | alive crates with the server's position (crate centre, studs) |
| `world.attacks` | {attack} | boss attacks still telegraphing: |
| `.id` | number | unique per player, increasing |
| `.shape` | `"circle"` or `"rect"` | |
| `.x`, `.z` | number | centre on the boss floor (`QuaisWorld.room("boss").floorY`) |
| `.radius` | number, circle only | studs |
| `.sizeX`, `.sizeZ` | number, rect only | length along its local x, width |
| `.yaw` | number, rect only | radians; the rect is `CFrame.new(x, floorY, z) * CFrame.Angles(0, yaw, 0)` with Size `(sizeX, h, sizeZ)` |
| `.landsIn` | number | seconds before it lands, as of this snapshot (count down locally) |

### `Notice` (server -> client, events)

`QuaisService.Notice:Connect(function(notice) ... end)`, `notice = { kind, id? }`
(only after `Ready()`; the ones before are queued, see "The ready handshake"):

- `{ kind = "title", id = titleId }`: a title drawn for the first time (manual
  or automatic roll);
- `{ kind = "boss_won" }`: Capitaine Ronce beaten;
- `{ kind = "boss_lost" }`: the fight is lost (three touches, leaving the boss
  room, or dying);
- `{ kind = "refused", id = room, reason, text }`: walking into the door of
  that room was refused. `reason` is stable ASCII
  (`locked`, `not_enough_money`, `too_far`, `no_character`, `rate_limited`,
  `bad_request`, `error`); `text` is the server's French message
  (`QuaisServerLogic.promptMessage`: "Steps missing (55 needed)",
  "Not enough money", "Too far", "Too many requests", "Unavailable"). A
  player leaning on a shut door gets at most one such notice every 2 s
  (`QuaisWorldLayout.doors.refusalGap`).

For the other kinds the text shown is the client's choice:
`QuaisView.notice(notice)` gives it (French texts in
`src/shared/Config/QuaisText.luau`).

### The view of the snapshot

`src/shared/Core/QuaisView.luau` (pure, tested in `tests/QuaisView.spec.luau`)
turns a snapshot into what the interface shows: `hud`, `panel`, `teleport`,
`chestIndex`, `boss`, `titles`, `plate(snap, nodeId)`, `roulette`, `notice`
and `refusal(reason)` (the French text of a method's refusal reason). Every
text comes from `QuaisText`; affordability is decided with the exact fields
as above. The GUI draws what these return and decides nothing itself.

## Rooms, landings and doors

There is one staircase: the steps of the Studio place's tower, drawn and
sold by its own scripts (`StepsClient`, through `UIPack.Remotes.Action`, see
below); the zone sells its first 88 (`QuaisTuning.Stairs.total`). Every 11th
step is a landing (a step like the others, in the price sequence); the rooms'
landings are steps 11, 22, 44, 55, 77 and 88 (`QuaisTuning.Stairs.roomSteps`),
none at 33 and 66. Every room is a real room of the tower behind its door:
the registre (step 11), the Smugglers' Den (E02, 22), the crates (E04, 44),
the skill tree (E05, 55), the titles (E07, 77) and the boss arena (E06, 88). Nothing in the Quais code draws steps.

**Every room has a door on the tower wall, at the corner of its landing**
(`QuaisWorld.door(room)`, numbers in `QuaisWorldLayout.doors`): 16 studs high,
14 wide, each a real opening into its room. Every door has a price, and **walking into it buys it**: in front of
each door the server puts an anchored, invisible, non-colliding, touchable
part `Workspace.Quais.Portes.Porte_<room>` (`QuaisWorld.doorTouch(room)`,
as wide as the door, 2.5 studs out of the wall, 6 high from the landing). Its
`Touched` calls `QuaisServerLogic.touchDoor`: within reach (12 studs of its
centre), a shut door is bought with the `BuyDoor` rules (its landing step
owned, the price paid, once); then the open door lets the player walk in:
nothing moves the character. The same door answers the same
player once a second (`touchCooldown`); a refusal comes as a `refused` notice.

The doors themselves are drawn by each client (`QuaisDoorController`, local
parts under `Workspace.QuaisDoors`, from `QuaisView.doorLook`): a sand stone
frame, two turquoise leaves (ForgeGUI art) that collide while shut and swing
in once bought, the room's name on a banner, and while shut a price plate
that is always shown: the price in green when the money pays it, in red when
not, with "N more steps" and a red "Locked" tag while the room's
steps are not all owned. The place's own grille of the registre and its four "Portes pleines"
of those landings are kept in `ServerStorage`.

**The registre is the real first-floor room of the tower**
(`QuaisWorldLayout.realRooms.registre`, `QuaisWorld.room("registre").real`):
the decorated workshop behind its door. Its box is the room's inner faces
measured in the place: x 5011.0 to 5041.1, z -162.3 (back wall) to -129.2
(the doorway), floor top y 188.3, ceiling y 206.3. Nothing is built for it
under `Workspace.Quais` but its sign (`Workspace.Quais.Signs.Sign_registre`,
below) and its door's touch part. The other rooms are the same (their boxes
in `QuaisWorldLayout.realRooms`).
`QuaisWorld.roomEntry("registre")` is a standing spot inside it, 3 studs
above its floor and 4 studs behind the doorway. Its landing (step 11,
`QuaisWorld.landing("registre")`) is in front of the door, outside the room.

Nothing is built away from the tower: no grey room, no ground, no exit
prompt (removed 2026-12-05). Under `Workspace.Quais` the server makes the door
touch parts, the signs, the den's placeholders, the boss dummy
`CapitaineRonce` and the tree plates under `Workspace.Quais.Arbre`. There is
no SpawnLocation (the place keeps its own spawn).

### The room panel's signs (Task 19)

`Workspace.Quais.Signs` holds one part per room, `Sign_<room>` (registre,
den, caisses, arbre, titres; the boss room has none since round 10, rule 22), from `QuaisWorld.sign(room)`
(`QuaisWorldLayout.signs`): anchored, `CanCollide` and `CanTouch` false,
**`CanQuery` true** (the mouse reaches a SurfaceGui's buttons through a ray
against its part: with `CanQuery` false no click arrives, measured in
Studio), dark (`Color3.fromRGB(14, 22, 48)`, SmoothPlastic), 20 studs wide,
10 tall, 0.5 thick, its CFrame `CFrame.lookAt(center, center + facing)` so
that its **Front** face looks along `facing`:

| Room | Centre | Facing |
|---|---|---|
| registre | (5026.05, 196.6, -160.55): 1.5 studs off the back wall z = -162.3 of the real room, straight ahead of the entry, top at y 201.6 under the roof beams | +z (the entry) |
| den | (4919.19, 221.38, -149.25): 1.5 studs off the -z side wall z = -150.75 of the real room E02 (step 22, about 50 x 50 around its 32 x 32 square, 2026-12-04), on the right of a player coming in, at the floor centre's x, its middle 8.3 studs over the floor | +z (into the room) |
| arbre, boss | (12090, floor + 10, 26) | -z (towards the entry) |
| caisses, titres | (12000, floor + 10, 26) | -z |

The client draws the room panel on it (see "The room panel" below); the
server draws nothing on it. Being queryable, a sign is hit by mouse rays:
nothing of the Quais code raycasts (rooms, crate touches, boss telegraphs
and prompts are decided from positions; prompts do not need line of
sight). The one mouse target nearby is a crate's ClickDetector in the
caisses, and since round 13 crates spawn only on the caisses' pick-up pier
(`QuaisWorld.crateArea()`), clear of the guide and the room panel.

The room of a door's touch part or of a prompt is bound by the server; the
client never names its own room. Both are accepted only from within
`QuaisWorldLayout.door.reach` (12 studs) of their part and go through the
per-player rate limiter. Neither gives the client an answer: a refusal comes
as a `Notice` of kind `refused` (above), a success shows as the move and the
next snapshot.

The tower room itself (`QuaisWorld.tower()`, the Studio place's
`Piece carree`) and the landings are in the zone (`world.inZone`) but in no
room, except the real registre room inside it. `Teleport(room)` moves the
character onto a landing (for the registre: in front of its door, never
through it); the window of the
spec ("Téléportation") lists the rooms with `teleport[room]` (clickable) and
`canUpgrade[room]` (red "!"). Each entry also shows how much of the room is
done ("40 % terminé", `QuaisView.teleport`), computed by the client from
fields the snapshot already carries: levels bought over max levels of the
room's `buttons` (registre, caisses, titres), `tree.owned` over all the nodes
(arbre), the item counts of `smugglersDen.items` over their caps (den), and
100 once `boss.defeated` (boss). No snapshot field exists for it.

## What the client renders itself

The client requires `ReplicatedStorage.Shared.Core.QuaisWorld` and draws,
locally:

- **the crates**: one part per `snap.world.crates` entry at `(x, y, z)` (size
  `QuaisWorldLayout.crate.size`), gold when `golden`; remove the ones that
  disappear from the list. Clicking or touching one calls `CollectCrate(id)`;
  crates appear up to 0.2 s after they spawn (snapshot rate).
- **the attack telegraphs**: a red circle or rectangle on the boss floor per
  `snap.world.attacks` entry, shown until `landsIn` reaches 0. The server tests
  the hit itself, at landing, against the character's position at that frame.
- **the HUD**: money and its per second, jetons only when `world.inZone`,
  stair counter, boss bar, the teleport window (`teleport`, `canUpgrade`,
  calling `Teleport(room)`), and the `refused` notices of the doors.
- **the doors**: see "Rooms, landings and doors" above (`QuaisDoorController`).
  The Titres, Index and Téléportation windows open from the left menu (see
  "The UI kit's look" below), not from the HUD.
- **the room panel, on the room's sign** (Task 19): the button panels with
  prices, the roulette and the tree prices are drawn on a `SurfaceGui`
  `PlayerGui.QuaisSign` (client-made, never under the part) whose `Adornee`
  is `Workspace.Quais.Signs.Sign_<snap.room>`, `Face = Front`,
  `SizingMode = FixedSize`, `CanvasSize` 1100 x 550 (55 px per stud,
  `src/client/QuaisUi/SignLayout.luau`), `LightInfluence = 0`,
  `AlwaysOnTop = false`, `MaxDistance = 70`, `ResetOnSpawn = false`,
  enabled only while the player is in a room. The board: a 110 px header
  row with the money bar on the left (banknote, `QuaisView.hud(snap).money`
  in 60 px text, the "+x/s" pill on its top edge) and the room's title
  (54 px) on a gold band filling the rest; then the columns (purchasable
  buttons), which take the whole rest of the board when nothing follows
  them (registre, caisses: name 44 px, level 34 px, icon 150 px, effect
  28 px on two lines, a 90 px buy button with 40 px text) and about 60 %
  of it when lines or the roulette follow (titres: the rest scrolls); every
  text at least 24 px. Clicked with the mouse or a
  tap like any GUI button; there is no close button. Entering another room
  re-adorns the same SurfaceGui (rows are rebuilt only when their ids
  change). While the sign part is missing (not replicated, streamed out)
  the client waits for it up to 10 s in a spawned task, then shows the same
  board on the screen at half size, bottom right (`QuaisHUD.RoomPanel`),
  until the part comes back.

Walking speed is set by the server (`Humanoid.WalkSpeed = 16 x` the Registre
vitesse multiplier, x2 at most); the client does not touch it.

## The tower of the Studio place (Task 13)

`QuaisService` is the only owner of the player's money, steps and doors. The
Studio place's own scripts (`StepsClient`, `AccesAtelierArlong`,
`LeaderboardService`) keep working unchanged through what they already read
and call.

### Player attributes (server -> every client)

| Attribute | Type | Value |
|---|---|---|
| `Cash` | number | the session's money (`QuaisServerLogic.cashOf`): the exact whole number when the money is within floating-point noise of one (so `Cash >= StepConfig.price(n)` exactly when the server would sell stair n), else the plain value, which may carry real decimals; `math.huge` past 1e300 |
| `Steps` | number | stairs owned, 0..88 (= `snapshot.stairs.count`) |
| `DoorOpen` | boolean | the registre door is open (= `snapshot.doors.registre`) |

`player.leaderstats.Cash` (a NumberValue, created by the server if missing)
always equals `Cash`. All four are set when the player joins, after every
client request or tower action, and at the snapshot rhythm (5 Hz); an
attribute is written only when its value changed. They are read-only views:
the HUD of the zone should keep reading the snapshot.

### Tower actions: `ReplicatedStorage.UIPack.Remotes.Action`

A RemoteFunction of the Studio place (not in the Rojo tree; the server finds
it within 10 s of starting and never creates it; if it is absent the server
warns once and runs without it). `Action:InvokeServer(name)` answers
`(success: boolean, message: string?)`; only `name` is read, any other
argument is ignored. It goes through its own per-player rate limiter (same
rate and burst, a separate bucket from the Knit methods and prompts), so the
stair script re-sending `BuyStep` on every touch cannot starve the Quais
clicks.

| `name` | Does | Messages on refusal |
|---|---|---|
| `"BuyStep"` | buys the next stair (`BuyStair`) | `"Not enough money"`, `"Staircase finished"` |
| `"BuyDoor"` | buys the registre door (the only door the tower knows) | `"Steps missing"` (fewer than 10 steps), `"Not enough money"` |
| anything else, or not a string | nothing | `"Unavailable"` |

Also `"Too many requests"` (rate limited) and `"Error"` (a server bug,
logged). `DoorConfig` (Price, StepsNeeded) reads `QuaisTuning.Doors.registre`
and `QuaisTuning.Stairs.roomSteps.registre`.

### The UI kit's server script

The kit's `ServerScriptService.UIPackServer` owned the same money. It must be
disabled in Studio. While it exists and is enabled when the server starts,
`QuaisService` warns once ("UIPackServer is still enabled") and neither binds
`Action` nor writes `Cash`, `Steps`, `DoorOpen` or `leaderstats.Cash`: two
owners of one money never run together. The Quais session itself still runs.

## The UI kit's look (client, Task 18)

The kit (`PlayerGui.UIPack`, built at runtime by the Studio-only script
`UIPackClient`) gives the Quais interface LOOKS only; it reads and changes
nothing of the game. The Quais client (`src/client/QuaisUi/Kit.luau`):

- **clones** (never reparents, never edits) `UIPack.Root.HUD.Menu.Daily`,
  `.Inventory`, `.Index`, `.Teleport` and `.Store` into
  `QuaisHUD.MenuDock.Menu`, relabels their `Face` TextLabel "Daily",
  "Titles", "Index", "Teleport", "Shop" and wires each `Activated` to its
  window; a red "!" on Daily (reward ready) and on Teleport. Scripts inside
  a clone are removed and its `UIScale` reset to 1. Rule 97: a 2 x 3 grid
  (room for 6) filled column by column from the top left, with a white
  triangle (`MenuDock.Tiroir`) that slides it off the left edge and back;
  the money block has the same (`MoneyHud...MoneyDock.Tiroir`, off the
  right edge), see `src/client/QuaisUi/Drawer.luau`.
- **the Shop button** (rule 99) wears the user's logo
  `rbxassetid://98532188147612` and opens the place's own old shop,
  `PlayerGui.MainHUD.ShopMenu` (the UIverse "Ready to Use HUD Kit" shop:
  passes, cash and spins cards, the limited offer, the user's CartIcon in
  its header). `QuaisShopController` builds, clones and edits nothing of it:
  it waits for `MainHUD.ShopMenu` (10 s at most), opens and closes it by
  firing its `Open` BindableEvent (the kit's `ShopMenuController` toggles on
  it; its own X and Escape close it too). The place keeps every MainHUD frame
  hidden, so on open the controller sets, on the player's copy only,
  `MainHUD.Enabled = true` and `ShopMenu.Visible = true`, and sets
  `ShopMenu.Visible = false` again once the kit has hidden its `Frame`.
  While the shop shows, every other ScreenGui of the player except MainHUD
  and UIPack is turned off (as a Stud kit menu does, so QuaisHUD and the
  money bar do not draw over it) and turned back on when it closes; UIPack
  stays on because its toast stack (`PlayerGui.StackToast`) is where the
  shop's Buy / Gift messages show (its HUD stays hidden). Opening the shop first
  closes an open Stud kit menu (`Stud.closeOpen`, then 0.2 s for it to give
  the screens back); a Stud kit menu opening while the shop shows closes the
  shop (`Stud.onMenuOpen`), and the screens come back when that menu closes
  (`Stud.anyOpen`). Buy and Gift go through the kit's own
  `MainHUD.PanelController` and `HUDConfig.Products` (every Id still 0: Buy
  shows the kit's red toast "Add the <key> ID in HUDConfig", no prompt;
  Gift closes the shop and opens the kit's GiftWindow, which lives in
  `MainHUD.Windows`, a frame the place keeps hidden: nothing shows and the
  kit's HUDBlur stays at 16 until Escape. Left as the kit and place have it).
  The Stud UI "Nest Shop" port of rule 98b is removed. The kit
  product-list window with our placeholder products is the zone 2
  merchant's (`QuaisMerchantController`, built on its first `:Toggle()`,
  opened by nothing in zone 1).
- clones the banknote `ImageLabel` of the kit's money block for the money
  bar (right edge) and kit icons as placeholder art for the room panel's
  columns (`src/client/QuaisUi/Icons.luau`).
- **hides** `UIPack.Root.HUD` (`Visible = false`, re-applied when the kit
  sets it visible or rebuilds `UIPack`): its money, menu and offers are
  meaningless with its server disabled. Nothing of the kit is destroyed or
  disabled; `MainHUD`, `Roll` and `AscensionHUD` are not touched (except
  the two runtime switches of the Shop above).
- waits for the kit at most 10 s per chain, in a spawned task; when the kit
  is absent or late, the menu is three plain text buttons, the money icon a
  plain green square, the column icons plain coloured squares. The kit's
  banknote image (`rbxassetid://80802791043649`) is a sprite sheet: it is
  only ever shown through a clone of the kit's ImageLabel (its ImageRect
  kept), on the HUD money bar, the sign's money bar and both sides of the
  sign's title, swapped in as soon as the kit exists.
- a column icon is first an uploaded image when `Icons.luau`'s `ASSET_IDS`
  has one for that button id (empty until the user's icon pack is
  uploaded), then the kit clone, then the square.

The look (Task 19, the kit's "Stud UI Clean" tokens), all in
`src/client/QuaisUi/Gui.luau`: fonts `Font.new` of
`rbxasset://fonts/families/Montserrat.json` Heavy (titles, names, prices,
levels, buttons), Montserrat Bold (descriptions), `GothamSSm.json` Heavy (HUD
lines, menu labels); no `Enum.Font` anywhere. Every text has a Contextual
`UIStroke` (round joins, 2.4 px, a dark tint of what it sits on). Windows
and the sign are dark glass (#0C141A) with a gold title band (#FFDE50,
#FFAA1E, #F5780A, white title outlined #0A1628); buttons are square glossy
faces (`UIGradient` at 28 degrees) with a lip and a border: green "cash"
(#EEFB3A to #62EC12, white text outlined #1A2402 at 3 px), grey (#E6EAF0 to #96A0B0) for
"AU MAXIMUM" and anything disabled, pink-red (#F96AAC to #F50F22) for the
close X, "Frapper" and "Retirer". A button's text is its child TextLabel
`Label` (a gradient on a text object would tint its text).

A purchasable column shows no description: its value comes from the row's
`effect` (QuaisView): the value now, then ` » ` the value after one more
level (up to three decimals, English dot), only the value at the maximum ("x1 » x1.075" for rendement, "1 s » 0.98 s"
for frequence, "x1 » x1.1" for vitesse, in seconds / multipliers / jetons for
the others), computed from the same Core formulas as the rules.

Motion (`src/client/QuaisUi/Motion.luau`, the skill's timings): every
`Gui.button` and the cloned kit menu buttons hover 1.04-1.05 / press 0.92 /
Back-Out release on their UIScale; a window opens with a 0.86 -> 1 bounce
(0.32 s) and closes with a fast 0.16 s shrink; the red "!" pulses. Windows are
nearly opaque (`Gui.GLASS` 0.04) so they stay readable over the world.

The money bar (`Gui.moneyBar`): a green glossy bar (gradient #96F048 to
#28A02C, a darker lip, dark green border) with the game's note
(`Gui.MONEY_ASSET`); on the HUD the note is larger than the bar and sticks
out of its left end, tilted. The HUD stands on the right edge at 40 % of the
screen height. Each time the amount changes (`Gui.setMoney`), the whole bar
(note and pill included, its `Body` frame) scales 1 -> 1.08 -> 1; the block
around it keeps its size, so nothing else moves.

## Rebirth

Spec `docs/superpowers/specs/2026-12-02-rebirth-design.md`. The rebirth room
lies behind the boss room (`QuaisWorld.rebirthRoom()`, the Studio model
"E06b - Rebirth Room"), reached through a 14 x 16 doorway in the arena's back
wall (`QuaisWorld.rebirthDoor()`, facing into the arena). It is no room of the
session: `snapshot.room` stays absent there, `world.inZone` is true.

- `snapshot.rebirth`: `count` (rebirths done), `price` (`{ m, e, text }`, the
  money price of the next one, `QuaisSession.rebirthPrice(count)` =
  `Rebirth.price x Rebirth.priceGrowth^count`), `doorOpen` (the boss of this
  run is beaten, or a rebirth was done: the door stays open after it),
  `canRebirth` (boss of this run beaten and the price held), `multiplier`
  (the money multiplier now, `10^count`) and `nextMultiplier` (after one more),
  `cratesMultiplier` (the crates multiplier now, `3^count`: that many times
  more crates per second, `Caisses.crowd` putting as many more on the ground
  as the crate area holds, 80 at most, and the rest into each crate's jetons)
  and `nextCratesMultiplier` (after one more). Crate positions never overlap:
  each new crate takes a free slot of `QuaisWorld.crateSlots()`.
- Method `Rebirth()`: no argument. Answers `(true)` or `(false, reason)`:
  `no_character`, `too_far` (not standing in the rebirth room), `boss` (the
  boss of this run is not beaten: text `QuaisText.reasons.boss`),
  `not_enough_money`, `rate_limited`, `bad_request`, `error`. On success the
  server resets the run (stairs, money, jetons, every button level and tree
  node, the doors, the boss of the run; the titles, the chest finds and the
  count stay) and respawns the character at the place's spawn. A second click
  answers `boss`: a double click resets once.
- The panel of the rebirth room: `Workspace.Quais.Signs.Sign_rebirth`
  (`QuaisWorld.rebirthSign()`, 20 x 10, facing the doorway), for the button.

## The fall off the stairs (server)

A player who falls off the tower's stairs is put back on the step he fell
from (`src/shared/Core/QuaisFall.luau`, tuning in `QuaisTuning.Stairs.fall`).
The server reads the place's `ReplicatedStorage.StairParts` (steps 1..88; 89..187 are parked in `ServerStorage.Zone2_Stairs_Parked` for zone 2,
landings included, by their `Idx` attribute) as plain boxes;
the client's local stair clones are never seen by it. A step counts only once
owned (`Steps >= Idx`). Standing on a step or a palier records it as the safe
spot; more than 7 studs below it, within 70 studs, on no step, the root part is
moved to the safe spot and its velocity zeroed. Nothing happens inside a room
(`QuaisWorld.roomAt`), far from the stairs, or without a character. Nothing for
the client to do.

## Boards, guides and props (round 10, 2026-12-03)

Built by the server under `Workspace.Quais` (any depth; Models with
`ModelStreamingMode = Persistent`). Each part's CFrame is
`CFrame.lookAt(center, center + facing)`: its **Front** face looks along
`facing`, into the room. Values from `QuaisWorldLayout` (`boards`, `guides`).

| Part | Centre | Size (x, y, z) | Facing | Look |
|---|---|---|---|---|
| `Boards.BoardSupport_titresIndex` | (4932.32, 346.771, 13.597): flat on the titres' back wall, centred on the room, bottom 1.5 over the floor | 30 x 16.875 x 0.2 (16:9) | (0.0324216, 0, -0.9994743) | invisible, CanQuery true |
| `Boards.BoardSupport_titresUpgrades` | (4899.424, 343.333, -16.335): flat on the titres' right wall (-x), middle 6.5 over the floor | 16 x 10.4 x 0.2 (800:520) | (0.9994743, 0, 0.0324216) | invisible, CanQuery true (buttons) |
| `Guides.GuideSupport_registre` | (5036.014, 197.333, -130.669): inside the front wall, left of the doorway, over the mooring post | 9 x 5.0625 x 0.3 | (0.0324216, 0, -0.9994743) | dark wood (44, 30, 24) on two posts `GuidePost_registre` |
| `Guides.GuideSupport_den` | (4938.193, 218.383, -148.657): -z side wall, by the entry | 10 x 5.625 x 0.3 | (-0.0324216, 0, 0.9994743) | same |
| `Guides.GuideSupport_caisses` | (5045.017, 277.771, -58.216): hung under the notice gantry over the way in, left of the doorway's axis, beside `Sign_caisses` (rule 36, round 13b) | 10 x 5.625 x 0.3 | (-0.9994743, 0, -0.0324216) | dark wood (44, 30, 24), no posts (`QuaisWorldLayout.hungGuides`) |
| `Guides.GuideSupport_arbre` | (5049.379, 292.633, -136.939): +x side wall, by the entry | 10 x 5.625 x 0.3 | (-0.9994743, 0, -0.0324216) | same |
| `Guides.GuideSupport_titres` | (4966.452, 342.133, -36.173): +x side wall (left of the entry) | 10 x 5.625 x 0.3 | (-0.9994743, 0, -0.0324216) | same |
| `Guides.GuideSupport_boss` | (5036.785, 366.883, -6.771): +z side wall, by the entry | 10 x 5.625 x 0.3 | (0.0324216, 0, -0.9994743) | same |

Moved signs: `Sign_caisses` (5044.506, 275.583, -42.474) facing
(-0.9994743, 0, -0.0324216) since round 13b (see below); `Sign_titres` (4965.731, 344.133, -13.944) facing
(-0.9994743, 0, -0.0324216) on the titres' left wall; `Sign_rebirth`
(5138.244, 368.88, -33.998). `Sign_boss` is gone.

Pure helpers: `QuaisWorld.board(id)`, `QuaisWorld.guide(room)`,
`QuaisWorld.rollCircle()` (centre (4933.256, 336.833, -15.238) on the floor,
radius 8), `QuaisWorld.inRollCircle(pos)`, `QuaisWorld.robuxStand("titres")`
(floor spot (4903.664, 336.833, 2.552), facing +x), `QuaisWorld.bossCenter()`
(the boss now stands at the arena's far side, (5100.13, 367.58, -47.239)),
`QuaisWorld.arenaCenter()`.

Crate props (Studio place, not Rojo): `ReplicatedStorage.QuaisProps.QuaisCrate`
and `ReplicatedStorage.QuaisProps.QuaisCrateGolden`. Since round 14 they are
the Blender crates (Crate_Wood and Crate_Gold, tools/studio/pier_blender_props
.luau): Models 3 x 3 x 3, attribute `CrateSize` 3 (also `Look`, `AssetId`,
`R14Gen`), PrimaryPart `Body` (an invisible 3 x 3 x 3 box at the centre, the
only part with CanQuery) and the MeshPart `Look` (3 across, its base on the
box's bottom), all anchored, none colliding or touching. Clone, `PivotTo` the
crate's centre. The client (QuaisWorldController) draws one on each crate's
hitbox part, which turns invisible and keeps its size, touch and click;
without the props the part keeps its plain colour. (The part-built crates of
round 10 / 13b, tools/studio/quais_crate_props.luau, are parked in
`ServerStorage.Zone1_Parked_Decor.R14_Pier`; that script no longer replaces
the Blender crates unless its FORCE is set.)

## The crates' pier (round 13, 2026-12-03)

Rules 35 to 37: the crates of the caisses (E04) lie on a pick-up pier, a raised
wooden deck in line with the doorway (36 wide x 44 deep, its top 0.5 over the
floor, `QuaisWorldLayout.crateAreas.caisses.deck`), edged with a turquoise trim,
border posts and a rope, open on the side of the entry. The crate area is 36
(x) x 28 (z) of crate centres around (5078.683, -49.235), so a crate's centre
is at y 264.583 (floor 262.583 + 0.5 + 1.5; was 264.083 on the floor).
`QuaisWorld.crateSlots()` is still 10 x 8 = 80 slots, now 4 studs apart
(`Caisses.CRATE_GAP` 1, was 4). Positions come from `snap.world.crates` as
before: nothing to change on the client but the new height.

`GuideSupport_caisses` and `Sign_caisses` hang side by side under one notice
gantry over the way in (round 13b): 16 studs inside the doorway's plane, the
guide left of the doorway's axis and the panel right of it, 0.75 studs apart,
both facing the doorway square, each 26 degrees off straight ahead for a player
coming in, their tops level 18 studs over the floor (the panel's bottom at 8,
over the heads): values in the table and "Moved signs" above. Built server side
as before; the guide gets no posts. The gantry's two posts, beam and trim are
place parts (`Décor.CratePier`).

Place parts (Studio, not Rojo; `tools/studio/crate_pier.luau`):
`Workspace["Piece carree"].Zone_01_Arlong.Salles["E04 - Quai de pêche"].Décor.CratePier`
holds the deck (`Deck`), the trim, the posts and ropes, the notice gantry and
`PropSlots`: one placeholder per prop slot, named `Crate_Wood` (2), `Crate_Gold`
(1), `Bollard` (2), `RopeCoil` (2), `CrateStack` (2), `Barrel` (3),
`PierBorderPost` (13) and `LampPost` (4, each with the pier's light), each with
the attributes `Prop` and `Slot`. The Blender props (assets/models/quais_props/)
replace them; nothing of the client reads them.

Round 14 (2026-12-03, `tools/studio/pier_blender_props.luau`): the
placeholders and the 16 ropes are parked (`ServerStorage.Zone1_Parked_Decor
.R14_Pier`); `PropSlots` now holds the Blender props, each with `Prop`, `Slot`
and `R14Gen`: 21 `PierBorderPost` and one `PierBorderPost_End` every 8 studs
around the zone (40 x 48 on the floor around the deck, open in front in line
with the doorway; each post carries the rope span to the next; an invisible
`Collider` box on each post is all that collides), 6 `LampPost` (three on each
side, 4 studs outside the border, PointLight 0.4 / 24; the 12 wall lamps 0.4 /
18), the cargo at the back left (`CrateStack`, 2 `Barrel`) and the mooring at
the back right (`Bollard`, `RopeCoil`; the winch and the boat moved there).
Nothing of the client reads them; the crates' positions do not change.

## The server boost (rules 107 and 108, 2026-12-04)

Service `ServerBoostService` (rules in `Core/ServerBoost`, numbers in
`QuaisTuning.ServerBoost`):

- `Workspace` attribute `ServerBoostEnds`: the end of this server's boost, in
  `workspace:GetServerTimeNow()` seconds (absent: none yet). A boost runs while
  `GetServerTimeNow() < ServerBoostEnds`; it replicates, so a client that joins
  during a boost sees it. x2 on every currency gain and every luck, never more.
- Signal `Boosted` (server -> every client) `{ name, userId, endsAt }` on each
  granted purchase: the red banner, the sound, the gold burst on `userId`.
- `DevBoost()`: STUDIO ONLY, one boost as a purchase gives it; `(false,
  "refused")` on a live server.
- Purchases: `MarketplaceService:PromptProductPurchase` of
  `QuaisTuning.ServerBoost.productId` (0 = not created yet: the button says
  "Coming soon" and prompts nothing). Receipts go through `ReceiptService`, the
  one router of the game's code: one `BindReceiptHandler` filtered on its
  registered product ids (the place's `HUDServer` keeps its `ProcessReceipt` for
  the kit's own products). A receipt is claimed once in the DataStore
  `ServerBoostReceipts_v1` (key `player_<UserId>_<PurchaseId>`) before the
  boost is applied; NotProcessedYet on a store failure.
- Top Boosters of the month: OrderedDataStore `Boosters_<yyyy>_<mm>` (UTC; in
  Studio `Boosters_Studio_<yyyy>_<mm>`), key `player_<UserId>`, +1 per granted
  PurchaseId. The board `Workspace.TopBoostersBoard.Board` near the enabled
  spawn carries the attributes `TopBoosters` (JSON rows `{ rank, userId, name,
  count }`, top 10) and `Month` ("2026-12"), refreshed every 60 s; the client
  draws them (QuaisBoostersBoardController).
- Every session gets the multiplier each frame (`QuaisSession.setBoost`,
  `state.serverBoost`); `Income.boostFactor` is the one place every income and
  luck path reads it. The simulator never sets it.
