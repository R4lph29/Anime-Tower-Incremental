# Titles: progression and bonus effects

How to design the titles of each zone and their bonuses. Measured on the reference captures in `docs/reference/titles-world1/` (world 1, five zones). Our names and theme stay our own; only the structure and the numbers' shape are taken.

## 1. One set of titles per zone
- Each zone has its own tab of 15 to 21 titles, rolled in that zone's titles room.
- Odds ladder inside a zone (1 in N), steps of about x2.5 to x5:
  Common (1), 4, 7, 12, 40, 80, 150, 500, 1K, 2K, 10K, 25K, 50K, 250K, 500K, 1M, 3M, 10M (zone 1).
- The top of the ladder climbs with the zone: zone 1 tops at 1 in 10M, zone 2 at 25M, zone 3 at 1B, zone 4 at 2.5B, zone 5 at 5B.
- From zone 3 on, the rarest 2 to 6 titles are hidden ("???", "Hidden bonus", odds shown, "Not found") until found once.

## 2. Bonus size: a power of the odds
The money bonus of a title follows about `bonus = common x oneIn ^ a`, with `a` between 0.14 and 0.22.

| Zone | Common money bonus | Top found | Exponent a |
|---|---|---|---|
| 1 | x1.7 | x32 at 1/10M | 0.18 |
| 2 | x3.3 | x130 at 1/25M | 0.22 |
| 3 | x8 | x220 at 1/150M | 0.18 |
| 4 | x45 | x590 at 1/60M | 0.14 |
| 5 | x260 | x4K at 1/250M | 0.14 |

- Inside a zone, each next title is about x1.15 to x1.3 the money bonus of the one before.
- Between zones, the common of the next zone is worth about a mid-ladder title of the previous one (zone 2 common x3.3 sits near zone 1's 1/12 to 1/40), so the new zone's first rolls already help, and its rare titles go far beyond the old ones.

## 3. Effects grow in number
- A title's first line is always money (x money).
- Then the zone's resource lines: zone 1 adds a second resource from 1/4 on; zone 2 titles carry 2 to 3 lines (money, the previous resource, the new one); later zones carry 2 to 3 lines with the newest resource last.
- Secondary bonuses are small next to money: x1.1 to x6 on the zone's resource, x1.3 to x10 at the top.
- The header shows the total of the worn titles' bonuses, per resource.

## 4. Title upgrades rooms (permanent, rule 102)
- Some zones (2 of the 5 in world 1 have one in the captures) have a titles upgrades room: "Title chance" up to 20/20 (x4, or x3 in the frozen one) and "Roll speed" up to 8/8 (0.8 s between rolls).
- These are permanent: they help every title rolled afterwards, in every zone. A Robux pass stacks on them (x1.5 chance, x1.5 faster rolls, +1 slot in the reference; ours: one title worn, rule 84).
- The skill tree multiplies the luck further; total luck reaches huge values late (the user had about 400,000 x 400,000), which is why the odds ladders climb to billions.

## 5. Look (with rule 84)
- Each card: name in its rarity gradient, a left bar in the rarity colour, bonus lines, "1 in N", equip hint.
- The index fills column by column, best titles last (rule 90b).

## 6. Checklist for a new zone's titles
1. 15 to 21 titles, odds ladder from Common to the zone's top, steps x2.5 to x5.
2. Money bonus `common x oneIn ^ a`, a about 0.15 to 0.2; the common worth a mid title of the zone before.
3. Money line first, then the zone's resource line(s), small.
4. Top 2 to 6 titles hidden from zone 3 on.
5. Original names on the zone's theme, English in game.
6. Check in the sim that the zone stays in its time bound and that the title upgrades still pay (spec "titres vitesse is useful").

## 7. Zone 1 as built (2026-12-08, owner's go)
The 18 titles of `QuaisTuning.Titres` follow sections 1 and 2 exactly: the ladder of section 1, money bonus `1.7 x oneIn ^ 0.18` (design table: `docs/design/titles-rebalance.md`).

| Odds (1 in) | 1 | 4 | 7 | 12 | 40 | 80 | 150 | 500 | 1K | 2K | 10K | 25K | 50K | 250K | 500K | 1M | 3M | 10M |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| Money | x1.7 | x2.2 | x2.4 | x2.7 | x3.3 | x3.7 | x4.2 | x5.2 | x5.9 | x6.7 | x8.9 | x10.5 | x11.9 | x15.9 | x18.0 | x20.4 | x24.9 | x31 |
| Jetons (step 2) | - | x1.3 | x1.4 | x1.5 | x1.8 | x2.0 | x2.2 | x2.5 | x2.8 | x3.1 | x3.8 | x4.3 | x4.7 | x5.9 | x6.5 | x7.1 | x8.2 | x9.7 |

- Step 1 (applied): the money line only, on every title.
- Step 2 (not built): the jetons line, `1.1 x oneIn ^ 0.135` from 1 in 4 on. It needs a title to hold a list of lines (money first).
- Simulator after step 1, seeds 0..9, median (min to max):
  - boss beaten at 62.6 min (53.9 to 68.5);
  - titles room open at 58.5 min;
  - second life 9.2 min (8.0 to 11.9);
  - income at the boss 103M/s;
  - boss hp 1.91B (was 733M);
  - 152 rolls and 7.5 titles in the first life;
  - spec "titres vitesse is useful" green.
- The first rebirth costs the next stair's price, 373M (300M x 1.02^11, a fixed number; owner, 2026-12-08). It is paid within seconds of the boss, the boss's key being the real gate.

## 8. Title index luck (rule 105)
- The title index shows titles found / total and a title-luck multiplier: x1 + 0.025 per distinct title found (reference: 92 of 216 gives x3.3).
- It stacks on the title upgrades and the tree's luck. Finding every title is worth about x6.4 more title luck (1 + 216 x 0.025 is about x6.4).
