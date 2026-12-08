# Commit 8 verification

## A. Implementation

Baseline: `2291457da8ac35659f0c0451f46b561e83550f6c`, clean working tree on
`feat/elite-enemy-system`. Local engine: `4.7.2.stable.official.ed1daf0bf`.
No engine was installed/upgraded and no personal executable path is committed.

The per-eligible-room probability is 0% below floor 1, 5% at 1-2, 10% at 3-4,
15% at 5-6, 20% at 7-9, and 25% from 10. The existing `elite_v1` stream,
modifier ordering, one-conversion limit and spawn-only lifecycle remain intact.
HP x1.4, normal movement x1.25 and post-floor rounded coin x1.5 are unchanged.

The pure modifier model owns the five canonical species/scene mapping.
BaseEnemy owns category/arena eligibility shared by conversion and rewards;
summoned, boss, armored, unsupported and tutorial-training actors are excluded.
The tutorial marker is arena-local, not a global completion flag.

EliteVisual adds a padded, cached alpha-silhouette outline: one source pixel,
amber `#E8B94F` / cyan `#49C5E8`, opacity 0.85. Each instance adds one Sprite2D
under its original animated sprite, inheriting transform, lighting and combat
tint. Original material/modulate, hitboxes and gameplay state are not overwritten.
Frame synchronization uses cached textures/signals; pulses retain 2.8/1.6 seconds.

## B. Files and scope

Production changes: `EliteEnemyModifier.gd`, `BaseEnemy.gd`, `EliteSpawner.gd`,
`EliteVisual.gd`, `GameManager.gd`, and the tutorial arena's local group marker in
`training_world.gd`. No dungeon generator, floor stats, AI, boss, item, shop,
wallet persistence or replay serialization implementation was changed.

Existing Selection, Acceptance, Runtime, Visual and Reward tests are updated or
expanded. Modifier tests, floor-balance tests and shared runner/unit tests were
reviewed and executed without unnecessary changes. The runner already executes
all six suites and its existing fail-closed/certificate policy is preserved.

Four independent optional probes (`elite_economy_probe`, `elite_gameplay_probe`,
`elite_combat_probe`, `elite_visual_benchmark`) include scene and generated UID
files. The existing visual preview includes hit feedback, dark/bright, flip and
crowded captures. This report and the system specification describe the current
contract. Screenshots, logs, profiles and measurement JSON remain ignored.

## C. Probability and deterministic regression

Commit 7: floors 1-2 were 0%; floors 7+ were 20%. Commit 8 changes only floors
1-2 and 10+ in that table. Distribution tests use 10,000 fixed room identities
at each of -1,0,1,2,3,4,5,6,7,9,10,12,20, independent expected probabilities
and six-sigma binomial tolerances, including 50/50 modifier weights.

Selection/Runtime/Reward traces match at 30 and 144 FPS. Against the Commit 7
local evidence, common selection traces change only at 1,2,12; common floors
3-7 remain identical. New distribution traces cover -1,0,9,10,20. Runtime,
Reward, Floor Balance, mixed AI, Navigation and Acceptance traces remain exactly
identical. Normal layouts, spawn counts/species/cells/loot seeds and generator
RNG have not changed. See `.godot/elite_commit8/baseline_trace_comparison.json`.

## D. Real Floor 1 fixtures and gameplay

- `ELITE-ECONOMY-00`: production FORTIFIED Werewolf, room 8, six enemies.
- `ELITE-ECONOMY-21`: production SWIFT Skeleton, room 8, three enemies.
- `ELITE-ECONOMY-02`: no Elite on Floor 1.

The final graphical probe uses seed 21 and starting Pyrois, with actual input,
AI and physics contacts. It shortcuts corridor navigation to a safe interior
cell; it does not inject Elite actors, buff the hero or call damage on the Elite.
It clears all three enemies: Elite HP 3, movement 137.5, coin 3 -> 5. The pickup
sum is 11 (8 already collected at the room-clear observation; 3 outstanding).
Hero ends with 4 HP and 1 armor. Elite TTK is 1.108 seconds; room observation is
8.267 seconds. These timings include the bot policy and are not theoretical DPS.

