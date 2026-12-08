# Gez — Design Document

A real-time-with-pause grand strategy game for Mac and iPad, in the spirit of
Europa Universalis V, with Total War–style battles and sieges. Time runs on a
daily tick like EU4, never turn-based.

## Vision

- Grand strategy on a historical map, starting **30 May 1453**, the day after
  Mehmed II's conquest of Constantinople.
- EU5-like depth: pops, economy, estates, religion, government, diplomacy.
- When armies meet, the player can **fight the battle in real time in a 2D
  top-down view** or **auto-resolve**. Sieges work the same way.
- Runs smoothly on an M1 Mac (minimum spec) and an M5 iPad.

## Map scope

The Old World (Phase 20.7, owner, 22–23 Nov 2026): all of Afro-Eurasia,
25° W to 148° E and 35° S to 71.5° N, at 48 pixels per degree (8304 × 5112
pixels, about 2.3 km per pixel). Europe, North Africa, the Horn, the Middle
East, Central Asia and India are filled in; East and Southeast Asia, Siberia
and Africa south of the Equator start as placeholder wasteland and are filled
region by region (`docs/HANDOFF.md`, "Old World region pull requests").
Target: roughly 3,000 land provinces and 500 countries.
**Australia and New Guinea are unknown land** (owner, 23 Nov 2026): not
playable, drawn as blank parchment (terra incognita). In the data they are
wasteland in the province map and carry the value `0xFFFF`
(`ProvinceIDMap.unknownLand`) in the sea map; mapgen makes them from `?`
seeds instead of `!`.

Map data is built from public-domain geography (e.g. Natural Earth). No data
or art from Paradox or Creative Assembly games may be used.

## Map structure

Region (e.g. *Anatolia*) → State (e.g. *Karaman*) → Province (e.g. *Konya*).
Provinces are the unit of ownership, sieges and movement. Province shapes
grow from their towns and stop at 73 major rivers, 20 mountain ridges and a
few hand-drawn frontier lines, so borders follow real geography. The random
"wobble" that keeps borders from looking too smooth is tied to fixed
latitudes and longitudes, so growing the map or changing its detail keeps
existing borders where they are. Borders
that run along a river are marked (crossing them will be slower and favour
the defender). A state can be
split between several owners. The map data lives in `data/map/` and is
turned into game files by `tools/mapgen/mapgen.py`.

## Time

- Calendar: 365-day years, no leap years (as in Paradox games).
- Speeds: paused + 5 speeds (0.5, 1, 2.5, 6, 20 days per real second).
- Controls: Space = pause, 1–5 = set speed, +/- = faster/slower.
- Tick order (fixed, deterministic):
  1. advance date
  2. daily systems: movement, supply, sieges, battles, combat
  3. monthly systems (1st of month): economy, population, estates, diplomacy AI
  4. yearly systems (1 January): long-term changes

## Systems

### Economy & pops (Phase 2, owner's choices)
- **62 goods** (EU5-like): food, luxuries, materials, animals, manufactured.
  Data in `data/economy/` → `tools/economy/econgen.py` → `economy1453.json`.
- **42 markets** at the start (Venice, Bruges, Cairo, Calicut...). Every
  province joins the market cheapest to reach (distance × terrain, sea is
  cheaper). New markets can grow from big towns later.
- **Supply and demand prices**: each month a price moves 25% toward
  base × √(demand/supply), kept within 0.2×–5× base.
- **Producers**: each province has a staple food (grain/rice/millet, yield by
  terrain), one trade good, fish on coasts (peasants and slaves work these),
  and 1–3 workshops worked by burghers (recipes with inputs; the first input
  is essential, others only slow work).
- **Needs by class** (`needs.txt`): peasants need staples, salt, meat,
  clothing, tools, drink; burghers and nobles want much more (wine, spices,
  silk, horses, jewellery...). Muslims don't buy wine/beer but buy coffee.
  Pop **satisfaction** (0–1) is the value-weighted share of needs met.
- Until trade routes (Phase 3), surplus flows to neighbouring markets in a
  simple exchange step; off-map goods (Spice Islands, China, Sahara gold,
  Siberian furs) arrive as imports at gateway markets.
- **Taxes**: 2.5% of farm/mine value, 3% of workshop profit go to the owner.
- Start-of-game yields are calibrated so world supply ≈ 1.15 × demand; the
  market runs 12 months before the start so prices settle.
- **Buildings** (`data/economy/buildings.txt`, `Economy/Buildings.swift`,
  `Systems/BuildingSystem.swift`): 33 types in four categories
  (production, trade and towns, religion and learning, military), levels
  1–5. Cost = ducats (+50% per level) plus materials bought from the
  province's market (they raise demand there next month). Build time in
  months (+25% per level). The state pays upkeep per level per year: 2% of
  the level-1 cost for trade and religion buildings, 1% for military (the
  first fort level is free); production buildings are run by their owners.
  Slots: 4 + 2 × development (+2 on the coast, +2 in a market town); each
  level uses one.
  Requirements: coast, matching trade good (mines need metal/stone...).
- **You build, pops work**: workshop buildings give 2,500 burgher jobs per
  level; if a province has fewer burghers (×0.7) than jobs, all its
  workshops run short-handed. Starting workshops come from `crafts.txt`;
  other starting buildings (universities, arsenals, market halls, temples,
  ports, forts) from `buildings_1453.txt` and simple rules.
- Temples show as Church/Mosque/Synagogue/Temple, colleges as
  University/Madrasa, by local faith.
- **AI**: each month a twelfth of computer countries consider their 8 most
  productive provinces and build the best tax return per ducat if it pays
  back within ~15 years and leaves 6 months of income in reserve.
- **Taxes by class** (budget window sliders, 0–2× normal): land taxes on
  peasants (60% of farm/mine value base), nobles (30%) and clergy (10%),
  burghers on workshop profits. Normal rates give 2.5% of land value and 3%
  of workshop profit. Above normal: −12% satisfaction per +1 level for that
  class; below normal: up to +5%.
