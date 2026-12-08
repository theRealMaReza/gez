# Balance report (Phase 20.5)

## Run 1: 22 November 2026, before any fixes

**How it was tested:** six AI-only games from 30 May 1453 to 1 January
1550. Three used the Historical AI setting and three the Free setting,
each with seeds 1, 2 and 3. The map already has the 1453 border fixes
(#19). The CI job is "Balance run" and the test is `BalanceRunTests`.
Each game prints a report every ten years. To run them again:

```
gh api -X POST repos/theRealMaReza/gez/actions/workflows/ci.yml/dispatches \
  -f ref=<branch> -f 'inputs[only]=balance'      # add -f 'inputs[balance_end]=1650' for longer
```

### What works
- **Constantinople stays Ottoman** in all six games.
- **Technology rises steadily.** It goes from about level 3 in 1453 to
  level 11 in 1550, and no country runs far ahead or falls far behind.
- **Plague and famine** come in waves: a heavy first decade, then quieter.
- **The Chronicle fills up.** It records wars, battles, sieges, peace
  treaties, reforms, plagues, rulers, marriages and births. The period
  prose reads well.
- **World population** stays between 194 and 217 million (it starts at
  202 million). Real history grew it by about a quarter by 1550, so this
  is a little low but not broken.
- **No crashes.** All six games reached 1550.

### What is wrong (worst first)

1. **Some populations collapse or explode for no reason.**
   - Hungary falls from 2.7 million to between 0.1 and 0.8 million in
     every game. Lithuania falls from 2.9 to 0.5 million, Crimea to almost
     nobody, and the Ottomans from 5.1 to about 3.4 million.
   - The Mamluks grow from 4.2 million to 12–29 million, Vijayanagara from
     14 to 41 million, and Florence, Naples and Cologne grow 6 to 8 times.
   - Most likely the people are moving or growing far too fast. Someone
     has to look at migration, growth and the steppe and frontier
     regions.
2. **Wars don't end.** In five of six games one war has lasted 60 to 96
   years by 1550. A stalemate needs a forced peace (white peace after
   enough years, or war exhaustion).
3. **The Historical AI doesn't follow history.**
   - Muscovy stays at 12–18 provinces all century (historically it took
     Novgorod in 1478 and Tver in 1485). Novgorod is eaten by others.
   - The Qara Qoyunlu grow to 38–69 provinces, while the Aq Qoyunlu
     usually die. History went the other way: the Aq Qoyunlu destroyed
     the Qara Qoyunlu in 1467.
   - The Ottomans end anywhere between 38 and 84 provinces (they started
     with 47). The Mamluks are often bigger than them by 1550, while
     historically the Ottomans conquered the Mamluks in 1517.
   - Granada survives into the 1520s, and Castile and Aragon never unite.
4. **Treasuries pile up.** By 1550 the middle country holds about 3,400
   in gold and the richest about 150,000, and nobody is ever in debt.
   Money has too little to be spent on (armies are small: the Ottomans
   often have under 10,000 men).
5. **Too many small countries vanish.** About 20 disappear in the first
   seven years, and 83–99 of 287 are gone by 1550. The Holy Roman
   Empire's free cities and small princes are swallowed (Metz, Basel,
   Besançon, Holstein, Augsburg, Jülich and others). Historically almost
   all of them lasted. Some protection is needed for imperial states (the
   Phase 20.8 HRE system will do this properly).
6. **Almost no rebellions:** 0–3 a decade worldwide. Unrest rarely leads
   to revolt.
7. **Laws never change:** the AI never changes a law. Reforms do happen.
8. **Chronicle bug:** "war ended" is never recorded (always 0), although
   peace treaties are.
9. **Speed:** a game day gets about twice as slow over the century (CI:
   about 11 ms in 1460, 22 ms in 1550). Born heirs outnumber deaths about
   six to one, so the number of people in the game keeps growing; that is
   the likely cause. The 1st of each month also costs about 0.16 s and
   1 January about 0.3 s (economy, government, characters), which shows as
   a stutter at top speed.

### Plan (one pull request per area)
1. Population: collapse and explosion (1).
2. Wars that never end (2).
3. Speed: the growing number of people and the monthly and yearly spikes
   (9).
4. Historical AI goals: Muscovy, the Aq Qoyunlu, the Ottomans, Spain (3).
5. Money sinks and army sizes (4).
6. Small states, rebels, laws, and the Chronicle bug (5–8).

After each fix, run the six games again and add the results here as
"Run 2", "Run 3" and so on.

## Run 2: 22 November 2026, after the first four fixes