The separate descent fixture completes the real boss through its damage API,
then tests its actual death/portal, real E input, perk-card callback and Floor 2
initialization. This is lifecycle evidence, not a claimed player-earned boss win.
The probe reports 12 PASS / 0 FAIL, exit 0. Evidence: `gameplay8.log` and
`gameplay.json` under `.godot/elite_commit8/`.

Earlier seed-00 attempts included a successful six-enemy Pyrois clear and later
bot losses after camera/navigation changes; a Miyabi attempt also lost. Those
logs are retained (`gameplay3/4/6/7.log`). The successful seed-21 fixture does not
establish that every early-floor encounter is easy or that the bot is robust.
Run `-- --seed=ELITE-ECONOMY-00 --hero-index=2` to inspect the harder case.

## E. Visual review

Real OpenGL Compatibility rendering used NVIDIA GeForce GTX 1650, driver 610.62.
Both 30/144 FPS previews saved all eleven states: idle, walk, attack, windup,
hit feedback, dark, bright, flip, crowded, hidden, death. There are 22 preview
PNGs plus six real-dungeon captures in `.godot/elite_commit8/`.

Images were opened and inspected, including the actual Floor 1 combat capture.
The one-pixel outline follows silhouettes (including wings/weapons), remains
crisp, and does not show a rectangular frame or adjacent-atlas bleeding in the
reviewed shots. Cyan/amber and the existing badges distinguish the two modifiers.
Werewolf's red windup and attack line remain visible. Death removes decorations.
Close clusters show the expected overlapping badges/rings; no added light,
unshaded overlay or minimap reveal is introduced. These observations are visual
judgments on this display, not a flicker/performance proof on all hardware.

Useful local images: `elite_preview_144_idle.png`, `elite_preview_144_windup.png`,
`elite_preview_144_dark.png`, `elite_preview_144_crowded.png`, `gameplay_combat.png`,
`gameplay_elite_defeated.png`, `gameplay_floor2.png`.

## F. Combat observations

The controlled open-arena matrix covers eight starting heroes x five species x
normal/FORTIFIED/SWIFT = 120 real AI/contact duels, using basic attacks only.
It reports 81 contract assertions PASS, zero runtime errors, exit 0; this count
is not the number of duel wins. Outcomes: 111 wins, 3 hero deaths and 6 censored
15-second observations. Normal/FORTIFIED/SWIFT wins are 37/36/38 out of 40 each.
Median observed winning duel times are 1.631 / 2.432 / 1.632 seconds respectively.
They are conditional on winning and confounded by the simple bot's movement.

Miya loses to FORTIFIED Orc; Luong Tho loses to normal and FORTIFIED Vampire.
Yugi times out against normal/both-modifier Archer and Vampire while neither
side loses HP. These are bot limitations/difficulty signals, not evidence that
Elite introduced a universal combat defect. The scoped input adapter uses
Yugi's actual mouse press/release contract and waits for hero introductions.
No approved multiplier was changed to make the observations pass.

Pyrois targeted observations: FORTIFIED Orc 2.031s, FORTIFIED Vampire 2.431s,
SWIFT Skeleton 0.832s, SWIFT Archer 1.632s, SWIFT Werewolf 1.632s. Movement
and HP/armor loss per case are in `combat.json`; `combat2.log` is the final log.
Existing dedicated Archer/Werewolf/attack timing suites verify special attack
timing and unchanged windup/pounce behavior. The bot matrix is open-arena
evidence; it is not an eight-hero full dungeon playtest or a narrow-corridor
balance certification.

A separate physical two-tile corridor probe compares normal/SWIFT Skeleton
chase: 53.167 versus 66.458 units over 30 physics observations (ratio 1.25),
with unchanged HP/damage. It passes 7/0, exit 0 at each of 30/144 FPS with
identical traces. This verifies narrow chase, not full corridor combat balance.

