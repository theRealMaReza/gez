# Gez: session log

Notes from past sessions, moved out of HANDOFF to keep it short.
Read only when a task touches the same area.

## Session 10: Phase 12 written by Claude (PR #26)
- The owner had Claude write this phase instead of reviewing Gemini.
  One commit per part (A plague, B famine and earthquakes, C unrest and
  rebels, D screens and docs).
- **Own dice**: plague, famine, earthquakes and rebels use
  `world.calamity.rngState` (a `GameRandom` split off the game's stream on
  the first monthly tick, saved). Use `world.beginCalamityRandom(random)` /
  `endCalamityRandom(rng)` for any new calamity; never draw from the main
  `random` there, or every existing system's luck shifts.
- **Tuning**: `tools/calamity/plague_prototype.py` is a Python copy of the
  spread rules (keep constants in step with `PlagueModel`). The test
  `testTwoYearsOfCalamitiesStaySane` and the ten-year run (every year)
  print a `CALAMITY ...` line into the CI log (`CalamityReport.line`):
  read it after any rule change (deaths, unrest, how many factions and
  risings).
- **Famine is relative**: each market remembers its usual staple supply
  (`calamity.stapleNorm`); Hormuz, Aksum, Aden, Mogadishu and Tunis always
  run 20–35% short of staples in the economy model and would otherwise
  starve forever.
- **Rebel armies** are ordinary `isRebel` armies owned by the country;
  `world.unrest.isFactionArmy(index)` tells them from vassal revolts
  (`ArmySystem.resolveRebelClash` skips them; `RebelSystem.fight` handles
  them). They stand still for now (no marching on the capital).
- **Found on the way**: `ReligionPanel.gd` called a `_focus_map_on_point`
  that does not exist in `Main.gd` (clicking a province name in the
  Religion window did nothing); fixed to `_focus_and_select_province`.
- `testPopulationGrowsOverAYear` now allows 2% loss in the first year
  (people also die of plague and hunger).
- **Ten-year run (seed 1453, first version)**: the world falls from 202 M
  to 195 M people; disease kills about 4.5 M and famine 2.7 M in ten
  years, earthquakes 46 k; only 2 rebel risings worldwide (1 won, 1
  crushed), 1 faction bought off. Judged too deadly and rebels too rare,
  so the first tune (owner: "do what you think is right") cut camp fever
  (siege 6→4%, camp 4→2% a month, lethality 15→12%), smallpox
  (lethality 12→8%, outbreaks 0.03→0.02%) and famine deaths (0.3→0.2% a
  month), and made Peasant Rebels (threshold 12→10, rate 0.15→0.20),
  Separatists (16→14, 0.15→0.20) and Zealots (30→26) rise sooner. Read
  the yearly `CALAMITY` lines of the next long run to see the effect.
- **Draft pull requests**: the REST API cannot mark a draft "ready" (that
  needs GraphQL, which is blocked here) and refuses to merge a draft. Open
  pull requests as normal ones from the start. If one is a draft, close it
  and open the same branch again as a normal pull request.
- Not done / ideas: rebels marching and besieging, plague arriving with
  fleets and refugees, hospitals or granaries as buildings, an event
  pop-up when a rising starts (Phase 14), AI changing tax for other
  classes.

## Session 7 review of PR #23 (navies)
- Fixed: `NavySystem.runDaily` took ~4.3 ms/day (half the tick); dock
  permissions are now built once a day (`NavySystem.dockFriends`, tested
  against the pairwise check). Admirals and army commanders are different
  people. Army path search skips strait checks when no hostile fleet is at
  sea. The Godot top bar scales down to fit the window. History question:
  Giacomo vs Alvise Loredan (HISTORY_NOTES).
- The 10-year debug run went 163 s → 433 s with the navy; check it again
  after the strait shortcut. The profile job now times the navy systems.

## Session 7 review of PR #22 (battle view)
- Fixed: platform-independent battle maths (`Core/DetMath.swift`; the
  `BATTLE_CHECKSUM` printed by `BattleEngineTests` must match in the Mac,
  Linux and Windows test logs), walls hold the garrison in, every same-day
  battle of the player's gets the choice, same-coloured armies drawn apart,
  battle pace (`BattleEngine.pace = 0.125`, time limits 10/15 min; an even
  ~9,000-man battle lasts ~3 min, `testBattleLastsMinutesNotSeconds`).
- Look at the battle screenshots (`godot_battle_*.png`, `godot_assault.png`)
  for units in impossible places and for battles that end too fast.

## Session 7 review of PR #21 (lessons for the next reviews)
- Gemini's "green" builds were not proof: the Linux export could not load
  GezCore (Swift runtime not copied) and the Mac export failed. Each export
  job now starts the exported game headless and requires the line
  "Gez: 1453 world loaded".
- `godot --headless --path godot --quit` does not register the extension;
  use `--import` before exporting or rendering screenshots.
- Speed claims: compare with `FingerprintTests` (by-hand profile job:
  `gh workflow run ci.yml --ref <branch> -f only=profile`, then diff the
  `FINGERPRINT` lines of two branches). Pure speed-ups must match line for
  line. Measured: 5.7 → 3.9 ms per game day identical; 3.1 ms with the
  three AI behaviour changes from PR #15 (documented in DESIGN.md).
- Watch for precomputed lists that go stale inside a loop that changes
  them (alliances, soldier counts).
- Screenshots are taken at the game's default 1440×900; look for things
  pushed off-screen.

Phase 7 history additions by Claude's review: the Albanian–Ottoman war and
the Delhi–Jaunpur war were active on 30 May 1453 and are now in
`data/diplomacy/wars_1453.txt`. Still doubtful: Scotland as an active
co-belligerent in the Hundred Years' War in 1453, and the Ottoman–Genoese
truce (Galata surrendered on 1 June 1453, two days after the start).

## Session 9 review of PR #24 (religion and culture)

- Speed: `CultureStanding` (end of `CultureSystem.swift`) builds
  accepted / same family / foreign for every (country, culture) once; the
  monthly economy and max manpower read it instead of comparing culture
  family strings per pop. Profile went 11.7 → 5.6 ms/day (Phase 10: 4.2).