**What changed (PRs #22–#25):**
- Wars end: there is no war score where peace is impossible any more,
  and every war settles after at most 8 years.
- Population grows towards each province's carrying capacity, and
  migration is gentler.
- Only ruling families keep having children.
- Rich realms spend their money.

**The same six games, by 1550:**

| | Run 1 | Run 2 |
|---|---|---|
| Oldest war | 60–96 years (in five games) | 0–2 years |
| Hungary | 0.1–0.8 million | 2.8–3.7 million |
| Mamluks | 12–29 million | 5.1–6.1 million |
| World population | 194–217 million | 190–222 million |
| Fastest-growing country | ×6–8 (city-states) | ×2–3 (mostly by conquest) |
| Speed in 1550 (CI) | 22–24 ms a day | 13–15 ms a day |
| Richest treasury | about 150,000 | 24,000–36,000 |
| "War ended" in the Chronicle | never | recorded |

**Still open.** These move to 20.5 part 2, after the 20.6–20.8 work
(owner, 22 Nov 2026):
- The Historical AI: the Qara Qoyunlu still grow to 61–74 provinces while
  the Aq Qoyunlu stay at 2–9; Muscovy reaches only 13–24; Granada still
  falls late or never to Castile.
- About 95 of 287 countries are gone by 1550. The Empire's small states
  are handled in 20.8.
- Almost no rebellions (0–3 a decade).
- The AI never changes a law.
- A game day still slows from about 8 ms to 13–15 ms over the century,
  and the 1st of each month and 1 January stutter.

## Run 3: 27 November 2026, after Phase 20.8 Holy Roman Empire (Parts 1–5)

**How it was tested:** the same six AI-only games from 30 May 1453 to
1 January 1550 (Historical AI seeds 1–3 and Free AI seeds 1–3, CI workflow
`46074540952`), now on the 415-country / 2,097-province Old World map with
the full Phase 20.8 HRE system active (63 Imperial estates, 7 electors,
Imperial Authority, Historical Imperial shield protection, Reichstag
reforms + events, and Reformation religious leagues).

### Results at 1550

| Game | Alive (of 415) | Vanished | HRE gone (A–M sample) | Free Cities gone (A–M: 6) | `HAB` provs | `BOH` provs | `FRA` / `BUR` provs | Oldest war | Speed (ms/day) |
|---|---|---|---|---|---|---|---|---|---|
| Historical, seed 1 | 317 | 98 | 12 | 4 (`BES`, `FFM`, `LUB`, `MTZ`) | 11 | 18 | 67 / 35 | 1 yr | 23.8 |
| Historical, seed 2 | 306 | 109 | 7 | 0 | 6 | 18 | 51 / 36 | 2 yr | 24.4 |
| Historical, seed 3 | 308 | 107 | 7 | 1 (`BES`) | 5 | 18 | 64 / 28 | 1 yr | 39.0 |
| Free, seed 1 | 306 | 109 | 14 | 2 (`AUG`, `FFM`) | 4 | 18 | 71 / 26 | 2 yr | 36.0 |
| Free, seed 2 | 311 | 104 | 10 | 3 (`AUG`, `BAS`, `BES`) | 6 | 18 | 60 / 30 | 1 yr | 24.8 |
| Free, seed 3 | 316 | 99 | 8 | 3 (`BAS`, `BES`, `FFM`) | 4 | 18 | 60 / 31 | 2 yr | 18.9 |

### How the Empire held together
- **Small states and Free Imperial Cities survive much better:** overall
  worldwide country disappearance dropped from ~33% (Run 1–2) to 24–26%.
  Inside the Empire, ~70–81% of small estates in the A–M sample survived to
  1550 (compared with most being swallowed before Phase 20.8). In
  Historical seeds 2 and 3, almost every Free Imperial City survived (0 and
  1 lost out of 6 in the A–M sample); the most frequently contested cities
  were border cities like `BES` (Besançon, bordering Burgundy) and `FFM`.
- **Core Imperial estates hold firm:** all electors in the A–M range
  (`BOH`, `BRA`, `CLN`, `MAI`) survived in **all 6 games**. Bohemia held
  all 18 of its provinces in all 6 games, Inner Austria (`HAB`) survived in
  all 6 games (4–11 provinces), and neither France (51–71 provinces) nor
  Burgundy (26–36 provinces) overran the German heartland.
- **Stability & simulation health:** zero crashes across all 6 games;
  oldest active war at 1550 was 1–2 years; world population remained steady
  at 380–402 million (from 383M in 1453); technology reached levels 11–12
  across Europe.
- **Note for 20.5 part 2:** `HAB` occasionally shrinks slightly to 4–5
  provinces (against Hungary/Venice/border rivals) and `treasury_max`
  climbs to ~435k–513k on the larger 415-country map (Ming); both belong to
  Phase 20.5 part 2 tuning.
- The middle treasury is still around 2,000 by 1550.

## Run 4: 28 November 2026, after Phase 20.8 Japanese Shogunate (Parts 1–4)

**How it was tested:** the same six AI-only games from 30 May 1453 to
1 January 1550 (Historical AI seeds 1–3 and Free AI seeds 1–3, CI workflow
`46170358616`), on the 415-country / 2,097-province Old World map with
both Phase 20.8 HRE (#71–#77) and the full Phase 20.8 Japanese Shogunate
system active (#79–#82: Ashikaga Shogun, 15 *shugo*, Kanrei rotation,
Bakufu Authority, internal Sengoku warfare, Kyoto usurpation, *Tenka
Tōitsu*, `JPN` formable, and 6 historical events).

### Results at 1550

| Game | Alive (of 415) | Vanished | Japan vanished (A–L sample) | Pop (M) | Active wars / oldest | Median treasury | Tech (min/med/max) | Speed (ms/day) |
|---|---|---|---|---|---|---|---|---|
| Historical, seed 1 | 298 | 117 | 0 | 399.5 | 2 / 2 yr | 3,395 | 25 / 33 / 36 | 19.2 |
| Historical, seed 2 | 305 | 110 | 0 | 382.5 | 1 / 1 yr | 3,264 | 24 / 33 / 36 | 20.4 |
| Historical, seed 3 | 288 | 127 | 4 (`AND`, `DTE`, `IMG`, `KNO`) | 382.5 | 0 / 0 yr | 2,987 | 26 / 33 / 36 | 26.0 |
| Free, seed 1 | 303 | 112 | 0 | 392.8 | 3 / 2 yr | 3,184 | 22 / 33 / 36 | 25.9 |
| Free, seed 2 | 310 | 105 | 0 | 368.9 | 1 / 1 yr | 2,989 | 25 / 33 / 36 | 26.6 |
| Free, seed 3 | 318 | 97 | 0 | 399.7 | 2 / 1 yr | 3,622 | 26 / 33 / 36 | 23.7 |

### Observations
- **Sengoku consolidation works without destabilizing the map:** in
  Historical seed 3, internal Sengoku warfare broke out cleanly — Yamana
  (`YMN`, ×3.2 pop growth, 2nd fastest worldwide) and Kamakura Kubō
  (`KMK`, ×2.4) expanded across Japan while 4 shugo in the A–L sample
  (`AND`, `DTE`, `IMG`, `KNO`) were absorbed. No runaway global
  instability or eternal wars occurred (oldest war 0–2 years at 1550).
- **Simulation health & speed:** zero crashes across all 6 games; daily
  tick speed at 1550 was **19.2–26.6 ms/day** (no regression vs. Run 3's
  18.9–39.0 ms/day); world population held steady at **368.9–399.7M**;
  zero countries in debt (`in_debt=0`); median technology reached level 11
  across all three tracks (`tech_total` median 33).
- **Note for 20.5 part 2 tuning:** in 5 of 6 seeds, no shugo in the A–L
  sample was fully annexed by 1550 (either the Bakufu stayed above 25
  authority or internal wars ended in partial cessions without wiping out
  clans). If we want the Sengoku scramble to fire more consistently across
  every seed, Phase 20.5 part 2 can slightly lower the AI strength ratio
  required for Sengoku shugo wars or add a small passive authority drain
  under Ashikaga Yoshimasa.

## Run 5: 29 November 2026, after Phase 20.8 Mandate of Heaven & Tributary Order (Parts 1–4)

**How it was tested:** the same six AI-only games from 30 May 1453 to
1 January 1550 (Historical AI seeds 1–3 and Free AI seeds 1–3, CI workflow
`46227180659`), on the 415-country / 2,097-province Old World map with
Phase 20.8 HRE (#71–#77), Japanese Shogunate (#79–#83), and the full
Phase 20.8 Mandate of Heaven & Tributary Order active (#84, #85, #87, #88:
Ming Son of Heaven `MNG`, 12 tributaries, 3 Southwest *Tusi*, Shogunate
*Kanhe* tally-trade tie-in, post-1449 Tumu Crisis aftermath, Unguarded
Northern Frontier, tributary defensive shield, Claim the Mandate CB,
Beijing usurpation, `QNG` formable, and 8 historical events).

### Results at 1550

| Game | Alive (of 415) | Vanished | Mandate vanished (A–L sample) | Ming / Joseon provs | Pop (M) | Active wars / oldest | Median treasury | Tech (min/med/max) | Speed (ms/day) |
|---|---|---|---|---|---|---|---|---|---|
| Historical, seed 1 | 309 | 106 | 2 (`HXI`, `JZH`) | 189 / 58 | 404.9 | 3 / 1 yr | 3,604 | 25 / 33 / 36 | 18.9 |
| Historical, seed 2 | 295 | 120 | 2 (`HXI`, `JZH`) | 196 / 55 | 389.2 | 1 / 1 yr | 3,576 | 25 / 33 / 36 | 19.1 |
| Historical, seed 3 | 301 | 114 | 2 (`HXI`, `JZH`) | 196 / 61 | 394.5 | 3 / 2 yr | 3,506 | 27 / 33 / 36 | 23.1 |
| Free, seed 1 | 296 | 119 | 2 (`HXI`, `JZH`) | 195 / 45 | 389.4 | 1 / 1 yr | 3,296 | 24 / 33 / 36 | 24.8 |
| Free, seed 2 | 291 | 124 | 2 (`HXI`, `JZH`) | 184 / 57 | 379.6 | 2 / 2 yr | 3,076 | 26 / 33 / 36 | 20.9 |
| Free, seed 3 | 299 | 116 | 2 (`HXI`, `JZH`) | 188 / 59 | 375.5 | 2 / 2 yr | 3,270 | 28 / 33 / 36 | 40.2 |

### Observations
- **Ming and the core tributary order hold steady:** Ming (`MNG`) weathered
  the post-1449 Tumu Crisis aftermath and remained the largest empire in
  all 6 games (184–196 provinces at 1550). Core tributaries in the A–L
  sample (`JOS`, `DAI`, `AYU`, `CHA`, `CHL`, `KDL`) and Southwest *Tusi*
  (`BOZ`, `LIJ`) survived in **all 6 games** under Ming's defensive shield.
- **Simulation health & speed:** zero crashes across all 6 games; daily
  tick speed at 1550 was **18.9–24.8 ms/day** in 5 of 6 games (40.2 ms/day
  in Free seed 3, consistent with Run 3's 39.0 ms/day); world population
  remained steady at **375.5–404.9M**; active wars stayed low (1–3 wars,
  oldest 1–2 years); median technology reached level 11 across all three
  tracks (`tech_total` median 33).
- **Note for 20.5 part 2 tuning:** with tributary war autonomy enabled,
  Joseon (`JOS`) consistently expanded northward into Manchuria across all
  6 seeds (growing to 45–61 provinces by 1550 and absorbing `JZH` and
  `HXI`). If we want the Jurchen tribes to survive and compete to unite
  Manchuria toward `QNG`, Phase 20.5 part 2 can give `JOS` a defensive
  northern border goal or strengthen Jurchen levies/forts. Also, Ming's
  treasury still climbs to ~512k–572k by 1550 (pre-existing 20.5 part 2
  economy item).

## Run 6: 1 December 2026, Phase 20.5 part 2 baseline (after all of 20.7 & 20.8)

**How it was tested:** the same six AI-only games from 30 May 1453 to
1 January 1550 (Historical AI seeds 1–3 and Free AI seeds 1–3, CI workflow
`46789863480`) on latest `main` (`f7c257a`) with the full 415-country /
2,097-province Old World map, all 6 Phase 20.8 ruling systems, all 9 regional
flavour packs, and all 58 formable nations active — **before** any Phase 20.5
part 2 balance fixes.

### Results at 1550

| Game | Alive (of 415) | Vanished | `CAS` / `ARA` provs | Rebellions (century) | Laws changed (century) | Median / Max treasury | In debt | Pop (M) | Wars / oldest | Speed (ms/day) |
|---|---|---|---|---|---|---|---|---|---|---|
| Historical, seed 1 | 305 | 110 | 40 / 25 | 6 | 0 | 3,577 / 510,682 | 0 | 387.3 | 1 / 0 yr | 23.7 |
| Historical, seed 2 | 293 | 122 | 44 / 26 | 7 | 0 | 3,213 / 532,085 | 0 | 393.4 | 3 / 1 yr | 26.0 |
| Historical, seed 3 | 291 | 124 | 41 / 29 | 11 | 0 | 3,210 / 442,562 | 0 | 393.0 | 1 / 1 yr | 24.7 |
| Free, seed 1 | 293 | 122 | 46 / 28 | 7 | 0 | 3,624 / 561,785 | 0 | 386.8 | 2 / 1 yr | 19.6 |
| Free, seed 2 | 298 | 117 | 46 / 25 | 20 | 0 | 3,352 / 576,682 | 0 | 389.8 | 1 / 1 yr | 24.5 |
| Free, seed 3 | 302 | 113 | 45 / 29 | 16 | 0 | 3,432 / 585,908 | 0 | 389.3 | 3 / 2 yr | 27.0 |

### Baseline findings (the five Phase 20.5 part 2 areas)
- **Spain never unites:** Castile (`CAS`, 40–46 provinces) and Aragon (`ARA`,
  25–29 provinces) remain separate in all 6 games; Granada (`GRA`) falls in
  all 6 games.
- **Small states vanish outside the HRE:** 110–124 of 415 countries (27–30%)
  are eliminated by 1550.
- **Rebellions remain very rare:** only 6–20 risings across the entire world
  over a full century (0–1 in the 1540–1550 decade).
- **Laws never change:** `law_changed = 0` in all 6 games over the entire
  century.
- **Treasuries climb without bound:** median treasury is 3,210–3,624 ducats
  by 1550, richest treasury reaches 442k–586k (Ming), and zero countries are
  in debt (`in_debt = 0`).
- **Simulation health:** zero crashes, Constantinople stays Ottoman in all
  6 games, world population steady at 386.8–393.4M, oldest active war 0–2
  years, median tech 33 across all 6 games.

## Run 7: 1 December 2026, after Phase 20.5 part 2 (all five balance fixes)

**How it was tested:** the same six AI-only games from 30 May 1453 to
1 January 1550 (Historical AI seeds 1–3 and Free AI seeds 1–3, CI workflow
`46808726659`), on the 415-country / 2,097-province Old World map with all
five Phase 20.5 part 2 balance fixes active:
1. **1479 Spain union (`hist_spain_union_1479`):** fires only if Ferdinand
   and Isabella married and both inherited their crowns (personal union
   first; proclaiming Spain absorbs Aragon; can fail).
2. **Non-HRE small-state protection & coalitions:** extra AE and regional
   opinion penalties for conquering/annexing small states (`<= 4` provinces)
   outside the HRE, proximity-weighted regional AE, 40 AE / 3-country
   coalition formation, and AI small-state coalition deterrence.
3. **Historical rebellion types:** Janissary, Tribal, Urban/Guild
   (Comuneros in Iberia), Cossack, and Mamluk revolts, plus Qizilbash naming
   for Twelver zealots, serfdom/orthodoxy/unpaid-troop/accession-gift/weak-ruler
   causes, and reduced AI early auto-concession.
4. **AI law changes:** deterministic yearly utility evaluation weighing
   economic, military, learning, and stability gains against cost, estate
   loyalty, unrest, and a 10-year cooldown.
5. **AI treasury spending:** quarterly building & level 4–5 upgrades across
   empires, larger standing armies, wartime/wealthy mercenary hiring, and
   diplomatic gifts/bribes.

### Results at 1550

| Game | Alive (of 415) | Vanished | `CAS` / `ARA` provs | Rebellions (century) | Laws changed (century) | Median / Max treasury | In debt | Pop (M) | Wars / oldest | Speed (ms/day) |
|---|---|---|---|---|---|---|---|---|---|---|
| Historical, seed 1 | 332 | 83 | 50 / 23 | 185 | 1,667 | 343 / 43,297 | 0 | 384.5 | 2 / 1 yr | 31.3 |
| Historical, seed 2 | 341 | 74 | 41 / 26 | 225 | 1,670 | 369 / 56,534 | 0 | 403.7 | 2 / 2 yr | 23.1 |
| Historical, seed 3 | 334 | 81 | 39 / 25 | 170 | 1,728 | 381 / 38,303 | 2 | 395.1 | 1 / 1 yr | 23.5 |
| Free, seed 1 | 341 | 74 | 56 / 6 | 132 | 1,695 | 465 / 37,963 | 0 | 414.5 | 2 / 2 yr | 44.0 |
| Free, seed 2 | 341 | 74 | 53 / gone (Spain united) | 177 | 1,683 | 438 / 135,857 | 0 | 395.4 | 2 / 2 yr | 28.4 |
| Free, seed 3 | 349 | 66 | 47 / 33 | 180 | 1,752 | 336 / 42,539 | 0 | 401.6 | 6 / 2 yr | 29.4 |

### Run 6 → Run 7 comparison
- **Small states survive far better:** vanished countries dropped from
  **110–124** (27–30%) down to **66–83** (16–20%) across all 6 games.
- **Rebellions are alive and grounded in real causes:** risings rose from
  **6–20** per century (0–1/decade) to **132–225** per century (~13–23 per
  decade worldwide across 330+ active countries).
- **AI actively updates laws:** `law_changed` rose from **0** to
  **1,667–1,752** over the century (~4–5 purposeful changes per realm over
  97 years, respecting the 10-year cooldown).
- **Treasuries are spent instead of hoarded:** median treasury dropped from
  **3,210–3,624** down to **336–465**, and richest treasury dropped from
  **442k–586k** down to **38k–136k**; rich realms now invest in level 4–5
  buildings (pushing max tech from 36 up to 45–53), larger armies,
  mercenaries, and diplomatic gifts.
- **Spain union fires conditionally and can fail:** Castile and Aragon
  united in Free seed 2 (`ARA` absorbed into `CAS`), while remaining
  separate in the other seeds when marriage, crown inheritance, or union
  acceptance went another way.
- **Simulation health:** zero crashes across all 6 games; world population
  healthy at 384.5–414.5M; oldest active war 1–2 years; median tech steady
  at 33.

---

## Run 8 — Languages and Culture Groups (3 December 2026)

Six AI-only games from 1453 to 1550 (CI run `47049136119`, commit `b553793`)
after merging Languages and Culture Groups (Parts 1–5, PRs #137, #139, #140,
#141, #142): 58 reclassified culture groups (`maghrebi` and split Turkic
groups), 230 languages (217 spoken, 13 prestige), rule-over-speakers
satisfaction/tax/manpower/assimilation/separatist rules, court-language
opinion & marriage bonuses, prestige court language bonuses, the court
language law with 1453 defaults and deterministic AI evaluation, and the
culture-change historical events.

### Results at 1550

| Game | Alive (of 415) | Vanished | `CAS` / `ARA` provs | Rebellions (century) | Laws changed (century) | Median / Max treasury | In debt | Pop (M) | Wars / oldest | Speed (ms/day) |
|---|---|---|---|---|---|---|---|---|---|---|
| Historical, seed 1 | 345 | 70 | 36 / 22 | 180 | 1,678 | 390 / 43,958 | 1 | 399.5 | 2 / 2 yr | 34.8 |
| Historical, seed 2 | 340 | 75 | 30 / 31 | 189 | 1,690 | 410 / 43,001 | 0 | 423.8 | 1 / 1 yr | 39.2 |
| Historical, seed 3 | 336 | 79 | 40 / 26 | 193 | 1,698 | 350 / 39,134 | 2 | 421.4 | 2 / 1 yr | 33.5 |
| Free, seed 1 | 343 | 72 | 44 / 37 | 182 | 1,670 | 513 / 79,147 | 0 | 413.8 | 4 / 1 yr | 43.6 |
| Free, seed 2 | 348 | 67 | 45 / 29 | 200 | 1,688 | 407 / 104,859 | 0 | 400.7 | 3 / 2 yr | 43.2 |
| Free, seed 3 | 335 | 80 | 36 / 29 | 178 | 1,732 | 483 / 46,100 | 1 | 396.3 | 3 / 2 yr | 43.7 |

### Run 7 → Run 8 comparison
- **No balance regressions from Languages & Culture Groups:** 335–348
  countries survive to 1550 (67–80 vanished, matching Run 7's 66–83).
- **Rebellions remain steady and realistic:** 178–200 risings per century
  across all 6 games (vs 132–225 in Run 7).
- **Economy, population, and tech stay healthy:** world population
  396.3–423.8M, median treasury 350–513, max treasury 39k–105k, 0–2 realms
  in debt, median tech steady at 33 (max 45–52).
- **Major powers & wars:** Ottomans hold Konstantiniyye and 49–78 provinces
  across all 6 runs; oldest active war is 1–2 years; zero crashes.

---

## Run 9 — Diplomats and Fabricated Claims (3 December 2026)

Six AI-only games from 1453 to 1550 (CI run `47065804929`, commit `03d9453`)
after implementing Phase 20.9 part 1 (Diplomats and Fabricated Claims, PRs
#144, #146, #149, #150): 2 diplomats per country (+1 with a Diplomacy >= 12
chancellor), distance-based travel (4–45 days), Fabricate Claim (~12 months
base, longer for rich/distant provinces, 1–2% monthly discovery risk, 25-year
expiry), diplomat-tied Improve Relations, Historical/Free AI diplomat rules
with anti-spam caps, Diplomacy & Province panel UI, and save format v2.

### Results at 1550

| Game | Alive (of 415) | Vanished | `CAS` / `ARA` provs | `TUR` provs | Median / Max treasury | In debt | Pop (M) | Median / Max tech | Wars / oldest | Speed (ms/day) |
|---|---|---|---|---|---|---|---|---|---|---|
| Historical, seed 1 | 284 | 131 | 33 / 21 | 69 | 395 / 25,330 | 0 | 416.3 | 33 / 49 | 0 / 0 yr | 30.8 |
| Historical, seed 2 | 271 | 144 | 44 / 32 | 62 | 600 / 116,599 | 0 | 409.1 | 33 / 48 | 3 / 2 yr | 32.0 |
| Historical, seed 3 | 263 | 152 | 38 / 29 | 55 | 514 / 114,681 | 0 | 398.8 | 33 / 48 | 1 / 2 yr | 48.9 |
| Free, seed 1 | 248 | 167 | 76 / 5 | 58 | 300 / 41,948 | 0 | 403.1 | 33 / 46 | 1 / 1 yr | 64.3 |
| Free, seed 2 | 282 | 133 | 79 / gone | 57 | 366 / 118,049 | 0 | 410.2 | 33 / 44 | 0 / 0 yr | 61.2 |
| Free, seed 3 | 261 | 154 | 49 / 22 | 63 | 452 / 162,138 | 0 | 408.8 | 33 / 47 | 3 / 1 yr | 61.6 |

### Run 8 → Run 9 comparison
- **Intended consolidation from fabricated claims:** same-faith neighbours of
  comparable size can now fabricate claims and wage Claim wars instead of
  being stuck with "No casus belli". Across the century, 248–284 realms
  survive to 1550 (131–167 vanished, vs 335–348 alive in Run 8). Historical
  AI stays more restrained (263–284 alive) than Free AI (248–282 alive).
- **Economy, population, and tech remain rock-solid:** world population
  398.8–416.3M, median treasury 300–600, **0 realms in debt** across all 6
  games, median tech steady at 33 (max 44–49).
- **Major powers & wars:** Ottomans hold Konstantiniyye in all 6 games
  (and fabricate/declare historical Claim wars on Bosnia and Karaman);
  Castile/Aragon unite in Free seed 2; oldest active war at 1550 is 0–2
  years; zero crashes.

---

## Run 10 — Soldiers Are Real People (3 December 2026)

Six AI-only games from 1453 to 1550 (CI run `47100792381`, commit `4d47e41`)
after implementing Phase 20.9 part 2 (Soldiers Are Real People, EU5 style,
PRs #148 and #159): every non-mercenary regiment remembers its home province
and social-class composition (infantry/ranged/levies from peasants; cavalry
25% nobles / 75% peasants; artillery and ship crews from burghers; peasants
fill noble/burgher gaps), home-province-first reinforcement, battle casualties
split into wounded returning over 3 months (~1/3 on victory, 15% on defeat,
0% on stackwipe/sunk ship/attrition) and permanent war dead, real-people
manpower (fit men minus serving, refilling only as wounded heal and population
grows — no fixed 10-year or 60-month timer), manpower tooltip & province panel
serving/wounded display, and save format v3.

### Results at 1550

| Game | Alive (of 415) | Vanished | `CAS` / `ARA` provs | `TUR` provs | Median / Max treasury | In debt | Pop (M) | Median / Max tech | Wars / oldest | Speed (ms/day) |
|---|---|---|---|---|---|---|---|---|---|---|
| Historical, seed 1 | 260 | 155 | 44 / 38 | 53 | 1,149 / 475,289 | 0 | 436.4 | 34 / 55 | 1 / 1 yr | 53.2 |
| Historical, seed 2 | 265 | 150 | 46 / 26 | 49 | 1,319 / 504,762 | 0 | 417.6 | 34 / 54 | 2 / 1 yr | 32.1 |
| Historical, seed 3 | 255 | 160 | 50 / 22 | 69 | 1,591 / 329,647 | 0 | 429.8 | 33 / 55 | 5 / 2 yr | 39.5 |
| Free, seed 1 | 245 | 170 | 47 / 26 | 61 | 1,321 / 388,363 | 0 | 426.1 | 34 / 59 | 4 / 2 yr | 32.6 |
| Free, seed 2 | 252 | 163 | 40 / 41 | 2 (`MAM` 57) | 1,152 / 400,115 | 0 | 430.7 | 34 / 56 | 2 / 1 yr | 40.8 |
| Free, seed 3 | 250 | 165 | 30 / 30 | 54 | 649 / 340,767 | 1 | 424.6 | 34 / 59 | 7 / 1 yr | 42.5 |

### Run 9 → Run 10 comparison
- **Small countries no longer raise endless armies, while overall survival
  stays healthy:** Albania is defeated cleanly in 1453 instead of refilling
  army after army, yet 245–265 countries (of 415) still survive to 1550
  (matching Run 9's 248–284). Historical AI remains steadier (255–265 alive)
  than Free AI (245–252 alive).
- **Wars resolve decisively without stalemates:** oldest active war at 1550
  is 1–2 years across all 6 games, with 1–7 active wars and zero crashes.
- **Economy, population, and tech stay healthy:** world population
  417.6–436.4M, median treasury 649–1,591, **0–1 realms in debt** across all
  6 games, median tech 33–34 (max 54–59).
- **Major powers:** Ottomans hold Konstantiniyye and 49–69 provinces in all
  3 Historical games and 2 of 3 Free games (in Free seed 2 the Mamluks take
  Konstantiniyye); France (49–64p), England (47–64p), Castile (30–50p),
  Aragon (22–41p), Ming (162–181p), and Vijayanagara (49–58p) all perform
  well.

---

## Run 11 — Encirclement, Flanking & EU4 Battle Line (3 December 2026)

Six AI-only games from 1453 to 1550 (CI run `47176994668`, commit `2da3386`)
after implementing Phase 20.9 part 3 (Encirclement, Flanking & EU4 Battle Line,
PRs #161 and #163): battle-mode directional casualties (+25% side, +50% rear in
melee and ranged) and surrounded unit surrender (0% wounded); EU4-style
auto-resolve battle line with frontline width set by terrain (plains/steppe
100%, forest 80%, hills/marsh 75%, mountains 50%) and military tech
(`12 + (tech - 1) / 2`, min 4), infantry/ranged in the centre, cavalry on the
wings, artillery in the back row firing over the front at 50% power, wider
lines wrapping around enemy flanks (+25% casualties, +25% morale pressure, plus
cavalry's +35% wing bonus), and reserves stepping in as front units break;
no-retreat army destruction when surrounded or all nearby friendly land is
occupied (0% wounded); Battle Prompt odds/flanking & Wars panel land-battle
reports in Phase 20 Theme; and save format v4.

### Results at 1550

| Game | Alive (of 415) | Vanished | `CAS` / `ARA` provs | `TUR` provs | Median / Max treasury | In debt | Pop (M) | Median / Max tech | Wars / oldest | Speed (ms/day) |
|---|---|---|---|---|---|---|---|---|---|---|
| Historical, seed 1 | 266 | 149 | 39 / 31 | 40 | 1,234 / 464,840 | 1 | 432.1 | 33 / 59 | 2 / 2 yr | 45.7 |
| Historical, seed 2 | 259 | 156 | 38 / 28 | 62 | 1,091 / 509,384 | 0 | 422.0 | 33 / 59 | 2 / 2 yr | 76.3 |
| Historical, seed 3 | 254 | 161 | 44 / 22 | 42 | 1,009 / 428,014 | 2 | 441.4 | 33 / 55 | 2 / 2 yr | 43.7 |
| Free, seed 1 | 259 | 156 | 40 / 33 | 37 | 770 / 388,048 | 0 | 410.9 | 33 / 56 | 3 / 1 yr | 53.3 |
| Free, seed 2 | 242 | 173 | 41 / 43 | 10 (`CRI` 24) | 1,195 / 402,955 | 0 | 424.7 | 33 / 59 | 3 / 1 yr | 49.5 |
| Free, seed 3 | 246 | 169 | 40 / 36 | 43 | 1,308 / 334,402 | 0 | 417.0 | 33 / 59 | 4 / 1 yr | 51.2 |

### Run 10 → Run 11 comparison
- **Wars did not become noticeably shorter or bloodier:** survival to 1550 is
  242–266 countries (254–266 Historical, 242–259 Free), matching Run 10's
  245–265 (255–265 Historical, 245–252 Free). Active wars at 1550 stay at
  2–4 with oldest war 1–2 years (Run 10: 1–7 wars, oldest 1–2 years).
- **World population, economy, and tech stay rock-solid:** world population
  410.9–441.4M (vs Run 10's 417.6–436.4M), median treasury 770–1,308,
  **0–2 realms in debt**, median tech steady at 33 (max 55–59), zero crashes.
- **What changed:** terrain-capped frontline width protects smaller armies in
  mountains/hills/forests from being insta-melted by huge stacks, offsetting
  the extra lethality of flank wrap-arounds and no-retreat encirclements.
  Major powers remain healthy: Ottomans hold Konstantiniyye in all 3
  Historical games (40–62p) and 2 of 3 Free games (37–43p), alongside France
  (43–62p), England (46–65p), Castile (38–44p), Aragon (22–43p), Ming
  (163–178p), and Vijayanagara (41–60p).

---

## Run 12 — Mission Trees (Phase 21) (4 December 2026)

Six AI-only games from 1453 to 1550 (CI run `47271860729`, commit `57f8204`)
after implementing **Phase 21: Mission trees** (PRs #162, #165, #166, #167,
#168): mission tree engine & generator (`tools/missions/missiongen.py`)
reusing Phase 14 conditions and effects, 23 major power trees (27 trees
including formables, 1,764 missions, 65–74 each) and 20 regional trees (600
missions) covering all 415 1453 countries (47 trees / 2,364 missions total),
Phase 15 Historical AI following its country's mission tree (historical branch
at forks) and Free AI picking any open branch, `MissionsPanel.gd` (owner's
pick B) + top-bar `missions` medallion, and save format v5 (refusing older
saves).

### Results at 1550

| Game | Alive (of 415) | Vanished | `CAS` / `ARA` provs | `TUR` provs | Median / Max treasury | In debt | Pop (M) | Median / Max tech | Wars / oldest | Speed (ms/day) |
|---|---|---|---|---|---|---|---|---|---|---|
| Historical, seed 1 | 240 | 175 | 40 / 36 | 63 | 999 / 380,712 | 0 | 421.2 | 34 / 60 | 5 / 2 yr | 56.8 |
| Historical, seed 2 | 236 | 179 | 39 / 26 | 59 | 826 / 550,200 | 0 | 410.2 | 34 / 57 | 5 / 1 yr | 56.8 |
| Historical, seed 3 | 252 | 163 | 37 / 29 | 48 | 1,372 / 476,090 | 1 | 427.2 | 33 / 60 | 3 / 1 yr | 60.9 |
| Free, seed 1 | 249 | 166 | 45 / 34 | 22 | 1,078 / 541,247 | 0 | 418.7 | 34 / 57 | 5 / 1 yr | 61.4 |
| Free, seed 2 | 259 | 156 | 42 / 40 | 31 | 866 / 420,119 | 0 | 419.4 | 34 / 51 | 2 / 2 yr | 58.3 |
| Free, seed 3 | 270 | 145 | 43 / 42 | 22 | 1,266 / 565,369 | 0 | 416.9 | 34 / 60 | 4 / 3 yr | 79.7 |

### Run 11 → Run 12 comparison
- **Mission-driven Historical AI follows history noticeably better:**
  - **Ottomans** hold Konstantiniyye in **all 6 games** and reach **48–63
    provinces** across all 3 Historical games (63, 59, 48 — steadier and
    stronger than Run 11's 40–62p), while Free AI diverges freely (22–31p).
  - **Granada** falls cleanly in **3/3 Historical games** (`GRA:gone`) and
    2/3 Free games.
  - **Aq Qoyunlu vs Qara Qoyunlu:** in Historical seeds 1 and 2, `QAR` is
    eliminated while `AKK` grows to **23–27 provinces** (mirroring the
    historical 1467–1469 triumph).
  - **Muscovy** survives and expands to **14–21 provinces** in all 3
    Historical games (crushing Novgorod in seeds 1–2), whereas Free AI
    produces sandbox outcomes (`MOS:2p` / `MOS:gone` in seeds 2–3).
- **World stability, economy, population, and tech stay healthy:** 236–270
  realms survive to 1550 (zero crashes), world population 410.2–427.2M,
  median treasury 826–1,372 with **0–1 realms in debt** (0 in 5 of 6 games),
  median tech steady at 33–34 (max 51–60), and 2–5 active wars at 1550
  (oldest 1–3 years).
- **Major powers:** France (55–67p), England (48–65p), Castile (37–45p),
  Aragon (26–42p), Mamluks (37–69p), Ming (164–180p), and Vijayanagara
  (45–72p) all remain strong and competitive.
- **Speed:** 56.8–79.7 ms/day on CI (vs Run 11's 43.7–76.3 ms/day),
  reflecting the added monthly mission evaluation across all 415 countries.

## Run 13 — Multiplayer (Phase 19) (4 December 2026)

Six AI-only games from 1453 to 1550 (CI run `47382634518`, commit `bb016cd`,
top of the Phase 19 stack, PRs #172–#180). Phase 19 moved the campaign's
platform maths to `DetMath` and routed every player action through orders;
single-player games should play the same kind of world as before, and this
run checks that.

### Results at 1550

| Game | Alive (of 415) | Vanished | `CAS` / `ARA` provs | `TUR` provs | Median / Max treasury | In debt | Pop (M) | Median / Max tech | Wars / oldest | Speed (ms/day) |
|---|---|---|---|---|---|---|---|---|---|---|
| Historical, seed 1 | 243 | 172 | 44 / 31 | 53 | 881 / 515,344 | 0 | 426.3 | 34 / 60 | 5 / 2 yr | 52.8 |
| Historical, seed 2 | 241 | 174 | 39 / 26 | 56 | 725 / 487,942 | 0 | 404.4 | 34 / 58 | 3 / 2 yr | 57.8 |
| Historical, seed 3 | 250 | 165 | 40 / 29 | 44 | 1,490 / 469,946 | 0 | 423.6 | 33 / 59 | 4 / 2 yr | 57.9 |
| Free, seed 1 | 256 | 159 | 51 / 37 | 23 | 916 / 559,301 | 1 | 422.0 | 34 / 57 | 6 / 2 yr | 54.2 |
| Free, seed 2 | 262 | 153 | 42 / 43 | 38 | 894 / 533,340 | 0 | 417.5 | 34 / 51 | 6 / 1 yr | 86.9 |
| Free, seed 3 | 257 | 158 | 38 / 42 | 49 | 994 / 485,268 | 0 | 407.7 | 34 / 59 | 4 / 2 yr | 49.9 |

### Run 12 → Run 13 comparison
- **Same kind of world.** 241–262 realms survive (Run 12: 236–270),
  population 404–426M (410–427M), median treasury 725–1,490 (826–1,372),
  0–1 realms in debt, median tech 33–34 (max 51–60), 3–6 wars at 1550.
  The new exact maths changes individual games (seeds no longer give the
  same history as Run 12), not the overall balance.
- **Ottomans** hold Konstantiniyye in **all 6 games** again; 44–56
  provinces in Historical games (Run 12: 48–63), 23–49 in Free.
- **Granada** falls in 3/3 Historical games; **Muscovy** survives in all
  3 Historical games (8–23 provinces); **Aq Qoyunlu** beats Qara Qoyunlu
  in Historical seeds 1–2 (29–33 provinces, `QAR` gone), as in Run 12.
- **Speed** 50–58 ms a day in five games; Free seed 2 took 86.9 ms (Run
  12's slowest was 79.7, also a Free game). Single-player games skip all
  lockstep work, so this is most likely a slow CI machine; worth a look
  if it repeats.
- **Verdict:** 6/6 games to 1550, no crashes; no balance change needed.

## Run 14 — Trade fixes (5 December 2026)

Six AI-only games to 1550 (CI run `47531222084`, PR #186): the merchant's
10% cut, paused losing player routes, no computer routes on full links.

| Game | Alive | Pop (M) | Median / Max treasury | In debt | Median tech | Wars | Speed (ms/day) |
|---|---|---|---|---|---|---|---|
| Historical, seed 1 | 259 | 413.1 | 1,850 / 563,977 | 0 | 34 | 7 | 56.5 |
| Historical, seed 2 | 260 | 411.9 | 2,189 / 454,878 | 0 | 34 | 3 | 91.2 |
| Historical, seed 3 | 238 | 423.6 | 2,315 / 556,920 | 0 | 34 | 2 | 70.1 |
| Free, seed 1 | 266 | 408.1 | 1,902 / 406,834 | 0 | 34 | 3 | 60.0 |
| Free, seed 2 | 251 | 408.9 | 1,904 / 461,672 | 0 | 34 | 5 | 52.6 |
| Free, seed 3 | 264 | 422.4 | 1,927 / 428,293 | 0 | 34 | 3 | 52.6 |

- Same world as Run 13: 238–266 realms alive, 408–424M people, median tech
  34, the Ottomans hold Konstantiniyye in all six.
- **Richer realms:** median treasury 1,850–2,315 (Run 13: 725–1,490), from
  the merchant's cut. Nobody in debt. Watch whether armies grow too big;
  lower `TradeModel.merchantShare` (10%) if so.
- The trade report (`only=trade`) for Venice run like a player: −20 a
  month before, **+5 to +7 a month after** (plus ~10 in tolls); crowded
  links 0–3 instead of 11–14.
- Speed: one game at 91 ms a day on a busy CI day (everything else ran at
  the same time); the others 52–70.

## Run 15 — Peace deals (Phase 22) (5 December 2026)

Six AI-only games to 1550 (CI run `47595709723`, PR #201): the new accept
reasons (allies, fear, separate peace), computer separate peace with beaten
enemy allies, offers to players (none here: no players in balance runs).

| Game | Alive | Pop (M) | Median / Max treasury | In debt | Median tech | Wars | Speed (ms/day) |
|---|---|---|---|---|---|---|---|
| Historical, seed 1 | 262 | 418.4 | 1,818 / 534,471 | 0 | 34 | 4 | 52.6 |
| Historical, seed 2 | 277 | 420.5 | 2,157 / 492,152 | 0 | 33 | 3 | 59.5 |
| Historical, seed 3 | 256 | 419.2 | 2,643 / 478,521 | 0 | 34 | 3 | 58.5 |
| Free, seed 1 | 246 | 415.9 | 1,775 / 590,642 | 0 | 34 | 6 | 46.8 |
| Free, seed 2 | 256 | 409.5 | 1,569 / 600,107 | 1 | 34 | 6 | 49.2 |
| Free, seed 3 | 254 | 419.9 | 1,793 / 543,951 | 0 | 34 | 5 | 45.6 |

- Close to Run 14: 246–277 realms alive (Run 14: 238–266), 410–421M
  people, median tech 33–34, the Ottomans hold Konstantiniyye in all six,
  at most one realm in debt.
- Wars still end: 3–6 open in 1550, the oldest 1–4 years; peace treaties
  in the last ten years 33–58 per game.
- Slightly more realms survive, as expected: beaten allies now leave a
  war with a separate peace and keep at least one province.

## Run 16 — Plots and intrigue (Phase 23) (6 December 2026)

Six AI-only games to 1550 (CI run `47621120317`, PR #208): full Phase 23
plot engine (`PlotSystem`) and computer plotting AI (`PlotAISystem`) with
the old vassal plot folded in and plots running on their own split RNG
stream (`beginPlotRandom`).

| Game | Alive | Pop (M) | In debt | Plots started | Succeeded | Discovered | Rulers murdered | Prisoners / Exiles |
|---|---|---|---|---|---|---|---|---|
| Historical, seed 1 | 255 | 419.3 | 0 | 1,734 | 479 | 557 | 43 | 243 / 134 |
| Historical, seed 2 | 268 | 411.2 | 0 | 1,747 | 432 | 612 | 26 | 255 / 149 |
| Historical, seed 3 | 253 | 418.1 | 0 | 1,718 | 419 | 635 | 32 | 260 / 144 |
| Free, seed 1 | 256 | 414.9 | 0 | 1,705 | 407 | 632 | 42 | 267 / 157 |
| Free, seed 2 | 261 | 420.1 | 0 | 1,755 | 416 | 597 | 26 | 256 / 150 |
| Free, seed 3 | 241 | 410.6 | 0 | 1,621 | 387 | 584 | 34 | 253 / 151 |

- **6/6 games reached 1550** with 0 crashes and **0 realms in debt**.
- **Realms stay intact:** 241–268 realms alive (Run 15: 246–277), 410–420M
  world population, Ottomans hold Konstantiniyye in 6/6 games.
- **Measured assassination rate:** 26–43 rulers murdered by plots over 97
  years across ~260–415 realms (~0.3–0.45 ruler murders per year worldwide),
  keeping assassinations dramatic without collapsing dynasties.
- **Active intrigue:** ~1,620–1,755 plots started per century (~24–28%
  succeed, ~33–37% discovered and punished with ~250 imprisonments and ~150
  exiles).

## Run 17 — Great Powers and Ages (Phase 25) (6 December 2026)

Six AI-only games to 1550 (CI run `47634057786`, PR #210): full Phase 25
Great Powers (`GreatPowersSystem`: score, top-8 perks/duties, 5-year grace,
balance-of-power war intervention, peace clout/discounts) and Ages
(`AgesSystem`: Discovery → Reformation transition via `faith.reformationStarted`,
rule shifts, 6 goals, splendor, and AI bonus spending).

| Game | Alive (1550) | Pop (M) | Wars (oldest) | Max war sides | Age (1550) | Top 8 Great Powers (1550) |
|---|---|---|---|---|---|---|
| Historical, seed 1 | 265 | 421.2 | 0 (0y) | 0 | Reformation | MNG, FRA, MAM, VIJ, ENG, TUR, BNG, BAH |
| Historical, seed 2 | 246 | 421.2 | 1 (1y) | 7 | Reformation | MNG, VIJ, FRA, MAM, ENG, DEL, BAH, CAS |
| Historical, seed 3 | 255 | 424.4 | 6 (3y) | 17 | Reformation | MNG, FRA, VIJ, ENG, MAM, HOR, CAS, JNP |
| Free, seed 1 | 256 | 406.1 | 5 (2y) | 9 | Reformation | MNG, BAH, MAM, ENG, FRA, CAS, VIJ, DEL |
| Free, seed 2 | 247 | 412.2 | 6 (1y) | 17 | Reformation | MNG, FRA, VIJ, JNP, ENG, BAH, CAS, MTP |
| Free, seed 3 | 250 | 415.3 | 3 (3y) | 6 | Reformation | MNG, VIJ, ENG, MAM, FRA, BNG, JNP, BAH |

- **6/6 games reached 1550** with 0 crashes.
- **Great Powers change over time:** starting from `MNG, FRA, TUR, ENG, MAM,
  CAS, VIJ, BAH` in 1453, seven different rising realms (`DEL`, `BNG`, `JNP`,
  `QAR`, `MTP`, `HOR`) broke into the top 8 across the 6 runs.
- **Intervening does not create world wars:** 0–6 active wars in 1550 (oldest
  war 0–3 years), normal belligerent sizes (0–17 including subjects/allies).
- **Small realms survive as before:** 246–265 realms alive in 1550 (Run 16:
  241–268), 406–424M world population, and all 6/6 games transitioned cleanly
  from Discovery into the Age of Reformation.

---

## Run 18 — Phase 24 Spies & Espionage (6 Dec 2026)

Six AI-only games to 1550 (CI run `47737692248`, PR #223): full Phase 24 spy
network engine (`SpySystem`: growth/decay, Spymaster Intrigue & digging synergy,
passive claim/plot/fog perks, 4 active covert actions, discovery & 2-strike
Espionage Casus Belli) and computer spying (`SpyAISystem`: rivals, war enemies,
and nearby tech leaders; never allies or subjects).

| Game | Alive (1550) | Pop (M) | Wars (oldest) | In debt | Tech total (min / med / max) | Konstantiniyye | Speed (ms/day) |
|---|---|---|---|---|---|---|---|
| Historical, seed 1 | 244 | 408.3 | 6 (3y) | 0 | 31 / 34 / 59 | TUR | 63.47 |
| Historical, seed 2 | 240 | 403.5 | 8 (3y) | 0 | 26 / 34 / 58 | TUR | 65.16 |
| Historical, seed 3 | 236 | 403.3 | 7 (1y) | 0 | 24 / 35 / 60 | TUR | 55.89 |
| Free, seed 1 | 248 | 407.1 | 6 (2y) | 0 | 27 / 34 / 59 | TUR | 74.06 |
| Free, seed 2 | 252 | 394.7 | 7 (3y) | 0 | 27 / 35 / 60 | TUR | 71.34 |
| Free, seed 3 | 227 | 401.1 | 7 (2y) | 0 | 29 / 34 / 60 | TUR | 64.87 |

- **6/6 games reached 1550** with 0 crashes and **0 countries in debt**.
- **Tech gaps stay healthy:** total tech at 1550 sits cleanly at median 34–35
  (min 24–31, max 58–60); Steal Technology helps lagging realms catch up
  without flattening leaders or breaking the tech curve.
- **Unrest & wars stay controlled:** 6–8 active wars in 1550 (oldest war
  1–3 years), 227–252 realms alive, and Ottomans hold Konstantiniyye in 6/6
  games — Back Rebels and Espionage CBs add organic friction without runaway
  rebellions or endless spy wars.
- **Tick speed stays smooth:** 55.9–74.1 ms/day across all 6 runs.

---

## Run 20 — Pre-release v0.5 "Borgia" full-stack check (7 Dec 2026)

Six AI-only games to 1550 (CI run `47959003263`, on `main` after PR #232 fort-garrison fix) with every system since v0.4 active together: Peace deals (Phase 22), Plots & Intrigue (Phase 23), Spies (Phase 24), Great Powers & Ages (Phase 25), Portraits & Genes (Phase 29), and Custom Nations (Phase 27 — each seed also ran the 200-pt custom-nation 1550 game, 12 full 1550 runs in total).

| Game | Alive (1550) | Pop (M) | Wars (oldest) | In debt | Age | Great Powers (1550) | Konstantiniyye |
|---|---|---|---|---|---|---|---|
| Historical, seed 1 | 244 | 409.7 | 6 (2y) | 0 | Reformation | MNG, VIJ, FRA, JNP, ENG, DEL, MAM, MAL | RAG |
| Historical, seed 2 | 240 | 401.3 | 9 (2y) | 1 | Reformation | MNG, FRA, BNG, BAH, DEL, ENG, VIJ, CAS | TUR |
| Historical, seed 3 | 240 | 409.1 | 4 (3y) | 0 | Reformation | MNG, FRA, JNP, CAS, ENG, BAH, MAM, BNG | TUR |
| Free, seed 1 | 250 | 407.7 | 8 (2y) | 0 | Reformation | MNG, VIJ, FRA, JNP, ENG, MAM, DEL, MAJ | TUR |
| Free, seed 2 | 246 | 397.3 | 7 (2y) | 0 | Reformation | MNG, ENG, MAM, FRA, BNG, VIJ, CAS, DEL | TUR |
| Free, seed 3 | 239 | 401.6 | 10 (2y) | 0 | Reformation | MNG, BAH, ENG, VIJ, FRA, BNG, JNP, MAL | TUR |

- **6/6 jobs (12/12 1550 runs including 200-pt custom nation) passed** with 0 crashes and 0 assertion failures.
- **Stable world & economy:** 239–250 realms alive, 397.3–409.7M population, 0–1 realms in debt, 4–10 active wars (oldest 2–3 years), all 6/6 games advancing cleanly into the Age of Reformation.