## G. Economy observations

Thirty fixed seeds at each requested floor produce 330 generated-floor samples.
They contain 3,795 Combat Rooms, 23,799 eligible enemies and 597 Elites
(276 FORTIFIED, 321 SWIFT). Total available Combat Room coins are normal-only
241,941; Commit 7 probability 244,224; Commit 8 probability 244,630.
That is +1.111% over normal-only and +0.166% over Commit 7.

This is simulated available income under complete clears, with kill index reset
per floor for matched controls, excluding boss/chest income, death, collection
losses and spending. It is not actual player earnings. With fixed shop prices,
the small aggregate increase may modestly accelerate purchases for survivors;
survival, encounter difficulty and purchase thresholds need player playtesting.
No equipment/rarity/potion/pity/price/cap policy is changed.

## H. Performance method and limits

Three sequential graphical processes at caps 30/60/144 compare normal
presentation, exact Commit 7 visual code and current visuals. Each configuration
uses 0.5s warmup and 90 measured frames. Workloads: 15 actors (10 Elite visuals),
150 actors (145 visuals), and a real generated Floor 7 dungeon with 95 regular
actors (two planned Elite visuals). AI is frozen to isolate render cost; this is
not an AI/combat performance benchmark. Warm shared caches remain in all modes.

Final measurements show zero animated cache growth, zero hidden decorative
processing, zero orphan nodes after cleanup, and 14 remaining owned/autoload
nodes after each workload. Each Elite adds one outline node over Commit 7.
Static-memory measurements include caches and engine state; they are not a
cold-start or GPU-memory measurement. The source-frame cache is intentionally
retained and bounded by loaded species animations.

Capped wall mean/P95 include scheduler/render waits. Similar capped means do
not prove zero GPU overhead or absence of performance regression. This is one
short run on one GPU, with no GPU timestamps or long-session leak proof.

## I. RED, GREEN and tooling corrections

Before production edits, real feature RED was Selection 76 PASS / 8 FAIL;
Visual 244/10; Runtime 1,294/18, all exit 1. Failures identified new probabilities,
missing outlines and summoned/tutorial/unknown eligibility. Logs are
`red_selection.log` and `local-c3b6017322c74b8493f4218dc07558ef/`.

Final shared gate has all six suites GREEN: Modifier 97, Selection 137,
Acceptance 63, Runtime 1,320, Visual 621, Reward 1,708; zero FAIL, exit 0.
Selection/Runtime/Reward run at both caps. A test-only inferred-type parser error
in an earlier run was corrected and is not RED evidence. Full Python runner
verification is 37/37, including the 13 Elite runner tests.

The broad discovery run initially used an inappropriate uncapped Pyrois command
and a non-disposable persistence project. The exact existing fixtures were
rerun in a correctly named disposable project: persistence 22/0 and Pyrois 60/0
at both 30/144 FPS, all exit 0. No assertion was weakened. Two legacy suites use
nonstandard success markers; their logs were reconciled with the existing
acceptance parser rather than treating missing generic summaries as gameplay
failures. Raw failed invocations remain in evidence.

Windows TemporaryDirectory permissions required an unsandboxed local unit-test
and disposable tutorial run. Long GLES shader-cache paths triggered native
initialization errors in the first expanded benchmark; fresh short temporary
profiles resolved them. Final graphical logs contain only the existing exact
Windows certificate-store diagnostic, handled by the existing narrow policy.
No broader error exception was added.

## J. Automated verification and reproduction

All 69 `test_*.tscn` entry scenes and both standalone SceneTree test scripts were
executed, together with all 37 Python runner tests. The two-phase cold relaunch
uses distinct processes and one shared disposable profile. Twelve additional
regressions run at both 30/144 FPS, as do the core Elite trace suites. Dungeon
generation benchmark covers 25 runs at each of 10/16/25/36/50 rooms. Latest
invocations pass; the raw broad invocation itself exited 1 for the fixture and
legacy-parser issues described above. See the reconciled JSON, not an invented
claim that the original command succeeded.

