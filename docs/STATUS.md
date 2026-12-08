# Gez: status (one page)

The short version of `docs/HANDOFF.md` and `docs/ROADMAP.md`, mirrored to
the claude.ai Project as `claude/STATUS.md`. Everything else lives in the
repo (`theRealMaReza/gez`): read only the parts a task needs.

Last updated: 7 December 2026 (**Play-test build "Borgia" (`v0.5-borgia`) released ✅** (owner's call to ship without Phase 28 Ironman & achievements): fixed red `main` CI `fortGarrison > maxGarrison` bug on spy fort sabotage (#232), pre-release screen check across all new v0.5 screens at 1440 × 900 & 1280 × 800 fixed top-bar cut hint (#233) and collapsed `INTRIGUE` header (#234), Run 20 full-stack balance 6/6 to 1550 (`47959003263`, 0 crashes, 239–250 alive, 0–1 in debt), bumped `GameVersion` to `"0.5"` (#235, commit `ac03ed7b`, save format v13 unchanged), verified Epic online play in Mac (`152 MB`) & Windows (`141 MB`) exports and 1453 world load in Linux (`128 MB`) on `main` CI run `47974026918`, and published to `https://therealmareza.github.io` / `theRealMaReza.github.io` Releases (`v0.5-borgia`); game-repo tags `v0.5-borgia` (`ac03ed7b`) and `v0.4-skanderbeg` (`2eeb4d55`) to push from the Mac; before that **Phase 27 Custom nations ✅** #220, #225, #227, #230: pure-Swift custom nation engine (`CustomNation.swift`, `CustomNationBuilder.swift`, `CustomNationCatalog.swift`, `CustomCharacterLooks.swift`) with 200/400/600/800/Infinite budget presets, 25-province cap (unlimited in Sandbox), `customNationWithinBudget` achievement mark (≤ 200 pts) for Phase 28, save format **v13** (no old-save fallbacks), multiplayer `GameSetup.customNations` lockstep sync, and reusable `.geznation` player-folder files; live procedural heraldry (`CustomFlagRenderer.gd`: 5 shapes, 12 patterns, 18 charges including polished Lion/Eagle/Crown, 16 swatches) in-game & in designer; 17 Phase 29 diploid gene sliders + `GameRandom` "Roll again" & "Random flag" + live full-body 3D ruler/heir portraits; Layout B map-sidebar designer (`CustomNationPanel.gd`, owner's pick B) with Choose Nation & Multiplayer Lobby entry points, Preview stand, bottom Budget ribbon, and live map clicking verified in all 8 `1280 × 800` CI screenshots (`godot_1280_custom_entry` … `_day1`); Run 19 balance 6/6 to 1550; before that **Phase 24 Spies ✅** #217, #221, #223, #226: EU4-style 0–100 spy networks scaled by Spymaster Intrigue (+25% speed when digging in the same country, cap 2 / 3 at Intrigue 14+, −2/mo decay), own split RNG stream, CoW SoA storage, passive perks (per-player fog sight at 50+, −25% claim time, +15% plot speed / +10% plot odds), 4 covert actions (`Sabotage Reputation`, `Back Rebels`, `Sabotage Building`, `Steal Technology`), scaled catch risk (+20% when guarding), caught penalties (−25 network, 6-mo freeze, −25 opinion, −10 trust) & 2-strike 5-year Espionage CB (50% less AE), fair computer spies with `spySuspected`/`spyCaught` alerts, tabbed Intrigue window (`Plots | Spies`, pick B) + Diplomacy shortcut verified at 1440 × 900 & 1280 × 800, Run 18 balance 6/6 to 1550; before that **Phase 26 Console & cheats ✅** #216, #219: EU4-style `~` console (owner's pick A, top-left floating drawer with live auto-complete & `↑/↓` history, verified at 1440 × 900 & 1280 × 800), 28 commands across resources, map/countries, characters/events/missions/wars, plots/secrets, GP score/Age/splendor, and view/debug; mutating & hidden-info commands mark `world.cheated` (one-time console notice, header pill, `[Cheated]` tag in Load Game), while `help`/`stats`/`speed` stay clean; locked in multiplayer & Ironman (Phase 28 hook); save format **v11**; before that **Phase 29 Portraits & genes ✅** #206, #207, #218: full-body 3D portraits rendered once on demand in Godot from Blender + MPFB2 CC0 meshes (12.2 MB uncompressed / ~4.5 MB zipped; Style B Stylized Oil Realism picked by owner), 36 diploid genes in pure Swift (`CharacterGeneTable` flat contiguous byte buffers, `GameRandom` inheritance with dominant/recessive skipping generations & ±4% mutations, 3 gentle congenital trait pairs, life-driven weight, save format **v10**), 55 documented 1453 historical appearances with sources + backward-generated unrecorded ancestors (`appearance_1453.txt`), 41-mesh regional wardrobe across all big courts + 6 role poses + scar/eye-patch/illness/mourning/prisoner/exile overlays, full-body portraits in Court & Diplomacy + cropped gold-framed small portraits, ~70 MB max LRU cache on M1 8 GB; before that **Phase 25 Great Powers & Ages ✅** #205, #210, #211: top-8 Great Powers with balanced score, +2/+1 diplomats & scaled prestige, 5-year grace, −25 prestige call-to-arms duty, balance-of-power war intervention, peace clout & cheaper demands; 4 EU4-style Ages hooking into the existing Reformation, 6 goals & 6 bonuses per age with splendor; tabbed Great Powers & Ages window (pick A) + top-bar Age pill verified at 1280 × 800; save v9; Run 17 balance 6/6; before that **Phase 23 Plots & intrigue ✅** #204, #208, #214: CK3-style plot engine, all 5 plot types, secrets & Spymaster digging, hooks, prisoners/exiles, folded vassal plot, 4 punishments, computer plotting AI, Plots screen (pick B) & Judgement event (pick Y) verified at 1440 × 900 & 1280 × 800, Run 16 balance 6/6; before that **Phase 22 Peace deals ✅** #200–#202: humiliate, change religion, status quo, EU4 separate peace, accept meter with advice, the computer offers peace, new peace window (pick A), Run 15 balance 6/6; before that **v0.5 work ✅**: province tabs #193, war preview with allies #194, fog of war #195, suggested trade #196; before that **Play-test build "Skanderbeg" (`v0.4-skanderbeg`) released ✅**: dark UI, alerts, trade fixes, flags, multiplayer screens; live at `https://therealmareza.github.io`; game-repo tag still to push from the Mac; before that 4 December: **Play-test build "Fatih" (`v0.3-fatih`)
released ✅**: tagged on `main` at `dd642df0`, published for Mac, Windows
and Linux at `https://therealmareza.github.io` / `theRealMaReza.github.io`
Releases with EOS online play and wax-seal icon, replacing Kayser; includes
**Phase 19 multiplayer ✅** Claude PRs #172–#180/#182, **Phase 21 Mission
Trees ✅** Gemini PRs #162/#165/#166/#167/#168/#181, **Phase 20.9 ✅**, and
**Game icon ✅** #169; earlier: **Alpha "Kayser" (`v0.2-kayser`)** 2 Dec.)

## Repo move (21–22 Nov 2026)
- Old account `yv28f5k922-dot` suspended (owner appealed). New repo
  **`theRealMaReza/gez`**: all 40 old branches pushed; Phases 16–17
  restored from the owner's bundle (original hashes); Phase 17 part 3 was
  old PR #35, merged here as PR #2. New PR numbers start again at #1.
- Loose ends: tell Gemini the new remote; public site
  `yv28f5k922-dot.github.io` is not moved (HANDOFF "Public site" still
  points there); owner decides whether to delete
  `~/Developer/Gez/.git/transfer` (≈1.9 GB) on the Mac. (Docs PR #3 was closed;
  its notes went into #13.)

## The owner
- Doesn't write code. Plain language, short replies (often on a phone).
- Design and history questions: multiple choice, 2–4 options,
  recommended first, one topic at a time. **Interface design: show
  mock-ups and ask** (owner, 22 Nov 2026).
- Game: EU5-style grand strategy from **30 May 1453**, daily tick with
  pause and 5 speeds, Total War–style battles (fight or auto-resolve),
  CK3-style real people of 1453. Mac and Windows (Godot); no iPad for now.
- No music ever. Local saves only. No extra paid services (art: free
  models, our code, and paintings the owner makes in the Gemini app). Never ask for API keys in chat.
- Build names: alpha **"Kayser"** (`v0.2-kayser`, 2 Dec 2026); play-test
  build **"Fatih"** (`v0.3-fatih`, 4 Dec 2026); play-test build
  **"Skanderbeg"** (`v0.4-skanderbeg`, 5 Dec 2026); play-test build
  **"Borgia"** (`v0.5-borgia`, 7 Dec 2026).

## Where things stand
- Phases 0–18 and **20** done (map, economy, trade, characters,
  government, armies, diplomacy and war, sieges, Godot screens, battle
  view, navies, religion and culture, plague/famine/rebels, technology,
  70 historical events, AI behaviour setting, sound + math tooltips, 3D
  map, towns, armies and battles).
- **Phase 20.5 part 1, 1453 border fixes** (#19, merged 22 Nov): free
  cities Metz, Besançon, Basel; Further Austria; St Gallen and Valais;
  Yemen split; five more Irish lordships; Malatesta, Pomerania,
  Schleswig, Rostov, Upper Oka, Ösel-Wiek, Alaiye; 21 new countries and
  5 new provinces (1,378). Doubts in `docs/HISTORY_NOTES.md`.
- **Phase 18 Chronicle and stats** (Gemini PRs #14–#17, rebased and fixed
  by Claude as PR #18, merged 22 Nov): Chronicle book by reign, Ledger and
  graphs, Map Timelapse; history stays compact in saves (tested at 400
  years, 200 events a year).
- **Phase 20 Interface and art** (Claude, session 13, PRs #4–#11 + part 9):
  one shared Theme (gold frames, leather, parchment, red banners, gold
  buttons, Cinzel / EB Garamond); top bar of medallions + numbers, screens
  in a medallion column on the left, glowing alert medallions; goods and
  building icons; manuscript-style portraits for everyone; shields by
  culture; compact tooltip cards; unrolling windows; curved country
  names; painted-chart look when zoomed out; forests; main menu and
  loading screen. Every look picked by the owner from mock-ups.
- **Phase 20.6 Polish** ✅ (no rule changes): part 2 Main.gd split (#26);
  part 3 map-mode dock (#32) and outliner (#33); part 1 (Claude, 23 Nov):
  map names measured instead of guessed (#35), engraved heart / broken
  heart / star glyphs instead of ♥ ✗ ★ (#36), province drawer bottom
  margin (#37), Court shows relatives once (owner's pick A, #40); part 4
  (Claude, 23 Nov): models with baked shading, dark plinths, towns capped
  by their province's size and shape, waving flags and sails (#38); battle
  view with a horizon and haze, thin ground outlines, small label plates,
  bigger soldiers that fill the rules' rectangle, musket and cannon smoke
  (#39). CI now always shoots a fixed battle (`godot_battle_showcase.png`,
  `godot_battle_closeup.png`).
- **Paintings still to make** (owner, Gemini app): 183 prompts in
  `docs/ART_PROMPTS.md` (main menu, loading screen, 152 event pictures,
  29 portraits). Drop them in `godot/assets/paintings/{menu,events,portraits}/`
  or attach them in a chat; stand-ins show until then.
- **Review rule changes once #85 is merged (owner, 28 Nov 2026):** each
  agent checks and merges only its own work; the `needs-claude` label
  ends. CI plan agreed the same day (faster PR checks, full builds still
  on risky PRs, old Apple `App/` deleted): HANDOFF "CI and workflow plan".
- **Who does what (owner, 23 Nov 2026):** Gemini (Gemini 4 Neon, in
  Antigravity) writes most code and tests and merges its own PRs when CI
  is green. PRs labelled `needs-claude` wait for Claude: looks, region
  PRs, save format, shared engine, multiplayer sync, weakened tests (list
  in `GEMINI.md`). Claude does the 20.8 engine, borders and landmarks,
  all visual design (mock-ups the owner picks; Gemini builds them) and
  the screen check before "Kayser". Routine: HANDOFF "Who does what".
- **20.7 East Asia core** (Gemini, #44, merged 23 Nov): Ming with its
  princes and tusi, Joseon, the Ashikaga and 15 shugo, Ryukyu, the Ainu;
  229 provinces (1,607). Mongolia, Manchuria, Tibet and the Tarim are
  still wasteland.
- **20.7 rest of East Asia** (Gemini, #46 Tarim and Moghulistan, #47 Tibet
  and Bhutan, #48 Mongols, Oirats and Manchuria; 1,732 provinces). Merged
  from the owner's account without Claude's review although labelled
  `needs-claude`; Claude checked them afterwards (24 Nov): Kunga Lekpa's
  birth year (#50); highland lakes were pits on the 3D map (#52); main
  was red after #48 (shipbuilding test, #53). Several shields are
  20th-century flags (owner's picks).
- **20.7 Southeast Asia & Sub-Saharan Africa** (Gemini, #58 Burma/Shan,
  #59 Siam/Indochina/Dai Viet, #60 Maritime SEA, #61 West Africa/Sahel/Guinea
  Coast, #62 East Africa/Great Lakes/Swahili Coast, #63 Central/Southern
  Africa & Madagascar; merged 25 Nov).
- **20.7 Siberia & Part III in-map detail** (Gemini, reviewed and merged
  26 Nov per owner): #64 Siberia (Khanate of Sibir, Pelym, Kod, Buryats,
  Evenks, Yakuts — removes the last Old World placeholder region), #65 HRE &
  Alps (8 new HRE tags, 21 provinces, 4 Silesian Piast great vassals; bumped
  Linux/macOS CI test timeout to 75m), #66 Italy (Piombino, Forlì, Benevento,
  Crema, Finale, Massa, Naples splits; bumped Windows CI timeout to 90m),
  #67 Ireland (Monaghan/Oriel + 6 provinces), #68 India (Velamas, Garhjat
  tributary, Khukhra, Ummattur, Barkur, Keladi). Map now stands at **2,097
  provinces, 345 states, 62 regions, 415 countries, 69 markets, 90 starting
  armies, and 110 great-vassal provinces**, with all Wikimedia Commons
  shields fetched by CI.
- **20.7 smooth borders** (Claude, #51): borders and coasts from a baked
  distance field (`tools/terrain/edge_field.py` → `edges.png`, made by
  `bake_terrain.py`), smooth curves at every zoom; far fewer texture reads.
  A test fails if `edges.png` is stale. Timing tool for the M1:
  `godot/tools/profile_map.gd` (owner to run).
- **20.7 landmarks** (Claude): Hagia Sophia built in code, owner's pick B
  (Mehmed II's red-brick minaret), #54. A town with a named landmark
  keeps its castle only if there is room beside it (Constantinople:
  none). **The rest of the landmarks go to Gemini** (owner, 24 Nov):
  guide in HANDOFF "Landmarks", prompt G10 in the Project's PHASE_PROMPTS.
- **Phase 20.7 part 1, Old World map foundation** (Claude, PR #43, 23 Nov):
  map grown to Afro-Eurasia (25 W–148 E, 35 S–71.5 N) at **48 px/degree**
  (8304 × 5112, owner's pick after measuring: about +580 MB in the game);
  **Australia and New Guinea are unknown-land parchment** (owner's pick);
  new land is placeholder wasteland; 59 new sea zones; old borders kept;
  new faiths (Mahayana, Confucian, Daoist, Shinto; West African, Bantu,
  East African, Siberian, Austronesian, Highland). Guide for Gemini's
  region PRs: HANDOFF "Old World region pull requests".
- **Map and flavour research** (owner, 22 Nov 2026): PR #13 (merged) adds
  `docs/MAP_EXPANSION_RESEARCH.md` (1453 border fixes, Afro-Eurasia
  expansion, regional governance, formables) with Claude's review notes.

- **20.8 part 1, ruling-systems engine** (Claude, #70, 26 Nov): a home for
  per-region ruling systems (members, roles, numbers, role effects,
  Swift hooks for elections and the like; saved whole, old saves load),
  formables that change a country in place (name, colour, shield,
  government, reforms, mission tree; tag and country list fixed), data in
  `data/rulings/` with `tools/rulings/rulinggen.py`, new event words,
  a Chronicle entry. Starter HRE data (emperor, 7 electors, free cities)
  and a Spain example (not formed by the computer yet). No change in
  play yet. Guide for Gemini: `docs/RULING_SYSTEMS.md`. Owner's order:
  **HRE, then Shogunate**. Screens picked: **HRE "Imperial Diet"
  window** and **"Crowns to claim" formables list** (both mock-up A).
- **20.8 HRE** (Gemini, #71–#77, merged 27 Nov): full 1453 HRE data (63
  estates, 157 provinces), `HRESystem` elections and Imperial Authority,
  Historical Imperial shield small-state protection, 6 Reichstag reforms
  + events, Reformation religious leagues + Peace of Augsburg, Run 3
  balance report, and the "Imperial Diet" window (mock-up A).
- **20.8 Shogunate** (Gemini, #79–#83, 28 Nov):
  1453 Shogunate data (`ASH` + 15 *shugo*, `HSK` as Kanrei, *Sankanrei*,
  Kamakura Kubō, 60 provinces, `JPN` formable), `ShogunateSystem`
  (Bakufu Authority, Kanrei rotation, Kyoto usurpation, Sengoku trigger
  below 25 authority, *Tenka Tōitsu*), internal Sengoku warfare + March on
  Kyoto hooks, 6 historical events (`07_shogunate.txt`), and Run 4 balance
  report (6 games to 1550). Screen picked: "The Bakufu" (mock-up A, 29 Nov).
- **20.8 Mandate of Heaven & Tributary Order** (Gemini, #84, #85, #87, #88
  + Run 5 balance report, 28–29 Nov): 1453 Mandate data (`MNG` Son of
  Heaven, 12 tributaries, 3 Southwest *Tusi*, Shogunate `kanhe_partner`,
  141 provinces, `QNG` formable), `MandateSystem` (post-1449 Tumu Crisis
  aftermath, monthly Mandate dynamics, Unguarded Northern Frontier, yearly
  *Chaogong* tribute & Shogunate *Kanhe* sync, Beijing usurpation),
  tributary defensive shield & Claim the Mandate CB diplomacy hooks, 8
  historical events (`08_mandate.txt`), and Run 5 balance report (6 games
  to 1550). Screen picked: "The Tributary Court" (mock-up A, 29 Nov).
- **20.8 Sejm and Royal Elections** (Gemini, #90, 29 Nov): 1453 Sejm data
  (`POL` leader, `LIT` `grand_duchy`, `MAZ`/`MOL` `crown_vassal`, 45
  provinces, `PLC` Polish–Lithuanian Commonwealth formable), `SejmSystem`
  (two-stage Jagiellonian Sejm → *Wolna Elekcja* Free Elections with
  foreign Christian royal candidates via `RulingEngine.elect`, Golden
  Liberty 0–100 trade-off meter, *Liberum Veto* deadlock & *Rokosz* risk
  at 75+, Union of Lublin & `PLC` rewards), and 7 historical events
  (`09_sejm.txt`). Screen picked: "The Sejm" (mock-up A with B's
  100 seats, 29 Nov).
- **20.8 Steppe Kurultai & Chinggisid Legitimacy** (Gemini, #91, 29 Nov):
  Pan-Steppe Chinggisid data (`NYU` puppet Khagan, 7 *Altan Urugh* & 4
  *Taishi/Bey* hordes across 102 provinces, excluding Oghuz Turkmen
  `AKK`/`QAR`; `YUA` Great Yuan & `GLH` Golden Horde formables),
  `KurultaiSystem` (dynamic Chinggisid bloodline & puppet-khan sync,
  per-horde `kurultai_legitimacy` & succession Kurultais, Esen Taishi
  usurpation backlash, Great Kurultai elections, Karakorum conquest seat
  transfer), and 7 historical/systemic events (`10_kurultai.txt`).
  Screen picked: "The Kurultai" (mock-up A, 29 Nov).
- **20.8 Mandala Tribute Rings** (Gemini, 29 Nov):
  Mainland & Maritime Southeast Asia Mandala data (30 realms across 126
  provinces, excluding Confucian `DAI`; 4 starting `mandala_center`s
  `AVA`/`AYU`/`MAJ`/`MLC`, 7 `outer_ring` subjects, 9 `maritime_entrepot`s;
  5 Southeast Asian formables `BRM` Burma, `SIA` Siam, `NUS` Nusantara,
  `MLY` Malaya, `VIE` Dai Nam), `MandalaSystem` (multiple rival Mandala
  Centers, per-country `mandala_aura` & dynamic rise/fall, yearly *Bunga
  Mas* tribute, peaceful tributary defection & attraction within 12°
  reach, *Water of Allegiance* succession oath crises), and 7 historical/
  systemic events (`11_mandala.txt`). Screen picked: "The Mandala" (mock-up A
  with B's rings, 29 Nov).
- **20.8 ruling-system & formables screens ✅** (Gemini, PRs #95, #97,
  #100, #101, #102, #104, #106, merged 30 Nov): six new medallions +
  `Warning` theme variation (#95); `FormablesPanel.gd` "Crowns to claim"
  (#97, `godot_crowns.png`); `ShogunatePanel.gd` "The Bakufu" +
  `RulingMeterBar.gd` (#100, `godot_bakufu.png`); `MandatePanel.gd` "The
  Tributary Court" (#101, `godot_tributary_court.png`); `SejmPanel.gd`
  "The Sejm" with `_draw()` 100-seat chamber (#102, `godot_sejm.png`);
  `KurultaiPanel.gd` "The Kurultai" with Great Kurultai vote forecast
  (#104, `godot_kurultai.png`); and `MandalaPanel.gd` "The Mandala" with
  `_draw()` tribute rings diagram (#106, `godot_mandala.png`). All six
  ruling-system medallions show only while the player is a member;
  `crowns` shows for everyone and glows when a crown is ready. Swift
  controller tests added for every new data function.
- **20.8 Holy Roman Empire ✅** (Gemini, #71–#77, merged 27 Nov): full
  1453 data (#71: 63 Imperial estates, 157 provinces, authority 20, favour,
  role effects), `HRESystem.swift` (#72: 7-elector voting via
  `RulingEngine.elect`, monthly authority rise/fall, `-5`/`-8` annex
  penalties, electorate replenishment), **Historical Imperial shield**
  (#73, owner's pick: Emperor defends members from outsiders & Free Cities
  from everyone, +50% AE & member opinion penalties), 6 Reichstag reforms
  & events (#74: Diet of Worms 1495, Ewiger Landfriede, Swabian War 1499,
  Erbreich), Reformation religious leagues (#75: Catholic/Protestant
  leagues, Schmalkaldic League & Peace of Augsburg events), Run 3 balance
  report (#76: 6/6 games to 1550 passed; ~70–81% small HRE estates
  survived, all A–M electors & `HAB` survived), and the **"Imperial Diet"
  window** (#77: mock-up A in Phase 20 Theme, `godot_imperial_diet.png`
  verified).
- **20.8 regional flavour & formables catalog ✅** (Gemini, #93, #96, #98,
  #99, #103, #105, #108, #109, #110, #111, #112, #113, merged 30 Nov–1 Dec):
  all 9 regional flavour packs (Ottoman, Mamluk, Persianate, Vijayanagara,
  Italian, Russian, Iberian, Ethiopian, West African — each with regional
  estates, privileges, reforms, a data-only 20.8 tracker, 5 historical
  events, and tests) plus all 3 formable-nation tiers (Tier 1 Historical
  #111, Tier 2 Plausible Alt-History #112, Tier 3 Broad Sandbox Unions #113;
  58 total formables including the 11 ruling-system formables, all
  `ai = true`, with Wikimedia Commons shield mappings in
  `data/heraldry/choices.txt` and `HeraldryTests` updated for formables).

- **Screen check before "Kayser"** (Claude, 2 Dec 2026, PRs #119–#128):
  more CI shots (Chronicle, Ledger, Timelapse, Africa 3D, long names,
  a 1280x800 pass: `godot_1280_*.png`, `godot_long_names_*.png`). Fixed:
  lakes drawn as blank parchment (#120); top bar cut faith names and
  long country names (#121); windows running off the bottom, Government
  estate names, Budget "−0.0" (#122); Mandala rings overlapping and
  shugo starting at loyalty 0, now historical estimates (owner's pick,
  #123); Chronicle, Ledger and Timelapse in the Phase 20 look, no armies
  on the timelapse (#124); alerts over the open map, wrapping into rows
  (owner's pick A, #125); unreadable greyed-out buttons, selected tabs
  as pressed gold (owner's pick, #127); Cossack rebels only on the East
  Slavic steppe frontier from 1490 (owner's pick, #128). 86 new painting
  prompts (#126): **183 paintings** to make in all.
- **Choices Claude made overnight (owner may overrule):** alerts wrap
  into rows of as many as fit beside a window; timelapse hides army and
  fleet badges; estate names over 140 px end in "…" (full name on hover).
- **Alpha build "Kayser" (`v0.2-kayser`, 2 Dec 2026) ✅**: Phase 20.5
  complete. PR #130 switched `Long simulation tests (Linux)` to optimised
  release mode (`-c release -Xswiftc -enable-testing`) after the debug run
  hit the 150-minute timeout; full `main` CI run `46971227131` (including
  debug tests, long simulations, and all three Godot exports) passed green.
  Tagged `v0.2-kayser` on `main` (`1691426`) and published `Gez-Mac.zip`
  (105 MB), `Gez-Windows.zip` (104 MB) and `Gez-Linux.tar.gz` (99 MB) via
  `theRealMaReza/theRealMaReza.github.io` Releases (live at
  `https://therealmareza.github.io`).
- **Phase 20.9 map look ✅** (Claude, 3 Dec 2026, from the owner's
  Kayser play-test): **occupation stripes** on the political map only,
  owner's colour with diagonal stripes in the occupier's (rebels: their
  badge red) (#151, `godot_occupation_war*.png`); **culture and faith
  names** on the culture and religion maps, curved like country names,
  one per culture or faith at every zoom, none for small or scattered
  areas (#152, `godot_names_*.png`); the **Ural** follows its real course
  (map regenerated, only 12 provinces along it change a little), **army
  and fleet badges** merge per country when zoomed out and other
  countries' are nudged apart (**owner's pick A**), the fleet window
  shows the admiral's whole name (#154, `godot_map_ural.png`,
  `godot_badges_seasia.png`).
- **Game icon ✅** (Claude, #169, 3 Dec 2026): a red wax seal pressed
  with a G on parchment (**owner's pick E**) replaces Godot's robot on
  the Mac, Windows and Linux builds and the start-up splash; drawn in
  code by `tools/uiart/app_icon.py`.
- **Owner played Kayser (2 Dec 2026) and liked it.** Changes wanted
  before mission trees, planned as **Phase 20.9** (ROADMAP; details in
  DESIGN "Kayser play-test changes"): EU4-style diplomats and fabricated
  claims; occupation stripes on the political map; culture and faith
  names on their maps; soldiers as real people (EU5: every regiment from
  a province's people, a third of losses wounded, the dead gone for good);
  encirclement and flanking in battle mode and an EU4-style battle line
  in auto-resolve; beaten armies with nowhere to retreat are lost.
  **Multiplayer moves to the very end.**

- **After the owner played v0.3 "Fatih" (5 Dec 2026, Claude):**
  multiplayer screen fixes (#184); EU4-style alerts and work in progress
  in the outliner (#185); trade repaired with a merchant's 10% cut, losing
  player routes that pause, no computer routes on full roads (#186, Run 14
  balance: realms richer, nothing broken); 145 missing flags (14
  historical, 131 designed, #187); no "Play as …" in a game; **UI rework
  (#188): the dark look, five menu tabs, the province strip along the
  bottom, Diplomacy on clicking another country, one Economy window.**
- **Play-test build "Skanderbeg" (`v0.4-skanderbeg`) ✅** (Claude, 5 Dec
  2026): `GameVersion` "0.4" (#189, save format still v5), builds from
  `main` CI run `47552568095` (Epic in Mac and Windows, Linux loads the
  1453 world), live at `https://therealmareza.github.io`. Published
  before the slow debug test job finished (owner's call). **To do:** push
  the tag `v0.4-skanderbeg` (commit `2eeb4d55`) from the Mac; the cloud
  session can't push tags.

- **After the owner played Skanderbeg (5 Dec 2026, Claude):** province
  window with **four tabs that fit the strip, key numbers on the left**
  (owner's pick A; build/shipyard/recruit in a small window above, extra
  rows behind More...) and **zoom decides what a click opens** (close up:
  province only; zoomed out: that country's Diplomacy, your Realm for your
  own land) (#193); **declare-war preview** of everyone likely to fight on
  both sides with a check or x, **tick boxes to call your allies** (#194);
  **fog of war** (own land and neighbours, allies' and subjects' sight,
  around your armies and fleets; armies hidden and land dimmed in fog; New
  Game on/off, on by default; save format 6) (#195); **suggested trade**
  (best routes to open, a slider for the share the game runs each month,
  Profit/Shortages, Stop) (#196). Decisions: DESIGN "After playing v0.4";
  Project `claude/V05_DECISIONS.md`.

- **Phase 22 Peace deals ✅** (Claude, 5–6 Dec 2026, PRs #200–#202):
  new demands **humiliate** (prestige swap, 15%), **change religion**
  (holy wars only), **status quo** (keep occupied cores and claims);
  **separate peace** by the EU4 rule (a leader may pick any enemy; an
  ally only white peace with the enemy leader). This fixed an ally's
  peace ending the whole war. An **accept meter** with reasons and advice
  ("6 points short: drop Kruje"). The **computer offers peace** to
  players every 6 months: white peace or status quo when stalled, two
  thirds of the war score when losing, a way out for players fighting as
  allies. It also makes separate peace with beaten enemy allies. The new
  **peace window** is the owner's pick A. Run 15 balance: 6/6 games to
  1550. Details: DESIGN "Phase 22: peace deals as built".
- **Phase 23 Plots and intrigue ✅**
  (Gemini, 6 Dec 2026, PRs #204, #208, #214): CK3-style plot engine on its own
  split RNG stream (`Plots.swift`, `PlotSystem.swift`, `PlotAISystem.swift`)
  with measured pace (1–2 years, 85% max success), all five plot types
  (murder, claim a throne, noble coup, sway/seduce, blackmail), secrets
  from real deeds + Spymaster digging, 10-year blackmail hooks, prisoners &
  exiles, old vassal plot folded in, four balanced "found out" punishments
  (imprison, execute, exile, forgive) with opinion shifts, computer
  plotting by rulers/vassals/heirs/rivals (same rules against players,
  Spymaster suspicion/discovery alerts), multiplayer `PlayerOrder`s,
  Plots screen (`PlotsPanel.gd`, pick B) & Judgement modal
  (`PlotJudgementModal.gd`, pick Y) with 1440 × 900 & 1280 × 800 CI
  screenshots verified (#214; Claude to compare against mock-ups), and
  Run 16 balance 6/6 to 1550 (0 crashes, 0 in debt, 26–43 rulers murdered,
  241–268 realms alive). Details: DESIGN "Phase 23: plots and intrigue as
  built".

## Next
0. **Planned (owner, 5 Dec 2026): Phases 22–28** in ROADMAP: peace deals
   ✅, then plots, spies, Great Powers and Ages, console and cheats, custom
   nations, ironman and achievements (in that order). The owner decides
   who builds each; **play-test build v0.5 after all of them.** Decisions:
   DESIGN "Phases 22–28"; Project `claude/PHASES_22_28_DECISIONS.md`.
1. Owner, when convenient: download and play-test **Skanderbeg (`v0.4-skanderbeg`)**
   (`https://therealmareza.github.io`), including Mission Trees, Phase 20.9
   changes, and **Play with Friends** (online via Epic join code or LAN;
   guide in `docs/MULTIPLAYER_TESTING.md`), plus paintings (`docs/ART_PROMPTS.md`).
2. **Done:** Phases 0–18, 20, **20.5 & Alpha "Kayser" ✅**, 20.6 ✅,
   20.7 Old World map regions ✅ (optional landmarks remain), 20.8
   ruling systems, screens, regional flavour & formables ✅,
   **20.9 G21 Languages & Culture Groups ✅** (Gemini, PRs #137, #139,
   #140, #141, #142, #145 + Run 8 balance report: 6/6 games to 1550 passed),
   **20.9 part 1 G22 Diplomats & Fabricated Claims ✅** (Gemini, PRs
   #144, #146, #149, #150 + Run 9 balance report: 6/6 games to 1550 passed),
   **20.9 part 2 Soldiers Are Real People ✅** (Gemini, PRs #148, #159 +
   Run 10 balance report: 6/6 games to 1550 passed), **20.9 part 3
   Encirclement, Flanking & EU4 Battle Line ✅** (Gemini, PRs #161, #163 +
   Run 11 balance report: 6/6 games to 1550 passed; **Phase 20.9 complete**),
   **Phase 21 Mission Trees ✅** (Gemini, PRs #162, #165, #166, #167,
   #168, #181 + Run 12 balance report: 6/6 games to 1550 passed),
   **Phase 19 Multiplayer ✅** (Claude, PRs #172–#180, #182 + Run 13
   balance report), and **Play-test build "Fatih" (`v0.3-fatih`) ✅**
   (4 Dec 2026, tagged on `dd642df0`, live at `https://therealmareza.github.io`).
   **Next:** owner play-test of **Fatih**, paintings (`docs/ART_PROMPTS.md`),
   and optional landmarks.
   Also fixed from the play-test: map stays on screen at its edges
   (#134), no wasteland on the Gulf of Sidra coast (#135).

- **Phase 19: Multiplayer ✅** (Claude, 3–4 Dec, merged 4 Dec,
  PRs #172–#180; the owner moved it from Gemini to Claude
  on 3 Dec). Lockstep: only orders travel, every computer runs the same
  simulation (`DetMath` everywhere, about 80 order kinds through
  `GameSession.perform`), monthly checksums name the first difference.
  Online through Epic Online Services (anonymous device sign-in, join
  codes like `KZ7-QM4`, Epic's relays); local network play without Epic;
  host's battle choice (pause with 1–15 min limit / auto-resolve / watch);
  multiplayer saves keep players' seats. Screens (owner's picks A, B, B):
  Play with Friends, the lobby on the map, the Players window. Tested:
  two games identical for 10 years; Mac, Windows and Linux matched 37
  months; a Mac host and a Windows guest played two years through Epic in
  CI and matched all 24 months; Run 13 balance 6/6 games to 1550. Website privacy page live (`therealmareza.github.io/privacy.html`).
  **Released in `v0.3-fatih`** (4 Dec 2026, EOS verified in Mac & Windows exports).
  Owner's guide: `docs/MULTIPLAYER_TESTING.md`. No backup relay server
  (owner, 3 Dec).

- **Phase 21: Mission trees ✅** (Gemini, 3–4 Dec, PRs #162, #165, #166,
  #167, #168): mission engine & generator (`tools/missions/missiongen.py`)
  reusing Phase 14 conditions/effects; 23 major powers (27 trees including
  formables, 1,764 missions, 65–74 each; all 124 `docs/ART_PROMPTS.md`
  keys wired) + 20 regional trees (600 missions) covering all 415 1453
  countries (47 trees / 2,364 missions total); Historical AI follows its
  country's mission tree (historical branch at forks) and Free AI picks any
  open branch; `MissionsPanel.gd` (owner's pick B, gold `"?"` parchment
  placeholder until paintings in `godot/assets/paintings/missions/<key>`
  are added), top-bar `missions` medallion with glow and red count badge,
  `getMissionTreeData()` / `completeMission(key)` bridge, CI screenshots
  `godot_missions.png` & `godot_1280_missions.png`; save format v5 (older
  saves refused); and Run 12 balance report (`docs/BALANCE_REPORT.md`: 6/6
  games to 1550, 0 crashes, 0–1 in debt, Ottomans hold Konstantiniyye 6/6
  and reach 48–63p in Historical games).

- **Encirclement, flanking & EU4 battle line ✅** (Gemini, 3 Dec, PRs #161,
  #163): battle-mode directional casualties (+25% side, +50% rear in melee
  and ranged) and surrounded unit surrender (0% wounded); EU4-style
  auto-resolve battle line (frontline width by terrain and military tech,
  infantry/ranged in centre, cavalry on wings, artillery in back row firing
  over front at 50% power, wider line wrapping enemy flanks, reserves
  stepping in); no-retreat army destruction when surrounded or all nearby
  friendly land is occupied (0% wounded); Battle Prompt odds/flanking,
  Wars panel Land Battles, and BattleView surrounded status in Phase 20
  Theme; save format v4 (older saves refused); and Run 11 balance report
  (`docs/BALANCE_REPORT.md`: 6/6 games to 1550, 0 crashes, 242–266 alive).

- **Soldiers are real people ✅** (Gemini, 3 Dec, PRs #148, #159): every
  non-mercenary regiment remembers its home province and social-class mix
  (infantry/ranged/levies from peasants; cavalry 25% nobles / 75% peasants;
  artillery and ship crews from burghers; peasants fill gaps per owner's
  pick A), home-province-first reinforcement, battle wounded returning over
  3 months (33.3% victory, 15% defeat, 0% stackwipe/sunk ship/attrition),
  permanent war dead shrinking workforce/tax until population grows back,
  real-people manpower (fit men minus serving, no timer), manpower tooltip
  by class & province panel `In service` row in Phase 20 Theme, save format
  v3 (older saves refused), and Run 10 balance report (`docs/BALANCE_REPORT.md`:
  6/6 games to 1550, 0 crashes, 0–1 in debt).

- **Diplomats and fabricated claims ✅** (Gemini, 3 Dec, PRs #144, #146,
  #149, #150): 2 diplomats per country (+1 with chancellor Diplomacy >= 12),
  distance travel (4–45 days), Fabricate Claim (~12 months base + richness
  and distance, 1–2% monthly discovery via `GameRandom`, 25-year expiry;
  1453/event claims permanent), diplomat-tied Improve Relations, Historical
  and Free AI diplomat rules with anti-spam caps, Diplomacy window
  (`Diplomats X/Y`, active missions + Recall, `Fabricate Claim...`) and
  Province drawer (claim years left / `Fabricate Claim` / `Recall`) in
  Phase 20 Theme, save format v2 (older saves refused), and Run 9 balance
  report (`docs/BALANCE_REPORT.md`: 6/6 games to 1550, 0 crashes, 0 in debt).

- **Languages and culture groups ✅** (Gemini, 2–3 Dec, PRs #137, #139,
  #140, #141, #142, #145): 58 culture groups, 230 languages (217 spoken,
  13 prestige), rule-over-speakers & diplomacy/marriage rules, court
  language law + 1453 defaults + deterministic AI, new event words &
  culture-change events (`21_culture_language.txt`), Government/People/
  Religion/Diplomacy UI lines & math tooltips, non-optional save fields
  (per PR #143), and Run 8 balance report (`docs/BALANCE_REPORT.md`).
  Phase 21 mission tree decisions so far: Project `claude/PHASE21_DECISIONS.md`.
- **Phase 21 mission tree screen picked** (Claude, C18, 3 Dec 2026):
  mock-up **B**, the tree on the left and a page for the chosen mission
  on the right (painting, requirements, rewards, fork warning,
  "Complete mission" button); a glowing **Missions medallion in the top
  bar**; the player **clicks to complete** a ready mission (the AI
  completes at once). Spec: DESIGN "Mission trees (Phase 21)", picture
  `docs/mockups/missions_B.jpg`. **124 mission pictures** to paint
  (`docs/ART_PROMPTS.md`, "Mission pictures"; **307 paintings** in all).
  23 full trees: the owner's 11 first, then Portugal, Austria, Hungary,
  Venice, Delhi, Vijayanagara, Ming, Joseon, Ashikaga, Ayutthaya, Mali,
  Songhai (#155).
  G19 prompt's screen part updated in the Project (`claude/PHASE_PROMPTS.md`).

## Saving tokens (owner's choice, 16 Nov 2026)
- One task per session (a phase part, or one PR review); HANDOFF carries
  memory between sessions.
- Sonnet for routine work (PR checks and merges, red-CI fixes, data
  edits, doc mirroring); Opus for writing phases, design and hard bugs.
- CI: run `tools/ci/status.sh <branch> --wait` once instead of polling;
  it prints pass/fail per job and only the error lines of failures.
- PR reviews: `git diff --stat` first, then read only the files that matter.
- Past session lessons are in `docs/SESSION_LOG.md`; open only when
  relevant.
- Owner: run `/explain-usage` at the end of sessions to see what costs most.