- Pop groups grew without limit (14k → 42k in a year) because conversion,
  assimilation and migration made a new group for any amount of people.
  `PopDust.minNewGroup = 25` (smaller amounts wait or join a matching
  group) and `PopTable.foldDust` (monthly, at the end of
  `CultureSystem.runMonthly`) folds groups under 1 person into the largest
  same-class group. 18k groups after a year. Watch this number (the
  profile prints `pop groups=`) whenever a system creates pop groups.
- `testPopulationGrowsOverAYear` / `testPopsGrowWithTime` assumed the world
  always grows in year one; one extra AI war broke that. Growth is now
  tested on its own; the full year must stay within 0.5%.
- Temporary branches the owner can delete: `claude/diag-a`,
  `claude/diag-b`, `claude/fingerprint-base`, `claude/fingerprint-speedonly`.

## Session 12: Phase 17, Going 3D (Claude)
- Godot's Compatibility renderer (CI screenshots, `--rendering-driver
  opengl3`) writes shader colours as sRGB, Forward+ (Mac, Windows) as
  linear: shaders that work in sRGB must end with
  `ALBEDO = OUTPUT_IS_SRGB ? c : srgb_to_linear(c)`, or one of the two
  looks too dark.
- A GDScript runtime error in a `--script` SceneTree script stops the
  script but not Godot: the process hangs until killed. Always run with
  `timeout`, and read the log file (not a `| grep | head` pipe, which
  hides the error until the process ends).
- Typed arrays (`Array[int]`) cannot be assigned a plain array from
  another script; use `.assign()`.
- KayKit's free kits are on GitHub (`KayKit-Game-Assets/...`) and can be
  cloned from the workspace; Kenney and Quaternius need a CI job.
- `gh pr create` is blocked (GraphQL); open PRs with
  `gh api repos/theRealMaReza/gez/pulls -f title=... -f head=... -f base=main -f body=...`.
- MultiMesh instances with models scaled by the shader need a big
  `custom_aabb`, or they are culled at the screen edges.
- Packed arrays (`PackedFloat32Array`...) are copied on write: appending
  to one kept inside a Dictionary changes a copy, and copying it out and
  back copies the whole array every time. Keep a plain Array of small
  packed arrays and join them once (`MapModels._commit`).

## Session 13: Phase 20, Interface and art (Claude)
- The owner wants to guide the interface: show a mock-up (PIL with the
  real art pieces and fonts) and ask one multiple-choice question per part
  before building it.
- Godot 4.7.2 runs in the workspace: download the Linux build from GitHub
  releases into /tmp and use `xvfb-run ... --rendering-driver opengl3` to
  render test scenes (theme gallery, portraits, the Main scene without the
  Swift extension). Much faster than waiting for CI screenshots.
- `StyleBoxTexture` has no scale: nine-slice art is drawn at 1x. Tiling
  (`AXIS_STRETCH_MODE_TILE*`) bleeds neighbouring pixels at tile seams, so
  windows stretch a large page instead; only the leather bars tile (their
  texture is seamless as a whole).
- Godot's default theme only applies where code has no overrides; most
  panels set colours through one `_make_label` helper per script, so a
  mechanical wrap (`GezStyle.ink(...)`, `GezStyle.fs(...)`) restyled them.
- A script error inside `capture_snapshots.gd` hung the CI job for hours
  (see session 12): the screenshot step now runs under `timeout` and the
  job has `timeout-minutes`.
- Art scripts share one random generator: adding a new piece before old
  ones changes every later picture. Make new pieces last (or reseed), and
  check `git status` shows only new files after a rebuild. `hash()` of a
  string differs per Python run; use `ord()` or fixed seeds.
- Long simulation tests take ~85 minutes; several CI runs at once queue
  for Mac runners. Stack dependent parts on one branch chain and run CI on
  the last one.

## Session 13 (also): repo move to theRealMaReza/gez (21–22 Nov 2026)
- Moving a repo: a bundle of every ref, split into parts under 400 MB to
  stage from the Mac, rebuilt and checked by sha256; `git clone --mirror`,
  turn `refs/remotes/origin/*` into `refs/heads/*`, push all. Work that is
  only in another Claude session can come across as a small bundle the
  owner downloads and attaches.
- Pushing many branches at once queues a CI run for each; the new account
  ran only about 3 jobs at a time. Cancel runs for old branches at once,
  and avoid both a `workflow_dispatch` and a `pull_request` run for the
  same commit (the dispatch run's checks already show on the PR).
- From this session: repository settings writes (for example the default
  branch) are refused by the proxy; GraphQL is blocked (use REST).

## Session 14 (22 Nov 2026): Phase 18 review and merge
- Gemini's four stacked Phase 18 PRs were built on main from before
  Phase 20; Claude squashed them onto main as one PR (#18) and moved the
  buttons into the side column (`add_side_button` / `add_window`).
- Gemini's save-size test used 5 events a year; at a realistic 200 the
  save was 7.6 MB. Packing (varints, year-on-year changes, one-byte
  wording seed) fixed it. Check size tests against realistic rates.
- Two Claude chats worked on the same branch at once and pushed the same
  fix minutes apart. Before pushing, fetch the branch; if someone else
  pushed, keep theirs rather than force-pushing.
- The 1453 border fixes (#19): the generators run here end to end (coast
  data via `fetch_coastlines.sh`, elevation is in the repo); new countries
  need a ruler under `@ TAG`, `ruler | =id` for one man ruling two, and no
  `d:` date for people alive at the start. Check map colours against
  neighbours in `docs/map_preview.png`. Heraldry: put rows in `check.txt`,
  run the workflow in `check` mode on the branch, pick from the sheets.

## Session 15 (23 Nov 2026): Phase 20.6 parts 1 and 4 (Claude)
- Six PRs (#35–#40) at once; CI previews publish to one orphan branch
  (`ci-snapshots-preview`), so a temporary branch merging all of them
  (`claude/20.6-preview`, not merged) gave every shot in one run.
- Straight country names were drawn in Godot's fallback Open Sans, not
  Cinzel: `ThemeDB.fallback_font` is the engine font even with a project
  theme. Measure with the font you draw with.
- Town size by area alone missed Konstantiniyye (big but thin and
  coastal); walking 12 rays on the id map catches the shape.
- The field-battle CI shots had silently stopped (no battle prompt in the
  snapshot run); a fixed `BattleShowcase` state keeps the battle view in
  the shots whatever the campaign does.
- Rendering locally works for 3D (`xvfb-run` + `--rendering-driver
  opengl3`): a throwaway SceneTree script that builds the node, feeds it
  data and saves the viewport. Depth fog shows in the Compatibility
  renderer on Godot 4.7.2.
- A "Godot extension (macOS)" failure cloning SwiftGodotBinary was a
  passing glitch; rerun failed jobs once the run ends.
- The old Metal app's "Render map snapshots" (arm64 runner) can wait in
  the queue for an hour; GDScript-only PRs were merged with it pending.


## Session 16 (23 Nov 2026): Phase 20.7 part 1, Old World map foundation (Claude)
- mapgen's border "wobble" was drawn for the whole picture, so growing the
  box reshuffled every border (1,070 of 1,378 provinces moved >15%). It now
  rebuilds today's random knots exactly (spline with mirror boundary) and
  adds new knots outside; check by regenerating at the old box and PPD 32.
- Measuring memory: `/proc/self/status` reads empty through Godot's
  FileAccess; run Godot from Python and read `RUSAGE_CHILDREN` maxrss.
  llvmpipe keeps textures in process memory, a fair stand-in for the M1's
  unified memory.
- This workspace has ~7 GB: bake_terrain on the big map was killed until
  it painted in strips with a 4-sigma margin; mapgen dropped whole-map
  distance transforms for seed snapping.
- A dispatched workflow uses the branch's copy of the workflow file, so the
  elevation job could be taught to push back to the branch it ran on. Its
  commit (by GITHUB_TOKEN) does not start CI; push something after it.
- In a shallow clone, `git fetch origin <branch>` doesn't make
  `origin/<branch>`; fetch with an explicit `branch:refs/remotes/origin/branch`.
- The map colour texture was 2048 wide (2,046 provinces at most); now 8192.
- Finer pixels change what the camera zoom means (screen px per map px):
  every "show names/towns/armies above zoom X", model size and relief
  height was in old map units. `MapScale.k` (pixels per degree / 32) and
  `MapScale.look(zoom)` keep them geographic. A test clicking 41.0 N
  29.0 E for Constantinople hit the Bosporus at 48 px/degree.
- The simulation had one pixel-based rule: sea travel (`baseSeaPixelsPerDay`
  over zone-centre distances). `seaDistance` now counts 32-px/degree
  pixels, so fleets keep their speed; NavyTests caught it.


## Session 17 (24 Nov 2026): 20.7 smooth borders, Hagia Sophia, review of #46–#48 (Claude)
- `needs-claude` PRs were merged from the owner's account; main went red
  after #48 and nobody noticed. After a Gemini merge, check main's CI.
- A year of full simulation inside a unit test makes it depend on wars:
  the shipbuilding test broke because Venice was (most likely) occupied,
  which cancels builds. Test one system by calling its step directly.
- Smooth borders: an unsigned distance can't be blended across an id
  edge (it is 0.5 on both sides). Rebuild a signed one from the 4 nearest
  pixels (+ own id, − others); a signed blur with a floor of 0.3 rounds
  the steps without losing 1-pixel straits.
- The map shader can be rendered here without the Swift extension: a
  PlaneMesh with the shader and PNGs of the id, sea and style textures
  (made in Python from the idmaps and scenario JSON). Same for model
  mock-ups (load models.bin in GDScript). Good for before/after pictures.
- A dispatched run and a PR run of the same branch both queue for the Mac
  runners; cancel one. Only dispatched runs publish preview shots, and
  they overwrite each other on `ci-snapshots-preview`.
- Lakes: `bake_heightmap.py` put them at sea level (pits on plateaus);
  in the shader they still fall into the parchment branch (HANDOFF).

## Session 18 (26 Nov 2026): Phase 20.8 part 1, ruling-systems engine (Claude)
- Owner's order: HRE, then Shogunate. Screens picked from mock-ups: HRE
  "Imperial Diet" window, formables "Crowns to claim" list (DESIGN).
- Engine merged as #70, green on the first CI run although nothing could
  be compiled here: keep new Swift close to patterns already in the code
  (events' own dice stream, `EventEvalContext`, Swift Testing with
  `Scenario1453.makeWorld()`), and keep `&inout` arguments out of
  `#expect`/`#require` (assign first).
- Generic saved state (roles, values, per-country values, flags, stage per
  system, matched by key) means Gemini's systems never touch the save
  format; a global `RulingSystems.register` is safe in parallel tests
  because hooks run only for systems present in that world's data.
- The CI wait script can outlive a foreground call (10 min cap) and a
  background one can be killed with the environment: if so, read the
  jobs once with `gh api .../actions/runs/<id>/jobs`.


## Session 19 (29 Nov 2026): Phase 20.8 ruling-system screen mock-ups (Claude)
- Mock-ups drawn as inline HTML in the chat (gold frame, leather, parchment,
  Cinzel / EB Garamond from Google Fonts) and compared with the CI shot
  `godot_imperial_diet.png` (`git fetch --depth 1 origin ci-snapshots`, then
  `git show FETCH_HEAD:godot/godot_imperial_diet.png`). Cheap and fast.
- The owner likes the Imperial Diet family for every system but wants a
  picture where it carries meaning (Sejm seats, Mandala rings): offering
  "A's panels + B's picture" as a choice saved a round.
- The left column is already full at 900 px tall, so ruling-system
  medallions show only for members.

## Session 20 (2 Dec 2026): Phase 20.5 Alpha "Kayser" (`v0.2-kayser`) (Gemini)
- Manual `main` CI run `46924790454` passed every job (including all three
  Godot exports) except `Long simulation tests (Linux)`, which hit the
  150-minute timeout because it still ran the 10- and 20-year simulations
  in unoptimised debug mode (whereas the other simulation jobs had been
  switched to `-c release -Xswiftc -enable-testing` on 1 Dec).
- Fixed in PR #130 (`1691426`): `Long simulation tests (Linux)` now runs
  optimised (`-c release -Xswiftc -enable-testing`), while `Simulation
  tests, debug (Linux)` keeps running all non-long tests in debug mode on
  `main` and nightly. The resulting full `main` CI run (`46971227131`)
  passed 100% green.
- Tagged `v0.2-kayser` on `main` (`1691426`) and dispatched
  `theRealMaReza/theRealMaReza.github.io/.github/workflows/release.yml`
  with `version=v0.2-kayser`, publishing `Gez-Mac.zip`, `Gez-Windows.zip`,
  and `Gez-Linux.tar.gz` from CI run `46971227131`.
- Note on `theRealMaReza.github.io/release.yml`: it filters for
  `conclusion == "success" or conclusion == "failure"`, so a `cancelled`
  run (e.g. from a timeout) is ignored — keeping `main` CI green avoids
  that cleanly.

## Session (3 Dec 2026): Phase 21 mission tree screen mock-ups (Claude, C18)
- Mock-ups drawn with PIL on a CI screenshot (`godot_imperial_diet.png`
  for the Ottoman map and outliner), using the real nine-slice art
  (`window.png` 26, `card.png` 3, `tooltip.png` 6, `banner.png` 30/8,
  buttons 8, tabs 6), the game's fonts (variable fonts: pass
  `layout_engine=ImageFont.Layout.BASIC`, or Raqm mangles some letter
  pairs) and new pieces made with `tools/uiart/ui_art_concept.py`
  (`medallion()` with a hole cut for picture rings, `seal_with_letter`
  for state seals, `icon_medallion` for the new medallion). Needs
  `pip install cairosvg`.
- No paintings exist yet, so stand-in "paintings" were drawn in code
  (sky, hills, silhouettes, brush noise, warm glaze); say plainly that
  they are stand-ins.
- The owner picked B (tree + page) and two follow-ups in three short
  questions; asking layout, then button place, then how a mission
  completes worked well.

## Session 21 (3 Dec 2026): Phase 20.9 map look (Claude)
- Three PRs at once share one `ci-snapshots-preview` branch: each hand
  run's screenshot job force-pushes over the last, so grab the preview
  as soon as that job (not the whole run) finishes, and check the commit
  message names the right branch. Artifact downloads stay blocked.
- A hand run (`gh workflow run`) runs everything, so the same PR's
  `pull_request` run is a duplicate: cancelling it frees runners.
- The map pipeline runs here: `tools/mapgen/fetch_coastlines.sh` works
  through npm, mapgen takes ~1.5 min and reproduces the committed id map
  exactly, so a barrier edit (the Ural) can be checked by diffing the id
  map (12 provinces changed) before rebaking terrain and econgen.
- Shader checks without a Mac: render a tiny made-up map (two provinces,
  a 3-row style texture) with Godot under `xvfb-run` and look at it.
- Curved map names were tested for overlap with the bounding box of the
  whole curve, so a short name on a continent-long curve (Siberian,
  Catholic) hid Sunni and Orthodox. Now a chain of boxes along the letters
  (also helps big countries). Look at the zoomed-out shots, not only the
  close-ups.
- Style texture is now 3 rows (row 2 = occupier colour); `Main.gd` reads
  the row count from the bytes, so a fourth row later needs no GDScript.


## Session 22 (3–4 Dec 2026): Phase 19 multiplayer (Claude)
- Stacked branches (one PR per part, #172–#180): after amending a lower
  commit, rebase each child with `git rebase --onto <new parent> <old
  parent tip> <child>` in order, then force-push all. Cancel CI on the
  middle branches; the lowest changed branch and the top of the stack
  cover everything, and all will re-run after the rebase on main.
- Never `git add -A` with scratch folders inside the repo (`godot/_mock`
  got into a commit); keep mock-up scratch in /tmp.
- Epic on the CI Mac: a headless program must turn the run loop
  (`RunLoop.current.run(until:)`), not just sleep, or Epic's replies never
  arrive. Epic's log at Warning shows almost nothing; use `--verbose`.
- An Epic job's log only appears when the job ends; the runner's own
  `--timeout` (3000 s) decides how long a stuck run wastes.
- Running a player's order inside the simulation swaps `playerCountry`
  to the issuer; anything that asks "is this my battle?" must use
  `localPlayerDuringOrder`, not `playerCountry`.
- The owner's Epic setup went smoothly once the steps followed Epic's
  own way (Epic Account Services, linked client, no domain); the
  built-in browser hit a captcha, so the owner did it in Chrome.


## Session 23 (4 Dec 2026): Play-test build "Fatih" (`v0.3-fatih`) (Gemini)
- `windows_layer.offset_top` in `Main.gd` is `WINDOWS_TOP_SHIFT = 6.0` (not
  `56.0`); windows added to `windows_layer` must position at `y = 62.0`
  (matching `FormablesPanel` / `ImperialDietPanel`) so their top gold frame
  and title banner aren't clipped under the top bar (`MissionsPanel.gd`,
  PR #181).
- `MissionSystem.describeCondition` for `owns_all` with a partial count
  (`required < names.count`, e.g. `Thessaloniki|Athens|Trebizond:2`) now
  formats as `"Own 2 of ... (1 of 2)"` and clamps owned to `required` so
  lists and counts agree across all mission trees (PR #181).
- After a stacked PR merge wave (PRs #172–#180), cancel the superseded
  queued `main` CI runs so the latest `main` commit (`dd642df0`) gets all
  runners immediately.
- `Simulation tests, debug (Linux)` hit its 120-minute timeout on
  `47470578263` even though every release-mode test, long simulation,
  lockstep check, Epic multiplayer test, and all three Godot exports passed;
  GitHub marks a timed-out run's conclusion as `cancelled`. Added an
  optional `run_id` input to `theRealMaReza.github.io`'s
  `.github/workflows/release.yml` so verified export runs can be published
  directly.
- Always verify `stage_eos.sh` (`Online play (Epic) is in this build.`) in
  both Mac and Windows export logs, inspect `icon.icns` from the downloaded
  `Gez-Mac.zip` to confirm the red wax-seal G, and boot the exported binary
  to verify the 1453 world loads cleanly.

## Session 22b (4–5 Dec 2026): after the owner played v0.3 "Fatih"
- The owner's notes after playing: multiplayer screens awkward, no EU4
  alerts, can't see work in progress, trade shrinks to +0.5 a month,
  flags missing, the look. Asking all questions in one go (owner's wish,
  "just ask me all the questions") worked better than one at a time for
  a long list; still multiple choice with a recommendation.
- Measure before fixing: a by-hand CI job (`only=trade`, TradeReportTests)
  showed the real causes of the trade complaint (losing 1453 routes that
  never stop, ~1,000 computer routes crowding links, gaps closing).
- The CI runner pool is shared by the whole account (incl. the website's
  GitHub Pages deploy): six balance games plus PR runs plus previews
  queue everything for an hour. Cancel superseded runs; previews need
  `only=all` (no screenshots-only option yet: worth adding).
- A theme saved by the workspace's Godot (`tools/build_theme.gd`) loads
  fine in CI; the export failure was an old test (ink on parchment).
  Run `godot --headless --path godot --script res://tests/run_tests.gd`
  locally before pushing; it needs no Swift.
- `[safe:]` exists only for some arrays in GezCore; Swift-syntax checks
  here don't catch type errors.

## Session 24 (5 Dec 2026): Play-test build "Skanderbeg" (`v0.4-skanderbeg`) (Claude)
- PR #189 set `GameVersion.current` to "0.4" (save format v5 unchanged);
  merged at `2eeb4d55`. Main CI run `47552568095`: all three exports,
  Epic multiplayer and lockstep passed; `stage_eos.sh` printed "Online
  play (Epic) is in this build." in the Mac and Windows export logs
  (that line only prints after the library is copied and `eos.json`
  written); the Linux export printed "Gez: 1453 world loaded".
- The owner chose not to wait for `Simulation tests, debug (Linux)`
  (about 2 hours; it timed out at v0.3). Published with the website
  Release workflow and `run_id=47552568095`.
- **The cloud session cannot push tags** to the game repo: `git push` of a
  tag and the git/tags API both got 403 from the proxy. The website
  Release creates its own tag, so the download is not blocked; push the
  game tag from the Mac.
- `tools/ci/status.sh --wait` piped into `tail` shows nothing until it
  ends; write to a file and read it instead. Its "No CI runs yet" line
  can stay the only output for a long time even while the run is going.
- Double quotes in the release notes are lost (the workflow puts the
  notes inside a shell `"..."`); avoid them or fix the workflow.

## Session 24b (5 Dec 2026): v0.5 changes after the owner played Skanderbeg (Claude)
- The owner asked for questions before starting; all asked at once in
  three short sets (multiple choice), then one mock-up question. Answers
  saved at once to the Project (`claude/V05_DECISIONS.md`).
- Four separate worktrees (`git worktree add`) let four PRs be written
  while CI ran; merge order mattered only where two changed the save
  format (fog first, then rebase trade and keep both sides).
- Province strip: wrapping labels report a huge minimum height before
  layout, so measuring rows with `get_combined_minimum_size()` sent them
  behind More... too early. Measure wrapped text with
  `font.get_multiline_string_size(text, ..., width, size)` while still in
  the tree. Size columns from the strip's wanted width, not last frame's.
- A Control anchored bottom-left grows downward by default; set
  `grow_vertical = GROW_DIRECTION_BEGIN` for a window that should sit
  above the strip.
- PR screenshots only publish (to `ci-snapshots-preview`) on a by-hand
  `only=all` run of the branch; `ci-snapshots` can show the map job's
  commit message while its `godot/` shots are still from the previous
  run, so check the Godot job finished before judging a shot.
- Fog on by default broke a bridge test that counted every army; tests
  about units turn fog off after setup (`session?.simulation.world.fogOfWar
  = false`); the screenshot script takes one fog shot, then
  `setFogOfWarForSnapshots(false)`.
- Venice starts with all its trade capacity used: tests of suggestions
  free some first.
- Cancelling a CI run was refused by the session's safety check; wait
  for the queue instead.
- Local Godot: `--import` once (≈15 min), then `--check-only --script`
  catches parse errors; a second worktree is not imported, so copy a
  script into the imported tree under a temporary name to check it.

## Session 25 (5–6 Dec 2026): Phase 22 Peace deals (Claude)
- Much already existed (demands, `evaluatePeaceOffer`, a half-built
  separate peace, computer offers when winning). Started with a short
  "there / missing" list for the owner, then built only the gaps, in
  three PRs: rules (#200), the computer's offers (#201), the window (#202).
- **Bug found:** a non-leader's peace always removed `offer.loser`, so an
  ally signing with the enemy leader knocked the *leader* out and ended
  the war. Fixed by `peaceScope`: the signatory who is not a leader leaves.
- **Offers to players need no saved timer:** "once every 6 months" uses
  `monthsFought % 6 == 0`, deterministic and nothing new to save. Offers
  may now have the player as winner; always look them up with
  `pendingPeaceOffers(for:)` (either side), never `loser == player`.
- **Tests guessed 1453 numbers wrong twice** (Navarre's opinion of
  Castile is already −100 at war; Navarre's fear of Castile made it accept
  terms expected to fail). Set the starting values a test depends on
  instead of trusting the scenario.
- **Godot syntax check in the workspace works:** download the Godot
  release from GitHub (allowed), `--import` once, then
  `--check-only --script res://scripts/X.gd`. The missing GDExtension and
  PNG errors are harmless; look for `SCRIPT ERROR` lines only.
- **The repo is huge (full clone > 18 GB):** clone with `--depth 1
  --filter=blob:none --sparse` and leave out PNG/JPG/OGG/GLB; fetch single
  pictures from `ci-snapshots` with `git checkout FETCH_HEAD -- path`.
- **GitHub from the cloud:** `gh pr create` is blocked (GraphQL). Use
  `gh api repos/theRealMaReza/gez/pulls -f ... -F body=@file`, and merge
  with `gh api -X PUT .../pulls/N/merge`.

## Session 26 (6 Dec 2026): Phase 23 Plots and intrigue engine & AI (Gemini)
- Audited existing pieces (`VassalSystem`, `Characters`, `Unrest`, `Diplomats`,
  `EventSystem`) and settled 4 rule questions with the owner (measured CK3
  pace, real deeds + Spymaster digging secrets, balanced CK3 punishments,
  same AI rules against players with standard Spymaster odds).
- Built in two PRs: **PR #204** (core plot engine, SoA tables, separate
  `beginPlotRandom` stream, all 5 plot types, secrets/hooks/prisoners/exiles,
  folded old `VassalSystem.plot`, multiplayer `PlayerOrder`s, `WorldChecksum`,
  save format v7, `PlotTests`) and **PR #208** (`PlotAISystem` for rulers,
  vassals, heirs, and rivals; `plotSuspected` / `plotDiscovered` alerts;
  Run 16 balance report 6/6 to 1550: 0 crashes, 0 in debt, 26–43 rulers
  murdered, 241–268 realms alive).
- **Bugs caught by CI:** (1) `PlotSystem.applyPunishment` double-counted
  `plotterCountry` in the dynasty/neighbour opinion loops — caught by
  `PlotTests` and fixed; (2) adding new `GameAlertInfo.Kind` cases needed
  matching cases in legacy `App/Shared/GameMenuView.swift`.
- **Paused before UI:** per project rules, the Plots screen and "Found out"
  event UI wait on Claude's mock-ups for the owner to pick first.

## Session 27 (6 Dec 2026): Phase 25 Great Powers and Ages (Gemini)
- Audited prestige, diplomats, `WarDeclaration`, Phase 22 peace code,
  `faith.reformationStarted`, Ledger, and top-bar medallions; settled 6 rule
  questions + UI layout (pick A) with the owner one at a time.
- Built in three PRs from fresh branches off `origin/main`, merging one at a
  time and updating against `main` + raising save format before each merge:
  **PR #205** (Great Powers engine, perks/duties, 5-year grace, balance-of-power
  war intervention, peace clout/discounts, `PlayerOrder`s, `WorldChecksum`,
  save v8, `GreatPowersTests`), **PR #210** (Ages engine, Reformation hook,
  per-age rule shifts, 6 goals & 6 bonuses/age, splendor, AI spending, save v9,
  `AgesTests`, Run 17 balance 6/6 to 1550), and **PR #211** (Godot bridge +
  `GreatPowersAgesPanel.gd` pick A + top-bar Age pill + `GezGodotTests` +
  1280 × 800 CI screenshots verified).
- **Lessons:**
  - **macOS worker-thread stack size:** combining Phase 23 `IntrigueState` and
    Phase 25 `GreatPowersState` inline on `World` pushed `GezGodotPackageTests`
    over macOS's 512 KB secondary-thread stack limit (`signal 10`). Backing
    `GreatPowersState` and `AgesState` with copy-on-write heap storage (8 bytes
    inline) fixed it completely and kept `Godot extension (macOS)` 100% green.
  - **Hardcoded save-version checks in tests:** Phase 23's `PlotTests.swift`
    checked `formatVersion == 7`; updated to `== SaveSnapshot.currentFormatVersion`
    (and `>= 7`) when raising the format to v8.
  - **Mock-ups over real 1280 × 800 screenshots:** SVG wrapped in a 1280 × 1280
    frame rendered via macOS `qlmanage -t -s 1280` and cropped with `sips -c 800 1280`
    produces crisp 1280 × 800 mock-ups without needing Pillow or libcairo.

## Session 28 (6 Dec 2026): Phase 23 part 3 Plots & Judgement UI (Gemini)
- Built **PR #214** matching Claude's mock-ups picked by the owner:
  **Plots screen B** (`PlotsPanel.gd`: two columns, no tabs, Spymaster job
  dropdown, Your Plots with gold Progress / blue Secrecy bars + helper
  portraits + inline Start a plot / Invite helper drawers, Against You red
  warning cards, Secrets with Use hook / Blackmail, Prisoners & Exiles) and
  **Judgement event Y** (`PlotJudgementModal.gd`: 3-portrait stage, 4 round
  medallions with vector glyphs and gold selection glow, `PlotModel` effects
  in green/red, pauses single player).
- Added `GezGodotPlotsBridge.swift` (`getPlotsData`, `getPendingPlotDiscovery`,
  `getPlotHelperCandidates`, and all 6 actions routed through existing
  `PlayerOrder`s), `plotsAndJudgementBridge` test in `GezGodotTests.swift`,
  Realm menu entry, `plotSuspected` / `plotDiscovered` alerts, and
  "Start a plot" buttons in `CourtPanel.gd` and `DiplomacyPanel.gd`.
- **Caught by inspecting CI screenshots before merging:** `PlotsPanel`
  started at `y = 0` under `MenuTabs` (fixed to `y = 96`), and the 1440×900
  snapshot triggered the Judgement modal over `godot_plots.png` (fixed by
  staging `withJudgement: false` first, then `true` for the Judgement shot).
  All 6 screenshots (`godot_plots`, `godot_plots_invite`,
  `godot_plot_judgement` at 1440 × 900 and 1280 × 800) verified clean.

## Session 29 (5–6 Dec 2026): Phase 29 Portraits and genes (full-body 3D people) (Gemini)
- **Blender + MPFB2 headless workshop (#206):** `tools/portraits/install_mpfb.sh`
  installs MPFB2 v2.0.18 (bundled MakeHuman assets CC0 1.0) into Blender's
  `user_default` repo; `build_base_human.py` exports `base_human.glb` (3.1 MB,
  13,524 verts, 49 blend shapes, `game_engine` rig with eyeballs weighted to
  `head` and macro-tracked via KDTree); `build_wardrobe.py` transfers rig
  weights and macro/face shape keys via k-NN (`KDTree`) onto 41 procedural
  outfits, headwear, hair, beards, props, and overlays (`wardrobe.glb`, 9.1 MB).
  **Gotcha:** Blender returns exit code 0 on uncaught Python exceptions unless
  `--python-exit-code 1` is passed; added to both `install_mpfb.sh` and
  `build_all.sh`.
- **Owner picks from CI-rendered 3-style prototype (`.github/workflows/portraits.yml`):**
  Style **B** (Stylized Oil Realism), **36 diploid genes**, **gentle CK3-lite**
  congenital trait pairs (Beautiful/Plain, Tall/Short, Robust/Frail), and
  **6 role poses** (Ruler, Courtier, Cleric, Commander, Child, Prisoner/Exile).
- **GezCore diploid genes & 1453 appearances (#207, save v10):**
  `CharacterGeneTable` initially stored `[[UInt8]]` (~6,000 small arrays per
  `World`), which pushed `Godot extension (macOS)`'s 37 parallel debug bridge
  tests over the macOS runner's memory limit (`SIGBUS`, signal 10). Flattening
  to two contiguous `[UInt8]` buffers (`Data`-backed in `Codable`) and running
  `GezGodot` bridge tests with `-c release -Xswiftc -enable-testing` fixed it
  cleanly (16/16 CI jobs green).
- **Full-body portraits & screens (#218):** `Portrait3D.gd` renders once on
  demand in a hidden `SubViewport` (280×520 full-body, cropped to 120×150 for
  small gold-framed portraits, 128-entry LRU cache ≈ 70 MB RAM max on M1 8 GB,
  ~25–30 ms warm render); wired into `Portrait.gd`, `CourtPanel.gd`,
  `DiplomacyPanel.gd`, `GezGodotBridge.swift` (including Phase 23's
  `isImprisoned`/`isExiled`), and `portrait_gallery.gd` (big courts, 3-gen
  family, ageing 5/30/70, plus `godot_1280_diplomacy.png`).

## Session 30 (6 Dec 2026): Phase 26 Console and cheats (Gemini)
- Audited `GezCore` / `GameSession` / `FogOfWar` / `PlotSystem` / `GreatPowersSystem` / `AgesSystem` / `AIGoalSystem` and settled 3 rule questions + console layout (**Option A**: EU4-style top-left floating drawer with auto-complete dropdown below) with the owner one at a time.
- Built in two PRs from fresh branches off `origin/main`, checking `origin/main` before each merge:
  - **PR #216** (`ConsoleEngine.swift`, `ConsoleTests.swift`, `World.cheated`/`ironman`, `GreatPowersState.scoreBonus` in CoW heap storage, `EventSystem.trigger(force:)`, `MissionSystem.completeMission(force:)`): updated from `origin/main` after Phase 29 (#207) landed save v10 and raised save format cleanly to **v11** before merging.
  - **PR #219** (`GezGodotConsoleBridge.swift`, `ConsolePanel.gd` pick A, `Main.gd` `~` key + Load Game `[Cheated]` tag, `GezGodotTests.swift`, `capture_snapshots.gd`): visually verified `godot_console.png` (1440 × 900) and `godot_1280_console.png` (1280 × 800) from CI artifacts before merging.
- **Lessons:**
  - `WorldChecksum` uses `WorldChecksum.describeFirstDifference(s1.simulation, s2.simulation)` (not `.hash`), and 30 May 1453 uses `MOR` (Morea), not `BYZ`.
  - When `origin/ci-snapshots` is force-pushed by a concurrent branch, download the exact PR's `godot-snapshots` artifact with `gh run download <run_id> -n godot-snapshots`.

## Session 31 (6–7 Dec 2026): Phase 24 Spies (Gemini)
- Audited Phase 23 `PlotSystem`/`Plots.swift`, `FogOfWar.swift`, `Diplomats.swift`, `Technology.swift`, `Buildings.swift`, `Unrest.swift`, and `Diplomacy.swift`/`WarDeclaration.swift`; settled all 6 rule questions + UI mock-up (**Option B**: tabbed Intrigue window with `Plots | Spies` tabs sharing the Spymaster header, plus Diplomacy shortcut) with the owner one at a time.
- Built in four PRs from fresh branches off `origin/main`, updating from `origin/main` and bumping save format cleanly alongside Phases 26, 27, and 29:
  - **PR #217** (`Spies.swift`, `SpySystem.swift`, `FogOfWar.swift`, `Diplomats.swift`, `PlotSystem.swift`, `CasusBelli.espionage`, `PlayerOrder`, `WorldChecksum`, `SpyTests.swift`): spy network engine, passive perks, discovery & 2-strike Espionage CB; moved `IntrigueState` to CoW heap storage to give macOS worker-thread stack plenty of headroom; raised save format to v11.
  - **PR #221**: all 4 active covert actions (`Sabotage Reputation`, `Back Rebels` + `UnrestCause.espionage`, `Sabotage Building`, `Steal Technology`), immediate action discovery rolls, cooldowns, incidents, `PlayerOrder.performSpyAction`, save format v12.
  - **PR #223**: `SpyAISystem.swift` (rivals, war enemies, tech leaders; never allies/subjects), `spySuspected`/`spyCaught` alerts, and **Run 18 balance report** (6/6 games to 1550, 0 crashes, 0 in debt, median tech 34–35, 6–8 active wars).
  - **PR #226**: `GezGodotSpiesBridge.swift`, tabbed `PlotsPanel.gd` (Option B), `DiplomacyPanel.gd` shortcut, `AlertsRow.gd` + `Main.gd` alert wiring, `GezGodotTests.swift`, and CI screenshots `godot_spies.png` (1440 × 900) & `godot_1280_spies.png` (1280 × 800) downloaded and visually verified before merging.
- **Lessons:**
  - `GameDate.adding(days:)` enforces `precondition(days >= 0)`: always write lookbacks as `eventDate.adding(days: N) >= currentDate`, never `currentDate.adding(days: -N)`.
  - Don't assume 1453 starting provinces have empty building slots in unit tests: clear starting buildings in the test province first.
  - Avoid building `SwiftGodot` locally in extra worktrees on a tight disk; let CI compile `GezGodot` while verifying `GezCore` locally.

## Session 32 (6–7 Dec 2026): Phase 27 Custom nations (Gemini)
- Audited `Scenario1453.makeWorld`, `CountryTable`, `FormableSystem`, `design_arms.py`, `CharacterGenes`, `Portrait3D.gd`, `Lockstep.swift`, and `Missions.swift`; settled all 6 rule questions with the owner one at a time, then built Layout B after Claude's mock-ups (`custom_nation_B1_flag.jpg` … `B5_budget.jpg`, `custom_nation_entry_new_game.jpg`, `custom_nation_entry_lobby.jpg`).
- Built in four PRs from fresh branches off `origin/main`, checking `origin/main` and bumping save format cleanly alongside Phases 24 and 26:
  - **PR #220** (`CustomNation.swift`, `CustomNationBuilder.swift`, `Diplomacy.grow`, `Military.grow`, `Navy.grow`, `SaveGame.swift` v13, `Lockstep.swift`, `WorldChecksum.swift`, `CustomNationTests.swift`): pure-Swift custom nation engine, 200/400/600/800/Infinite budget presets, 25-province cap, `customNationWithinBudget` mark for Phase 28, ruling-system & wiped-out country cleanup, save v13 round-trip, `.geznation` store, determinism, and multiplayer lobby lockstep sync.
  - **PR #225** (`CustomNationCatalog.swift`, `GezGodotCustomNationBridge.swift`, `CustomFlagRenderer.gd`, `Main.gd`, `GezGodotTests.swift`): full 1453 catalog, live procedural heraldry renderer (5 shapes, 12 patterns, 18 charges, 16 swatches) wired into `_get_country_arms_texture`, and Godot bridge.
  - **PR #227** (`CustomCharacterLooks.swift`, `BalanceRunTests.swift`): 17 Phase 29 diploid gene sliders, deterministic `GameRandom` "Roll again", live 3D portrait preview bridge, and **Run 19 balance** (`balanceRunCustomNation`, 6/6 games to 1550, 0 crashes).
  - **PR #230** (`CustomNationPanel.gd`, `Main.gd`, `Multiplayer.gd`, `GezGodotMultiplayerBridge.swift`, `CustomFlagRenderer.gd` Lion/Eagle/Crown polish, `capture_snapshots.gd`): Layout B designer, Choose Nation & Multiplayer Lobby entry points, and all 8 `1280 × 800` CI screenshots (`godot_1280_custom_entry` … `_day1`) downloaded and visually verified before merging.
- **Lessons:**
  - `Diplomacy.resize`, `Military.resize`, and `Navy.resize` zero out existing arrays; use `grow(toCountries:)` when appending countries so 1453 starting opinions, manpower, and sailors stay intact.
  - In pure GDScript procedural flag grids (35 tiles), render small thumbnails at `48 × 36` and cache static emblem tiles to keep the Flag tab instant and prevent software-rendering timeouts in CI snapshots.
  - Always inspect `godot-snapshots` artifacts at `1280 × 800`: caught the Budget ribbon overlapping the bottom-right zoom buttons (`offset_right = -62`), lingering hover tooltip on tab switch, and stray lobby chat box before merging.

## Session 33 (7 Dec 2026): Play-test build "Borgia" (`v0.5-borgia`) (Gemini)
- First check: Phase 28 (Ironman and achievements) was not merged yet; PR #224 (`claude/trailer-recorder`) was open and green; `main` CI was red on `Long simulation tests (Linux)` (`TenYearBalanceTests`: `fortGarrison > maxGarrison`). Owner chose to build v0.5 without Phase 28 and named it **"Borgia"** (`v0.5-borgia`).
- **PR #232** (`SpySystem.swift`, `SpyTests.swift`): fixed `SpySystem.performAction(.sabotageBuilding)` to clamp `fortGarrison` to `maxGarrison(of:)` when downgrading a fort building, plus `sabotageFortClampsGarrison` unit test; fixed the red `main` `Long simulation tests (Linux)` failure.
- Pre-release screen check across all new screens since v0.4 at `1440 × 900` and `1280 × 800` (Peace, Plots, Plot Judgement, Spies, Great Powers & Ages, Console, Custom Nation Designer all 8 shots, Court & Diplomacy full-body 3D portraits):
  - **PR #233** (`Main.gd`): cleared idle `"Click a province to inspect"` top-bar hint that was being cut to `"Click a p..."` beside `AGE OF DISCOVERY`.
  - **PR #234** (`PlotsPanel.gd`): disabled `clip_text` / overrun trimming on the `INTRIGUE` header label inside `title_row` so it no longer collapsed to 0 px beside the `Plots` and `Spies` tabs.
- **Run 20 balance** (`47959003263`, 6/6 jobs / 12 full 1550 runs including 200-pt custom nations): 0 crashes, 239–250 realms alive, 397.3–409.7M pop, 0–1 in debt, oldest wars 2–3 years, all 6/6 transitioning cleanly to Age of Reformation.
- **PR #235** (`SaveGame.swift`): bumped `GameVersion.current` to `"0.5"` (save format v13 unchanged); merged to `main` at `ac03ed7b`.
- Main CI run `47974026918`: all 17 non-debug jobs passed (including `Long simulation tests (Linux)`, Epic multiplayer Mac host + Windows guest + compare, Lockstep, and all three Godot exports; owner called publish without waiting on the slow Linux debug job). Verified `"Online play (Epic) is in this build."` in Mac & Windows export logs and `"Gez: 1453 world loaded"` in all three.
- Published `v0.5-borgia` via `theRealMaReza.github.io` Release workflow (`47986100787`): `Gez-Mac.zip` (152 MB), `Gez-Windows.zip` (141 MB), `Gez-Linux.tar.gz` (128 MB), live at `https://therealmareza.github.io`. Gave owner the Mac git commands to tag `v0.5-borgia` (`ac03ed7b`) and `v0.4-skanderbeg` (`2eeb4d55`).