Use the installed Godot 4.7.2 executable through a local variable or `--godot`;
do not put a personal path in source or CI. Primary commands:

```text
python -m unittest discover -s tests -p test_*runner.py -v
python tests/run_elite_verification.py --godot <executable> --cross-fps --import-project --regressions
godot --headless --path . --max-fps 30 --script res://tests/test_enemy_tactics.gd
godot --headless --path . --max-fps 144 --script res://tests/test_enemy_tactics.gd
godot --headless --path . --max-fps 144 res://tests/benchmark_dungeon_generator.tscn
godot --headless --path . res://tests/elite_economy_probe.tscn
godot --path . --max-fps 60 res://tests/elite_combat_probe.tscn
godot --headless --path . --max-fps 30 res://tests/elite_combat_probe.tscn -- --narrow-only
godot --headless --path . --max-fps 144 res://tests/elite_combat_probe.tscn -- --narrow-only
godot --path . --max-fps 60 res://tests/elite_gameplay_probe.tscn
godot --path . --max-fps 30 res://tests/elite_visual_preview.tscn -- --capture-elite=30
godot --path . --max-fps 144 res://tests/elite_visual_preview.tscn -- --capture-elite=144
```

For tutorial persistence use `run_tutorial_verification.prepare()` to create its
owned disposable project before running the scene; the test deliberately refuses
to change permissions on a normal profile. For Pyrois supply a nonzero FPS cap.
Use isolated APPDATA/LOCALAPPDATA/XDG profiles for every process. Graphical
Windows profiles should use short temporary paths to avoid GLES MAX_PATH issues.
The optional benchmark requires the historical component saved by read-only
`git show 2291457:Scene/Enemies/Elite/EliteVisual.gd` into the ignored directory,
as documented in the main specification.

Evidence index:

- `.godot/elite_verification/run-726901820c2b4471b4f35456ab2a945a/results.json`:
  all six Elite suites, import and eight core regressions.
- `.godot/elite_commit8/all_regression_reconciled.json`: all 56 additional
  scene suites, including raw failures and corrected tutorial evidence.
- `.godot/elite_commit8/cross_regressions/results.json`: twelve additional
  suites at 30/144 with commands/counts/exit codes/traces.
- `.godot/elite_commit8/tutorial_targeted_results.json`: correct disposable
  persistence and capped Pyrois verification.
- `.godot/elite_commit8/misc/results.json`: final import/UID generation,
  EnemyTactics and dungeon-generation benchmark.
- `.godot/elite_commit8/narrow/results.json`: normal/SWIFT physical corridor
  chase at 30/144 FPS.
- `.godot/elite_commit8/python_units_unrestricted.log`: 37 successful tests.
- `.godot/elite_commit8/economy.json`, `combat.json`, `gameplay.json`,
  `performance_30/60/144.json`, `graphical_results.json`: measured probes.

Exact machine-local commands and raw logs remain with those ignored artifacts.

## K. Fixes discovered during verification

Category checks previously disagreed: summoned, tutorial and unknown actors
could be converted while reward logic rejected some of them. Conversion/reward
now share the same category check and planning shares the canonical species map.
The outline implementation pads atlas edges, preserves combat presentation and
stops/hides with the existing lifecycle. Test fixture fixes addressed inferred
types, Yugi mouse input, camera smoothing after navigation shortcuts and owned
profile requirements. Environmental fixes changed only local invocation/profile
paths. No unrelated combat/timing/save implementation was changed to get PASS.

## L. Remaining limitations

Early encounters can defeat the simple bot; the approved multipliers are not
empirically certified as balanced. Player playtesting, broader navigation/dodge
policies, long-session profiling and more hardware remain useful follow-up work.
The open-arena matrix does not prove narrow-corridor difficulty or universal
hero viability. Old gameplay-version replay outcomes remain unverified; saved
wallet and replay formats are untouched and wallet isolation tests pass.