- **Banks** (`data/economy/banks.txt`): 15 houses of 1453 (Medici, Casa di
  San Giorgio, Venetian banks, Hanseatic merchants, Galata, Karimi,
  Gujarati shroffs, Multani moneylenders...). Each has limited money and
  lends only in its regions (judged by the borrower's capital). Rate =
  base × (1 + debt / yearly income). Loans of 50–500 for 5 years; interest
  goes to the bank; due loans are repaid or rolled over.
- **Out of money**: the cheapest willing bank lends the shortfall; if none
  will, **bankruptcy**: debts cancelled (banks lose them), 5 years of no
  loans, income ×0.75, −15% satisfaction.
- **Debasement**: once (+3 months' income, +5% inflation) or ongoing
  (+20% income, +0.4% inflation a month). Inflation raises building costs
  (later army costs), angers burghers (−0.8 × inflation), nobles (−0.4×)
  and others (−0.2×); falls 0.15% a month when not debasing.
- AI repays loans when it has a reserve; never debases.

### Trade (Phase 3, owner's choices)
- **Routes are drawn by players** (trade window, or tap a good in a market's
  price list): a good, a source market, a destination market and an amount
  (10–100 units a year). The path through linked markets is found
  automatically (sea steps cheaper); it avoids markets closed to you.
- The 1453 world starts with ~50 historical routes owned by the countries
  that ran them (`data/economy/routes_1453.txt`): Venice's spices from
  Cairo and silk from Aleppo, the Karimi Red Sea trade, Hormuz, Calicut,
  Gujarati cloth, the Hansa's furs, wax, grain and salt, English and
  Castilian wool to Bruges...
- **Earning: merchants + tolls.** The route owner buys at the source price,
  pays transport (2% a sea step, 4% a land step) and tolls, and sells at
  the destination. Owners of market towns passed through collect tolls
  (normal 4%, high 10% of the goods' value).
- **Capacity**: each country has merchant capacity (40 + 30 per market town
  owned + market halls, ports, caravanserais, roads); a route uses
  units × base price × steps / 10. Each market link also carries a limited
  value a year (land 1,500, sea 3,000, raised by ports, roads, market halls
  and the new Caravanserai); overloaded links squeeze every route on them.
  War and pirates will cut links later.
- **Control**: embargo a country (its merchants can't trade in or pass
  your market towns) or close your markets to all foreigners.
- The old neighbour exchange stays as small-scale local trade.
- **AI**: a twelfth of computer countries each month open the most
  profitable route into their home market (≤ 5 markets long, ≤ 8 routes);
  routes losing money 6 months running are dropped.
- Markets map mode draws routes (gold = yours), widths by value.

### Diplomacy & war
- Opinions (-100 to +100), trust (0 to 100), relation slots (scaled by
  Diplomacy skill & Chancellery), Aggressive Expansion decay and punitive
  coalitions (forming at 50+ AE across 4+ outraged independent realms).
- Treaties: alliances, guarantees, non-aggression pacts, military access,
  truces (5–15 years scaled by peace cost), royal marriages and subjects.
- Casus belli (Reconquest, Claim, Holy War, Subjugation, Tribute, Coalition,
  Succession, No-CB), call-to-arms evaluations, war score (-100% to +100%
  from battles up to ±40%, province/capital occupation, ±25% ticking war
  goal), and multi-demand peace treaties (province cession, core return,
  war reparations, indemnities, vassalization, annul treaties, release
  nations).
- Multi-day alternating Fire & Shock battles with commander Martial rolls
  (`GameRandom`), terrain/river penalties, cavalry flanking, shattered
  retreat/stackwipe, unfortified province occupation, and wartime/diplomatic AI.

- **War AI** (`Systems/DiplomacyAISystem.swift`): idle wartime armies march
  to the nearest target by marching time (war goal first, then unoccupied
  enemy land, then their own occupied land), found in one path search;
  armies standing on enemy land they occupy, or on their own occupied land
  they are freeing, hold position. The stalemate white peace (48 months
  under 15% war score) counts months from 30 May 1453 at the earliest, so
  the wars already under way in 1453 do not end on the first monthly tick.
- **Army AI in peacetime** (`ArmySystem.runAI`): idle stacks standing in
  the same province merge, and new standing regiments join the army
  already in the capital instead of forming a new one.

### Sieges & forts (Phase 8)
- **Forts & Zone of Control** (`Systems/SiegeSystem.swift`): fort levels
  1–5 hold 1,000 garrison per level, recover garrison monthly when
  unbesieged, and project hostile Zone of Control into adjacent provinces
  so enemy armies cannot march past a fort without besieging it.
- **Sieges & storm assaults**: a siege needs at least 1,000 besiegers per
  fort level and advances in 30-day phases, rolling `GameRandom` modified
  by artillery, commander Martial, fort level, blockade and breaches
  (Supplies Holding, Food/Water Shortage, Defender Desertion, Disease
  Outbreak, Wall Breach, Surrender). Once breached, the besieger may order
  a costly **Storm Assault**; Phase 9 makes assaults playable.

### Save, load & first playable game (Phase 8)
- **Deterministic saves** (`Core/SaveGame.swift`): versioned JSON snapshots
  of the mutable `World`, date, tick count and exact `GameRandom` state.
- **Local storage & autosave**: named saves, Quick Save and one rotating
  autosave file, frequency monthly / 3 months / 6 months / yearly / never.
- **First playable UI**: nation picker over all 266 countries plus featured
  1453 powers, New Game / Load / Save / Switch Country menu, alerts row,
  10-year headless balance test.

### Speed (Phase 8.5 step 3e)
- Daily and monthly systems build per-country and per-province lookups
  once per call instead of scanning every province or army repeatedly.
  The `FingerprintTests` checksum (printed by the by-hand "profile" CI job)
  proved these give exactly the same world as before over two game years;
  the release tick went from about 5.7 to 3.9 ms per day on CI. The
  three AI changes above (one path search, merging, recruiting into the
  capital army) change the game and bring it to about 3.1 ms per day.

### Battles & tactical assaults (Phase 9)
- **Trigger & choice modal** (`Core/GameSession.swift`): when a human player's army meets a hostile army in the same province, or the player orders a **Storm Assault** on a breached fort, the campaign pauses and opens a choice modal (**Lead Battle in Person** or **Auto-Resolve** via `BattleSystem`). AI-vs-AI clashes remain auto-resolved.
- **Deterministic core** (`Packages/GezCore/Sources/GezCore/Battle/`): all battle and assault rules run in pure Swift using struct-of-arrays (`BattleUnitTable`) and `GameRandom` on a fixed **10 Hz** tick (`dt = 0.1 s`, speeds **Pause**, **0.5x**, **1x**, **2x**). Godot (`BattleView.gd`) only renders state and dispatches orders via `GezGodotBridge`. Angles and hill shapes use `Core/DetMath.swift` (atan2, sin, cos from +, −, ×, ÷ and √ only) instead of each platform's maths library, so the same orders give the same battle on Mac, Windows and Linux; `testBattleChecksumIsPrintedForCrossPlatformComparison` prints a `BATTLE_CHECKSUM` that must match in the three CI logs. When two of the player's battles start on the same day, both wait and are offered the choice in turn. **Pace** (owner, session 7): a battle led in person lasts about 2–4 minutes at 1x, so `BattleEngine.pace = 0.125` multiplies casualties per hit and melee fatigue, and ammunition is divided by it (archers and guns keep their share); wall damage is not scaled. `testBattleLastsMinutesNotSeconds` keeps a ~9,000-man battle between 1 and 7 minutes.
- **Battlefield generation** (`Battle/BattlefieldGenerator.swift`): deterministic `1200 × 800` arena generated from the province's real terrain, elevation contour hills, forest patches, and river border crossings (with fords), plus a pre-battle deployment zone per side (skipped when ambushed crossing a river).
- **Real-time orders, formations & stances** (`Battle/BattleCombat.swift`): click/tap or box selection, move, attack target, draw-path, drag-frontline, and retreat orders. Six formations scale movement and combat stats: **Line** (`1.0×`), **Column** (`1.35×` speed, `0.75×` attack, `0.78×` defence, `0.78×` march fatigue), **Wedge** (`1.14×` speed, `1.32×` attack, `0.90×` defence), **Square** (`0.36×` speed, `1.15×` defence, `0.45×` cavalry damage taken, `1.45×` artillery damage taken, `0.35×` flank morale penalty), **Wagon-Laager** (`0.18×` / `0.25×` speed, `1.45×` defence, `1.22×` ranged attack, `0.62×` ranged incoming, `0.40×` cavalry damage taken, `0.30×` flank morale penalty), and **Skirmish** (`1.20×` speed, `1.12×` ranged attack, `0.74×` ranged incoming, `0.70×` artillery damage taken). Five stances: **Hold**, **Advance**, **Charge** (`1.25×` engagement speed, `1.85×` march fatigue), **Volley / Hold Fire**, and **Retreat**.
- **Range, fatigue, flanking & morale**: base weapon ranges are **420** (artillery), **250** (longbowmen), **215** (archers), **190** (horse archers), **170** (handgunners), and **165** (war wagons), with limited ammunition. Marching accumulates fatigue (`0.018 * marchFatigueMultiplier * stanceMult * dt`) and melee adds `0.032 * dt`, reducing speed/combat effectiveness down to `0.60×–0.62×`. Flanking and rear hits amplify casualties and morale loss; units rout at morale `<= 0.15` and may rally above `0.38 × maxMorale`. Enemy AI (`BattleAI.swift`) deploys, holds favorable terrain early, flanks on wings, storms or defends forts, and retreats when heavily beaten.
- **Playable siege assaults** (`Battle/BattlefieldGenerator.swift`, `BattleCombat.swift`): fort layout scales with `fortLevel` (`1...6`) at curtain `x = 760` (`wallLeft = 740`, `wallRight = 784`): 4 towers (`340 + 170×lvl` HP), 2 walls (`260 + 140×lvl` HP, north wall `1.15×` at `lvl >= 4`), central gate (`180 + 110×lvl` HP), and inner keep (`x = 1050`, `520 + 200×lvl` HP, win capture zone `x = 965...1130`), with existing siege breaches opening the south wall and defenders on walls gaining `14 + 4×lvl` elevation bonus. Artillery bombards structures, infantry with **Ladders** scales walls at `0.40×` speed, infantry with a **Ram** breaches gates, and unequipped infantry funnels toward breaches to seize the keep.
- **Campaign write-back & result panel** (`Battle/BattleWriteBack.swift`): after victory or rout, exact surviving regiment headcounts and morale are written back in sorted `ArmyID` order (preserving reduced levy headcounts so disbanding returns only survivors to home province pops), war score uses the shared `BattleSystem.applyBattleWarScore` formula, stackwiped/beaten armies retreat or clean up, assault breaches and garrison strength persist, won assaults call `SiegeSystem.captureFort`, and commander fates roll via `GameRandom` (`45%`/`30%`/`25%` capture/kill/wound on stackwipe; `8%`/`8%`/`20%` on heavy defeat `lossRatio > 0.45`; `4%`/`12%` kill/wound on pyrrhic victory `lossRatio > 0.40`).

### People (pops)
- Every province's people are split into groups by **culture** (187, in
  families), **religion** (25, in six families), optional **sect** (Sunni
  schools of law, Hindu traditions) and **social class** (nobles, clergy,
  burghers, peasants, slaves).
- Provinces, states and countries show their mix as percentages.
- Sufi orders are present per province with a strength (the Safaviyya in
  Ardabil will matter politically).
- Population comes from 1453 estimates per region (202 million in total),
  spread over provinces by development and size.
- Pops feed the estates (Phase 5). Later: conversion, assimilation,
  migration, plague, unrest by unhappy groups.

### Characters (Phase 4, owner's choices)
- **Real people of 1453**: rulers, heirs, spouses, children and key figures
  (`data/characters/people_1453.txt` for rulers and courts: Mehmed II, Hunyadi,
  Skanderbeg, Vlad Dracula, Cosimo de' Medici, Zara Yaqob, Bahlul Lodi,
  Rana Kumbha...). Personal unions: one person can rule several countries
  (Ladislaus V: Hungary, Austria, Bohemia; Christian I: Denmark, Norway).
- **Gaps** (owner's rule): a country with no one recorded gets an invented
  ruler and an invented sibling heir; empty council seats get invented
  courtiers ("Isa of Silistra"). Invented people are flagged in the game.
  `tools/characters/chargen.py` builds `characters1453.json`.
- **CK-style traits and skills**: diplomacy, martial, stewardship,
  intrigue, learning (0–20); 28 traits (`traits.txt`) change skills and
  opinion (shared +10, opposite −15, family +20, faith −5/−20).
- **Life**: monthly deaths (adult risk roughly doubles every ten years;
  childhood is dangerous; sickly ×2), births to married women 16–42,
  children named from culture lists (often after a grandparent), inheriting
  a parent's trait half the time.
- **Succession laws** (`succession.txt`): primogeniture (sons, brothers,
  nephews, daughters, nearest of the dynasty), salic (France, Burgundy,
  Anjou, Lorraine: never women), seniority (steppe hordes, tribes),
  elective (republics, theocracies, Hungary, Bohemia, the Mamluks: ablest
  courtier). No heir at all: a relative is found or invented.
- **Council**: chancellor, marshal, steward, spymaster, court chaplain.
  Now: ruler stewardship ±1.5% tax per point from 5, steward ±1%
  (−15%…+25%); ruler learning/8 + chaplain learning/4 learning a year.
  Chancellor, marshal and spymaster matter from Phases 6–7.
- **Marriages**: you propose for unmarried members of your ruling family;
  refused for wrong age (<15 or >25 years apart), different faith family,
  or if a ruler/heir of a realm 2.5× bigger. Muslim men up to four wives.
  The wife joins her husband's court unless she rules. AI marries off its
  families each January (best realm first, else a local noble).
- **Whole real families** (owner: "fully like CK3"): parents (dead ones as
  ancestors), brothers, sisters, children and bastards are recorded where
  history knows them (`people_2_west.txt` … `people_5_south.txt`, ~560
  living real people and ~80 ancestors). Only gaps are invented.
- **Great vassals** (owner chose "real landed nobles"): real lords hold
  provinces for their liege (Hunyadi: Temesvár, Szörény, Szeben; Rožmberk:
  Budějovice; Olelko: Kiev; Ottoman march lords; Georgian princes...),
  about 75 provinces in all.
  - A vassal keeps 40% of his provinces' tax as private gold; the crown
    gets the rest (shown in the budget as "Kept by vassals").
  - Opinion of the liege: personal opinion of the ruler + 10, +15 same
    house, ± lasting favour (fades 1 a month), and −30 at the highest noble
    tax (+30 at none).
  - Below 0: discontent. Below −25: refuses all taxes. Below −50 with
    intrigue 8+: plots; 1% a month to strike. Success 30% ± 5% per point of
    intrigue over the spymaster's, +5% per 100 gold in bribes (5–60%); the
    ruler dies. If caught, the plotter loses all land.
  - Land passes to lawful sons (and their sons), then brothers and nephews,
    then daughters (not under Salic law), then bastard sons, else back to
    the crown. A vassal who becomes ruler merges his land into the crown.
  - The player grants crown provinces to courtiers (+40 favour) and can
    revoke them (−80 for the holder, −20 for every other vassal).
  - Vassal families marry local nobles each January so lines go on.
  - Open revolt with armies comes with Phase 6 (armies).
- **Chronicle**: inheritances, grants, refusals and plots are logged and
  shown in the Court window.

### Government, laws and estates (Phase 5, owner's choices)
Data in `data/government/` → `tools/government/govgen.py` →
`government1453.json`; code in `Government/Government.swift` and
`Systems/GovernmentSystem.swift`; Government window in the top bar.
- **Laws (EU5-style law areas)**: 11 areas: succession, crown authority,
  taxation, army, religious policy, trade, justice, peasants and land,
  towns, learning, coinage. Each has 2–4 options with trade-offs
  (`laws.txt`). Changing one costs a month's income and takes 6 months;
  only one change per area at a time. Changing succession costs 1
  stability. Some options need a government type (no primogeniture in a
  republic). Sound money forbids debasing.
- **Estates (core + regional)**: nobles, clergy, burghers and peasants
  everywhere; Janissaries (Ottomans), Mamluk emirs (Mamluks), Rajputs
  (Hindu nobles of Rajput cultures), Tribes (tribal cultures in tribal,
  steppe and listed Muslim realms) and Dhimmi (non-Muslims in Muslim
  realms, which they take from the other estates).
- **Power (from pops)**: raw power = thousands of people × weight (nobles
  30, clergy 25, Rajputs 30, burghers 5, tribes 3, dhimmi 0.6, peasants
  0.25) × (0.5 + contentment); Janissaries 12% and Mamluks 35% of the pop
  total; × (1 + power changes). The crown has its own share (monarchy 45%
  of the estates' total, theocracy 40, horde 35, republic 30, tribal 20,
  × crown-power changes). Shares add to 100%.
- **Loyalty** 0–100 heads 10% a month toward: 50 + laws and privileges +
  (contentment − 50%) × 40 + 3 per stability − 25 × power share − 20 per
  tax level above normal on their class − grudges. Loyal (60+) estates
  give bonuses, disloyal (<30) ones penalties scaled by their power.
  A disloyal (<20) estate with 35%+ power has a 5% monthly chance to
  seize its strongest missing privilege (−1 stability).
- **Privileges** (`privileges.txt`, 23): loyalty and power for the estate,
  plus effects; some pay or cost money once. Revoking: −1 stability and a
  grudge of 2× their loyalty, fading 3% a month.
- **Stability** −3…+3: each point ±3% tax, ±2 contentment, ±0.15 reform
  progress. Raising costs 2 months' income (min 25), +50% per point above
  0. Falls: ruler dies without an adult heir (−1), succession law change
  (−1), revoked privilege (−1), estate seizure (−1), bankruptcy (−2).
- **Reforms (a tree per government)**: 4 tiers costing 0/60/120/200
  progress; progress 0.4 a month + stability + laws. Some reforms change
  the government (tribal → kingdom/emirate, horde → settled khanate,
  theocracy → secular principality, republic → hereditary signore); the
  new type starts again at tier 1 and laws it does not allow fall back.
- **Effects reach**: tax (overall and per class), contentment by class and
  other faiths, merchant profit, vassal tax share and opinion, loan
  interest, building costs, learning, inflation. Manpower, levy size, army
  quality and fort defence are stored for Phase 6.
- **AI**: takes reforms (keeping its government unless tribal), raises
  stability below +1 when cheap, grants a privilege each January to a
  strong estate below 35 loyalty. AI does not change laws yet.
- Religions: see `Packages/GezCore/Sources/GezCore/Faith/Religion.swift`.

### Armies and logistics (Phase 6, owner's choices)
Data in `data/military/` → `tools/military/milgen.py` →
`military1453.json`; models in `Military/Military.swift`.
- **Three regiment origins**:
  - **Levies**: raised fast from a province's peasant, noble and tribal
    pops, shrinking the province's workforce while under arms and returning
    surviving soldiers to the pops when disbanded; casualties permanently
    reduce the pop.
  - **Standing professionals**: recruited from the national manpower pool
    (fed by population, barracks and government modifiers) for ducats plus
    market goods (`weapons`, `horses`, `gunpowder`, `cannons`, `camels`,
    `elephants`, `wood`) demanded from the recruiting province's market.
  - **Mercenaries**: hired for coin alone without using national manpower
    or local pops (higher recruitment cost and monthly upkeep).
- **15 unit types** (`data/military/units.txt`):
  - **5 core units** available everywhere: Footmen (`infantry`), Horsemen
    (`cavalry`), Archers (`archers`), Handgunners (`handgunners`) and
    Bombards (`artillery`, 500 men, slow pace 0.70, siege +2).
  - **10 historical 1453 regional units** unlocked by estate, government,
    culture, region or tag: `janissaries` (Janissaries estate),
    `mamluk_cavalry` (Mamluks estate), `rajput_cavalry` (Rajputs estate),
    `war_elephants` (Indian regions), `horse_archers` (steppe hordes and
    Tribes estate), `camel_riders` (Arab, Berber, Egyptian and Horn of
    Africa cultures), `gendarmes` (France, Burgundy, Provence, Lorraine,
    Brittany), `longbowmen` (England and Wales), `swiss_pikemen` (Swiss)
    and `war_wagons` (Hussite Bohemia and Jan Jiskra).
- **Starting armies on 30 May 1453** (`data/military/armies_1453.txt`):
  only historical standing forces and active campaign hosts start on the
  map (39 armies, 235 regiments, 225,000 troops — Mehmed II's victorious
  host at Constantinople with Janissaries and bombards, France's Compagnies
  d'Ordonnance under Dunois and Jean Bureau, Talbot in Gascony, Cairo's
  Royal Mamluks, Hunyadi's Banderium, Poděbrady's war wagons, Skanderbeg,
  Uzun Hasan, Jahan Shah, Bahlul Lodi, Kapilendra Deva, Rana Kumbha,
  Vijayanagara, Zara Yaqob...), while seasonal levies stay home at the
  plough until raised.
- **Commanders**: rulers, heirs, marshals, great vassals and courtiers can
  lead an army; their Martial skill speeds marches and strengthens combat.
- **Movement, supply & vassal revolts** (`Systems/ArmySystem.swift`):
  daily province-to-province marches scaled by real distance, terrain,
  river crossings (+35%), Paved Roads (−8% per level), commander Martial
  skill (+1.5% per point) and slowest unit speed; province supply limit
  from population, staple food output, terrain, ports and forts with
  monthly starvation/disease attrition (2–15%) and 10% monthly
  reinforcement in supplied friendly land; deeply disloyal (`opinion < −60`)
  or defiantly revoked great vassals raise their domain levies in open
  revolt.

### Navies and sea power

Pure-Swift naval simulation in `Packages/GezCore/Sources/GezCore/Navy/` and `Systems/Navy*.swift`, using struct-of-arrays (`FleetTable`, `ShipTable`) and deterministic `GameRandom`:

- **Ship classes (`data/navy/ships.txt`, `tools/navy/navgen.py` -> `navy1453.json`)**:
  - **4 core classes**: `cog` (transport, 1 regiment / 1,000 men, 90 hull, 2 cannons, 80 crew, 6 mo, 15d), `galley` (oared, +50% combat & +25% speed in inland seas: Mediterranean, Black Sea, Baltic, Red Sea; 80 hull, 4 cannons, 150 crew, 6 mo, 18d), `carrack` (heavy warship, 220 hull, 24 cannons, 250 crew, 12 mo, 50d), `light_ship` (`Caravel`, 100 hull, 8 cannons, 100 crew, 8 mo, 24d).
  - **4 regional ships**: `venetian_great_galley` (`VEN` / Venetian, 125 hull, 10 cannons), `ottoman_galley` (`TUR` / Turkish, 85 hull, 5 cannons, 5 mo), `dhow` (Indian Ocean / Arabian / Persian light ship), `ghurab` (Indian Ocean / Arabian heavy warship, 165 hull, 14 cannons).
- **Docks, shipbuilding & sailors (`Systems/NavySystem.swift`)**:
  - **Sailor pool**: `0.8%` of coastal peasant + burgher pops plus `250` per Shipyard / Docks level; refills from `0` to max over `60` months; monthly fleet upkeep scaled by `0.55`.
  - **Shipbuilding**: built only in un-occupied owned coastal provinces with Shipyard / Docks (1 concurrent ship per Docks level); draws ducats, national sailors (`maxCrew`), and market goods (`wood`, `naval_supplies`, `linen`/`wool_cloth`/`cotton_cloth`, `cannons`).
  - **Starting fleets on 30 May 1453** (`data/navy/fleets_1453.txt`): 28 historical squadrons (230 ships) across Ottomans (`hamza_bey`), Venice (`loredan_alvise`), Genoa, Aragon, Naples (`vilamari`), Portugal (`henry_nav`), Castile (`enriquez`), Hansa & Baltic, England, France (`bueil`), Rhodes, Mamluks, North Africa and the Indian Ocean.
- **Movement, supply & fleet AI (`Systems/NavyMovement.swift`, `Systems/NavyAI.swift`)**:
  - Daily sea-zone movement sped up by admiral Martial and inland galley speed (`1.25x`); open-sea attrition past naval supply range; friendly port repairs (`+15` hull / month) and crew reinforcement (`25%` maxCrew / month).
  - Wartime AI hunts weaker enemy fleets and blockades enemy ports; peacetime AI protects own coasts/trade and repairs in port.
- **Auto-resolved naval battles, blockades & straits (`Systems/NavyBattleSystem.swift`)**:
  - Multi-day auto-resolved engagements (Days 1–2 cannon phase, Day 3+ boarding phase) with `GameRandom` + admiral Martial dice rolls, `1.50x` inland galley effectiveness, `18%` capture chance when ships are disabled, retreated survivors heading to friendly port, and BattleSystem war score contribution.
  - **Blockades**: hostile fleets at sea remove the `-2` coastal-fort siege penalty, cut blockaded markets' sea-trade capacity by up to `75%`, and tick war score.
  - **Straits**: hostile fleets standing in a strait sea zone block enemy armies from crossing unless that army's side controls both shores.
- **Naval transport & amphibious landings (`Systems/NavyTransportSystem.swift`)**:
  - Armies embark onto friendly/allied Cogs in port (`1` transport ship per `1,000` men), sail aboard the fleet, disembark onto accessible or hostile coastal shores (`-2` amphibious combat penalty for recent landings), and are routed overseas by military AI when no same-landmass war target exists.

### Religion and culture (Phase 11, owner's choices)
Pure-Swift faith and culture systems in `Packages/GezCore/Sources/GezCore/Faith/` and `Systems/{FaithSystem,MovementSystem,CultureSystem}.swift`, using struct-of-arrays (`ProvinceTable` conversion/assimilation progress, `religiousUnrest`, `devastation`, `famine`, `lastNetMigration`; `CountryTable.prestige`, `primaryCulture`, `acceptedCultures`) and deterministic `GameRandom`:

- **Conversion & missionaries (`FaithSystem.swift`)**:
  - Monthly pop conversion fraction is `(passive + missionary) * clergyFactor * templeFactor * familyFactor`, capped at `0.25/month`, where `basePassiveConversionRate = 0.0005` (`0.05%/mo`) and `missionaryConversionBonus = 0.012` (`1.20%/mo`, costing `0.50` ducats/mo).
  - Multipliers: **Faith law** (`orthodoxy` passive `1.6x` / missionary `1.25x`; `tolerance` `0.6x` / `0.9x`; `open` `0.2x` / `0.5x`), **Clergy loyalty** `0.5 + loyalty/100` (`0.5x` to `1.5x`), **Temples** `+35%` per level (`templeConversionBonusPerLevel = 0.35`), and **same religion family** `1.25x` vs `0.85x` across families.
  - **Blocks & slowdowns**: Muslim owners with non-Muslim pops are completely blocked by the Dhimmi `millet` privilege and slowed (`0.5x`/`0.55x` passive, `0.7x`/`0.75x` missionary) by `own_courts` / `lower_jizya`; Catholic ↔ Hussite conversion is blocked while `hussiteCompactsActive` holds.
  - Missionary cap: `1` base slot, `+1` at `≥ 180` total development, `+1` under `orthodoxy` law.
- **Religious unrest (`FaithSystem.swift`)**: stored as `0...100` per province (`religiousUnrest`) for Phase 12 rebels, converging at `0.25/month` toward a target driven by non-state pop share, `orthodoxy`/`tolerance`/`open` law modifiers, Dhimmi privilege relief, and recent conquest/conversion.
- **Faiths (Phase 20.7, owner's choice: granular)**: besides the 1453 set,
  Mahayana Buddhist (Dharmic family), Confucian, Daoist and Shinto (a new
  East Asian family), and the old traditions split by region (Pagan family):
  West African, Bantu, East African (Waaqeffanna of the Oromo, Sidama, Kafa),
  Siberian shamanism, Austronesian and (mainland Southeast Asian) Highland
  traditions. Generic "folk" stays for Baltic, Uralic, Caucasian and Indian
  hill peoples. New cases are appended to `Religion` so older ones keep their
  place (history stores a religion's position). The Python generators share
  one list, `tools/faiths.py`.
- **Holy sites (`data/faith/holy_sites.txt` -> `tools/faith/faithgen.py` -> `faith1453.json`)**: 43 sacred sites (Rome, Konstantiniyye, Jerusalem, Mecca, Medina, Najaf/Kufa, Karbala/Hillah, Benares/Varanasi, Bodh Gaya, Aksum, etc.). Each unoccupied held site sacred to the state religion grants `+0.05/month` (`+0.6/yr`) prestige (decay `0.005/month`), `+3%` Clergy target loyalty (capped at `+12%`), and `-5%` stability-raising cost (capped at `-25%`).
- **Historical movements (`MovementSystem.swift`)**:
  - **Bohemia (1453+)**: Utraquist / Taborite question (`resolveHussiteQuestion`: uphold Basel Compacts, Taborite revival breaking the Compacts and adopting Hussite, or submit to Rome).
  - **Sufi orders & Safaviyya**: Sufi order influence grows across Muslim lands; Ardabil's Safaviyya advances through `growing -> militant (Qizilbash) -> triumphant (Safavid Twelver state)` from the late 15th/early 16th century via condition + date window + `GameRandom`.
  - **Reformation (`.protestant`, `.reformed`)**: Never triggers before `1500` (`minReformationYear = 1500`); Centres of Reformation appear probabilistically in the ~1517 window (and by ~1530 in Catholic realms with unsatisfied/low-Clergy-loyalty conditions) and spread to home provinces, adjacent neighbours, and trade-route partners.
- **Accepted cultures & assimilation (`CultureSystem.swift`)**:
  - Government rank (`Duchy` `<45` dev = `1` slot, `Kingdom` `45...124` dev = `2` slots, `Empire` `≥125` dev = `3` slots; subjects capped at `Duchy`) plus `accepted_cultures` modifiers from `faith`/`crown` laws determine accepted-culture slots.
  - Non-accepted cultures incur tax (`0.90` same family / `0.80` foreign), manpower (`0.80` / `0.50`), and pop satisfaction (`-0.04` / `-0.09`) penalties; revoking acceptance inflicts `-0.08` satisfaction on that culture.
  - **Slow assimilation**: up to `0.0025/month` (capped `0.05`) when state and province religions match, pop satisfaction is `≥ 0.55`, and adjacent provinces or the province itself holds the target culture.
- **Devastation, famine & pop-conserving migration (`CultureSystem.swift`)**: War (`siegeDevastationGain = 0.08`, `battleDevastationGain = 0.05`, peacetime decay `0.025/mo`), heavy religious persecution, and staple-food shortfall push pops to relocate to neighbouring provinces and along active trade-route markets (`maxMonthlyMigrationRate = 0.12/mo`), conserving total world population bit-for-bit.

### Plague, famine and rebellion (Phase 12, owner's choices)
Written by Claude (session 10). State lives in `world.calamity`
(`Calamity/Calamity.swift`) and `world.unrest` (`Unrest/Unrest.swift`), both
saved; all three systems draw their dice from the calamities' own
`GameRandom` stream (split off the game's stream on the first month and
saved), so plague rolls do not reshuffle every other system's luck.

- **Diseases (`Systems/PlagueSystem.swift`, monthly)**: Plague, Camp fever
  (typhus) and Smallpox. An outbreak in a province runs a fixed course
  (9 / 6 / 7 months, slow start, peak in the middle) and strikes a share of
  the people: base 30% / 20% / 35% × crowding (0.35 at development 1 to
  1.25 at 10) × the share not immune × dice (0.6–1.4), at most 60%. Of the
  struck, 35% / 12% / 8% die, times class: nobles 0.5, clergy 0.85,
  burghers 0.9, peasants 1.0, slaves 1.25. Soldiers standing there die 1.5×
  as fast (never the last man), garrisons too.
  - **Where it starts**: plague 0.04% and smallpox 0.02% a month × dev/7 in
    crowded provinces (development 7+, or 5+ on the sea); camp fever 4% a
    month in a besieged province, 2% where 15,000+ soldiers camp, 0.4% in
    a famine above 40%.
  - **How it spreads** (each month, chance = min(cap, k × share struck)):
    to each neighbour (k 3, cap 12%, × 0.5–1.2 by the neighbour's
    development; camp fever half), along running trade routes from market
    town to market town (k 4, cap 20%), from port to port on the same sea
    (k 3, cap 12%, +25% per Port level), and with armies (an army that
    stood in a struck province carries it for 3 months: 50% a month to
    infect where it stands).
  - **Immunity**: after an outbreak the province counts as 75% immune; this
    fades 0.3% / 1% / 0.15% a month. A province can only be struck while at
    least 45% are not immune, so plague returns about every 9 years at the
    soonest and smallpox once a generation.
  - **Port Quarantine** (coastal provinces; 0.4 + 0.08 × development ducats
    a month): only 20% of sea-borne spread gets in or out; −15% tax there
    and the market's sea links carry half. **Cordon** (0.6 + 0.06 × dev a
    month): only 25% of land spread, nobody migrates in or out; −10% tax
    and marches through take 50% longer. The AI quarantines good ports
    (dev 6+) while plague is on their sea and cordons up to three struck
    provinces, when it has 40+ ducats and a monthly surplus.
  - Plague or smallpox in a capital can kill courtiers and rulers (chance
    0.12 × share struck a month, double from age 50).
  - People flee struck provinces (existing migration) unless cordoned.
  - Balance prototype: `tools/calamity/plague_prototype.py` (about 0.1% of
    the world dies of plague and smallpox in an average year, in local and
    regional waves; in the full game camp fever, armies and trade routes
    add to it. Read the `CALAMITY` line in the CI log after any change).
- **Harvests and famine (`Systems/FamineSystem.swift`, monthly)**: on
  1 August every region rolls its harvest (three dice: 1.0 on average,
  mostly ±0.10, limits 0.6–1.2) plus a small roll per state. A province's
  staple output is harvest × (1 − 8% for each harvest month, July to
  September, its levies stayed raised) × (1 − 50% × devastation) × 0.7 if
  besieged or occupied. Each market remembers the staple supply ÷ demand it
  is used to (a slow average, so desert markets that always import are not
  permanently starving); when supply falls below 90% of that, famine sets
  in (3 points per point of shortfall, worse where the local harvest
  failed, fading 15 points a month afterwards). Famine kills up to 0.2% of
  peasants a month (nobles 0.2×, clergy 0.4×, burghers 0.8×, slaves 1.3×),
  lowers contentment, raises unrest, breeds camp fever and feeds the
  existing migration.
- **Earthquakes (`Systems/QuakeSystem.swift`)**: 27 fault zones and 4 known
  earthquakes in `data/calamity/fault_zones.txt` →
  `tools/calamity/calamitygen.py` → `calamity1453.json` (provinces are
  stored by index: rerun after a map change). Each zone has a yearly chance
  (0.4%–4%; about one damaging quake somewhere every two years) and a
  strength. At the epicentre each building level falls with chance 45% ×
  strength, forts lose levels the same way (the last wall of a besieged
  fort stands), 3% × strength of the people die and devastation rises 25
  points × strength; neighbours feel half.
- **Unrest (`Systems/UnrestSystem.swift`)**: one number 0–100 per province
  that moves 30% of the way each month toward the sum of its causes:
  taxes (30 points per level above normal, weighted peasants 60% /
  burghers 20% / nobles 10% / clergy 10%; −12 per level below), religion
  (40% of Phase 11's religious unrest), foreign rule (14 for a foreign
  unaccepted culture, 6 for a kindred one, by share of people), disloyal
  estates (power × points below 30 loyalty × 1.2, at most 20), war damage
  (15 × devastation), famine (25 × famine), plague (up to 15), war
  weariness (0.25 per month at war, at most 12), stability and succession
  (4 per point below 0, −2 per point above; +5 child or no ruler, +2 no
  heir), unmet needs (30 per point of contentment below 60%); calmed by
  soldiers and forts (1.5 per 1,000 loyal soldiers + 1 per fort level, at
  most 12) and by recent settlements (fading 0.5 a month).
- **Rebel factions (`Systems/RebelSystem.swift`)**: one of each kind per
  country. Progress moves by (grievance − threshold) × rate a month (at
  most +2.5 / −3), slower when under 10% of the realm backs them, 0.3× in
  the quiet years after a rising, and less with soldiers among them.

  | Faction | Grievance | Threshold / rate | Who rises | Demand if they win |
  |---|---|---|---|---|
  | Peasant Rebels | taxes + famine + war damage + unmet needs + war weariness + plague | 10 / 0.20 | 3% of peasants | peasant tax capped at 50% for 5 years |
  | Religious Zealots | religious unrest of their faith's provinces | 26 / 0.08 | 4% of that faith | 40%+ of the realm: their faith becomes the state's; else no missionaries, less unrest, tolerant law |
  | Cultural Separatists | foreign rule + half the other grievances | 14 / 0.20 | 4% of that culture | their provinces go to a landless country with a core there, or of their culture, or a neighbour of their culture; else (or if over half the realm) their culture is accepted |
  | Estate Rebels | points below 30 loyalty × (0.5 + 2 × power) | 0 / 0.10 | 25% of nobles + 1.5% of peasants | the strongest privilege they lack (or 3 months' income) |
  | Pretender | −stability × 8, child ruler +10, no heir +4, his skill | 12 / 0.12 | 2% of peasants and nobles | the throne (a real adult man of the ruler's house; never invented) |

  At 100% they raise a real army (1,500–30,000 men, taken from those pops
  in their four angriest provinces like levies; survivors go home
  afterwards). Each month a crown army on their province fights them
  (same strength formula as vassal revolts). Unbeaten for 12 months, or 6
  after routing a royal army, they enforce their demand (−1 stability).
  One rising at a time per country; afterwards 5 quiet years.
  - **Answers**: *Concede* (a milder version: 75% tax cap for 3 years,
    toleration, acceptance, the privilege, or buying off the pretender for
    6 months' income; −3 prestige, 3 quiet years), *Send troops* (the
    strongest free army marches there) and *Lower taxes* (−25% on
    peasants).
  - **AI**: at 70% it sets a raised peasant tax back to normal; at 85% it
    sends troops if its army is twice what would rise, otherwise concedes;
    against a risen faction the army AI marches and raises levies, and it
    concedes after 3 months if it has under 60% of their numbers.
- **Screens (`godot/scripts/RebelsPanel.gd`, `MapCalamityLayer.gd`,
  `GezGodotCalamityBridge.swift`)**: Rebels button and window; Plague (P)
  and Unrest (L) map modes with markers; province People tab shows
  sickness, immunity, harvest, famine, Quarantine/Cordon buttons, unrest
  with every cause and rebel progress; alerts for plague, famine,
  earthquakes and rebels.

### Technology and institutions (Phase 13, owner's choices)
Three EU4-style technology tracks (**Administrative**, **Diplomatic**,
**Military**, levels **1–20**, starting in 1453 at levels **2–4**) plus four
historical institutions, all defined in plain-text tables in
`data/technology/` (`techgen.py` -> `technology1453.json`):
- **Starting levels in 1453**:
  - Wide spread **2–4** by region: Western/Italian/German/Anatolian-Balkan/Islamic
    core regions start at **3–4** (with specific 1453 leaders such as Venice,
    Florence, Genoa, Rome, Milan, Naples, Ottomans, Mamluks, Castile, Portugal,
    France, Burgundy, Austria, Timurids, Delhi, Gujarat, Bengal, etc. having
    country overrides up to 4 on their strengths); steppe nomads, Siberia, and
    remote tribal periphery start at **2**; government caps apply (`tribal` capped
    at level 2 except tribal hordes at level 3 MIL).
- **Monthly research & Focus**:
  - Per-track base **+0.50/mo**, matching ruler skill (**+0.25** per point:
    Stewardship/ADM, Diplomacy/DIP, Martial/MIL), matching council seat skill
    (**+0.20** per point: Steward/ADM, Chancellor/DIP, Marshal/MIL).
  - Shared learning pool: court Learning (`0.50 * CharacterSystem.learningPerYear`),
    unoccupied Colleges/Universities (`0.30 * level` sum), and capital market
    fulfillment of `paper` (`+0.60 * met`) and `books` (`+0.90 * met`), scaled
    by government education/learning laws and routed by **Focus**:
    - `balanced`: `1/3` to each track
    - `administrative` / `diplomatic` / `military`: `50%` to focus track,
      `25%` to each other track (AI chooses balanced or focuses behind/critical track,
      prioritising MIL during war).
  - Each embraced institution gives **+5% research speed** across all tracks.
- **Tech cost modifiers & advancement**:
  - Base cost per level: **600 points** (stepped per era).
  - **Neighbour bonus**: **−5%** cost per level a land/strait neighbour is ahead,
    capped at **−25%**.
  - **Ahead-of-time penalty**: **+10%** per year ahead of `target_year`, capped
    at **+200%**.
  - **Unembraced institution penalty**: **+1%** per year since each unembraced
    spawned institution appeared, capped at **+50%** per institution.
  - When `progress >= effectiveCost`, level advances automatically (excess carries over).
- **Track unlocks (1–20, EU4-style)**:
  - **Military**: progressive EU4 unit unlocks (26 unit types total across
    `data/military/units.txt`, keeping all 1453 starting regiments intact and
    gating only *new* recruitment), **Military Tactics** (`0.50` -> `2.20`),
    **Land Morale** bonuses (up to `+2.00`), and **Fort levels 2–5** (Lv 2 at
    MIL 4, Lv 3 at MIL 8, Lv 4 at MIL 12, Lv 5 at MIL 16; existing 1453 forts
    stay even if tech is lower).
  - **Diplomatic**: progressive EU4 ship unlocks (16 ship types total across
    `data/navy/ships.txt`, gating only *new* shipyard builds while keeping
    1453 ships), **Trade Range** expansion in market steps (`3` -> `50`),
    **Trade Efficiency** (up to `+38%`), and bonus **Diplomatic Relation** slots (up to `+2`).
  - **Administrative**: **Building Levels 4 and 5** unlocked at ADM 6 and ADM 12
    (never tearing down existing 1453 buildings), **Tax** and **Production Efficiency**
    (up to `+35%`), **Accepted Culture** slots (up to `+2`), **Reform Progress**
    (up to `+0.20`), and **Administrative Efficiency** from ADM 10+ (up to `+20%`,
    scaling peace-deal warscore cost downward).
- **Historical institutions (`data/technology/institutions.txt`)**:
  - **Renaissance** (1453): active across `Italy` at game start (Italian capitals start embraced).
  - **Printing Press** (1462): spawns on 1 Jan 1462 in `Mainz` (delayed from c. 1450 secrecy until the Sack of Mainz scattered printers).
  - **Global Trade** (1550): spawns dynamically in the highest-value coastal port market centre.
  - **Manufactories** (1600): spawns dynamically in the highest-industrialised workshop province.
  - Spread monthly via a dedicated `GameRandom` stream (`world.tech.rngState`): land/strait neighbours (halved across active war borders), active trade-route market centres, and literate `burghers`+`clergy` pop share × `books` supply × College/Bookmaker/Paper Mill buildings.
  - Countries with `>= 10%` of development reached (threshold `50%+` presence) can **Embrace** for **2 ducats per unreached dev** (min 20 ducats); AI embraces once >=35% of dev is reached and treasury covers 1.5x cost.
- **Screens (`godot/scripts/TechnologyPanel.gd`, `MapTechLayer.gd`, `GezGodotTechBridge.swift`)**:
  top-bar `Tech` button (`Tech X/Y/Z`) and Technology window (tracks, progress, gain sources, cost modifiers, next unlocks, Focus buttons, Institutions with Embrace controls), Institutions (`K`) map mode with origin markers, province People tab institution breakdown, tech & institution alerts, and headless snapshots after multi-year simulation (`godot_map_institutions.png`, `godot_technology_window.png`).

## Historical & Chronicle Events (Phase 14)

Condition-triggered narrative events with 2–4 player/AI choices (mission trees moved to a later phase, with conditions & effects kept reusable):

- **Data pipeline (`data/events/*.txt` → `tools/events/eventgen.py` → `events1453.json`)**:
  reproducible JSON generator validating every country tag, province name, character ID, trait key, estate, good/tech/institution key, condition, and effect (`Scenario1453.loadEvents()` indexes country-whitelisted vs global candidates on load).
- **Fixed reusable condition & effect vocabulary (`Packages/GezCore/Sources/GezCore/Events/Events.swift`, `EventSystem.swift`)**:
  - Conditions: `tag`, `not_tag`, `exists`, `not_exists`, `owns`, `not_owns`, `controls`, `province_owner`, `province_religion`, `at_war_with`, `at_war`, `religion`, `not_religion`, `religion_family`, `culture`, `culture_family`, `government`, `is_subject`, `is_vassal_of`, `adm_tech`, `dip_tech`, `mil_tech`, `institution_spawned`, `institution_embraced`, `institution_present`, `stability_min`/`max`, `treasury_min`/`max`, `is_coastal`, `has_flag`, `not_flag`, `global_flag`, `not_global_flag`, `ruler_alive`, `not_ruler_alive`, `character_alive`, `ruler_trait`, `ruler_skill_min`, `reformation_started`, `safaviyya_phase`, `year_min`/`max`; Phase 20.8 adds the `ruling_*` and formable words (`docs/RULING_SYSTEMS.md` §5).
  - Effects: `ducats`, `stability`, `prestige`, `estate_loyalty`, `unrest`, `pops_convert`, `add_claim`, `add_cb`, `spawn_units`, `set_flag`, `clear_flag`, `set_global_flag`, `clear_global_flag`, `add_modifier` (duration in months, applied in `GovernmentSystem`), `change_opinion`, `change_opinion_both`, `change_religion`, `accept_culture`, `manpower`, `sailors`, `tech_progress`, `kill_character`, `add_vassal_favour`, `province_dev`, `province_fort`, `institution_spread`, `spawn_reformation`, `advance_safaviyya`.
- **Monthly evaluation & own dice**:
  - Pre-filtered by country whitelist and `[date_from, date_to]` / `exact_date` with an `EventEvalContext` cache built once per month (`EventSystem.runMonthly`).
  - Uses dedicated saved RNG stream `world.events.rngState` (`world.beginEventRandom` / `endEventRandom`), never drawing from `Simulation.random`.
  - Exact-date events fire on the first monthly tick on or after `exact_date`; MTTH events use standard monthly probability $1 - 0.5^{1/(\text{mtth}\cdot\text{mult})}$ capped at `1.0`.
- **Player pop-up & AI choices**:
  - Player events enqueue in `world.events.pending` (`EventReport` alert pill `"Event: ..."`) and auto-pause `GameSession` unless `pauseOnEvents == false`.
  - AI picks weighted options asynchronously (`ai_weight` scaled by situation modifiers).
- **Historical & Chronicle events (70 total)**:
  - **66 historical events** across five handcrafted files (`01_iberia_west.txt`, `02_central_italy_nordic.txt`, `03_balkans_east_russia.txt`, `04_persia_india_africa.txt`): End of the Hundred Years' War, Peace of Lodi, Belgrade 1456 (+ Ottoman fallback), Ladislaus V 1457, Printing Press at Mainz, Skanderbeg, Trebizond 1461, Otranto 1480 (`Lecce`), Fall of Granada (war & conquered fallbacks), Columbus patron chain (`POR` → `CAS` → northern courts), Vasco da Gama at Calicut 1498, Safavid rise 1501 (`MovementSystem`), Babur at Kabul/Panipat, Luther's Ninety-Five Theses 1517 (`MovementSystem`), Diet of Worms, etc.
  - **4 chronicle event pop-ups** (`05_chronicle_events.txt`, triggered directly by systems): `chronicle_rebel_rising` (`RebelSystem`), `chronicle_vassal_plot_success` / `chronicle_vassal_plot_uncovered` (`VassalSystem`, suppressing duplicate death pop-up when poisoned), and `chronicle_ruler_death` (`CharacterSystem`).
- **Godot screens (`godot/scripts/EventPopup.gd`, `Main.gd`, `GezGodotEventBridge.swift`, `capture_snapshots.gd`)**:
  centered Event pop-up modal (category, date, title, wrapped narrative, optional `Locate` button, 2–4 option buttons with effect tooltips, `"Pause game on events"` toggle mirrored in Game Menu), collapsible `"Recent Events"` strip in the alerts area, and `godot_event_popup.png` snapshot.

## Ruling systems and formables (Phase 20.8)

Engine by Claude (PR #70); systems, formables and flavour by Gemini.
Full guide: `docs/RULING_SYSTEMS.md`. Order (owner, 26 Nov 2026): **HRE,
then Shogunate**, then Mandate of Heaven and tributary order, Sejm and
royal elections, kurultai, mandala rings.

- **Ruling systems** (`Rulings/`): each is a data file
  (`data/rulings/systems/<key>.txt` → `tools/rulings/rulinggen.py` →
  `rulings1453.json`) with a leader, members, named roles, system numbers
  with limits, per-country numbers, constants and role effects
  (modifiers for every holder of a role, optionally scaled by a system
  number), plus an optional Swift type implementing the `RulingSystem`
  hooks (`start`, `runMonthly`, `runYearly`, `rulerChanged`,
  `countryVanished`, `countryFormed`, `addEffects`).
- **Tick:** `RulingEngine.runMonthly` runs right before the government
  tick (members that lost all land leave, systems in data order, then
  formables); `runYearly` after the vassals; `rulerChanged` on every
  succession; role effects join the government effects on every refresh.
- **Own dice:** a saved ruling stream (`world.rulings.rngState`) split off
  `Simulation.random` without drawing from it.
- **Elections:** `RulingEngine.elect`: each voter backs its top-scored
  candidate (optional random bonus); most votes wins, ties to the higher
  total score, then candidate order.
- **Formables** (`FormableSystem`): a country is transformed in place —
  shown name, map colour, shield key (`countries.shield`), optionally
  government type (reform tree restarts) and reform options, extra event
  effects, and a Phase 21 mission tree key. Tag and country slot never
  change, so saves stay valid and events for the old tag still apply.
  Computer countries form an `ai = true` formable as soon as they can
  (one a month); players get the event pop-up once per formable
  ("Proclaim X" / "Not now"). A Chronicle entry ("nation formed") keeps
  the old name. Example: Spain (Castile or Aragon holding Toledo, Seville,
  Zaragoza, Valencia, Barcelona; `ai = false` until balanced).
- **Event words:** `ruling_*` conditions and effects, `formed`,
  `not_formed`, `is_formed`, `can_form`, `form_nation` (list in the guide).
- **Saves:** the whole `RulingState` (`SaveSnapshot.rulings`, optional):
  systems matched by key, so old saves load with the 1453 state.
- **Screens (owner's picks, 26 Nov 2026; Gemini builds, Claude checks the
  screenshots):**
  - **HRE: "Imperial Diet" window (mock-up A)**, its own window from a
    left-column medallion: the emperor's shield, name, realm and years;
    an Imperial Authority bar (0–100); the seven electors' shields in a
    row, each with the tag it leans to for the next election; the
    Reichstag reforms as a ladder of plates (passed = green, next = with
    its cost, later ones faded); a footer line with member and free-city
    counts and the player's favour.
  - **Formables: "Crowns to claim" list (mock-up A, built PR #97,
    `FormablesPanel.gd`, medallion `crowns`, `getFormablesData` /
    `proclaimFormable`)**, a new left-column medallion shown to everyone
    that glows when a crown can be proclaimed; one card per open formable
    (shield, name, "4 of 5 provinces held"), a two-column checklist of
    requirements (check icons, from `FormableSystem.requirements`), and a
    Proclaim button (faded until every requirement is met). Far-off crowns
    show only the count. The bridge also gives `getCountryShieldKey`.
- **Ruling-system screens (owner's picks, 29 Nov 2026; built and verified
  on CI in PRs #95, #97, #100, #101, #102, #104, #106).** All five follow
  the Imperial Diet window (`ImperialDietPanel.gd`): one script per window
  plus shared `RulingMeterBar.gd` for ticked 0–100 bars, a `PanelContainer`
  with red `GezStyle.title` banner + `close_button`, `"Card"` sections with
  `"Heading"` labels, `"Warning"` strip at the bottom, Phase 20 Theme only
  (no colour or stylebox overrides except the bar fills and seat/ring
  colours named below). One bridge call per window returning a dictionary
  (`get<Name>Data`), polled like the Diet (rebuild only when its signature
  changes). Shields come from `getCountryShieldKey`. CI screenshots:
  `godot_crowns.png` (`CAS`), `godot_bakufu.png` (`ASH`),
  `godot_tributary_court.png` (`MNG`), `godot_sejm.png` (`POL`),
  `godot_kurultai.png` (`NYU`), `godot_mandala.png` (`AYU`).
  - **Shared rules.**
    - *Medallions:* each window gets its own left-column medallion
      (keys below; pictures listed in `docs/ART_PROMPTS.md`, "Ruling-system
      medallions"). A system's medallion shows only while the player's
      country is a member of that system (leader or any role), so the
      column does not overflow; the Imperial Diet keeps its medallion for
      everyone (it already has an "Outside the Empire" footer). The
      "Crowns to claim" medallion shows for everyone and glows when a
      crown can be proclaimed.
    - *Meter bars:* a `ProgressBar` 0–100 with thin tick marks at the
      system's thresholds (a dark red tick for the danger line, a gold
      tick for the good line) and a caption row under it naming both
      ends ("Sengoku below 25 · Tenka Tōitsu at 60"). The header row
      shows "value / 100 (±x.xx / mo)".
    - *Warning strip:* the last line of each window is a dark red strip
      with gold text (the `"Warning"` card variation, new in the Theme:
      deep red page, gold text, thin gold border). It always shows; when
      nothing is wrong it says how far the danger is ("Sengoku: not yet,
      15 above the line").
    - *Lists:* at most 5–6 rows shown, sorted as stated, then "… N more"
      which expands the card into a scroll list.
    - Numbers in the mock-ups are examples; real values come from the
      system's state.
  - **Shogunate: "The Bakufu" window (mock-up A, `ShogunatePanel.gd`,
    medallion key `shogunate`, data `getShogunateData`).**
    1. *Shogun card:* Shogun's shield, "Shogun <name>", realm and tag,
       years as Shogun.
    2. *Bakufu Authority:* meter with a dark red tick at 25 (Sengoku) and
       a gold tick at 60 (Tenka Tōitsu); fill dark red.
    3. *Kanrei rotation:* a row of the three *sankanrei* houses (shield,
       house name, "Kanrei now" / "next" / "then", in rotation order);
       the current Kanrei sits in a gold outline. After a thin divider:
       the Kamakura Kubō (shield, name, "Kantō" and loyal / wavering /
       hostile). If no sankanrei is left, the row shows the strongest
       loyal shugo as Kanrei.
    4. *Shugo loyalty:* three columns of "house name, small loyalty bar,
       number", sorted by loyalty, highest first; the six highest, then
       "+ N more…". Hover gives the tag and provinces held.
    5. *Warning strip:* before Sengoku "Sengoku: not yet. Below 25
       authority (or the Ōnin War) shugo may fight each other and march
       on Kyoto."; during Sengoku "Sengoku: shugo wars and the March on
       Kyoto are open."; after Tenka Tōitsu "Tenka Tōitsu: the realm is
       at peace."
  - **Mandate of Heaven: "The Tributary Court" window (mock-up A,
    `MandatePanel.gd`, key `mandate`, data `getMandateData`).**
    1. *Son of Heaven card:* shield, "Son of Heaven · <ruler>", realm,
       years on the throne.
    2. *Mandate of Heaven:* meter, fill dark gold, red tick at 40
       (dynastic crisis), gold tick at 60 (Celestial Zenith). Under it a
       row of small chips for active flags: *Tumu aftermath*, *Dynastic
       crisis*, *Unguarded frontier* (red chips), *Kanhe trade active* /
       *Kanhe suspended* (green / red), *Celestial Zenith* (green).
    3. *Tributaries and tusi:* heading "Tributaries (N) and tusi (M)",
       right-hand "tribute last year: X ducats"; rows of shield, name,
       "loyalty N", tribute sent last year (or "refused" in red);
       sorted by loyalty; rows under 25 loyalty in red. The Kanhe partner
       (the Shogun) is not listed here; its state is the chip above.
    4. *Northern frontier:* one line: the strongest non-tributary steppe
       or Jurchen neighbour (shield, tag, provinces) and "Great Wall:
       rebuilt / not rebuilt".
    5. *Warning strip:* the worst active problem (Dynastic crisis, then
       Unguarded frontier with its −8% army quality, then Tumu
       aftermath), or "Mandate secure" with the distance to 40.
  - **Sejm: "The Sejm" window (mock-up A with mock-up B's seats,
    `SejmPanel.gd`, key `sejm`, data `getSejmData`).**
    1. *King card:* shield, "King <name>", realm and union line ("also
       Grand Duke of Lithuania"), years; a muted line for the stage
       ("Jagiellonian Sejm · heirs strongly favoured" / "Free Election" /
       "Liberum Veto risk").
    2. *Golden Liberty* meter (dark gold fill, red tick at 75, caption
       "More levies and noble mood · less crown power and tax" on the
       left and "Liberum Veto at 75" on the right), then *Crown
       cohesion* meter (green fill) in the same card.
    3. *Crown lands:* one row of members, shield and role ("Crown",
       "Grand Duchy", "Fief").
    4. *Next royal election:* left, a half-circle chamber of **100
       seats** (five rows, small round dots) drawn with `_draw()` in a
       small `Control`; seats are coloured by the candidate they back,
       filled from the left in candidate order (each candidate's share =
       its support, rounded to whole seats, total 100). Seat colours: the
       first candidate dark red, then gold, slate blue, green, purple
       (fixed list, not the country colours, so they read on parchment).
       Right, the candidates: a coloured dot, shield, name (and "(heir)"),
       support number. Under them a muted line: before the Free Election
       "Foreign candidates open with the Free Election."; after it, the
       patron country of each foreign candidate.
    5. *Warning strip:* "Liberum Veto risk: none yet. At 75 Golden
       Liberty one deputy can break up the Sejm." / "Liberum Veto risk:
       each year the Sejm may break up." / "Sejm reformed: the veto is
       gone."
  - **Kurultai: "The Kurultai" window (mock-up A, `KurultaiPanel.gd`,
    key `kurultai`, data `getKurultaiData`).**
    1. *Khagan card:* shield with a gold rim if Chinggisid, "Great Khagan
       <name>", realm, dynasty, and "puppet Khan" when it is one; a muted
       line "Real power: <ruler> of the <realm> (<tag>)" when a Taishi
       rules through him, or "Usurper: not of the Golden Lineage" when
       `usurped_khaganate`.
    2. *Khaganate Authority* meter (dark red fill, red tick at 30) with
       the caption "Below 30, the Khagan's death calls a Great Kurultai
       that may move the title."
    3. *The hordes (N):* rows of shield (gold rim = Golden Lineage),
       name, a bordered tag "Altan Urugh" or "Taishi", legitimacy bar and
       number; sorted by legitimacy; header note "gold rim = Golden
       Lineage".
    4. *If a Great Kurultai met now:* one line of votes per candidate
       horde, from the same scoring as the real election (forecast,
       no dice).
    5. *Warning strip:* "Usurpation watch: a Taishi rules through a
       puppet Khan…" / "Usurped Khaganate: legitimacy drains every
       month." / "Succession crisis in <horde>" after a Contested or
       Crisis kurultai this year / else "The hordes accept the Khagan."
  - **Mandala: "The Mandala" window (mock-up A with mock-up B's rings,
    `MandalaPanel.gd`, key `mandala`, data `getMandalaData`).**
    1. *Leading court card:* shield of the foremost centre, "King <name>
       · Chakravartin", realm, "foremost of N Mandala centres", muted
       "Aura N · M courts in the outer ring". If the player is a centre
       but not the leader, the card shows the player's own court and
       its rank.
    2. *Mandala Splendour* meter (dark gold fill, no ticks), caption
       "average aura of the centres".
    3. *Rings picture* (from mock-up B), a card about 520 × 240 drawn
       with `_draw()`: each centre placed by its capital's map position
       (scaled into the card), a soft disc whose radius grows with aura
       (pale gold; pale red below 40), a gold coin with the tag in the
       middle, and its outer-ring subjects as small parchment discs on a
       dashed circle round it (red outline if they may defect). Caption
       "Glow size = aura · dashed ring = outer-ring subjects · red =
       falling below 40". Clicking a centre selects it on the map.
    4. *The centres:* rows of shield, name, aura bar and number, "ring:
       tags" (or "—"); a centre under 40 in red.
    5. *Your outer ring* (centres) or *Your centre* (subjects): who pays
       or receives *Bunga Mas*, last year's gold and prestige, and each
       subject's mood (content / restless).
    6. *Warning strip:* the first centre under 40 aura ("Majapahit's aura
       is below 40: Bali and Palembang may defect…"), a Water of
       Allegiance crisis, or "The rings hold."
- **Holy Roman Empire (`hre`):**
  - **1453 membership:** 63 Imperial estates across 157 Imperial provinces
    — Emperor `HAB` (Frederick III), 7 electors (`MAI`, `TRI`, `CLN`,
    `BOH`, `PAL`, `SAX`, `BRA`), 9 Free Imperial Cities (`NUR`, `ULM`,
    `AUG`, `LUB`, `STB`, `MTZ`, `FFM`, `BES`, `BAS`), 18 ecclesiastical
    princes (`prince_bishop`, including the 3 spiritual electors), and 31
    secular princes and imperial republics (`SWI`, `SAV`, `HAM`, etc.).
  - **Values & role effects:** Imperial Authority starts at 20 (0–100);
    per-member Imperial `favour` (0–100). Free Imperial Cities get +10%
    trade, +5% tax, +15% fort defence; Electors get -5% stability cost
    and +5% reform progress; Prince-Bishops get +5 clergy mood and +5%
    clergy tax; the Emperor gets +10% manpower, +5% tax, plus up to +10%
    crown power, +15 vassal opinion, and +10% tax scaled by
    `authority / 100`.
  - **Small-state protection (owner's pick, 27 Nov 2026 — Historical
    Imperial shield):** Emperor defends all members from outsiders and
    defends Free Imperial Cities from everyone; annexing HRE states gives
    +50% extra Aggressive Expansion and member opinion penalties.
  - **Elections & Imperial Authority (`HRESystem.swift`):**
    - On the Emperor's death (`rulerChanged`), the 7 electors vote via
      `RulingEngine.elect` (jitter 5.0) among eligible landed Christian
      monarchies in the Empire, scored by opinion (`×0.6`), same faith
      (`+30` / `-40` other Christian / `-100` non-Christian), alliance
      (`+25`), incumbency (`+35`), shared dynasty (`+15` with voter, `+20`
      with late Emperor), ruler diplomacy (`×3`), realm size (up to `+30`),
      Imperial favour (`×0.25`), and self-vote (`+15`). Re-election gives
      `+5` authority; a new Emperor gives `+2`. Vacated electorates are
      replenished up to 7 by highest favour + opinion with the Emperor.
    - Monthly authority delta: `+0.25` for internal peace (or `-0.08` per
      internal HRE war, cap `-0.40`), `+0.004` per member above 20,
      `+0.015` per Free Imperial City, `-0.03` per Imperial province held
      by a non-member (cap `-0.60`), and `-0.01` per heretic member (cap
      `-0.30`). Annexing a member costs `-5` authority (`-8` for a Free
      Imperial City). Yearly favour drifts `+2` for friendly members and
      `-10` for members at war with the Emperor.
  - **Reichstag reforms & events (`data/events/06_hre.txt`):** Six staged
    reforms (`stage` 1–6 + flags): (1) *Reichsreform* (50 IA: members
    -5% build cost, +5% reform progress; Emperor +5% tax), (2)
    *Reichskammergericht* (50 IA: members -8% stability cost; Emperor
    +5% crown power), (3) *Gemeiner Pfennig* (50 IA: members +5% tax;
    Emperor +10% tax, +10% manpower), (4) *Ewiger Landfriede* (50 IA:
    forbids internal HRE wars; members +5% trade, +5% learning), (5)
    *Privilegium de Non Appellando* (50 IA: members +10% fort defence,
    +5% army quality; Emperor +10 vassal opinion), (6) *Erbreich*
    (60 IA: hereditary Imperial crown skipping elections; Emperor +10%
    crown power, +15% levy size, +10% tax). Accompanied by historical
    events for the Diet of Worms (1495), Ewiger Landfriede, the Swabian
    War (1499), and Free City *Römermonate*.
  - **Reformation religious leagues (1517+):** Once the Reformation starts
    and at least one elector (or 4+ members) turns Protestant/Reformed from
    1530 onward (or via the *Schmalkaldic League* event), `leagues_active`
    opens the `catholic_league` (+5% army quality, +5 clergy mood) and
    `protestant_league` (+5% army quality, +5% learning) roles. AI estates
    align by faith. Settling the confessional question (`catholic_official`,
    `protestant_official`, or `religious_peace` via the *Peace of Augsburg*
    event) disbands the leagues, enforces official-faith eligibility for
    the Imperial crown (triggering an immediate election if needed), or
    halves religious disunity authority drain under `religious_peace`.
- **Japanese Shogunate (`shogunate`):**
  - **1453 membership (`data/rulings/systems/shogunate.txt`):** 16
    countries across 60 Shogunate provinces — Shogun `ASH` (Ashikaga
    Yoshimasa in Kyoto) and 15 `shugo` vassal houses (`HSK`, `YMN`,
    `HTK`, `SHB`, `OUC`, `SMZ`, `OTM`, `SHN`, `KNO`, `KMK`, `UES`,
    `TKD`, `IMG`, `DTE`, `AND`). `HSK` (Hosokawa Katsumoto) holds the
    `kanrei` (Deputy Shogun) office among the three `sankanrei` houses
    (`HSK`, `HTK`, `SHB`), and `KMK` (Ashikaga Shigeuji) holds the
    `kanto_kubo` viceroyalty. `RYU` and `AIN` are outside the system.
  - **Values & role effects:** `bakufu_authority` starts at 40 (0–100);
    per-shugo `loyalty` (0–100). `shugo` get +10% levy size and +5% fort
    defence; `kanrei` gets +5% crown power, +8% tax, -5% stability cost;
    `kanto_kubo` gets +5% levy size, +5% army quality; the Shogun gets
    +10% manpower, +5% tax, plus up to +12% crown power, +20 vassal
    opinion, and +10% tax scaled by `bakufu_authority / 100`.
  - **Owner's design choices (27 Nov 2026):**
    - *Sengoku warfare:* Shugo remain nominal vassals of the Shogun;
      internal shugo-vs-shugo wars (without calling in the Shogun) and
      marching on Kyoto to challenge the Shogun unlock once the Ōnin War
      fires or `bakufu_authority` drops below 25 (`sengoku_active`).
    - *Kanrei rotation:* Starts with `HSK` and rotates among the three
      `sankanrei` houses (`HSK`, `HTK`, `SHB`, falling back to the
      strongest loyal shugo if none remain) on succession or dismissal;
      a loyal Kanrei props up Bakufu Authority while a hostile Kanrei
      drains it.
    - *Claiming the Shogunate & Unification (`JPN`):* Any shugo or
      Japanese lord who takes Kyoto becomes the new Shogun (inheriting
      remaining shugo vassals, `bakufu_authority` reset to 40). Holding
      Kyoto and 75%+ of the 60 Shogunate provinces (directly or via
      vassals) with `bakufu_authority >= 60` proclaims *Tenka Tōitsu*
      (ending internal Sengoku wars) and unlocks the unified **Japan
      (`JPN`)** formable (`data/rulings/formables/02_japan.txt`).
  - **Bakufu Authority, Kanrei & Transitions (`ShogunateSystem.swift`):**
    - Monthly authority delta: Shogun competence (`stewardship + diplomacy >= 14`
      gives `+0.15`, `<= 8` gives `-0.12`), Kanrei loyalty (`+0.15` if
      opinion `>= 20`, `-0.20` if hostile/at war), internal Shogunate wars
      (`-0.18` each, cap `-0.72`; or `+0.10` pre-Sengoku peace dividend),
      disloyal shugo (`-0.04` each with opinion `<= -50`, cap `-0.32`),
      foreign-held Shogunate provinces (`-0.04` each, cap `-0.40`), and
      `+0.25` under `tenka_toitsu`. Shogun succession costs `-5` authority
      (before `tenka_toitsu`); annexing a shugo costs `-3`.
    - Yearly `loyalty` drift: `+3` (`+5` for Kanrei) when opinion `>= 25`,
      `-3` when `<= -30`, `-12` when at war with the Shogun.
    - Stage effects: during `sengoku_active` (stage 1), `shugo` gain `+5%`
      army quality and `+10%` levy size while the Shogun suffers `-8%`
      crown power. Under `tenka_toitsu` (stage 2), the Shogun gains `+10%`
      crown power, `+10%` tax, `-10%` stability cost, and all members gain
      `+5%` trade.
  - **Historical events (`data/events/07_shogunate.txt`):** Six events
    driving the Muromachi-to-Sengoku arc: *The Kyōtoku Incident* (1454+,
    `KMK` vs. `UES`/`ASH`), *The Hatakeyama Succession Crisis* (1454+,
    `HTK` splitting Hosokawa and Yamana), *The Ōnin War* (1467+, sets
    `sengoku_active` and drops `bakufu_authority` by 25), *The Ikkō-ikki
    Rising in Kaga* (1488+), *Gekokujō* (shugo military empowerment vs.
    Bakufu authority), and *Tenka Tōitsu* (pacification event ending
    `sengoku_active` once Kyoto is secure and authority reaches 60+).
- **Mandate of Heaven & Tributary Order (`mandate`):**
  - **1453 membership (`data/rulings/systems/mandate.txt`):** 17 countries
    across 141 Celestial Empire provinces — Son of Heaven `MNG` (Jingtai
    Emperor in Beijing), 12 `tributary` realms (`JOS`, `RYU`, `CHL`, `KDL`,
    `URI`, `JZH`, `HXI`, `MOG`, `DAI`, `AYU`, `CHA`, `MLC`), 3 Southwest
    `tusi` vassals (`LIJ`, `BOZ`, `SHX`), and the active Japanese Shogun
    (`ASH`) as the `kanhe_partner` (tally-trade mission partner, not a
    political subject).
  - **Values & role effects:** `mandate` starts shaken at 45 (0–100) after
    the 1449 Tumu Crisis; per-member `tribute_loyalty` (0–100). `tributary`
    realms get +6% trade and +4% learning; `tusi` get +10% fort defence and
    +8% levy size; `kanhe_partner` gets +8% trade and +3% learning (paused
    during Sengoku chaos or Ningbo disputes); the Son of Heaven gets +8%
    manpower, +5% tax, plus up to +12% crown power, +20 vassal opinion,
    +10% tax, and -10% stability cost scaled by `mandate / 100`.
  - **Owner's design choices (28 Nov 2026):**
    - *Full dynastic cycle & usurpation:* High Mandate (`>= 60`) grants
      Celestial Zenith bonuses; low Mandate (`< 40`) triggers a Dynastic
      Crisis (`mandate_crisis`: unrest, tax/stability/army penalties) and an
      "Unguarded Northern Frontier" penalty (`unguarded_frontier`) if a
      non-tributary steppe/Jurchen neighbour holds 15+ provinces. A
      neighbouring East Asian or steppe power that takes Beijing can claim
      the Mandate as the new Son of Heaven; unified Jurchens (`JZH`, `HXI`,
      `WJR`) holding Beijing, Hetu Ala, Shenyang, and Ula can form the
      **Qing Dynasty (`QNG`)** (`data/rulings/formables/03_china.txt`).
    - *Tributary exchange & Shogunate Kanhe tie-in:* Tributaries pay a small
      yearly tribute gift to the Son of Heaven in exchange for defensive
      protection against non-tributary attackers plus trade/learning bonuses.
      The `kanhe_partner` role tracks the active leader of the `shogunate`
      system through `RulingEngine` state, sending periodic tally-trade
      missions for shared trade profit and Mandate while pausing during
      `shogunate:sengoku_active` or Ningbo disputes (`kanhe_suspended`).
    - *1449 Tumu Crisis aftermath & historical events:* Ming starts in 1453
      with `tumu_aftermath` active (shaken Mandate at 45, military recovery
      penalty, Oirat frontier pressure), cleared by Great Wall
      reconstruction or restoring Mandate to 65+. Historical events cover
      Esen Taishi's threat, the 1457 *Duomen* Restoration coup, Great Wall
      reconstruction, *Haijin* Maritime Ban, Prince of Ning's ambition,
      Southwest *Tusi* autonomy, the Ningbo *Kanhe* Incident, and Yellow
      River floods.
  - **Mandate dynamics, Kanhe sync & transitions (`MandateSystem.swift`):**
    - Monthly Mandate delta: stability (`+0.08`/pos, `-0.15`/neg), loyal
      tributaries (`+0.02` each, cap `+0.30`), active *Kanhe* mission
      (`+0.05`), troubled provinces with unrest `>= 30` or famine `>= 0.3`
      (`-0.02` each, cap `-0.35`), loans (`-0.05` each, cap `-0.20`) or
      bankruptcy (`-0.20`), `unguarded_frontier` (`-0.25`), `tumu_aftermath`
      (`-0.08`), and foreign-held Celestial core provinces (`-0.03` each,
      cap `-0.45`). Emperor succession costs `-5` Mandate (`-2` at 60+);
      losing a tributary costs `-2` (`-1` for a Tusi).
    - Yearly *Chaogong* exchange: peaceful tributaries send 4% of yearly
      income (clamped `5..40` ducats) for `+3/+2` opinion and `+2`
      `tribute_loyalty`; hostile tributaries refuse (`-10` loyalty, `-2`
      Mandate, leaving if loyalty hits 0). Active *Kanhe* missions grant
      `+25` ducats each to Emperor and Shogun, `+1.5` Mandate, and `+4`
      opinion.
    - Stage & flag effects: `tumu_aftermath` (`-8%` army quality, `-8%`
      crown power), `mandate_crisis` (stage 1, `mandate < 40`: `-12%` army
      quality, `-10%` tax, `+15%` stability cost, `-10` vassal opinion),
      `unguarded_frontier` (`-8%` army quality, `-5%` fort defence), and
      Celestial Zenith (stage 2, `mandate >= 60` and `!tumu_aftermath`:
      `+8%` tax, `-8%` stability cost, `+5%` learning).
  - **Diplomacy, Tributary Shield & Claim Mandate CB (`WarDeclaration.swift`, `PeaceTreaty.swift`, `DiplomacyAISystem.swift`):**
    - *Tributary shield:* When a non-tributary outsider attacks a loyal
      tributary (`tribute_loyalty >= 20`) while `mandate >= 25`, the Son of
      Heaven (and non-tributary subjects like Tusi) automatically joins as
      a defender; AI outsiders factor the Son of Heaven's armies into war
      evaluation. Tributaries remain free to wage wars against other
      tributaries or outsiders without pulling the Emperor into local wars.
    - *Claim the Mandate CB & Peace:* Eligible neighbouring realms get a
      *Claim the Mandate of Heaven* CB on Beijing whenever `mandate < 50`,
      `unguarded_frontier`, or `tumu_aftermath` is active. Seizing Beijing
      in peace immediately transfers the Mandate; winning a `.makeTributary`
      peace demand as the Son of Heaven adds the loser as a `tributary`
      (`tribute_loyalty = 40`, `+3` Mandate).
  - **Historical events (`data/events/08_mandate.txt`):** Eight events
    driving the post-Tumu Ming and tributary arc: *Shadow of the Tumu
    Crisis* (1453+, Yu Qian vs. Esen Taishi), *The Duomen Restoration Coup*
    (1457+, Yingzong vs. Jingtai), *Rebuilding the Great Wall and Nine
    Garrisons* (1460+, clears `tumu_aftermath`), *The Haijin Maritime Ban*
    (1465+), *Ambition of the Imperial Princes* (1480+, Prince of Ning),
    *Gaitu Guiliu in the Southwest* (1460+, `LIJ`/`BOZ`/`SHX` *Tusi*),
    *The Ningbo Tally-Trade Dispute* (1485+, may suspend Japan *Kanhe*
    missions via `kanhe_suspended`), and *The Yellow River Breaches Its
    Dikes* (1455+ when Mandate `<= 45`).
- **Sejm and Royal Elections (`sejm`):**
  - **1453 membership (`data/rulings/systems/sejm.txt`):** 4 countries
    across 45 core Polish, Mazovian, and Lithuanian provinces — leader
    `POL` (Casimir IV Jagiellon), `grand_duchy` `LIT` (sharing Casimir IV
    in personal union), and `crown_vassal` fiefs `MAZ` and `MOL`.
  - **Values & role effects:** `golden_liberty` starts at 35 (0–100);
    `crown_cohesion` starts at 65 (0–100); per-country `foreign_support`
    (0–100) tracks domestic and foreign European Christian candidate backing
    among the *szlachta*. The leader gets `+10%` other-faith mood plus
    scaled `golden_liberty / 100` trade-off effects (`+20%` levy size,
    `+8%` army quality, `+20%` noble mood vs. `-18%` crown power, `-12%`
    tax, `+15%` stability cost). `grand_duchy` gets `+8%` levy size, `+10%`
    other-faith mood, `+5%` fort defence; `crown_vassal` gets `+4%` tax,
    `+5%` levy size.
  - **Owner's design choices (29 Nov 2026):**
    - *Two-stage evolution from 1453:* Stage 0 (Jagiellonian Sejm) is
      active from 1453 with elections strongly favouring Jagiellon heirs
      (`+60` domestic score) and preserving the Polish-Lithuanian personal
      union across successions. Stage 1 (Free Election / *Wolna Elekcja*,
      flag `free_election`, `+10` Golden Liberty) activates when the
      Jagiellon line leaves the throne, upon the Union of Lublin / forming
      `PLC`, or by 1572, opening royal elections to foreign European
      Christian monarchies (`HAB`, `FRA`, `HUN`, `BOH`, `SWE`, `SAX`,
      `BRA`, `DAN`, etc.) via `RulingEngine.elect`. Winning foreign
      candidates install their patron's dynasty, add `+35` mutual opinion
      and `+10` patron prestige, and grant `+8` *Pacta Conventa* Golden
      Liberty (`+3` Jagiellon, `+6` domestic free election).
    - *Trade-off meter & Liberum Veto:* `golden_liberty` rises with
      *Nieszawa* (`+0.04`/mo), *Nihil Novi* (`+0.08`/mo), Free Election
      (`+0.06`/mo), high noble power/low loyalty, weak stewardship, low
      stability, and foreign wars; falls with strong stewardship, high
      stability, or `sejm_reformed` (`-0.15`/mo). At `>= 75` (unless
      `sejm_reformed`), Stage 2 sets `liberum_veto_risk` (`-10%` crown
      power, `-15%` reform progress, `+15%` stability cost) and rolls
      yearly for `sejm_liberum_veto_deadlock` (concede privileges or defy
      the veto and face a *Rokosz* unrest spike).
    - *Polish–Lithuanian Commonwealth (`PLC`) & Union of Lublin:*
      Formable in `data/rulings/formables/04_poland_lithuania.txt`
      (eligible `POL`, `LIT`; requires Krakow, Warsaw, Vilnius, Lwow +
      Sejm membership; `ai = true`, `unique = true`), granting
      `commonwealth_formed` (`+6%` army quality, `+10%` other-faith mood,
      `+1` accepted culture) and `union_of_lublin`.
  - **Historical events (`data/events/09_sejm.txt`):** Seven events:
    *The Statutes of Nieszawa* (1454+), *Constitution of Nihil Novi*
    (1500+), *Incorporation of the Duchy of Mazovia* (1520+), *The Union
    of Lublin* (1555+), *The Warsaw Confederation* (1570+, `+12%`
    other-faith mood), *Liberum Veto! The Sejm Breaks Up*
    (`triggered_only`), and *Reform of the Sejm* (1540+ when
    `golden_liberty <= 30` and `crown_cohesion >= 65`, setting
    `sejm_reformed`).
  - **Screen:** "The Sejm" window (owner's pick 29 Nov 2026: mock-up A
    with B's seats), see "Ruling-system screens" above.
- **Steppe Kurultai & Chinggisid Legitimacy (`kurultai`):**
  - **1453 membership (`data/rulings/systems/kurultai.txt`):** Pan-Steppe
    Chinggisid world (11 Mongol and post-Mongol hordes across 102 steppe
    provinces, excluding Oghuz Turkmen `AKK`/`QAR`): leader `NYU`
    (Agbarjin Jinong, Borjigin *puppet_khan* under `OIR`), 7 Chinggisid
    *Altan Urugh* hordes (`NYU`, `MGH`, `KDL`, `GRH`, `CRI`, `KAZ`, `UZB`),
    and 4 non-Chinggisid *Taishi / Bey* hordes (`OIR`, `URI`, `NOG`, `SIB`).
  - **Values & role effects:** `khaganate_authority` starts at 35 (0–100);
    per-country `kurultai_legitimacy` (0–100) tracks each horde's tribal
    cohesion (seeded 45–75 in 1453). The leader gets scaled
    `khaganate_authority / 100` bonuses (`+10%` army quality, `+15%` levy
    size, `+15` vassal opinion); `altan_urugh` gets `+8` vassal opinion,
    `-8%` stability cost; `taishi` gets `+5%` army quality, `+8%` levy
    size; `puppet_khan` gets `-10%` crown power. Dynamic modifiers in
    `KurultaiSystem.addEffects` grant high-legitimacy (`>= 70`) army/levy/noble
    bonuses, low-legitimacy (`< 35`) penalties, safe regency bonuses for a
    `taishi` ruling over a `puppet_khan` vassal (`+6%` crown power, `-6%`
    stability cost), and severe usurpation backlash (`usurped_khaganate`:
    `-15%` crown power, `+20%` stability cost, `-15%` noble mood, `-15`
    vassal opinion, `-0.45`/mo legitimacy drain) when a non-Chinggisid
    claims the Khaganate directly (modelling Esen Taishi's 1453–1455
    downfall).
  - **Owner's design choices (29 Nov 2026):**
    - *Pan-Steppe scope & dynamic bloodline sync:* Bloodline roles
      (`altan_urugh` vs. `taishi`) and `puppet_khan` sync automatically
      with each horde's current ruler dynasty (e.g., if a Shaybanid takes
      Sibir, `SIB` becomes `altan_urugh`).
    - *Per-horde Succession Kurultais & Great Kurultai Elections:* On any
      member's ruler change, a Kurultai assembly scores `kurultai_legitimacy`,
      new ruler Martial/Diplomacy, prestige, and bloodline (`+20` Chinggisid,
      `0` Taishi with puppet Khan, `-15` bare Taishi) into **Acclaimed**
      (`>= 55`), **Contested** (`35..<55`), or **Succession Crisis**
      (`< 35`, `-1` stability, `+18` capital unrest, triggering
      `kurultai_succession_crisis`). If the Great Khagan dies while usurped
      or below 30 authority, a Great Kurultai election (`RulingEngine.elect`)
      can transfer the Khaganate title to a rival independent horde.
    - *Karakorum seat transfer & Steppe formables:* Conquering `Karakorum`
      as an independent member (when the current Khagan is not your vassal)
      automatically transfers the Khaganate seat. Two formables in
      `data/rulings/formables/05_steppe.txt` (`ai = true`, `unique = true`):
      **Great Yuan (`YUA`)** (any of the 11 hordes owning `Karakorum`,
      `Beijing`, `Shangdu`) and **Golden Horde (`GLH`)** (Jochid/Volga/Ural
      hordes `GRH`, `CRI`, `KAZ`, `UZB`, `NOG`, `SIB` owning `Saray`,
      `Astrakhan`, `Kazan`, `Qirq Yer`, `Saraychik`). No global diplomacy/CB
      engine edits, preserving war/border balance.
  - **Historical events (`data/events/10_kurultai.txt`):** Seven events:
    *Esen Taishi Claims the Great Khaganate* (1453+), *Rebellion of Alag
    Chingsang* (1454+ if `usurped_khaganate`), *Dayan Khan Unites the Six
    Tumens* (1479+), *Secession of Kerei and Janibek* (1462+ `UZB`), *The
    Great Yassa and the Sharia* (1460+ Muslim hordes), *The Great Stand on
    the Ugra* (1478+ `GRH`), and *A Divided Kurultai* (`triggered_only`).
  - **Screen:** "The Kurultai" window (mock-up A, 29 Nov 2026), see
    "Ruling-system screens" above.

- **Mandala Tribute Rings (`mandala`, Phase 20.8, 29 Nov 2026):**
  - **1453 data (`data/rulings/systems/mandala.txt`):** 30 Mainland and
    Maritime Southeast Asian realms across 126 provinces (excluding
    Sinicized Confucian `DAI` / Dai Viet): 4 starting `mandala_center`
    courts (`AVA`, `AYU`, `MAJ`, `MLC`, with `AYU` as foremost `leader`),
    7 `outer_ring` subjects (`HSE`, `HSI`, `KAL` under `AVA`; `PAT`, `KED`
    under `AYU`; `BAL`, `PLB` under `MAJ`), 9 `maritime_entrepot` courts
    (`MLC`, `PSA`, `ACE`, `PLB`, `BNI`, `SUL`, `MKS`, `TER`, `TID`), and
    12 other independent regional realms.
  - **Values & role effects:** `mandala_splendour` starts at 55 (0–100)
    and tracks the average Aura of active Mandala Centers; per-country
    `mandala_aura` (0–100, seeded 35–72 in 1453) drifts monthly with
    prestige, stability, ruler Diplomacy/Martial, capital development, and
    outer-ring subject count. `leader` gets scaled `mandala_splendour / 100`
    bonuses (`+12` vassal opinion, `+5%` tax, `+6%` trade);
    `mandala_center` gets `+10` vassal opinion, `+5%` crown power;
    `outer_ring` gets `+5%` trade, `-6%` stability cost;
    `maritime_entrepot` gets `+8%` trade, `+4%` tax. Dynamic modifiers in
    `MandalaSystem.addEffects` grant high-Aura (`>= 70`) bonuses,
    low-Aura (`< 30`) penalties, and reform/formable bonuses
    (`sakdina_reforms`, `laksamana_ordinances`, `toungoo_hegemony`,
    `nusantara_restored`).
  - **Owner's design choices (29 Nov 2026):**
    - *Mainland + Maritime scope (excluding Dai Viet):* Covers all 30
      Indianized, Malay, and Austronesian polities while leaving Confucian
      `DAI` outside the Mandala system.
    - *Multiple rival Mandala Centers & fluid outer tribute rings:* Any
      independent member with `>= 5` provinces (or `>= 2` Mandala subjects)
      and `mandala_aura >= 65` rises to `mandala_center`, while a center
      below 25 Aura with no subjects falls; `leader` dynamically follows
      the foremost center by Aura. Yearly *Bunga Mas* tribute transfers
      gold and prestige from outer-ring subjects to their center. When a
      center's Aura collapses (`< 40`), unhappy `.tributary` subjects may
      defect peacefully to a stronger nearby rival center (`>= +20` Aura
      gap within 12° reach) or break free; high-Aura centers (`>= 70`) can
      peacefully draw small independent neighbors (`<= 3` provinces) into
      their outer ring.
    - *Succession Oath Crisis (*Water of Allegiance*):* When a
      `mandala_center`'s ruler dies, its Aura dips (`-6` renewed, `-12`
      contested, `-20` crisis for weak heirs `dip + mil < 14`, triggering
      `mandala_water_of_allegiance_crisis`) and unhappy tributaries may
      immediately defect or break free if Aura falls below 40. Core
      war/peace AI rules remain unchanged.
    - *Southeast Asian formables (`data/rulings/formables/06_southeast_asia.txt`):*
      Five historical formables (`ai = true`, `unique = true`): **Burma
      (`BRM`)**, **Siam (`SIA`)**, **Nusantara (`NUS`)**, **Malaya
      (`MLY`)**, and **Dai Nam (`VIE`)**.
  - **Historical events (`data/events/11_mandala.txt`):** Seven events:
    *Borommatrailokkanat's Sakdina Reforms* (1454+ `AYU`), *The Maritime
    Laws of Malacca* (1455+ `MLC`), *Queen Shin Sawbu Gilds the Shwedagon*
    (1454+ `PEG`), *The Coastal Ports Defy Trowulan* (1470+ `MAJ`), *Rise
    of the Toungoo Chakravartin* (1515+ `AVA`/`PEG`), *Embassy of the
    Golden Flowers* (repeatable high-Aura center), and *The Water of
    Allegiance Contested* (`triggered_only`).
  - **Screen:** "The Mandala" window (mock-up A with B's rings, 29 Nov
    2026), see "Ruling-system screens" above.

- **Regional flavour & formables (Phase 20.8, owner's choices 29 Nov 2026):**
  - *Architecture:* Each of the 9 regional flavour areas combines data-driven estates, privileges, and reforms in `data/government/` with a lightweight data-only 20.8 ruling tracker in `data/rulings/systems/` (no Swift code) and historical events in `data/events/`.
  - *Formables AI & eligibility:* AI forms nations across all three tiers (Historical, Plausible Alt-History, Broad Sandbox Unions) when requirements are met. Persia (`PER`) is open to any Iranian or Turkmen realm regardless of sect (Twelver Shi'a receives Qizilbash flavour); the Papal States (`PAP`) cannot form secular Italy (`ITA`).
  - **Ottoman Sublime Porte (`ottoman_divan`):** Adds `timariots` estate (`TUR`), Devshirme/Timar/Millet privileges (`devshirme_levy`, `enderun_school`, `timar_registers`, `hereditary_zeamet`, `akinci_raiders`, `millet_patriarchate`), monarchy reforms (`timar_administration`, `kapudan_pasha`), data-only tracker (`timar_strength`, `devshirme_reach`, `millet_harmony`), and 5 events (`data/events/12_ottoman_flavour.txt`).
  - **Mamluk Citadel of Cairo (`mamluk_citadel`):** Adds `awlad_al_nas` estate (`MAM`), Mamluk/Iqta/Awlad al-Nas privileges (`iqta_rotation`, `royal_julban`, `halqa_stipends`, `waqf_endowments`), monarchy reforms (`iqta_diwan`, `burji_sultanate`), data-only tracker (`iqta_order`, `faction_cohesion`), and 5 events (`data/events/13_mamluk_flavour.txt`).
  - **Persianate Diwan and Sufi Orders (`persianate_diwan`):** Adds `tajik_diwan` and `sufi_orders` estates across 13 Iranian/Timurid realms, privileges (`diwan_chancery`, `soyurghal_grants`, `khanqah_endowments`, `murid_militia`), monarchy reforms (`persian_diwan`, `soyurghal_tenures`), data-only tracker (`pen_and_sword`, `sufi_patronage`, `naqshbandi_patron`/`safaviyya_patron` roles), and 5 events (`data/events/14_persianate_flavour.txt`).
  - **Vijayanagara Amara-Nayaka System (`vijayanagara_nayakas`):** Adds `nayakas` (`VIJ`) and `temple_mathas` (`VIJ`, `ORI`, `CLT`, `KLT`) estates, privileges (`amaram_tenures`, `palaiyakkarar_forts`, `nayaka_tribute`, `devadana_grants`, `temple_irrigation`), monarchy reforms (`amara_nayaka_system`, `rajya_governorships`), data-only tracker (`nayaka_loyalty`, `temple_patronage`), and 5 events (`data/events/15_vijayanagara_flavour.txt`).
  - **Italian Signorie and Condottieri (`italian_league`):** Adds `condottieri` estate across 14 Italian states, privileges (`standing_condotta`, `captain_general_feud`, `civic_militia_levy`, `monte_bonds`), republic/monarchy reforms (`consiglio_dei_dieci`, `condottieri_contracts`, `renaissance_signoria`), data-only tracker (`league_balance`, `condotta_trust`, `signoria_court`/`republic_commune` roles), and 5 events (`data/events/16_italian_flavour.txt`).
  - **Russian Prikazy and Pomestie (`rus_prikazy`):** Adds `pomeshchiki` estate across 7 Rus' principalities, privileges (`pomestie_grants`, `streltsy_garrisons`, `mestnichestvo_rolls`, `veche_assembly`), monarchy/republic reforms (`prikazy_chancelleries`, `pomestie_levy`, `veche_republic`), data-only tracker (`prikazy_reach`, `pomestie_register`, `grand_principality`/`veche_commune` roles), and 5 events (`data/events/17_russian_flavour.txt`).
  - **Iberian Cortes, Mesta and Hermandades (`iberian_cortes`):** Adds `mesta` (`CAS`) and `hermandades` (`CAS`, `ARA`, `NAV`) estates, privileges (`canadas_reales`, `merino_wool_staple`, `santa_hermandad`, `municipal_fueros`, `cortes_pactism`), monarchy reforms (`cortes_generales`, `casa_da_india`), data-only tracker (`hermandad_order`, `mesta_prosperity`, `mesta_crown`/`pactist_cortes` roles), and 5 events (`data/events/18_iberian_flavour.txt`).
  - **Ethiopian Solomonic Ketema, Chewa and Gult (`solomonic_court`):** Adds `chewa` estate (`ETH`), privileges (`gult_estates`, `frontier_chewa_colonies`, `ketema_royal_camp`, `monastic_gult`), monarchy reforms (`ketema_court`, `chewa_garrisons`), data-only tracker (`chewa_readiness`, `gult_balance`), and 5 events (`data/events/19_ethiopian_flavour.txt`).
  - **West African Gold Guilds (`west_african_gold`):** Adds `gold_guilds` estate across 14 West African realms, privileges (`wangara_caravans`, `nyamakala_crafts`, `benin_palace_guilds`, `sankore_patronage`), monarchy reforms (`trans_saharan_monopoly`, `palace_guild_council`), data-only tracker (`caravan_flow`, `guild_standing`, `goldfield_patron`/`caravan_entrepot` roles), and 5 events (`data/events/20_west_africa_flavour.txt`).
  - **Formable Nations — Tier 1: Historical (`data/rulings/formables/07_historical_tier.txt`):** Adds 18 historical formables (`GBR`, `NED`, `GER`, `PRU`, `ITA` [excluding `PAP`], `TTS`, `HEL`, `SCA`, `IRE`, `KUR`, `RUS`, `ROM`, `GEO_R`, `PER` [any Iranian/Turkmen realm], `MUG`, `KZK`, `TIB`, `MAR_F`) with `ai = true` and shields in `data/heraldry/choices.txt`, alongside the 11 ruling-system formables (`SPA` also set to `ai = true`, `JPN`, `QNG`, `PLC`, `YUA`, `GLH`, `BRM`, `SIA`, `NUS`, `MLY`, `VIE`).
  - **Formable Nations — Tier 2: Plausible Alternative History (`data/rulings/formables/08_althistory_tier.txt`):** Adds 17 alt-history formables (`ANG`, `LOT`, `WLS_F`, `RUT`, `BYZ`, `LAT`, `ILY`, `ARM_F`, `RUM`, `TIM_R`, `AYY`, `ADU`, `MGB`, `DEC`, `RJP_F`, `NUB`, `AXM`) with `ai = true` and shields in `data/heraldry/choices.txt`.
  - **Formable Nations — Tier 3: Broad Sandbox Unions (`data/rulings/formables/09_sandbox_tier.txt`):** Adds 12 broad sandbox union formables (`ROM_E`, `HRE_U`, `CEL`, `NSE`, `AUH`, `TRN`, `ARB`, `HND`, `BHA`, `WSA`, `ZIM`, `SWA`) with `ai = true` and shields in `data/heraldry/choices.txt` (58 formables total across all 3 tiers plus ruling-system formables).

## AI Behaviour Setting (Phase 15)

New-game setting (`AIBehaviourSetting`: `Historical` default vs `Free`), saved in `.gezsave` (`SaveSnapshot.ai`, defaulting old saves to `.historical`):

- **Data pipeline (`data/ai/goals_1453.txt` → `tools/ai/aigen.py` → `ai_goals1453.json`)**:
  157 ordered goals across 28 key 1453 country tags (`TUR`, `HUN`, `VEN`, `GEN`, `MLO`, `FLO`, `NAP`, `ARA`, `PAP`, `FRA`, `ENG`, `BUR`, `CAS`, `POR`, `HAB`, `AUS`, `POL`, `LIT`, `MOS`, `SER`, `BOS`, `WAL`, `MOL`, `ALB`, `MOE`, `TRE`, `MAM`, `KNI`). Each goal stores `id`, `type` (`conquer_province`, `defend_province`, `ally_with`, `vassalize`, `keep_peace_with`, `build_up`), `target`, `earliestDate`, `giveUpDate`, `priority`, and historical `note`.
- **Historical AI (`Systems/AIGoalSystem.swift`)**:
  - Follows the highest-priority feasible goal in `[earliestDate, giveUpDate]`.
  - Automatically completes achieved goals (e.g. `hun_belgrade_1456` upon `belgrade_1456_resolved` or passing `1457-06-01`, province conquests, alliances, vassalizations, build-up thresholds) and skips impossible goals (target gone, `date > giveUpDate`, bankrupt or potential strength `< 0.45x` target alliance, unreachable overseas).
  - Drives war declarations, peace priorities, alliance formation, non-aggression/restraint (`keep_peace_with`), defensive garrisoning/relief (`defend_province`), and army/economy build-up while still obeying strength, treasury, stability, and truce rules.
  - Falls back seamlessly to Free AI once a country's historical goal list runs out (or for countries without a list).
- **Free AI**:
  - Evaluates opportunities solely from live threats, weak neighbours, trade/development wealth, balance-of-power alliances, and ruler personality traits (`AIGoalSystem.traitProfile`, adjusting war willingness, strength thresholds, economy investment, diplomacy, and event choice weights) with no history script.
- **Godot UI (`Main.gd`, `DiplomacyPanel.gd`, `GezGodotBridge.swift`)**:
  Nation Picker `"AI behaviour"` selector (`Historical` / `Free`), active AI indicator in Game Menu, and `AI Goal:` line in the Country View (`DiplomacyPanel`).

## Architecture

| Layer | Tech | Notes |
|---|---|---|
| Simulation (`Packages/GezCore`) | Pure Swift | No Apple-only frameworks. Fully unit-tested. Portable. |
| Screens (`godot/`) | Godot 4.7 + SwiftGodot | Main front-end from Phase 8.5: map shader, panels, input on Mac, Windows and Linux. GezCore loads as a GDExtension (`godot/swift`, `GezGodotBridge`). |
| Old app shell (`App/`) | SwiftUI | Apple-only; kept until the owner retires it. |
| Old map renderer | Metal | Province-ID texture + baked terrain texture + one shader for all map modes (ported to Godot's shading language). |
| Battle view | Metal or SpriteKit | Instanced 2D sprites for thousands of soldiers. |

Principles:
- **Data-oriented**: provinces and countries are stored as struct-of-arrays.
- **Deterministic**: all randomness comes from a seeded `GameRandom`, so the
  same save + inputs always gives the same result.
- **Simulation is separate from rendering**: the renderer only reads state.

## Art direction

The owner found the first flat-colour look ugly, so looks are a priority.

- **Map (now):** Metal renderer over a baked terrain picture made from real
  elevation (hill shading, biomes, rock and snow, sea depth, rivers).
  Country colours are a tint over the terrain, with soft coloured bands at
  country borders, animated water and a light paper grain.
- **Borders and coasts (Phase 20.7):** drawn from a baked distance field
  (`tools/terrain/edge_field.py` → `edges.png`, distance from each pixel
  to its own province's edge, smoothed by 1.2 px). The shader rebuilds a
  signed distance from the four nearest pixels, so lines are smooth curves
  at any zoom and fragments past the curve take the neighbour's colour.
  Owner and state are looked up only next to an edge (one neighbour id,
  found in those four pixels or one step down the distance slope), so
  conquest still redraws borders at once. Coast foam and the chart's
  coastal ripples read the same field.
- **Map (later):** the same shading on a 3D terrain mesh with a camera
  that tilts as you zoom in, then 3D cities, forts and armies.
- **Interface (Phase 20):** see "Interface and art (Phase 20)" below.
- **Battles:** fight or auto-resolve. 2D sprites or 3D models (free CC0
  medieval models exist); to be decided with the owner.
- Art can come from code, free asset packs, an artist, or an AI image
  pipeline (Gemini via a GitHub secret); see `docs/HANDOFF.md`.

## Milestones

See `docs/ROADMAP.md` for the agreed feature decisions and build order.

## Sound effects and breakdown tooltips (Phase 16)

- **Shared simulation breakdowns (`Packages/GezCore/Sources/GezCore/Core/Breakdowns.swift`)**: every major tooltip breakdown (`monthlyIncome`, `manpower`, `sailors`, `armyMorale`, `siege`, `stability`, `unrest`, `researchSpeed`, `techCost`, `relations`, `relationSlots`, `aiGoal`, `provinceSupply`, `warScore`) calls the exact helper functions shared with simulation ticks so tooltip figures never diverge from monthly/daily math.
- **Shared parchment tooltip panel (`godot/scripts/TooltipManager.gd`)**: singleton autoload on top canvas layer (`0.30s` hover delay, automatic viewport clamping, no off-screen clipping) intercepting `tooltip_text` and resolving live `@Callable` breakdown callbacks and canvas unit/fort hover tips.
- **Non-musical audio (`godot/scripts/AudioManager.gd`)**: strictly zero music or tonal instruments; three AudioServer buses (`UI`, `Effects`, `Ambience`) with saved sliders + Master Mute (`user://audio_settings.cfg`), capped concurrent voice pools (`MAX_UI_PLAYERS = 3`, `MAX_EFFECT_PLAYERS = 5`), per-cue cooldowns, pause-gating (`Effects` suppressed and `Ambience` faded when paused; `UI` remains responsive), and camera zoom/terrain ambience weighting via `getAmbienceContext`.

## Going 3D (Phase 17)

- **Map camera.** The game keeps its 2D camera state (zoom, offset) and
  builds a perspective camera from it (`godot/scripts/MapProjector.gd`,
  30° field of view): straight down up to 1.6× the whole-map zoom (exactly
  the old 2D picture), easing to a 52° tilt at 70% of the maximum zoom.
  Every 2D layer and every click converts through this one camera.
- **Terrain.** Height map at half the map size, 8-bit, stored as
  sqrt(height / 6,000 m); 6,000 m is drawn 34 map pixels high (strong
  exaggeration so relief reads when tilted). The terrain mesh has a cell
  every 6 map pixels; the shader lifts it and lights slopes only when
  tilted (the baked terrain picture already has hill shading).
- **Regional styles** (bridge, `GezGodotPhase17Bridge.swift`): Tibetan and
  Theravada → East Asian; Hindu and Jain → Indian (East Asian east of
  93°E); Tengri → Steppe; folk religions → Steppe north of 40°N, else
  Islamic; Muslims → Indian in India (66–93°E, 5–31.5°N), Steppe on steppe
  terrain north of 38°N, else Islamic; Eastern Christians and
  Zoroastrians → Islamic look; other Christians and Jews → European.
  Towns use the province's majority religion; armies, fleets and battle
  sides use their country's capital.
- **Towns.** Houses 1 + 0.65 × development (max 7); temple from
  development 4 (or capitals), market from 6, great building from 8 (or
  capitals from 5). Forts: level 2 tower, 3 strong tower, 4+ castle.
  Ports get a pier and a ship on the nearest water. Towns appear from zoom
  0.6 (development 5+ and capitals), 1.1 (3+) and 1.6 (all).
- **Units on the map.** One soldier per ~8,000 men (1–4) plus a standard
  in the owner's colour; steppe armies ride. Moving armies stand part-way
  to their next stop (days walked / days needed) and bob as they march.
  Fleets: 1–3 ships (1 per 6 ships) with sails in the owner's colour.
  Model size on screen grows slowly with zoom (9.5 × zoom^−0.38 map
  pixels per model unit; soldiers ×1.5, ships ×1.25).
- **Battle view.** One soldier per 60 men (max 40 per regiment) filling the
  regiment's rectangle; cavalry ride, ranged units carry bows (handguns in
  Europe), artillery are guns with crews. Walls stand 34 field units
  tall; breached walls become rubble. Rules, timings and results are the
  Phase 9 ones; the 3D view only reads the battle state.

## Interface and art (Phase 20)

The owner picked each look from mock-ups (session 13).

- **One shared Theme** (`godot/scripts/GezTheme.gd`, saved as
  `godot/assets/ui/gez_theme.tres`, the project's default theme): every
  plain Godot control gets the look with no per-panel styling. Windows
  are a gold rope frame with corner rosettes around a tooled-leather band
  and a parchment page; inner sections are thin gold "Card"s; titles are
  red cloth banners ("Title" variation); buttons are bevelled gold, tabs
  dark leather ("Tab"). Cinzel for titles and the top bar, EB Garamond for
  text. Text on parchment is dark ink; `GezStyle.ink()` darkens colours
  that older code chose for dark panels (keeping their hue).
- **Layout:** top bar of medallion + number (names and breakdowns on
  hover); the screens are a column of medallions down the left edge
  (`Main.add_side_button`); windows open right of it (`Main.add_window`).
  Map modes and zoom are medallions; alerts are glowing medallions centred
  under the top bar (red danger, amber attention, blue sea, green good news).
- **Icons:** goods in colour on gold roundels; buildings rendered from our
  3D models on gold-edged plaques, workshops with their good as a badge;
  trait wax seals stamped with the trait's initial and coloured by kind.
- **Portraits:** generated in the style of an illuminated manuscript (ink
  lines on gold leaf, arched gold frame), parts picked by culture family,
  religion, age, sex and rank, the variant by the person's id. A painting
  named after the person's id replaces it (29 rulers and captains of 1453).
- **Shields** by the capital's culture: heater (Latin Europe, and Catholic
  realms in Greek lands), round (Islamic world), lobed (India), tall oval
  (steppe), kite (Orthodox east), leaf (Africa), rounded square (East Asia).
- **Tooltips:** compact parchment cards, red heading, gains green, costs
  red, double rule above the total.
- **Motion:** windows unroll from the top in 0.16 s; medallions swell on
  hover and press in. Nothing runs while nothing moves.
- **Map:** country names in letter-spaced capitals curve along the
  country's shape (within ±40° of level). Zoomed out (below zoom 0.78), the
  map turns into a painted chart: parchment washed with the map colours,
  ink mountains, coast ripple lines, blank parchment for land outside the
  map, sea creatures, ships and a compass rose. Zoomed in: 3D forests.
- **Paintings** (the owner's, from `docs/ART_PROMPTS.md`, made in the free
  Gemini app): main menu and loading screen (Constantinople, 1453), 66
  event pictures, 29 portraits; stand-ins until they arrive. Dropping a
  picture in `godot/assets/paintings/<menu|events|portraits>/` is all it takes.


## Chronicle, Ledger & Map Timelapse (Phase 18)
- **Recording (`HistoryState`, `HistorySystem`)**:
  - New games initialize at 1453-05-30; legacy saves initialize at their loaded date and record from then on (`SaveGame.swift`).
  - Uses a dedicated deterministic RNG stream (`world.history.rngState`) so main simulation RNG and `FingerprintTests` are unaffected.
  - **Chronicle events (`ChronicleEventTable`)**: struct-of-arrays storing 15 event kinds (`warDeclared`, `warEnded`, `majorBattle` >= 2,000 men or >= 500 casualties, `navalBattle` >= 8 ships or >= 2 lost, `siegeCaptured`, `peaceTreaty`, `lawChanged`, `reformAdopted`, `plagueOutbreak`, `famine`, `rebellion`, `rulerCrowned`, `rulerDied`, `marriage`, `heirBorn`) with compact integer IDs and a `templateSeed`. Saved as one varint blob (date as a step from the previous event, IDs stored plus one, one byte for the text variant). `siegeCaptured` is recorded only for forts of level 2+ or a capital, so the book is not flooded by small forts.
  - **Regnal chapters (`RegnalChapterTable`)**: tracks each ruler's reign start/end dates per country so Chronicle entries are grouped into chapters by ruler.
  - **Prose templates (`data/chronicle/templates.txt` -> `chronicle_templates.json` via `tools/chronicle/chroniclegen.py`)**: 60 period-prose variants (4 per kind), rendered deterministically on demand by `ChronicleTemplateSet`.
  - **Yearly stats (`CountryStatsHistory`)**: struct-of-arrays recording population, monthly income (cents), army size, navy size, and packed tech levels once a year on 1 January for every active country; saved as each country's change from its previous year, so 400 years of recorded history stays well under 5 MB (test: `fourHundredYearSaveSize`).
  - **Map Timelapse (`TimelapseHistory`)**: delta-encoded yearly province owner and religion snapshots (baseline frame + yearly changed pairs), replayed on the live 3D map via `GezGodotPhase18Bridge` and `TimelapsePanel.gd`.
- **Godot screens**: `ChroniclePanel.gd` (regnal chapters, country filter, event-kind filter), `LedgerPanel.gd` (time-series comparison for player + up to 7 countries, religion & culture pie charts, world ledger table), and `TimelapsePanel.gd` (play, pause, 1x/2x/5x/10x speed, Political/Religion toggle, year scrubber), using plain Godot controls for the shared Phase 20 Theme. They open from the side column (`add_side_button`) inside `windows_layer` (`add_window`); the curved country names hide while the Timelapse shows an old year.

## Phase 20.5 Part 2 Balance Fixes (owner's choices, 1 Dec 2026)
- **Spain 1479 union (`hist_spain_union_1479`):** Fires only if Ferdinand and Isabella married (`hist_union_of_crowns_iberia`, linking them as spouses) AND both inherited their crowns (`isabella_c` rules `CAS`, `ferdinand_a` rules `ARA`), and can fail if declined or if either succession goes another way. **Owner's choice:** Personal union first (`ARA` becomes Castile's `.personalUnion` subject in 1479), and once the union holds (at peace, Aragon opinion >= 50), forming Spain (`SPA`) absorbs Aragon's lands and armies into one kingdom.
- **Rebellion types (owner's choice):** Alongside the existing 5 types (Peasants, Zealots, Separatists, Nobles/Estates, Pretender) and the requested Janissary, Qizilbash/Religious, and Tribal revolts, also add Urban/Guild revolts (e.g. Comuneros, Flemish & Italian city risings), Cossack/Frontier revolts (steppe borderlands under serfdom/taxes; restricted to the East Slavic steppe frontier from 1490, owner's pick #128), and Mamluk/Palace Guard revolts (unpaid military elites on succession).
- **Screen check & Alpha "Kayser" (`v0.2-kayser`, 2 Dec 2026):**
  - Alerts wrap into rows over the open map beside an open window (owner's pick A, #125); selected tabs use pressed gold and disabled buttons stay legible (#127); shugo vassals start with historical loyalty estimates (#123); Timelapse hides army and fleet badges (#124); estate names over 140 px truncate with `…` (full name on hover, #122).
  - Alpha build **"Kayser"** (`v0.2-kayser`) tagged on `main` (`1691426`) after a green full CI run (`46971227131`) and published as unsigned Godot exports (`Gez-Mac.zip`, `Gez-Windows.zip`, `Gez-Linux.tar.gz`) via GitHub Releases on `theRealMaReza.github.io`.

## Kayser play-test changes (Phase 20.9, owner's choices, 2 Dec 2026)

The owner played the alpha "Kayser" and liked it. These come before
mission trees (Phase 21); multiplayer (Phase 19) moves to the very end.

### Diplomats and fabricated claims (EU4 style)
- **Diplomats:** every country has **2** (+1 when its chancellor's
  diplomacy skill is high). Shown in the top bar or Diplomacy window as
  "Diplomats 1/2". A diplomat travels to the target (a few days to a few
  weeks by distance) and is busy until its task ends or is recalled.
- **Tasks:** *Fabricate claim* and *Improve relations* (improve
  relations moves to diplomats: it now ties one up while it lasts).
- **Fabricate claim:** on one province that borders you or your
  subjects, or that your ships can reach (a coastal province in or next
  to a sea zone bordering your coast). Takes **about 12 months**,
  longer for rich or distant provinces. Each month there is a small
  chance (about 1–2%) of being **caught**: the claim fails, the diplomat
  comes home, the target's opinion of you drops, you lose a little
  prestige. Not on your own provinces, your subjects' or your allies'.
- **Fabricated claims last 25 years** (shown with the years left);
  claims from the 1453 data and events stay permanent. A claim gives the
  existing **Claim** casus belli.
- **AI:** the same rules. The Historical AI fabricates mainly towards
  its historical goals; the Free AI wherever it wants to expand.
- Saved with the game; deterministic (`GameRandom`); tests.
- **Built (Gemini, Phase 20.9 part 1, PRs #144, #146, #149, #150, 3 Dec
  2026):** `Diplomats.swift` (`DiplomatMission`, `DiplomatTask`,
  `DiplomatRules`, `DetMath` travel 4–45 days), base 2 diplomats (+1 with
  chancellor Diplomacy >= 12), Fabricate Claim (365 days base + richness &
  distance, 1–2% monthly discovery via `GameRandom` dropping opinion -20 &
  prestige -5, 25-year expiry in `ProvinceTable.claimExpiry`; 1453/event
  claims permanent), diplomat-tied Improve Relations (+2–3/month),
  Historical/Free AI diplomat rules (max 1 active fabrication, max 3
  fabricated claims, every 3rd month), Diplomacy window (`Diplomats X/Y`,
  active missions + Recall, `Fabricate Claim...` menu) & Province drawer
  (claim years left / `Fabricate Claim` / `Recall`) in Phase 20 Theme,
  save format v2 (non-optional `claimExpiry`, v1 refused), `DiplomatTests`
  + `GezGodotTests`, and Run 9 balance report (6/6 games to 1550 passed).

### Occupation on the map (EU4 style)
- On the **political map only**, an occupied province keeps its owner's
  colour with **diagonal stripes in the occupier's colour**. Other map
  modes stay clean. Rebel occupation uses the rebels' colour.
- Built in the map shader from a per-province "controller" texture.
- **Built (Claude, Phase 20.9):** a third row of the style texture holds
  the occupier's colour (rebels: the red of their army badges, where a
  risen rebel army stands); stripes about 11 screen pixels apart at every
  zoom, lying flat on the tilted map. CI shots `godot_occupation_war*.png`.

### Game icon (owner's pick E, 3 Dec 2026)
- A red wax seal pressed with a Cinzel "G", two blue silk ribbons, on
  parchment, in a rounded tile with a thin gilt edge; drawn in code by
  `tools/uiart/app_icon.py` (no outside art) into `godot/assets/icon/`
  (`gez_icon.png` 1024 px, `gez_icon.ico` for Windows). Used as the app
  icon on Mac, Windows and Linux and on the start-up splash, in place of
  Godot's default robot.

### Army and fleet badges when zoomed out (owner's pick A, 3 Dec 2026)
- When zoomed out (no province names), **one country's armies whose badges
  would overlap become one badge**: the total men (fleets: "TAG ships")
  with a small round count of how many. Badges of different countries are
  **nudged apart** so none cover another; the selected army keeps its own
  badge; yours, enemies' and the biggest are placed first. Clicking a
  merged badge zooms in, where every army has its own badge again.
  Zoomed in nothing changes. (`godot/scripts/BadgeDeclutter.gd`.)

### Culture and faith names
- The **culture map** names each culture, the **religion map** each
  faith, across the area where it is the majority, curved and sized like
  country names on the political map (one name per culture or faith at
  every zoom; no group names). Small, scattered areas get no name.
- **Built (Claude, Phase 20.9):** the name goes on the biggest connected
  area where the culture or faith is the majority; it needs at least
  9,000 map pixels (about two average provinces) and 30% of all that
  culture's or faith's land, else it counts as scattered. Same Cinzel
  capitals and curves as country names, and no province names in these
  two modes. CI shots `godot_names_{culture,religion}_*.png`.

### Soldiers are real people (EU5 style) ✅ (Gemini, PRs #148, #159, 3 Dec 2026)
- **Every regiment**, not only levies, is raised from a province's
  people and refilled from them. By unit type: infantry, ranged, and levies
  from **peasants**; cavalry partly from **nobles** (25% knights/sipahis),
  the rest (75%) from peasants; artillery and ships' crews from **townsfolk**
  (burghers). Losing cavalry thins out your nobles.
- **Class shortage rule (owner's pick A, 3 Dec 2026):** when a country runs
  short of fit nobles (for cavalry) or fit burghers (for artillery/ships),
  **peasants fill the gap** after taking all available nobles/burghers first
  (from the home province, then nearest owned unoccupied provinces).
- **Losses:** about **a third (33.3%) are wounded** on the winning side and
  go back to their home province over 3 months; fewer (**15%**) after a lost
  battle; **0%** from a destroyed/stackwiped army, sunken ship, or attrition.
  The dead are gone for good: fewer taxpayers and workers, and the province's
  tax and production fall with them.
- **Manpower** is the number of fit men left to call up (eligible class
  shares: 1.5% peasants, 12% nobles, 2.5% burghers, culture-weighted +
  barracks and modifiers, minus war dead, recovering wounded, and those
  already serving). It refills only as wounded recover and `PopulationSystem`
  grows the population back — never on a 10-year or 60-month timer. A small
  country that loses army after army runs out of men, as Albania should.
- Disbanded soldiers (both professionals and levies) go home to their home
  province's pops by social class; mercenaries remain gold-only.
- **UI, saves & balance:** Manpower tooltip (`Breakdowns.manpower`) lists fit
  men by class, currently serving, wounded returning over 3 months, and war
  dead; Province panel (People tab) shows `In service` (serving & wounded
  from that province/state) in the shared Phase 20 Theme. Persisted in
  `SaveGame.swift` format v3 (`ProvinceManpowerTable` SoA; older saves
  refused). Verified by `RealPeopleSoldiersTests` and Run 10 balance report
  (`docs/BALANCE_REPORT.md`: 6/6 games to 1550 passed).

### Encirclement and flanking ✅ (Gemini, PRs #161, #163, 3 Dec 2026)
- **Battle mode (Total War style):** a unit hit from the side or from
  behind loses more **men**, not only morale (side **+25%**, rear **+50%**
  casualties in both melee and ranged combat; resisted by Square and
  Wagon-Laager formations). A unit surrounded by active enemies on 3+
  quadrants (or trapped in a close front-and-rear pincer) loses morale
  steadily and, when it breaks or tries to rout while trapped, is cut down
  or surrenders (`surrendered = true`, **0% wounded** on write-back — dead
  or captured).
- **Auto-resolve (EU4 style):** a battle line with a **frontline width**
  set by terrain (plains/farmland/steppe/desert 100%, forest 80%,
  hills/marsh 75%, mountains 50%) and military tech (`12 + (tech - 1) / 2`,
  minimum 4), infantry and ranged in the centre, cavalry on the **wings**,
  artillery in the **back row** firing over the front at 50% power while
  screened, and excess regiments waiting in reserve to step in as front
  units break or fall. When one army's line is wider than the other's, its
  extra wing units (within flanking reach: 1 slot for infantry/ranged,
  2 slots for cavalry) **wrap around the flanks** and hit the enemy's end
  units (+25% casualties, +25% morale pressure, plus cavalry's +35% wing
  bonus). Both ways of fighting reward the same things: more men, more
  cavalry on the flanks, good ground.
- **No retreat:** `BattleSystem.findRetreatProvince` (up to 4 hops, never
  crossing provinces held by enemy armies) looks for a safe province
  controlled by the country or its allies/subjects/overlord. A beaten army
  (in auto-resolve or battle mode) with no safe province to fall back to
  (surrounded, or all its nearby land occupied) is lost
  (`destroyedNoRetreat = true`, `wasStackwipe = true`, **0% wounded** —
  dead or captured).
- **UI, saves & balance:** Battle Prompt shows frontline width, odds, and
  flanking preview; Wars panel shows Land Battles per war with frontline
  width, flanking side, and `"Surrounded: army lost"`; BattleView shows
  `SURROUNDED!` on encircled units and `"Surrounded: army lost"` /
  surrendered regiments on the result panel (all in Phase 20 Theme, no new
  window). Persisted in `SaveGame.swift` format **v4** (older saves
  refused). Verified by `EncirclementBattleLineTests`, `GezGodotTests`, and
  Run 11 balance report (`docs/BALANCE_REPORT.md`: 6/6 games to 1550
  passed, survival 242–266, 0 crashes).

---

## Languages and culture groups (Phase 20.9, G21 ✅ — PRs #137, #139, #140, #141, #142, #145)

Full specification in `docs/LANGUAGES.md`; data in `data/map/culture_groups.txt`, `data/map/languages.txt`, and `data/map/culture_languages.txt`.

- **Culture groups (58 groups, 277 cultures):** replace the old third column of `cultures.txt` everywhere (accepted cultures, character names, portraits, shields by culture, events, and `RebelSystem.cossackProvinces` restricted to `east_slavic`). Split `maghrebi` out of `arab`, and split `turkic` into `oghuz`, `kipchak`, `central_asian_turkic`, and `siberian_turkic`.
- **Languages (230 total: 217 spoken, 13 prestige, 36 language families):** every culture speaks one spoken language; every country has a primary language (from primary culture) and a **court language** law.
- **Rule over speakers (`LanguageSystem`):** "your languages" = primary language + active spoken court language. Speakers of your languages get satisfaction `+0.02`, same-group non-accepted tax (`0.90`) and manpower (`0.80`), assimilation `×1.5`, and Cultural Separatists strength `×0.75`. Same language family: satisfaction `0`, assimilation `×1.0`. Unrelated language: satisfaction `−0.02`, assimilation `×0.6`.
- **Diplomacy & marriages:** same active court language gives opinion `+10` and marriage acceptance `+10`; same language family gives opinion `+5`.
- **Court language law & prestige languages:** eligible choices are primary language, any spoken language of ≥15% of realm pops, or a state-religion-allowed prestige language (Hebrew never allowed). Law change: 24-month transition (court-language bonuses paused), one-time −10 Nobles loyalty, 20-year cooldown. Active prestige court language grants `+0.05` monthly prestige (scaled to Gez's prestige units) and `+5` Clergy target loyalty, without counting as a spoken language for rule over speakers. 1453 historical overrides in `LanguageSystem.startingCourtLanguageOverrides` (Kazan and Kasimov use Volga Tatar `tatar` as their primary language). Deterministic AI keeps its historical court language unless another choice clearly pays (`aiSwitchMargin = 25`).
- **Culture-change events (`data/events/21_culture_language.txt`):** new event words `culture_convert`, `country_culture`, `court_language` (free), and `culture_language`, plus historical events for Andalusi Moriscos & Maghreb exiles, Novgorodian → Russian, Uzbek adopting Chagatai speech, Anatolian Turkmen → Turkish, and the Ottoman Turkish/Classical Persian court choice after 1520.
- **UI & saves:** Court Language shown as the 12th law in Government; `"speaks <Language>"` lines and satisfaction/assimilation math tooltips in People tab and Religion & Culture; court language in Diplomacy header/tooltip and opinion breakdown. Non-optional save fields in `SaveGame.swift` (per PR #143). Verified across 6 balance games to 1550 (`docs/BALANCE_REPORT.md` Run 8).

---

## Mission trees (Phase 21)

Rules decided by the owner on 1 Dec 2026 (also in the Project doc
`claude/PHASE21_DECISIONS.md`):
- **Shape:** an EU4-style grid of about 5 columns; each mission unlocks
  the one below it (a mission may also need one from another column).
  The whole tree is visible at once.
- **Forks:** exclusive branches exist (Persia: Sunni / Shia /
  Zoroastrian; Ottomans: Kayser-i Rum or Servant of the Two Sanctuaries).
  The lock is **per country, not per name**: if one country forms Persia
  and takes the Sunni path, and a different country later forms Persia,
  that second Persia may take the Shia path.
- **Length:** at least 300 years of play, about 60–80 missions per full
  tree. Few full trees at first.
- **Dates:** case by case; generally no deadline.
- **Full trees (owner, 1 and 3 Dec 2026):** first Spain (Castile /
  Aragon), England, France, Muscovy → Russia, Ottomans, Mamluks, Aq
  Qoyunlu, Qara Qoyunlu, Iran (Persia formable), Granada → Al-Andalus,
  Timurids; then the other major powers: Portugal, Austria, Hungary,
  Venice, Delhi, Vijayanagara, Ming, Joseon, Ashikaga, Ayutthaya, Mali
  and Songhai (23 full trees).
- **Everyone else:** shared regional trees (Italian city, steppe horde,
  Indian sultanate, …) until they get their own.
- **Rewards:** a mix, mostly lasting: claims (permanent, unlike
  fabricated ones), permanent bonuses, events unlocked, formables and
  ruling-system roles; some money or prestige.
- **Forming a nation:** the country switches to the new nation's tree;
  missions it already finished count where the two trees share them.
- **Completing (owner, 3 Dec 2026):** a mission whose requirements are all
  met is **ready**: it glows and the player clicks "Complete mission" when
  they choose (for example to wait before a fork). The AI completes a
  ready mission at once.

### Mission tree screen (owner's pick B, 3 Dec 2026)

Picked from three mock-ups (A: round pictures with details on hover;
**B: the tree on the left and a page for the chosen mission on the
right**; C: wide cards in rows by era). Picture of the pick:
`docs/mockups/missions_B.jpg` (Ottomans, 1453 screenshot underneath; the
paintings in it are rough stand-ins drawn in code).

- **Opening it:** a new `missions` medallion in the **top bar, left of the
  menu button** (owner's pick; the left column is full). Shown for every
  country. When one or more missions are ready it glows (the alert glow)
  and carries a small red disc with the number ready. Tooltip: "Missions —
  2 ready" or "Missions — 6 of 74 done". Medallion picture: a branching
  path of three linked seals, `M12 21v-5M12 16l-6-5M12 16l6-5M6 11V7M18 11V7M4 5a2 2 0 1 0 4 0a2 2 0 1 0-4 0M16 5a2 2 0 1 0 4 0a2 2 0 1 0-4 0M10 18a2 2 0 1 0 4 0`
  (add `'missions'` to `ICONS` / `MEDALLIONS` in
  `tools/uiart/ui_art_concept.py` as new last entries, built after the
  ruling medallions so older art never changes).
- **Window:** `godot/scripts/MissionsPanel.gd`, a `PanelContainer` added
  with `main.add_window`, from the left column to the outliner (at
  1440 × 900 about x 80–1130, the full height under the top bar; at
  1280 × 800 the same edges). Phase 20 Theme only: `GezStyle.title`
  banner "Missions of <country>" with `close_button`, "Card" sections,
  "Heading" labels, "Warning" strip, gold buttons. No colour or stylebox
  overrides except the ones named here.
- **Summary line** under the banner (bold ink): "6 of 74 done · 1 ready";
  after a fork is taken, "· Branch: Kayser-i Rum".
- **Left: the tree** (about 600 px wide, `ScrollContainer`, vertical
  scrolling only):
  - Five columns, each headed by its name in red Cinzel capitals ("Heading",
    about 12 px; wraps to two lines).
  - Each mission: a **16:9 picture, 104 × 59 px**, with a thin two-tone
    gold frame (inner `#966834` 2 px, outer `#5C3E1E` 1 px), and its name
    under it centred (EB Garamond bold 14, at most two lines, then "…").
    Rows about 166 px apart, so four rows show at 900 px tall.
  - **States** (seal at the picture's top-right corner, made like the
    trait seals):
    - *Done:* green wax seal with a cream tick.
    - *Ready:* the alert glow behind the picture and a gold seal with "!".
    - *In progress* (a timed part is running, such as a diplomat
      fabricating a claim): a dark red bar along the bottom of the
      picture showing how far it has got.
    - *Open:* plain.
    - *Locked* (the mission above isn't done): picture in sepia and dimmed,
      name in soft ink, regular weight.
    - *Closed* (the other side of a fork was taken by this country): picture
      tinted dull red, red seal; the page says which choice closed it.
  - **Arrows:** gold lines with small arrowheads from the bottom of a
    mission's name to the top of the picture it unlocks; a line that
    changes column goes down, across and down. Lines into locked
    missions are thinner and greyer. Drawn in one `_draw()` behind the
    pictures.
  - **Forks:** a small dark-red disc with a gold rim and "or" in cream
    Cinzel sits between the two (or three) exclusive missions.
  - **Choosing:** a click selects a mission: a red 3 px outline round
    picture and name with a faint red tint. When the window opens it
    selects the first ready mission, else the first open one, and
    scrolls so it is in view.
- **Right: the mission page** (a "Card", about 360 px wide, full height):
  - The painting at full width, 16:9, same frame.
  - A red banner with the mission's name.
  - An italic line: "<column> · <state>" ("needs 2 more", "ready",
    "in progress", "done 14 March 1461", "closed by Kayser-i Rum").
  - The description (EB Garamond 15, ink): two to four sentences.
  - **REQUIREMENTS** ("Heading"): one line each with the Theme's check box
    picture (`check_on.png` / `check_off.png`); met lines in ink, unmet in
    soft ink; counts in brackets ("Own Thessaloniki, Athens, the Morea and
    Trebizond (2 of 4)"). A running timed part adds a red italic line
    ("Diplomat at work in Durrës: 7 of 12 months").
  - **REWARDS** ("Heading"): one green line each, starting "+ ", in plain
    words ("Permanent claims on every province of Albania", "Role in the
    Kurultai: Protector of the Girays").
  - **Fork warning** (only on fork missions): the "Warning" strip, gold on
    dark red: "Choosing this closes “Servant of the Two Sanctuaries” for
    this realm. A realm that forms the Ottoman crown later may choose
    again."
  - **Button** at the bottom: "Complete mission" (gold, enabled only when
    ready); otherwise disabled with "Not yet: 2 requirements left"; for a
    done mission no button, just the date in the italic line.
- **Pictures:** each mission names a picture in its data (`picture =`):
  its own painting in `godot/assets/paintings/missions/<key>` (list of
  124 pictures to paint in `docs/ART_PROMPTS.md`, "Mission pictures").
  Until a real picture exists there, every mission shows the parchment
  placeholder with a large gold `"?"` (Phase 20 look, no fallback to
  shared event paintings), both in the tree and on the right-hand page.
  Adding a file in `godot/assets/paintings/missions/<key>` replaces the
  `"?"` automatically.
- **Data from the game:** one bridge call `getMissionTreeData()`
  returning the country's tree (columns, missions with key, name,
  column, row, picture, state, progress 0–1, requirements with met /
  count text, rewards text, fork group, unlocks, done date) and one action
  `completeMission(key)`. Polled like the Imperial Diet and rebuilt only
  when its signature changes.
- **Persistence & AI:** mission progress (completed missions, active
  branch locks, modifiers, and completion dates) is saved in save format
  **v5** (older saves are refused). The **Historical AI** follows its
  country's mission tree (historical branch at forks), while the **Free
  AI** may pick any open branch; both AI modes complete ready missions
  automatically.
- **Built (PRs #162, #165, #166, #167, #168):** 47 trees / 2,364 missions
  total — 23 major powers (27 trees including formables, 1,764 missions,
  65–74 each; Ottomans = 74) and 20 regional trees (600 missions) covering
  all 415 1453 countries.
- **CI screenshots:** `godot_missions.png` (Ottomans with a few missions
  done, two ready, and a fork in view) and `godot_1280_missions.png`;
  verified against `docs/mockups/missions_B.jpg`.

## Multiplayer (Phase 19, Claude, PRs #172–#179)
- **Lockstep.** Every computer runs the whole simulation. Only player
  orders travel. The host numbers orders into *steps* (orders, then at most
  one day); every computer runs the same steps in the same order. Peers
  acknowledge steps; the host runs at most 30 steps ahead of the slowest.
  Any player may pause; only the host sets the speed.
- **Every action is an order** (`PlayerOrder`, about 80 kinds, run by
  `OrderExecutor`). `GameSession.perform(order)` runs it at once in single
  player and queues it in multiplayer. New player actions must go through
  it. System orders: a player left; a battle's time limit ran out.
- **Same result everywhere.** Campaign maths uses `DetMath` (exp, log,
  pow, asin, distances), never the platform's; randomness only through
  `GameRandom`. Golden-bit tests run on Linux, Mac and Windows.
- **Desync check.** Each month every computer sends a checksum of 26 named
  parts of the world; a mismatch names the first part and item that
  differs and shows "Out of sync" in the Players window.
- **Online through Epic Online Services**: anonymous device sign-in (no
  Epic account), lobby found by join code (`KZ7-QM4` style: 6 letters and
  digits without look-alikes), peer-to-peer with Epic's relays as
  fallback. No backup server of our own (owner, 3 Dec 2026).
- **Local network play** without Epic: Godot ENet on port 47850, games
  announced on UDP 47851.
- **Battles fought by hand** (host's choice per game): *pause* (everyone
  waits, with a time limit of 1–15 minutes, then auto-resolve), *auto-resolve
  only*, or *watch* (other players see the battle live). Battle commands
  are orders too, so every computer plays the same battle.
- **Saves.** A multiplayer save remembers who played which country; the
  host can continue it and players get their old seats back. Saves are
  refused during a hand-fought battle.
- **Screens** (owner's picks, 3 Dec 2026): "Play with Friends" on the main
  menu (host online, join by code, games on this network); the lobby on the
  map like the nation picker; a Players window in game (who is connected,
  what everyone waits for, chat).

## Alerts and work in progress (owner, 5 Dec 2026, after playing v0.3)
- **Work in progress shows in the outliner** (mock-up A,
  `docs/mockups/alerts_progress_A.jpg`): sieges, building work and
  diplomats each have a bar and the time left; a Diplomats section says
  "n of m busy". Clicking a row jumps there. Recruiting is instant, so it
  has no section.
- **New alerts** (owner's picks: idle helpers, things you can do,
  warnings; not "finished work"):
  - green: a diplomat is free; you can build (nothing under way and money
    for a building; points at your most developed province where one
    fits); a mission is ready; a crown is ready;
  - amber: idle armies or fleets (only while at war: standing still, not
    besieging, fighting or retreating); manpower under 25%; a fabricated
    claim ending within a year;
  - red: a war declared on you (30 days); armies starving (more men in a
    province than it can feed).
  The slower checks (build, mission, crown, claims) are worked out once a
  day or when money, building work, missions or crowns change.

## The dark look and the UI rework (owner, 5 Dec 2026, after playing v0.3)
The owner's complaints: hard to find things, and the look. Picks:
- **Darker, like EU4/EU5**: cream text on near-black panels with gold
  edges; gold headings (was deep red on parchment). One theme
  (`GezTheme.gd`) gives every screen the look.
- **Main screen: five named tabs under the top bar** (Realm, Economy,
  Military, Diplomacy, Records); each drops down its screens with a
  one-line description (`docs/mockups/dark_main_B.jpg`). The medallion
  column is gone (kept hidden as the record of badges and glows). Map
  modes stay icons only.
- **Province window: a wide strip along the bottom**, EU4-style: facts on
  the left, building tiles with levels and progress in the middle, Build /
  Recruit / Ships on the right (`dark_province_B.jpg`).
- **Diplomacy: clicking another country's land brings up all its
  diplomacy, like EU4**: opinion, relations, and every action named
  (improve relations, fabricate a claim on that province, alliance,
  marriage, embargo, war); the full Diplomacy window (country list,
  Diplomats & Claims, Wars & Peace tabs) stays for lists
  (`dark_diplomacy_A.jpg`, `dark_diplomacy_card_B.jpg`).
- **Economy: one window with tabs** Budget / Trade Routes / Markets /
  Loans; routes show running or paused, how much gets through, and profit
  (`dark_economy_B.jpg`).
- No "Play as …" button during a game.
## Trade fixes (owner's pick, 5 Dec 2026, after playing v0.3)
The trade report (CI `only=trade`, `TradeReportTests`) showed, for Venice
run like a player over 30 years: its 1453 routes lost money from the first
month and never stopped (−20 a month); the computer grew from ~100 to ~1,000
routes, so crowded links let through only a quarter to a half of Venice's
goods; and buying and selling closed the price gaps routes live on.
Fixes ("repair + merchant's cut"):
- **Merchant's cut:** merchants keep 10% of what they sell on top of the
  price gap, so a busy, short route still earns something.
- **Losing player routes pause** after 3 losing months (amber alert "Trade
  route paused"); a paused route moves nothing and resumes by itself when
  the trip pays again. Computer routes still cancel after 6 losing months.
- **No new computer routes on full links.**

## After playing v0.4 "Skanderbeg" (owner, 5 Dec 2026)
Asked as multiple-choice questions, all at once; decisions also in the
Project's `claude/V05_DECISIONS.md`.

### Province window: tabs that fit (owner's pick A)
- The bottom strip **never scrolls**. Left: name, owner and the key
  numbers (development, population, unrest, supply, fortress, worth).
  Right: four tabs **Overview** (holder, claim, land, rivers, holy sites,
  institutions, buildings as small cards, Build...), **Economy** (market,
  goods made, worth, needs met), **People** (cultures and faiths, top 5 / 4
  with the rest on hover, classes, conversion, assimilation, health and
  harvest, unrest), **Military** (soldiers from here, levies and
  recruiting, fortress and siege, port and ships).
- The build menu, shipyard and recruit list open in a small window just
  above the strip; anything else that does not fit goes behind
  **More...** (`docs/mockups/province_tabs_A.jpg`; CI shots
  `godot_province_{overview,economy,people,military}.png`).
- **Clicks by zoom:** close up, a click opens only the province. Zoomed
  out (once the big country names show, `MapScale.look(zoom) < 1.1`), a
  click opens that country's Diplomacy, or your Realm (Government) window
  for your own land.

### Declaring war: who fights, and calling allies
- The declare-war part of Diplomacy shows **Your side** and **Their
  side**: subjects, coalitions, the Emperor, the Son of Heaven, the
  Shogun's loyal shugo (all join at once), the target's allies (it calls
  them at once) and your allies. Each has a drawn **check** (will join) or
  **x** (won't), soldiers, and the reasons on hover.
- **Your allies have tick boxes**; ticked allies are called as you
  declare. A refusal still **breaks the alliance** (trust −25, as before).
- The joining rules live in one place, `World.warBelligerents`, used by
  `declareWar` and `World.previewWar`, so the preview always matches.

### Fog of war
- You see your own provinces and those next to them, what your **allies,
  subjects and overlord** see the same way, and the land and sea around
  your and their **armies and fleets**.
- In fog: armies and fleets hidden; garrison, buildings, building work and
  troop numbers withheld; land slightly dimmed (style texture row 3).
  Map, owners and borders stay visible.
- **Computer players see everything**; fog is display only and never
  changes the game. Per human player in multiplayer.
- **Fog of war** check box in New Game, on by default; saved with the game
  (`World.fogOfWar`, save format 6).

### Suggested trade
- **Suggested trade** list (best 8 routes you could open now, with yearly
  profit and capacity; one click to open).
- **Game runs X%** slider: each month the game keeps that share of your
  trade capacity filled (at most 3 new routes a month), drops its own
  routes that pause or lose money 2 months running, and trims them if the
  share is lowered. Your own routes are never touched.
- **Aim for Profit** (most earned per capacity after the merchant's cut,
  transport and tolls; imports and exports from your markets) or
  **Shortages** (goods your own markets lack, never at a loss).
- **Stop** (share 0): the game's routes stay and become yours.
- Computer countries never use it (share 0), so AI-only games are
  unchanged.

## Phases 22–28 (owner, 5 Dec 2026)
Owner's answers to multiple-choice questions after v0.5's changes; plan in
ROADMAP "Phases 22–28". Who builds each: the owner decides. Play-test
build v0.5 after all of them.

- **Order:** peace deals, plots, spies, Great Powers and Ages, console and
  cheats, custom nations, ironman and achievements (owner's order, with
  the two new ones placed before ironman because ironman depends on them).
- **Peace deals:** accept/refuse meter with reasons; reparations, break
  alliances, release nations, make subject, change religion, humiliate;
  separate peace; the computer offers white peace or status quo when a
  war stalls. Built (Phase 22, Claude, 5–6 Dec 2026), details below.

### Phase 22: peace deals as built (owner's picks, 5 Dec 2026)
- **Humiliate:** prestige swap. Loser −25 prestige and −1 stability, winner
  +25 prestige; the loser's opinion of the winner −50. Costs 15% war score
  (`PeaceModel`).
- **Change religion:** only in holy wars. Costs 1.5 × the loser's
  development (15–75%). The loser's state religion becomes the winner's;
  its provinces keep their faith. The accept meter gives "Faith at stake"
  −15.
- **Status quo:** each of the two signatories keeps the other's provinces
  it occupies, but only its own cores and claims; other land goes back.
  Worth the war score of what the winner gains minus what it gives up
  (never below 0).
- **Separate peace (EU4 rule):** a deal between the two war leaders ends
  the war. A war leader may make peace with any enemy, who leaves the
  war. An ally may only deal with the enemy war leader, may only ask for
  white peace (or status quo), and then the ally leaves. Two allies
  cannot make peace with each other (`Diplomacy.peaceScope`,
  `War.peaceTarget`).
- **Accept meter:** new reasons are allies still fighting −10 (their
  side has more soldiers) or allies losing too +5 (ours has twice
  theirs); fear of your might +5 (3× their development) or +10 (6×);
  leaving someone else's war +5; one enemy fewer +10 (an ally leaving).
  `peaceAdvice` gives the points short of a yes and the cheapest demand
  to drop, or the dearest ones in turn. It also says when they would
  refuse even white peace.
- **The computer's offers to a player:** at most one every 6 months of
  war. A stalled war (24+ months, war score under 15% either way) gets
  status quo when that leaves the computer better off, otherwise white
  peace. A computer losing by 10%+ offers land the player's side occupies
  (the player's cores and claims first, then the smallest), then gold,
  worth about two thirds of the player's war score. A player fighting as
  an ally in a stalled war is offered a white-peace way out. Offers can
  give the player terms (the player is the winner).
- **Computer separate peace:** a computer war leader takes a fully
  occupied enemy ally out of the war (its cores and claims and gold, up
  to 50%; it always keeps a province) and drops enemy allies with no land.
- **Peace window (owner's pick A):** wide window over the Wars window;
  enemy buttons; the meter with advice in words; demands left, reasons
  and the treaty right; White peace / Cancel / Send always visible; fits
  1280 × 800.
- **Plots:** full CK3 set (murder, claim a throne, coup, sway or seduce,
  blackmail); everyone plots, including against the player; when found
  out, the victim chooses (imprison, execute, exile, forgive) and others'
  opinion follows. Engine & AI built (Phase 23, Gemini, PRs #204 & #208,
  6 Dec 2026); UI awaits Claude's mock-ups.

### Phase 23: plots and intrigue as built (owner's picks, 6 Dec 2026)
- **Measured CK3 pace (`PlotModel`, `PlotSystem`):** base progress 4.5%/month
  (1.5–16%/month with plotter Intrigue vs target/Spymaster defense and
  helpers), so typical plots take 1–2 years. Success at 100% progress caps
  at **85%** (10–85%). Secrecy starts around 85, drops by 7 per recruited
  helper, and drives monthly discovery risk `(100 − secrecy) × 0.0018`,
  boosted +20% when the target's Spymaster is on home defense.
- **Own RNG stream & struct-of-arrays (`IntrigueState`):** plots, secrets,
  hooks, prisoners, and exiles live in SoA tables and draw exclusively from
  `World.beginPlotRandom` / `endPlotRandom`, keeping all other systems' luck
  unchanged. Save format bumped to **v7** (older saves refused).
- **Full set of plots:** **Murder** (kills target, creates `.murderer`
  secret), **Claim Throne** (25-year `CasusBelli.succession` + capital
  claim), **Noble Coup** (deposes and imprisons ruler, installs plotter,
  −1 stability, or triggers noble revolt), **Sway** (+20 favour/opinion),
  **Seduce** (+35 favour, +25 opinion, creates `.adulterer` secrets for
  both), **Blackmail** (requires a known secret; grants a 10-year **Hook**
  to demand up to 50 ducats, force target to abandon their plot against you,
  or force them to join your plot as a helper).
- **Secrets (real deeds + Spymaster digging):** secrets come from actual
  deeds (murder, affair, uncovered conspiracy, illegitimate birth) and from
  assigning your Spymaster to dig at a foreign court (`setSpymasterDigTarget`;
  default `nil` = home defense).
- **Folded vassal plot:** removed the old flat 1%/month `VassalSystem.plot`
  roll; scheming vassals below −50 opinion with Intrigue 8+ now start real
  Murder plots through `PlotSystem`.
- **Found out punishments (balanced CK3 trade-offs):** **Imprison** (locks
  plotter up cleanly, revokes vassal holdings if same realm, −10 foreign
  opinion), **Execute** (kills plotter, +5 prestige, −20 dynasty/plotter
  country opinion, −15 favour/opinion with Kind/Just vassals and rulers),
  **Exile** (strips holdings and personal gold to crown, moves to foreign
  court, −5 family/plotter country opinion), **Forgive** (+5 prestige, +15
  opinion/favour with vassals and plotter country, +7 with neighbours).
- **Computer plotting (`PlotAISystem`) & warnings:** computer rulers,
  disgruntled great vassals, ambitious heirs, and rivals plot by the exact
  same rules against AI and human players (no special cap). When a target's
  Spymaster beats the suspicion roll (2.5× discovery chance at ≥ 25%
  progress), a `plotSuspected` warning alert fires; full exposure raises
  `plotDiscovered` and queues `PendingPlotDiscovery` for human victims.
- **Multiplayer:** all player actions (`startPlot`, `abandonPlot`,
  `invitePlotHelper`, `setSpymasterDig`, `useHook`, `resolvePlotDiscovery`)
  go through `PlayerOrder` / `OrderExecutor`, and `intrigue` is hashed in
  `WorldChecksum`.
- **UI (owner's picks, 6 Dec 2026): Plots screen B and "Found out" Y.**
  Pictures: `docs/mockups/plots_B.jpg`, `docs/mockups/plot_found_out_Y.jpg`
  (portraits there are today's stand-ins). Dark UI, same frame, fonts and
  buttons as Court and the peace window; fits 1280 x 800.
  - **Opening it:** a Plots medallion in the Realm menu (and the top-bar
    alerts for `plotSuspected` / `plotDiscovered` open it); "Start a plot"
    also on a character's page in Court and Diplomacy.
  - **Plots screen B ("Intrigue"), two columns, no tabs:**
    - Header: spymaster name and Intrigue, and a drop-down for his job:
      "Guarding the court" (`setSpymasterDig` target none) or "Digging at
      <country>" (pick a foreign court).
    - **Left, "Your plots · n of 2":** one card per plot: target portrait,
      kind and target name, Progress bar (gold) with %, Secrecy bar (blue)
      with %, helpers' small portraits (up to 5), success chance when ready
      (`PlotSystem.successChance`), monthly discovery risk on hover
      (`monthlyDiscoveryChance`). Below: **Start a plot…** (kind, then
      target, showing what each kind needs, e.g. blackmail needs a known
      secret), **Invite helper…** (candidates with acceptance chance,
      tick boxes "Bribe 25 gold" and "Use a hook"), **Abandon…**.
    - **Right, "Against you":** a red warning card for each suspected plot
      (`suspectedPlots`): kind if known, "suspected n months ago", plotter
      name or "unknown: your spymaster is digging", a rough ripeness bar,
      and **Set spymaster to guard you**. Then **Secrets you know** (owner
      portrait, name, secret kind; **Use hook ▾**: demand gold, make them
      abandon their plot, force them to help yours) and **Prisoners &
      exiles** (who, where, since when).
    - Every number explains itself on hover, like the rest of the game.
  - **"Plot uncovered" Y (judgement scene):** a modal over the map when a
    `PendingPlotDiscovery` is for the player. Title "Judgement", a line
    saying what was uncovered; your portrait small on the left, the
    plotter large in the middle (name, post, plot kind and how far it
    got), helpers' small portraits on the right; one sentence of story.
    Four round medallions, **Imprison, Execute, Exile, Forgive**, each
    with its real effects under it in green/red (from `PlotModel`);
    clicking one selects it (gold glow), then **Pass judgement** sends
    `resolvePlotDiscovery`. "Other rulers will hear of what you choose."
    Pausing: the game pauses while it is open in single player; in
    multiplayer it follows the host's pause rule like other choices.
- **Spies:** EU4 networks plus the CK3 spymaster's skill; see through fog,
  steal technology, sabotage and unrest, help plots and claims. **Built (Phase 24,
  6–7 Dec 2026, PRs #217, #221, #223, #226), details below.**

### Phase 24: spies and espionage as built (owner's picks, 6 Dec 2026)
- **Spy networks & Spymaster integration (`Spies.swift`, `SpySystem.swift`):**
  - EU4-style **0–100** network strength growing at **+2.5/month** base
    (`+0.20` per own Spymaster Intrigue above 8, `−0.15` per target Spymaster
    Intrigue above 8, clamped to `0.5–6.0/month`).
  - **Fits with Phase 23's Spymaster jobs:** your Spymaster oversees all spy
    networks alongside `Guarding the court` or `Digging for secrets`; digging
    at the same country where you have a network gives that network **+25%
    growth speed**.
  - **Cap & decay:** up to **2 active networks** (**3** if Spymaster Intrigue
    ≥ 14). Stopped networks decay **−2.0/month** until removed at 0.
  - **Storage & RNG:** copy-on-write heap-backed struct-of-arrays
    (`EspionageState`, 8 bytes inline on `World`; `IntrigueState` also moved
    to CoW heap storage in #217 for macOS thread stack headroom), dedicated
    split RNG stream (`World.beginSpyRandom` / `endSpyRandom`), hashed in
    `WorldChecksum`, saved with no old-save fallbacks.
- **Passive perks (no spend):**
  - **See through fog of war:** automatically reveals an infiltrated country's
    provinces, armies, and fleets while network strength is **≥ 50**
    (`FogOfWar.visibility(for:in:)` — per-player, display-only, lockstep-safe).
  - **Faster claims:** up to **−25%** claim fabrication work days at 100
    network (`Diplomats.swift`).
  - **Stronger foreign plots:** up to **+15%** monthly plot progress and
    **+10%** plot success chance at 100 network (`PlotSystem.swift`, still
    respecting the 85% cap).
- **Active covert actions (owner's pick: balanced EU4 mix):**
  - **Sabotage Reputation** (35 network): −15 prestige and −20 opinion from all
    neighbouring countries (3-year cooldown per target).
  - **Back Rebels** (45 network + 40 ducats): +30% progress to the target's
    strongest brewing rebel faction, or +10 spy-fomented unrest for 2 years in
    up to 3 restless provinces (`UnrestCause.espionage` / `"Foreign spies"`).
  - **Sabotage Building** (55 network + 30 ducats): cancels active construction
    in the chosen province or downgrades its highest-level building by 1 level.
  - **Steal Technology** (60 network, 5-year cooldown): when the target is ahead
    on a track, grants **+25%** of one tech level's research points on that track.
- **Discovery, penalties & Espionage Casus Belli:**
  - While building (at ≥ 25 strength): **1.5%–3.5%/month** base risk; active
    actions roll **15%–25%** immediately. Both shift by own vs target Spymaster
    Intrigue and rise **+20%** when the victim's Spymaster is guarding the court.
  - Being caught cuts network **−25**, freezes building for **6 months**, and
    drops victim **opinion −25** and **trust −10**.
  - **2 catches within 10 years** grant a **5-year Espionage Casus Belli**
    (`CasusBelli.espionage`): Superiority war goal, no stability hit, **50% less
    Aggressive Expansion** on peace demands.
- **Computer spies & player warnings (`SpyAISystem.swift`):**
  - AI realms follow the exact same rules and odds against players and AI alike,
    targeting war enemies, hostile neighbours/rivals, and nearby tech leaders
    (never allies, subjects, or overlords), firing actions sparingly.
  - Top-bar alerts `spySuspected` (whispers of a foreign network ≥ 30) and
    `spyCaught` (caught spies or sabotage in the last 90 days) warn human
    victims just like Phase 23's plot alerts.
- **UI (owner's pick B, PR #226):**
  - One tabbed **Intrigue** window (`PlotsPanel.gd`) with pressed-gold
    **Plots** and **Spies** tabs sharing the Spymaster header and job picker;
    left column shows network cards, passive perks, `+ Build Spy Network...`,
    and the red **Against You · Counter-Espionage** card; right column shows
    the 4 covert actions and recent incidents / Espionage war causes.
  - `DiplomacyPanel.gd` adds a `Build Spy Network` / `Spy Network (N/100)`
    button on every foreign country; `spySuspected` / `spyCaught` alerts jump
    straight to the Spies tab. Verified in CI screenshots `godot_spies.png`
    (1440 × 900) and `godot_1280_spies.png` (1280 × 800).
- **Great Powers:** EU5 perks and duties and ranking screen, plus EU4's
  right to intervene in wars and a stronger say in peace. **Built (Phase 25,
  6 Dec 2026, PRs #205, #211), details below.**
- **Ages:** Discovery, Reformation, Absolutism, Revolutions, each with
  rule changes and goals that earn splendor for age bonuses. **Built (Phase 25,
  6 Dec 2026, PRs #210, #211), details below.**

### Phase 25: Great Powers and Ages as built (owner's picks, 6 Dec 2026)
- **Great Power score (owner's pick: balanced mix):** independent landed realms
  only; `development (+ 50% of direct subjects' development) + army (1.5 per
  1,000 soldiers) + monthly income (×2.0) + total tech (×8.0 per level)`.
  Ranked monthly (`GreatPowersSystem.refreshRankings`), deterministic tie-break
  by development then country index.
- **Perks, duties & grace period (owner's pick):**
  - **Diplomats:** `#1–#4` gain **+2 diplomats**, `#5–#8` gain **+1 diplomat**
    (`DiplomatCapacityComponents.greatPowerBonus`).
  - **Prestige:** monthly prestige scales from **+0.50/mo at #1** down to
    **+0.15/mo at #8** (`FaithSystem.runMonthly`).
  - **Grace period:** dropping out of the top 8 grants **60 months (5 years)**
    of grace (effective rank `#8` perks); lost immediately if annexed or
    subjugated.
  - **Duty:** declining (or letting expire after 60 days) a call to arms costs
    a Great Power **−25 prestige** on top of the broken alliance / trust loss.
    Human allies receive a `PendingCallToArms` answered via
    `PlayerOrder.answerCallToArms`.
- **War intervention (owner's pick: balance of power):** a Great Power with no
  truce against the enemy war leader may intervene via
  `PlayerOrder.interveneInWar` when (a) both sides have Great Powers and the
  enemy side has strictly more (e.g. 2 vs 1), OR (b) a Great Power is beating a
  smaller non-GP realm in reach (neighbour or same region) by **25%+ war score**.
  AI Great Powers intervene sparingly (12%/mo when not already at war, army ≥ 8k,
  total GPs in war < 3, hostile opinion ≤ −25 or AE ≥ 25).
- **Stronger say in peace (owner's pick):** **+10** accept-meter clout against
  non-Great Powers (**+5** against lower-ranked Great Powers) in
  `evaluatePeaceOffer`, plus **15% cheaper** (`#1–#3`) or **10% cheaper**
  (`#4–#8`) war-score demand costs against non-Great Powers in
  `peaceDemandCost`, keeping Phase 22's EU4 separate-peace rules intact.
- **Ages & historical triggers (owner's pick):**
  - **Age of Discovery** (1453 – Reformation): claim fabrication work time −20%,
    trade route profits +10%.
  - **Age of Reformation** (starts automatically when `faith.reformationStarted`
    triggers, ~1517–1530, until 1610): Holy War peace cost −15%, Holy War AE
    −15%, missionary strength +25%.
  - **Age of Absolutism** (1610 – 1710): stability cost −15%, province peace
    cost −10%, AE monthly decay +15%.
  - **Age of Revolutions** (1710 onward): non-accepted culture unrest +1.5,
    tech research speed +10%, army morale +15%.
- **Goals, splendor & bonuses (owner's pick):** 6 historical goals per Age
  (**+1 base + +2/mo per met goal** splendor); 6 bonuses per Age (**400 splendor**
  each, resetting when a new Age starts). Players unlock bonuses via
  `PlayerOrder.unlockAgeBonus`; AI spends splendor deterministically through
  `GameRandom`.
- **Saves & determinism:** `GreatPowersState` and `AgesState` use copy-on-write
  struct-of-arrays storage (8 bytes inline on `World`), persisted in saves
  (**format v9**, older saves refused), and hashed in `WorldChecksum`.
- **Screens (owner's pick A, PR #211):** one tabbed **"Great Powers & Ages"**
  window (`GreatPowersAgesPanel.gd`, fits 1280 × 800, opened from Diplomacy,
  Records, or a compact **AGE OF ...** pill in the top bar) with score breakdown,
  Pending Calls to Arms, Wars Open to Intervention, and the two-column Ages
  Goals & Bonuses page. Verified in CI screenshots `godot_1280_great_powers.png`
  and `godot_1280_ages.png`.
- **Console and cheats:** ~ key console (EU4 style); resources, map and
  countries, characters and events, view and debug. Cheats turn off
  achievements; console locked in ironman and multiplayer. **Built (Phase 26,
  6 Dec 2026, PRs #216, #219), details below.**

### Phase 26: console and cheats as built (owner's picks, 6 Dec 2026)
- **Activation & locks (owner's pick):** ready right away on the `~` key in
  any single-player non-ironman game (like EU4; no Settings switch required).
  Locked in multiplayer (`GameSession.isMultiplayer`) and Ironman
  (`world.ironman`, hooked now for Phase 28). All commands run through
  `GameSession.executeConsoleCommand` in pure Swift (`ConsoleEngine.swift`),
  never by poking data from GDScript, and all randomness goes through
  `GameRandom`.
- **Cheated mark & display (owner's picks):**
  - Only commands that change the world or reveal hidden info (`fow`,
    `ai_plans`, `reveal_secrets`, `tag`, and all mutating commands) mark
    `world.cheated = true`. Viewing/speed commands (`help`, `stats`, `speed`)
    and failed/bad-input commands do **not** mark the game as cheated.
  - Shown via a one-time notice in the console (`"Achievements disabled for
    this game."`), a quiet `CHEATED · Achievements off` pill in the console
    header, and a `[Cheated]` tag on the save in the Load Game list.
  - Both `cheated` and `ironman` are saved in `SaveMetadata` and
    `SaveSnapshot` (**save format v11**, no fallbacks for old saves).
- **Commands (28 commands + aliases, with `Tab` auto-complete & `↑/↓` history):**
  - **Resources:** `cash <amount> [tag]` (`money`), `manpower <amount> [tag]`
    (scales province peasant pop and refreshes Phase 20.9 real-people
    manpower), `prestige <amount> [tag]`, `stability <amount> [tag]`,
    `legitimacy <amount> [tag]` (adjusts crown power),
    `tech <levels> [adm|dip|mil|all] [tag]`.
  - **Map & countries:** `give_province <province> [tag]` (`own`),
    `take_province <province> [tag]`, `annex <target_tag> [receiver_tag]`,
    `release <tag>` (releases from cores or frees a subject),
    `tag <country_tag>` (`play`).
  - **Characters & events:** `kill_ruler [tag_or_character]` (`kill`),
    `make_ruler [tag] [dip mar stew int lrn]` (`ruler`),
    `event <event_id> [tag]`, `mission <mission_key> [tag]` (`finish_mission`),
    `war <defender_tag>` / `war <attacker_tag> <defender_tag>`,
    `peace [tag1] [tag2]` (`end_war`).
  - **Intrigue, Great Powers & Ages:** `plot_start <kind> <target_char_or_tag>
    [plotter_tag]`, `plot_end [plot_id|all] [tag]`, `reveal_secrets [tag]`,
    `gp_score <amount> [tag]` (copy-on-write `GreatPowersState.scoreBonus`),
    `age <discovery|reformation|absolutism|revolutions>`,
    `splendor <amount> [tag]`.
  - **View & debug:** `fow [on|off]` (`fog`, `ti`) [cheat],
    `ai_plans [tag]` [cheat], `speed <0..5|pause>` [view],
    `stats [tag|world]` [view], `help [command]` [view].
- **Console screen (owner's pick A, PR #219):** EU4-style top-left floating
  drawer (`ConsolePanel.gd`, `620 × 336 px` below the top bar) in Gez's dark
  obsidian + gold hairline frame, scrollable colour-coded log, quiet
  `CHEATED · Achievements off` header pill, input bar with `↑/↓` history, and
  live clickable auto-complete dropdown below (`Tab` to accept). Verified in
  CI screenshots `godot_console.png` (1440 × 900) and `godot_1280_console.png`
  (1280 × 800).
- **Custom nations:** flag from patterns, emblems and colours; name and
  map colour; religion, culture, ethnic group, court language;
  government, rank, ruler and heir; starting tech and mission tree style.
  Provinces taken from others; point budget with a sandbox switch;
  allowed in multiplayer and ironman, achievements only within budget.
- **Ironman and achievements:** EU4-style ironman (one autosaved save, no
  reloading, New Game choice); about 40 achievements (easy, historical,
  very hard) that count only in ironman.

### Phase 27: custom nations as built (owner's picks, 6–7 Dec 2026)
- **Point budget & presets (`CustomNationBudget`):** selectable presets **200
  (Standard) / 400 (Generous) / 600 (Grand) / 800 (Imperial) / Infinite
  (Sandbox)**. Point costs: provinces `2 + development`, rank `0 / 25 / 60`
  (Duchy / Kingdom / Empire), ruler & heir skills above `5` at `4 pts` each,
  traits `+5` to `+15`, starting tech above capital's regional baseline
  `20 pts` per level. Soft cap of **25 provinces** in budgeted modes,
  unlimited in Infinite (sandbox). Achievement eligibility
  (`world.customNationWithinBudget`, saved in `SaveMetadata` and `SaveSnapshot`
  for Phase 28) is `true` only when every custom nation stays within **200
  points**, **25 provinces**, and is not Infinite.
- **Governments, ranks & characters:** all 5 governments (Monarchy, Republic,
  Theocracy, Steppe Horde, Tribal) and all 3 ranks (Duchy, Kingdom, Empire via
  `CountryTable.rankOverride`) allowed; republics and theocracies skip the
  heir. Ruler & heir use Phase 29 diploid genes (`CustomCharacterLooks.swift`:
  17 Face / Colouring & Hair / Body sliders, deterministic "Roll again" via
  `GameRandom`, live full-body 3D preview via `Portrait3D.gd`) plus 5
  deterministic starting council advisors.
- **Starting forces, people & diplomacy:** treasury `max(50, 3 × totalDev)`,
  standing army (~60% force limit at capital, min 3,000 men), and a small
  coastal fleet if holding coastal ports. The **capital** converts to the
  custom nation's culture and religion; other picked provinces keep their 1453
  pops. Displaced owners lose cores on taken provinces with no Day-1 grudge,
  relocate capitals/armies/fleets, and wiped-out tags clean up via
  `RulingEngine.countryVanished`. If the capital belonged to an HRE, Shogunate,
  or Mandala member, the custom nation joins as an ordinary member.
- **Flags, saves, multiplayer & shareable files:** `CustomFlagRenderer.gd`
  draws 5 shapes × 12 patterns × 18 charges (with polished Lion/Eagle/Crown
  silhouettes) × 16 heraldic swatches live in Godot for both the designer and
  in-game shields (`Main.gd:_get_country_arms_texture`). Save format bumped to
  **v13** (no old-save fallbacks); `GameSetup.customNations` travels with the
  multiplayer lobby so every peer builds the identical world (`WorldChecksum`
  verified). Reusable `.geznation` files live in the player's own
  `CustomNations/` folder (`CustomNationStore`).
- **Balance (Run 19, 6/6 games to 1550):** `balanceRunCustomNation` simulated
  a budgeted custom Kingdom (`Magna Graecia`, `C01`, 127/200 pts in Southern
  Italy) across 3 Historical and 3 Free seeds to 1550 with 0 crashes; it
  expanded to 13 provinces / 43 dev / 14k soldiers in Free seed 3 and fell to
  neighbours in 5/6 games, confirming custom nations are neither unbeatable
  nor destabilising.

### Phase 27: Custom Nation Designer screens (owner's pick B, 7 Dec 2026)
Pictures (drawn over real `ci-snapshots` shots, 1280 × 800):
`docs/mockups/custom_nation_entry_new_game.jpg`, `custom_nation_entry_lobby.jpg`,
`custom_nation_B1_flag.jpg` … `custom_nation_B5_budget.jpg`. Example design in
the pictures: Kingdom of Arborea (Sardinia + Corsica, capital Oristano,
148 / 200 pts). Flags in the pictures come from a straight port of
`CustomFlagRenderer.gd`, so they are what the game draws today.
Options A (workshop window) and C (two pages) were not picked.

- **Entry points.** New Game → Choose Nation: a gold **✦ Create Custom
  Nation…** button after the featured powers, and **My designs ▾** (saved
  designs with flag, points and ★ if within 200, plus "Import .geznation
  file…"). Multiplayer Lobby: **✦ Custom nation…** next to "Click your
  country on the map, or search"; the player's row then shows the custom
  flag and "Arborea (custom · 148 pts ★)", and chat says "<player> chose a
  custom nation: <name>". The design travels with the lobby's game settings.
- **Layout B: map sidebar.** A 500 px panel on the left over the live map,
  same frame as Choose Nation and the Lobby (12 px from the left, from below
  the menu bar to 12 px from the bottom). Header: small live flag, nation
  name ("Kingdom of Arborea"), "Custom nation · click the map any time to
  add land", close ×. Under it five tabs with symbols: **Flag, Identity,
  Ruler, Land, Budget**. Footer on every tab: **Save · Load ▾ · Share… ·
  Start Game** (gold; disabled with the reason on hover while the design is
  invalid, e.g. no capital or over budget).
  The map stays clickable on every tab: clicking a province adds or removes
  it, right-click marks the capital (gold ★ on the map). Picked land is
  tinted in the nation's map colour, hatched, with a gold outline. When the
  designer opens, the camera centres on the picked land (or the player's
  last view) to the right of the panel.
- **Preview stand** (top right, where the outliner is; the outliner hides
  while the designer is open): 240 px wide, "Preview": big live flag ("As
  shown on the map, shields & diplomacy") and ruler and heir full-body 3D
  portraits. On the Ruler tab it grows to ~400 px tall with a large ruler
  (live, drag to turn, scroll to zoom) and a smaller heir.
- **Budget ribbon** (bottom of the map, right of the panel, ~744 × 66):
  "Budget 148 / 200", ★ Achievements allowed badge (only when ≤ 200 pts),
  limit presets **200 · 400 · 600 · 800 · ∞**, a coloured meter and chips
  Land · Rank · Ruler · Heir · Traits · Tech, and "4 / 25 prov.". Over the
  limit: the total and meter turn red. Always visible.
- **Flag tab (B1).** Shape: 5 tiles with names (Heater Shield, Banner,
  Swallowtail, Pennant, Square Crest). Pattern · 12: 6 × 2 tiles drawn with
  the current colours. Emblem · 18: 9 × 2 tiles (first is None). Colours:
  three rows **Field, Pattern, Emblem**, each the 16 swatches of
  `CustomNationCatalog.defaultPalette`. Buttons **⟳ Random flag** (through
  `GameRandom`), **Swap colours**; note "Flags cost no points".
- **Identity tab (B3).** Name, Adjective, Tag (3 letters, checked against
  existing tags); Map colour (16 swatches); Religion, Court language,
  Culture, Culture group (drop-downs from the catalog; picking a culture
  sets its group and language, still changeable); Government (all 5
  buttons); Rank (Duchy 0, Kingdom 25, Empire 60 pts); Starting technology
  ADM/DIP/MIL steppers showing the base from the capital's 1453 owner and
  +20 pts a level; Mission tree style drop-down (regional trees with mission
  count) and **Preview…** (opens the missions screen read-only).
- **Ruler tab (B2).** Ruler | Heir toggle and **⟳ Roll again**. Name,
  Dynasty, Sex (Male/Female), Age; Skills Dip/Mar/Ste/Int/Lea with − +
  ("+4 pts per point above 5"); Traits up to 3 with **+ Add trait** (costs
  shown); Looks with **Face / Colouring & Hair / Body** sub-tabs holding the
  `CustomLooksSlider` sliders of that group ("From <culture> genes"). A line
  at the bottom sums up the heir (skills, trait, points). The Heir toggle
  and line hide for Republic and Theocracy.
- **Land tab (B4).** How-to line; "4 / 25 provinces" with a bar and the
  points; list of picked provinces (★ capital, dev, pts, ✕ to remove);
  **Taken from** (country · n provinces · keeps m); **Map shows**
  Political / Development / Culture / Religion; **Undo · Clear all · Find
  province…**. Hovering a province on the map shows a tooltip: name ·
  state, development, religion, culture, "+n pts → total / limit", "Click
  to add · right-click for capital"; already-owned-by-another-player
  provinces in multiplayer cannot be picked (tooltip says why).
- **Budget tab (B5).** The full itemised list with the meter; "Flag, names,
  culture, religion, looks — free"; ★ badge with "only at 200 points or
  less"; limit presets as five buttons with names (Standard, Generous,
  Grand, Imperial, Sandbox) and "Sandbox removes the point and 25-province
  limits"; **Saved designs** (flag, name, points, ★, provinces) with
  **Load · Delete · Share .geznation · Import…**.
- **Bridge:** everything above uses `GezGodotCustomNationBridge`
  (`customNationCatalogJSON`, `evaluateCustomNationDesign`,
  `list/save/deleteSavedCustomNationDesign`, `rollCustomCharacterGenes`,
  `applyCustomCharacterSliders`, `buildCustomCharacterPortraitData`,
  `startNewGameWithCustomNation`); flags via `CustomFlagRenderer`.
- **CI screenshots (1280 × 800, checked before merging):**
  `godot_1280_custom_entry` (Choose Nation with the button and My designs
  open), `godot_1280_custom_lobby`, `godot_1280_custom_flag`,
  `godot_1280_custom_identity`, `godot_1280_custom_ruler` (3D portraits
  showing), `godot_1280_custom_land` (picked land, capital ★, tooltip),
  `godot_1280_custom_budget`, and `godot_1280_custom_day1` (first day of a
  game as the custom nation: its flag in the top bar, land on the map).
- **Seen while drawing (optional polish):** in `CustomFlagRenderer` the
  Lion and Eagle silhouettes read poorly at tile size (the eagle looks like
  an aeroplane) and the Crown's points are faint.

## Phase 29: Portraits and genes (full-body 3D people; owner's brief & picks, 5 Dec 2026)

- **Visual style (owner's pick B — Stylized Oil Realism):** balanced
  portrait painting and 3D sculpture — smooth warm subsurface skin shading,
  matte velvet/silk cloth with gleaming metallic gold regalia, soft three-point
  studio lighting, and rich dark court backdrops that match Gez's gold frames.
  Every character is rendered once as a full-body 3D still (`280×520`) in a
  hidden Godot `SubViewport` and cached on demand (only visible characters are
  rendered); small portraits (`120×150`) crop the head and shoulders from the
  same render inside the gold portrait frame.
- **Blender workshop (`tools/portraits/`):** headless Blender + MPFB2 v2.0.18
  (MakeHuman CC0 1.0 assets) exports one rigged base human
  (`godot/assets/portraits/base_human.glb`, 3.1 MB, 49 blend shapes,
  `game_engine` skeleton) and modular outfits/hair/beards/headwear/regalia
  (`godot/assets/portraits/wardrobe.glb`, rigged and shape-keyed to fit every
  body). CI rebuilds and renders through `.github/workflows/portraits.yml`.
- **Genes (owner's pick: 36 diploid genes in `GezCore`):** struct-of-arrays
  storage in pure Swift (`CharacterGenes`), every random draw via `GameRandom`,
  saved in the save file (raised save format, no fallbacks for old saves).
  Each gene carries a **maternal** and a **paternal** allele (`UInt8`, 0–255)
  plus dominance rules:
  - **20 face genes:** face width, face length, face round/square, jaw width,
    chin length, chin prominence, chin cleft, cheekbones height, cheek fullness,
    nose length, nose width, nose bridge/aquiline, nose tip, eye size, eye tilt,
    epicanthic fold, brow height/arch, forehead height, mouth width, lip fullness,
    ear size/protrusion (mapped directly onto the base human's blend shapes).
  - **6 colouring, hair & beard genes:** skin melanin, skin warmth/undertone,
    hair colour, eye colour, hair type/curl, beard thickness/style.
  - **4 body genes:** height, muscularity/build, genetic weight propensity,
    frame/shoulder breadth (actual visual weight also drifts with life:
    gluttony/feasting increases weight, illness/famine reduces it).
  - **3 cranial/ancestry proportion genes:** Eurasian/Mediterranean, East
    Asian, Sub-Saharan African cranial structure (blended smoothly, never
    stereotyped; real variety within every culture).
  - **3 rare congenital gene loci:** Beauty (Beautiful / Plain), Stature
    (Tall / Short), Constitution (Robust / Frail).
  - **Inheritance:** each child inherits 1 allele from mother and 1 from father
    (randomly choosing maternal or paternal copy per locus via `GameRandom`),
    with dominant/recessive expression so traits can skip a generation and
    ±4% (±10/255) small mutations so siblings differ while families look alike.
- **Rare inherited physical traits (owner's pick: gentle CK3-lite):** 3 pairs,
  ~2–4% natural occurrence, ~35–50% inherited if a parent carries the allele:
  - **Beautiful** (+2 Diplomacy, +10 opinion) / **Plain** (−1 Diplomacy)
  - **Tall** (+1 Martial, +5% battle bravery) / **Short** (−1 Martial)
  - **Robust** (+1 Martial, lower illness risk) / **Frail** (−1 Martial, higher illness risk)
- **Still poses (owner's pick: 6 role poses):**
  1. **Ruler** (upright 3/4 stance with regalia/sword)
  2. **Courtier** (poised 3/4 stance, hands clasped)
  3. **Cleric** (dignified stance with staff/book)
  4. **Commander** (martial stance, hand on sword hilt)
  5. **Child** (natural relaxed child stance, scaled proportions)
  6. **Prisoner / Exile** (slumped/bound or hooded cloak, paired with cell-bars / exile overlays)
- **Historical accuracy (`data/characters/appearance_1453.txt`):** researched
  appearance entries for real 1453 characters with sources and per-feature
  confidence (`recorded` / `likely` / `unknown`); unrecorded parents and
  grandparents generated to agree genetically with their documented children;
  doubtful cases logged in `docs/HISTORY_NOTES.md`.