Commit 7's remote [run 223](https://github.com/Gumaisme2005/Keep-Fighting-And-Earning/actions/runs/48073600326)
was inspected again after local verification: the workflow completed successfully,
including both jobs. This is not a remote CI result for Commit 8. Commit 8 is verified locally and
must not be described as remotely green before its own pushed workflow finishes.

## M. Diff review

Review covers probability boundaries, single eligibility authority, no unrelated
RNG/layout/loot changes, no personal executable path, bounded cached resources,
one outline per Elite, unchanged coin limits/death guards, parser/resource error
handling, and no tracked `.godot`/save/screenshot artifacts. Final Git details
and local commit identity are reported in the task response.

## N. Readiness

Local implementation and the stated automated/scripted/graphical checks are
complete. The result supports a focused local Commit 8, not a claim of complete
economy balance, exhaustive player playtesting, backward-compatible old replay
outcomes, or permission to push/merge into development/main.

The following tables are generated from the actual local evidence JSON.

### Shared gate

| Suite | FPS | PASS | FAIL | Exit |
|---|---:|---:|---:|---:|
| import | - | - | - | 0 |
| test_elite_enemy_modifier | - | 97 | 0 | 0 |
| test_elite_selection | 30 | 137 | 0 | 0 |
| test_elite_selection | 144 | 137 | 0 | 0 |
| test_elite_enemy_red | - | 63 | 0 | 0 |
| test_elite_enemy_runtime | 30 | 1320 | 0 | 0 |
| test_elite_enemy_runtime | 144 | 1320 | 0 | 0 |
| test_elite_visual | - | 621 | 0 | 0 |
| test_elite_reward | 30 | 1708 | 0 | 0 |
| test_elite_reward | 144 | 1708 | 0 | 0 |
| test_enemy_floor_balance | - | 2027 | 0 | 0 |
| test_enemy_ai_integration | - | 48 | 0 | 0 |
| test_tactical_navigation_contract | - | 49 | 0 | 0 |
| test_enemy_attack_timing | - | 39 | 0 | 0 |
| test_dungeon_generator_unit | - | 28 | 0 | 0 |
| test_issue75_acceptance | - | 61 | 0 | 0 |
| test_coins | - | 38 | 0 | 0 |
| test_replay_security | - | 39 | 0 | 0 |

### Remaining scene suites

| Suite | PASS | FAIL | Exit | Note |
|---|---:|---:|---:|---|
| test_archer_combat_lifecycle | 12 | 0 | 0 |  |
| test_archer_tactical_ai | 120 | 0 | 0 |  |
| test_bug_bash_regressions | 43 | 0 | 0 |  |
| test_defensive_combat_balance | 232 | 0 | 0 |  |
| test_descent_portal | 36 | 0 | 0 |  |
| test_doraemon | 49 | 0 | 0 |  |
| test_dungeon_properties | 11 | 0 | 0 |  |
| test_equipment_loot_perk_balance | 430 | 0 | 0 |  |
| test_guild_hall | 89 | 0 | 0 |  |
| test_hall_select | 63 | 0 | 0 |  |
| test_hero_sfx | 33 | 0 | 0 |  |
| test_issue75_acquisition | 162 | 0 | 0 |  |
| test_issue75_combat_pacing | 337 | 0 | 0 |  |
| test_issue75_development_integration | 73 | 0 | 0 |  |
| test_issue75_progression_balance | 42327 | 0 | 0 |  |
| test_luong_tho | 16 | 0 | 0 |  |
| test_mage_shop | 33 | 0 | 0 |  |
| test_main_menu_modals | 151 | 0 | 0 |  |
| test_miyabi | 18 | 0 | 0 |  |
| test_moba_hud_and_inventory | 223 | 0 | 0 |  |
| test_new_mechanics | - | 0 | 0 |  Legacy terminal marker; no aggregate assertion count |
| test_orc_battle | 5 | 0 | 0 |  |
| test_orc_directional_attack | 365 | 0 | 0 |  |
| test_orc_tactical_ai | 90 | 0 | 0 |  |
| test_perk_system | 42 | 0 | 0 |  |
| test_potion_shop | 19 | 0 | 0 |  |
| test_potion_system | 132 | 0 | 0 |  |
| test_projectile_obstacles | 11 | 0 | 0 |  |
| test_rune_portal | 73 | 0 | 0 |  |
| test_shop | 52 | 0 | 0 |  |
| test_skeleton_king | 22 | 0 | 0 |  |
| test_tactical_base_enemy_integration | 49 | 0 | 0 |  |
| test_tutorial_cold_relaunch | 23 | 0 | 0 | write |
| test_tutorial_cold_relaunch | 11 | 0 | 0 | read |
| test_tutorial_combat | 98 | 0 | 0 |  |
| test_tutorial_dungeon_entry | 268 | 0 | 0 |  |
| test_tutorial_end_to_end | 92 | 0 | 0 |  |
| test_tutorial_final_regression | 399 | 0 | 0 |  |
| test_tutorial_framework | 56 | 0 | 0 |  |
| test_tutorial_hall_integration | 82 | 0 | 0 |  |
| test_tutorial_hero_skills | 115 | 0 | 0 |  |
| test_tutorial_input_isolation | 135 | 0 | 0 |  |
| test_tutorial_inventory | 33 | 0 | 0 |  |
| test_tutorial_inventory_isolation | 100 | 0 | 0 |  |
| test_tutorial_movement | 27 | 0 | 0 |  |
| test_tutorial_persistence | 22 | 0 | 0 | Correct disposable/capped invocation at 30 and 144; raw earlier failure retained |
| test_tutorial_pyrois_probe | 60 | 0 | 0 | Correct disposable/capped invocation at 30 and 144; raw earlier failure retained |
| test_tutorial_recovery | 35 | 0 | 0 |  |
| test_tutorial_survival | 57 | 0 | 0 |  |
| test_tutorial_transition_safety | 290 | 0 | 0 |  |
| test_tutorial_ui | 119 | 0 | 0 |  |
| test_visual_backdrop | - | 0 | 0 |  Legacy terminal marker; no aggregate assertion count |
| test_wallet | 47 | 0 | 0 |  |
| test_wandering_merchant | 56 | 0 | 0 |  |
| test_werewolf | 52 | 0 | 0 |  |
| test_yugi | - | 0 | 0 |  Legacy terminal marker; no aggregate assertion count |
| test_yugi_audio | 49 | 0 | 0 |  |

### Additional 30/144 FPS regressions

| Suite | PASS per run | FAIL | Exit | Nonempty trace match |
|---|---:|---:|---:|---|
| test_enemy_floor_balance | 2027 | 0 | 0 | True |
| test_enemy_ai_integration | 48 | 0 | 0 | True |
| test_tactical_navigation_contract | 49 | 0 | 0 | True |
| test_enemy_attack_timing | 39 | 0 | 0 | False |
| test_coins | 38 | 0 | 0 | False |
| test_replay_security | 39 | 0 | 0 | False |
| test_equipment_loot_perk_balance | 430 | 0 | 0 | True |
| test_potion_system | 132 | 0 | 0 | True |
| test_wallet | 47 | 0 | 0 | False |
| test_orc_directional_attack | 365 | 0 | 0 | True |
| test_archer_tactical_ai | 120 | 0 | 0 | True |
| test_werewolf | 52 | 0 | 0 | False |

False in the final column means no trace is emitted or timing traces are not byte-identical; only the three Elite trace suites mandate matching nonempty traces. All listed assertions and processes pass.

### Economy: spawn corpus

| Floor | Rooms | Eligible enemies | Elites | Fortified | Swift | Mean Elites/floor |
|---:|---:|---:|---:|---:|---:|---:|
| 1 | 346 | 1447 | 14 | 11 | 3 | 0.467 |
| 2 | 350 | 1652 | 19 | 10 | 9 | 0.633 |
| 3 | 340 | 1869 | 41 | 17 | 24 | 1.367 |
| 4 | 346 | 2059 | 42 | 19 | 23 | 1.400 |
| 5 | 347 | 2224 | 58 | 26 | 32 | 1.933 |
| 6 | 345 | 2290 | 57 | 29 | 28 | 1.900 |
| 7 | 344 | 2430 | 64 | 30 | 34 | 2.133 |
| 9 | 349 | 2502 | 50 | 27 | 23 | 1.667 |
| 10 | 342 | 2412 | 89 | 39 | 50 | 2.967 |
| 12 | 344 | 2459 | 85 | 40 | 45 | 2.833 |
| 20 | 342 | 2455 | 78 | 28 | 50 | 2.600 |

### Economy: available Combat Room coins

| Floor | Normal total | Commit 7 total | Commit 8 total | Mean C8/floor | Increase/normal | Increase/C7 |
|---:|---:|---:|---:|---:|---:|---:|
| 1 | 7440 | 7440 | 7471 | 249.03 | 0.417% | 0.417% |
| 2 | 9499 | 9499 | 9547 | 318.23 | 0.505% | 0.505% |
| 3 | 12430 | 12547 | 12547 | 418.23 | 0.941% | 0.000% |
| 4 | 14834 | 14962 | 14962 | 498.73 | 0.863% | 0.000% |
| 5 | 18079 | 18263 | 18263 | 608.77 | 1.018% | 0.000% |
| 6 | 20419 | 20632 | 20632 | 687.73 | 1.043% | 0.000% |
| 7 | 24278 | 24514 | 24514 | 817.13 | 0.972% | 0.000% |
| 9 | 27549 | 27781 | 27781 | 926.03 | 0.842% | 0.000% |
| 10 | 27775 | 28129 | 28212 | 940.40 | 1.573% | 0.295% |
| 12 | 32400 | 32749 | 32855 | 1095.17 | 1.404% | 0.324% |
| 20 | 47238 | 47708 | 47846 | 1594.87 | 1.287% | 0.289% |

### Graphical performance

| Cap | Workload/actors | Mode | Mean ms | P95 ms | Observed FPS | Nodes | Static MiB | Orphans after cleanup |
|---:|---|---|---:|---:|---:|---:|---:|---:|
| 30 | controlled/15 | normal | 32.974 | 33.798 | 30.33 | 140 | 84.63 | 0 |
| 30 | controlled/15 | commit7 | 32.976 | 34.278 | 30.33 | 170 | 84.88 | 0 |
| 30 | controlled/15 | commit8 | 32.975 | 33.743 | 30.33 | 180 | 84.93 | 0 |
| 30 | controlled/150 | normal | 32.976 | 33.748 | 30.32 | 1085 | 90.57 | 0 |
| 30 | controlled/150 | commit7 | 33.010 | 34.039 | 30.29 | 1520 | 93.10 | 0 |
| 30 | controlled/150 | commit8 | 33.002 | 34.148 | 30.30 | 1665 | 93.62 | 0 |
| 30 | production_dungeon_floor7/95 | normal | 32.982 | 34.136 | 30.32 | 1753 | 125.72 | 0 |
| 30 | production_dungeon_floor7/95 | commit7 | 32.982 | 33.974 | 30.32 | 1759 | 125.83 | 0 |
| 30 | production_dungeon_floor7/95 | commit8 | 32.980 | 34.087 | 30.32 | 1761 | 125.84 | 0 |
| 60 | controlled/15 | normal | 16.493 | 17.006 | 60.63 | 140 | 84.63 | 0 |
| 60 | controlled/15 | commit7 | 16.502 | 17.125 | 60.60 | 170 | 84.88 | 0 |
| 60 | controlled/15 | commit8 | 16.495 | 17.126 | 60.63 | 180 | 84.93 | 0 |
| 60 | controlled/150 | normal | 16.493 | 17.207 | 60.63 | 1085 | 90.57 | 0 |
| 60 | controlled/150 | commit7 | 16.518 | 17.873 | 60.54 | 1520 | 93.10 | 0 |
| 60 | controlled/150 | commit8 | 16.521 | 17.985 | 60.53 | 1665 | 93.62 | 0 |
| 60 | production_dungeon_floor7/95 | normal | 16.500 | 17.597 | 60.61 | 1753 | 125.75 | 0 |
| 60 | production_dungeon_floor7/95 | commit7 | 16.496 | 17.767 | 60.62 | 1759 | 125.86 | 0 |
| 60 | production_dungeon_floor7/95 | commit8 | 16.494 | 17.298 | 60.63 | 1761 | 125.86 | 0 |
| 144 | controlled/15 | normal | 6.881 | 7.275 | 145.32 | 140 | 84.71 | 0 |
| 144 | controlled/15 | commit7 | 6.888 | 7.415 | 145.18 | 170 | 84.96 | 0 |
| 144 | controlled/15 | commit8 | 6.881 | 7.626 | 145.34 | 180 | 85.01 | 0 |
| 144 | controlled/150 | normal | 6.881 | 7.651 | 145.34 | 1085 | 90.57 | 0 |
| 144 | controlled/150 | commit7 | 6.908 | 7.775 | 144.76 | 1520 | 93.10 | 0 |
| 144 | controlled/150 | commit8 | 6.911 | 8.444 | 144.69 | 1665 | 93.62 | 0 |
| 144 | production_dungeon_floor7/95 | normal | 6.888 | 8.705 | 145.18 | 1754 | 126.83 | 0 |
| 144 | production_dungeon_floor7/95 | commit7 | 6.922 | 8.182 | 144.46 | 1760 | 126.96 | 0 |
| 144 | production_dungeon_floor7/95 | commit8 | 6.890 | 8.087 | 145.15 | 1762 | 126.97 | 0 |

### Standalone and generation benchmark

| Entry | FPS | PASS | FAIL | Exit |
|---|---:|---:|---:|---:|
| import | 144 | - | - | 0 |
| test_enemy_tactics | 30 | 94 | 0 | 0 |
| test_enemy_tactics | 144 | 94 | 0 | 0 |
| benchmark_dungeon_generator | 144 | - | - | 0 |

### Changed paths

- `Scene/Enemies/BaseEnemy.gd`
- `Scene/Enemies/Elite/EliteSpawner.gd`
- `Scene/Enemies/Elite/EliteVisual.gd`
- `Scene/Enemies/EliteEnemyModifier.gd`
- `Scene/GameManager.gd`
- `Scene/Tutorial/training_world.gd`
- `docs/ELITE_COMMIT8_VERIFICATION.md`
- `docs/ELITE_ENEMY_SYSTEM_SPEC.md`
- `tests/elite_combat_probe.gd`
- `tests/elite_combat_probe.gd.uid`
- `tests/elite_combat_probe.tscn`
- `tests/elite_economy_probe.gd`
- `tests/elite_economy_probe.gd.uid`
- `tests/elite_economy_probe.tscn`
- `tests/elite_gameplay_probe.gd`
- `tests/elite_gameplay_probe.gd.uid`
- `tests/elite_gameplay_probe.tscn`
- `tests/elite_visual_benchmark.gd`
- `tests/elite_visual_benchmark.gd.uid`
- `tests/elite_visual_benchmark.tscn`
- `tests/elite_visual_preview.gd`
- `tests/test_elite_enemy_red.gd`
- `tests/test_elite_enemy_runtime.gd`
- `tests/test_elite_reward.gd`
- `tests/test_elite_selection.gd`
- `tests/test_elite_visual.gd`
