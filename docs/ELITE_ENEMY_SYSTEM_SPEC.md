# Elite Enemy System — Specification (through Commit 8)

Status: **Current Commit 8 contract.** Selection/stat/coin APIs retain the staged
architecture described below. Commit 8 enables early Elites and silhouette
outlines. Sections 10-13 contain explicitly historical implementation notes;
section 14 describes the current polish and verification requirements.

Test entry point:

```text
godot --headless --path . res://tests/test_elite_enemy_red.tscn
```

The suite must fail before the feature exists. Each failure must be an
assertion failure with a feature-specific label, never a parser, load, or
environment error.

## 1. Scope

The MVP adds one optional enemy conversion per Combat Room:

- exactly one elite selection roll per Combat Room;
- zero or one elite in that room;
- one of exactly two modifiers: `FORTIFIED` or `SWIFT`;
- deterministic selection that does not consume the dungeon generator RNG.

Out of scope: new modifiers, modifier stacking, UI, sprites, animations, AI
changes, balance re-tuning, boss changes, and changes to dungeon layout,
spawn positions, spawn counts, or the existing Armored Orc.

## 2. Terminology

- **Combat Room**: a room whose `room_types[i]` equals
  `DungeonGenerator.RoomType.COMBAT`.
- **Boss Room**: a room whose room type equals `DungeonGenerator.RoomType.BOSS`.
- **Eligible enemy**: an instantiated regular enemy (`BaseEnemy`) that is not in
  the `boss` group, has one of the five supported species, is neither summoned
  nor in a tutorial training arena, and is not already elite.
- **Elite assignment**: a room-level record containing the selected spawn index
  and the selected modifier.

## 3. Spawn eligibility

Elite conversion is evaluated only for Combat Rooms. It is **one roll per room**,
not one roll per enemy:

| Floor | Elite spawn chance |
|---|---:|
| Below 1 | 0% |
| 1-2 | 5% |
| 3–4 | 10% |
| 5–6 | 15% |
| 7-9 | 20% |
| 10+ | 25% |

Rules:

1. Floors below 1 never select elites. Floors 1-2 have a 5% chance, with no
   guaranteed spawn or pity; both Elite and zero-Elite seeds exist.
2. Floors 3-4 use 10%, 5-6 use 15%, 7-9 use 20%, and 10+ use 25%.
3. The roll happens once per Combat Room. A failed roll means zero elites in
   that room; a successful roll selects at most one eligible enemy.
4. Elite selection never occurs in Boss Rooms or any non-Combat Room.
5. If a Combat Room has no eligible enemy, no elite is created. The roll must
   not fall through to another room or create a new enemy.
6. A successful roll converts an **existing planned spawn**; it never adds,
   removes, or relocates a spawn.

## 4. Modifiers

Only these two modifiers exist in the MVP:

### FORTIFIED

- Increases Max HP by 40%.
- Formula: `new_max_hp = roundi(base_max_hp * 1.4)`.
- The enemy is spawned at full health: `hp = new_max_hp`.
- `base_max_hp` is the value after floor scaling and before the modifier.

### SWIFT

- Increases Move Speed by 25%.
- Formula: `new_speed = base_speed * 1.25`.
- No HP change.

General rules:

- Exactly one modifier is applied to an elite.
- Modifiers do not stack.
- An enemy cannot receive a second modifier.
- Only `FORTIFIED` and `SWIFT` are valid. Matching is exact and
  case-sensitive: `"fortified"`, `"TOUGH"`, `"ELITE"`, and `""` are invalid.
- Invalid modifiers must be rejected explicitly (`false` return value), never
  accepted silently.
- Applying a modifier must not mutate `BalanceConfig`, its `.tres` resources, or
  the enemy's damage, attack range, armor, or AI state.

## 5. Limits and idempotency

- At most one elite per Combat Room.
- Repeated planning or repeated spawn/initialization calls must not create a
  second elite, duplicate the assignment, or apply a modifier twice.
- Planning is a full recomputation from the same inputs: calling it multiple
  times produces the same assignment array.
- An enemy already carrying `is_elite == true` cannot be converted again.
- A failed engine-level call must not increment counters or mutate stats
  partially.

## 6. Enemy exclusions

The following are never converted:

- **Bosses**: any node in the `boss` group, including bosses that are not
  `BaseEnemy` subclasses.
- **Armored Orc**: `enemy_balance_id == "armored_orc"` is excluded so its
  existing armor, rage damage, defences, behaviour, and base stats remain
  unchanged.
- **Already-elite enemies**.
- **Summoned enemies**, unsupported species and non-enemy nodes.
- **Tutorial training arenas**: the arena-local `tutorial_training` group applies
  to descendants. Tutorial completion never disables real dungeon Elites.

Enemies not selected as elite keep their HP, Max HP, Move Speed, AI behaviour,
and existing spawn mechanics. `BalanceConfig` values are never modified.

## 7. Deterministic selection

- Elite selection must be reproducible: the same dungeon seed, floor, room
  index, and spawn list must produce the same assignment and the same selected
  enemy.
- Selection uses a dedicated `RandomNumberGenerator` seeded from the dungeon's
  effective seed plus the floor/room context. A stable salt such as
  `"elite_v1"` must be included to keep the stream independent of other
  systems. Example seed string:

  ```text
  "%s|elite_v1|%d|%d" % [gen.get_effective_seed_string(), current_level, room_index]
  ```

- Elite planning must **not** read, write, seed, or advance `gen.rng`. It must
  not change any existing dungeon generation result, tile, trap, room, or
  planned spawn.
- Selection must not depend on unrelated RNG calls, global RNG state, frame
  timing, node order, or caller order.
- Two different seeds are not required to produce different results.

## 8. Required production contract

The tests use a safe dynamic contract so that missing files or methods produce
assertion failures instead of parser/load errors.

### 8.1 `res://Scene/Enemies/Elite/EliteSpawner.gd`

A `RefCounted` script (class name optional) exposing:

| Static function | Contract |
|---|---|
| `spawn_chance_for_floor(floor_number: int) -> float` | Returns the table value from section 3. |
| `is_valid_modifier(modifier: String) -> bool` | `true` only for exact `"FORTIFIED"` / `"SWIFT"`. |
| `can_be_elite(enemy: Node) -> bool` | `true` only for a regular, eligible `BaseEnemy`. |
| `apply_modifier(enemy: Node, modifier: String) -> bool` | Applies one valid modifier once. Returns `false` for invalid modifiers, excluded enemies, or already-elite enemies, without side effects. |
| `select_elite_for_room(room_type: int, floor_number: int, room_index: int, dungeon_seed: String, eligible_spawn_indices: Array) -> Dictionary` | Pure selection. Returns `{}` when no elite is selected, otherwise `{"spawn_index": int, "modifier": String}`. Must not mutate the input array. |

The returned `spawn_index` must be one of the values in
`eligible_spawn_indices`, and the returned `modifier` must be one of the two
valid strings. Non-Combat room types, floors below 1, and empty
`eligible_spawn_indices` always return `{}`. The caller is responsible for
filtering out ineligible spawns before calling this function; in particular,
`plan_elite_assignments` excludes Armored Orc spawns.

### 8.2 `DungeonSpawner.plan_elite_assignments(gen: TileMap) -> void`

A new static function on the existing `DungeonSpawner` module. It runs after
`plan_enemy_spawns(gen)` and fills a new generator state field:

```gdscript
var planned_elite_assignments: Array
```

Schema:

- Length equals `gen.generated_rooms.size()`.
- Indexed by room index, in the same order as `generated_rooms`.
- Each entry is either:
  - an empty Dictionary `{}` — no elite in that room; or
  - `{"spawn_index": int, "modifier": "FORTIFIED"|"SWIFT"}` — one elite.

For each Combat Room, the planner builds the list of eligible spawn indices
from `gen.planned_enemy_spawns[room_index]`. A spawn is eligible when its
`gen.enemy_scenes[enemy_idx]` matches one of the five canonical regular scenes
in `EliteEnemyModifier.ELIGIBLE_SCENES`. That filtered list
is passed to `select_elite_for_room`; if it is empty, the room entry is `{}`.

`DungeonGenerator.generate_dungeon()` must call
`plan_elite_assignments(self)` immediately after `plan_enemy_spawns()`, so the
assignment field is populated automatically by normal generation.

It must **not** modify `planned_enemy_spawns` entries. In particular, spawn
dictionaries must keep their existing keys (`cell`, `enemy_idx`, `loot_seed`)
and values. This preserves existing dungeon/seed compatibility tests.

`plan_elite_assignments` resets the array on every call, so repeated calls are
idempotent, and it must not consume `gen.rng`.

### 8.3 Elite state on enemies

Commit 3 records elite state on the instantiated enemy through node metadata:

```gdscript
enemy.set_meta("is_elite", true)
enemy.set_meta("elite_modifier", modifier)  # "FORTIFIED" or "SWIFT"
```

`apply_modifier` writes both metadata keys only after a successful application.
Normal enemies receive no elite metadata. Commit 3 does not apply combat stat
multipliers.

Commit 4 will promote this state to first-class `BaseEnemy` fields:

```gdscript
var is_elite: bool = false
var elite_modifier: String = ""
```

and apply the `EliteEnemyModifier` stat multipliers.

### 8.4 Spawn integration

`DungeonSpawner.spawn_entities(gen)` must continue to instantiate exactly the
existing planned spawns at their existing cells. It must consume
`planned_elite_assignments` as-is: no re-rolling or recomputation. For each
spawn that has an elite assignment, it must apply the assigned modifier once to
the instantiated enemy, after the enemy's normal floor stats are initialized.
Every other enemy remains unchanged.

If no elite assignment exists for a room, spawn behaviour must be identical to
the current implementation.

## 9. Acceptance test groups

The RED suite `tests/test_elite_enemy_red.gd` covers the following groups:

| Group | Coverage |
|---|---|
| A - Spawn eligibility | Current floor chance table, invalid floors excluded, early-floor production seeds, one room-level roll, Combat-only, Boss-room exclusion, automatic generation wiring. |
| B - Elite limit | At most one per room, repeat-safe planning, no duplicate or second modifier, exactly the planned assignment is applied at spawn time. |
| C — Modifier validation | FORTIFIED and SWIFT accepted, undefined modifiers rejected, no silent mutation. |
| D — Enemy exclusion | Boss excluded, Armored Orc excluded and unchanged, normal enemies unchanged, balance resources unchanged. |
| E — Deterministic selection | Same seed reproduces assignment and enemy, dungeon RNG untouched, unrelated RNG calls do not matter. |
| F — Spawn regression | Existing positions/counts/normal spawns unchanged, existing spawn invariants still hold. |

The suite reports `ELITE RED RESULTS: <passed> PASSED, <failed> FAILED` and exits
non-zero while the feature is unimplemented. It contains no skips, ignores, or
expected-failure markers.

## 10. Commit 3 implementation note (architectural clarification)

Commit 3 implements the selection contract only. `EliteSpawner.apply_modifier()`
records the selected modifier on the instantiated enemy as node metadata
(`is_elite`, `elite_modifier`) and deliberately does not change Max HP, Move
Speed, damage, range, armor, AI, or visuals. Commit 4 will promote these values
to first-class `BaseEnemy` fields and apply the `EliteEnemyModifier` stat
multipliers.

The first-class `is_elite` / `elite_modifier` fields are intentionally introduced
in Commit 4. Selection, planning, and spawn wiring are complete and deterministic
in Commit 3.

## 11. Commit 5 verification and lifecycle notes

Commit 4 implements the first-class runtime fields and the spawn-only modifier
API. Commit 5 verified the then-current gameplay contract with no Elite bonus.
That historical coin policy is superseded by section 13; equipment/potion
invariants and the lifecycle guards still apply.

- `DungeonGenerator.spawn_entities()` and direct `DungeonSpawner.spawn_entities()`
  calls are repeat-safe for an initialized floor. They reuse `entities_ready` as
  a guard; repeated wrapper calls do not re-emit `entities_initialized`.
- `generate_dungeon()` resets readiness and rebuilds the plans. It is a layout /
  planning operation, not a live-entity teardown API. `next_level()` remains the
  supported live floor transition: remove old entities, regenerate, defer spawn.
- Selection tests use 10,000 fixed room identities **per floor** for floors
  -1, 0, 1, 2, 3, 4, 5, 6, 7, 9, 10, 12 and 20 (expanded in Commit 8), with seed `ELITE-DISTRIBUTION-V1`. Expected counts
  use the independent specification probabilities. Zero-probability tiers must
  select exactly zero; other counts must be within six binomial standard
  deviations, `6 * sqrt(N * p * (1 - p))`. Modifier weights use the same six-sigma
  rule around 50% of selected rooms. The fixed corpus and conservative bands
  avoid flaky sampling while detecting materially incorrect probabilities.
- Stable selection traces include the counts and a SHA-256 digest of selected
  room/index/modifier tuples. Runtime traces cover initialized stats, floor
  transitions, room clearing and rewards; no timestamps or instance IDs. Commit 7
  intentionally changes only the Elite coin portion of those reward traces.

The same stdlib Python gate runs locally and in CI:

```text
python tests/run_elite_verification.py --godot <executable> --cross-fps
python tests/run_elite_verification.py --godot <executable> --cross-fps --import-project --regressions
python -m unittest discover -s tests -p test_elite_runner.py -v
```

`run_tests.bat` invokes this gate before its existing suites. Set `GODOT_BIN` or
put Godot on PATH; no machine-specific path is required. The gate runs all configured
Elite suites even if one fails. Selection, Runtime and Reward run at 30 and 144 FPS with
mandatory nonempty, matching traces. `--regressions` additionally runs floor
balance, AI, navigation, attack timing, dungeon units, room acceptance, coins and
replay security. Every process uses a fresh save profile. Evidence includes exact
commands, process exit codes, counts, diagnostics and traces in ignored
`.godot/elite_verification/run-*/results.json` and logs.

The gate rejects timeouts, nonzero process exits, parser/script/resource errors,
failed assertions, missing/duplicate/malformed summaries and trace mismatches.
ANSI console colors cannot hide errors. On Windows only, the exact pre-existing
startup message `ERROR: Failed to read the root certificate store.` is recorded
as an environmental warning; all other errors and all Linux CI errors fail the
gate. This exception does not alter any existing CI checks or unrelated runners.

## 12. Commit 6 visual identification

`EliteVisual.gd` is a presentation-only child created by BaseEnemy after a
successful modifier application. Normal and excluded enemies create no visual.
It reads the authoritative modifier, builds a small foot ring and a pixel badge,
and never changes sprite properties, collisions, stats, AI, rewards or RNG.

- FORTIFIED uses an amber shield, highlight and a 2.8-second opacity pulse.
- SWIFT uses a cyan lightning bolt and a 1.6-second opacity pulse.
- The ring is behind the sprite; the badge is above it. Placement uses the
  sprite's actual occupied pixels, scale and offset, reserving headroom across
  every living animation. Texture bounds and animation headroom are cached;
  no textures, materials or nodes are created per frame.
- The component inherits enemy visibility and canvas lighting. It adds no
  lights, unshaded materials, CanvasLayers or minimap markers. Existing world
  darkness and minimap discovery remain unchanged. Inactive/hidden enemies stop
  decorative processing; activation/visibility changes resume it.
- BaseEnemy stops and hides the decoration on death. Normal death animation,
  Werewolf windup tint and hitboxes remain owned by the existing enemy scripts.
  Parenting owns cleanup on deletion and floor transitions.

`test_elite_visual.tscn` is the fifth suite in the shared Elite gate. It verifies
all five eligible species with both modifiers, exclusions, geometry/animation
compatibility, global/dungeon RNG isolation, instance isolation and cleanup.
Cosmetic pulse values are intentionally absent from gameplay traces.

Repeatable graphical preview (uses the real world floor TileSet, atmospheric
light texture, all 15 normal/Elite instances and the gameplay camera zoom 2.2):

```text
godot --path . res://tests/elite_visual_preview.tscn
godot --path . --max-fps 30 res://tests/elite_visual_preview.tscn -- --capture-elite=30
godot --path . --max-fps 144 res://tests/elite_visual_preview.tscn -- --capture-elite=144
```

Keys: 1 idle, 2 walk, 3 attack animation, 4 Werewolf windup, H hide/show the gold
column, D death. Capture mode requires a real rendering display and saves idle,
walk, attack, windup, hidden and death PNGs under ignored `.godot/elite_commit6/`.
This controlled preview demonstrates presentation; it is not a full dungeon
playthrough or a performance benchmark. Headless tests alone do not prove visual
quality, and preview lighting does not replace manual review across real rooms.

## 13. Commit 7 approved coin rewards

Both FORTIFIED and SWIFT receive **1.5 times the final normal coin reward**.
Normal enemies retain 1.0. First perform the existing base roll and floor scaling,
including its rounding; then apply `roundi(float(normal_reward) * 1.5)` exactly
once. Examples: 0 → 0, 2 → 3, 3 → 5, 4 → 6, 7 → 11, 10 → 15. The pure
`EliteEnemyModifier.get_coin_reward_multiplier()` / `get_coin_reward()` API owns
the multiplier; invalid identifiers preserve the normal reward. Existing stat
configuration and supported modifier ordering are unchanged.

GameManager grants the bonus only to a BaseEnemy with authoritative
`is_elite == true`, an exact supported `elite_modifier`, and one of the five
eligible balance IDs: orc, skeleton, skeleton_archer, vampire, werewolf.
Compatibility metadata alone grants nothing. Boss-group enemies, boss reward
keys, Armored Orc identity/scene/reward key, summoned enemies, unsupported IDs
and malformed modifiers retain their existing rewards even with forged Elite
state. Reward calculation does not re-evaluate spawn eligibility at death.

The existing pipeline remains: BaseEnemy death guard → register one kill and
one perk callback → normal seeded coin roll/floor rounding → Elite calculation
→ split pickups → deferred creation → existing collect/wallet APIs. No additional
RNG roll is consumed. The regular cap is still six pieces; boss cap is fourteen.
Pickup values sum to the calculated total; wallet cap remains 9,999,999.
EliteSpawner and EliteVisual have no reward responsibility.

Repeated lethal damage and `_die()` calls stop at `is_dead`. Animation completion
does not register another kill. Existing loot guards prevent repeated drops;
pickup `_collected` prevents collect/cleanup double credit. Same-frame deaths
retain their individual kill-index seeds. Same-run floor removal credits outstanding
pickups; deferred creation retains its existing missing-parent fallback. Both
deferred and live pickups reject another `run_id`. Replay still routes through
`add_coins()`, which refuses wallet changes; replay tests compare wallet file bytes.
These are existing safeguards verified by the new suite, not new persistence rules.

Equipment probabilities, full item contents/rarity, potion probabilities and pity,
shared balance resources, perk callbacks, shops, save formats and replay
serialization are unchanged. Coin totals (and sometimes piece counts before the
six-piece cap) intentionally differ. Legacy replay outcomes across gameplay
versions have **not** been verified: changed pickup totals/counts may affect old
playback. Wallet protection does not imply backward-compatible gameplay replay.

`test_elite_reward.tscn` is the sixth gate suite. It checks independently calculated
rounding, floor ordering, both modifiers/all five species, exclusions, split values,
collection/caps/cleanup, duplicate death/animation callbacks, simultaneous kills,
matched equipment/potion/pity/perk RNG, shared resources, replay and run isolation.
Its fixed repeated fixtures emit deterministic reward traces at 30/144 FPS.
The existing runtime room fixture keeps seed/loot seed and normal six coins;
FORTIFIED and SWIFT change from six to nine coins. Both retain
`Dwarven Steel Breastplate` and `Phial of the Star Queen`, one kill and one room
clear. Those were Commit 7 invariants. Commit 8 intentionally changes selection
traces at floors 1-2 and 10+, and any affected spawn-state trace; normal plans,
layout/RNG traces and reward arithmetic remain unchanged.

Verification commands (Windows may use `py -3` in place of `python`):

```text
python -m unittest discover -s tests -p test_elite_runner.py -v
python tests/run_elite_verification.py --godot <Godot-4.7.2-executable> --cross-fps --import-project --regressions
godot --headless --path . res://tests/test_elite_reward.tscn
godot --headless --path . res://tests/test_wallet.tscn
godot --headless --path . res://tests/test_equipment_loot_perk_balance.tscn
godot --headless --path . res://tests/test_potion_system.tscn
godot --headless --path . res://tests/test_issue75_progression_balance.tscn
godot --headless --path . res://tests/test_perk_system.tscn
godot --headless --path . res://tests/test_shop.tscn
godot --headless --path . res://tests/test_potion_shop.tscn
godot --headless --path . res://tests/test_mage_shop.tscn
```

Use isolated APPDATA/LOCALAPPDATA/XDG profiles for direct verification as the
shared runner does; keep logs/commands/counts/exit codes under ignored `.godot/`.
The local pre-production Reward RED run (`.godot/elite_commit7/red2.log`) recorded
974 PASS / 630 FAIL, exit 1, with feature assertions rather than parser failures.
An earlier parser setup error is not RED evidence. The GREEN Reward suite records
1,706 PASS / 0 FAIL, exit 0 at each of 30/144 FPS, with identical traces. Full
evidence is emitted by the shared gate and additional direct suites. CI configuration is updated locally;
no remote CI success is inferred without a push.

The approved 1.5 value is a policy, not an empirically balanced result. Controlled
tests establish implementation correctness and isolation; full economy playtesting
and balancing remain Commit 8 work. This commit adds no bonus equipment, rare
guarantees, potion bonuses, currency, shop, UI, combat tuning or VFX.

## 14. Commit 8 early spawn and visual polish

The probability table in section 3 is current; Commit 7 had 0% on floors 1-2
and 20% for all floors 7+. `elite_v1`, the single per-room roll, equal modifier
weights, existing spawn ordering and normal generator RNG remain unchanged.
Only five canonical species are eligible. The pure modifier model owns the
species mapping; BaseEnemy owns category/arena checks shared by conversion and
reward calculation. Dead enemies retain reward eligibility; spawn lifecycle
checks remain separate. Summoned and tutorial-training enemies cannot convert
or receive bonus even if their runtime Elite fields are forged.

EliteVisual adds a one-source-pixel silhouette outline at alpha 0.85: amber
`#E8B94F` for FORTIFIED and cyan `#49C5E8` for SWIFT. Each atlas frame is extracted
and padded by one pixel, then its alpha mask grows by one pixel; only the outside
border is drawn. Adjacent atlas regions cannot bleed into it and edge pixels are
not clipped. Baked outline textures are shared and cached per source texture,
with no textures/materials/nodes created during animation. Each instance has one
Sprite2D drawing child under its source AnimatedSprite2D, behind that sprite.
Source transform/lighting/combat tint are inherited. Frame signals synchronize
cached textures; the existing active/visible pulse callback synchronizes flips
and offset/centering. There is no write to the original sprite's material,
modulate, collision, animation or gameplay properties. Ring/badge/pulse periods
remain 2.8 seconds and 1.6 seconds. Hidden/inactive effects stop decorative
`_process`; frame synchronization remains event-driven. Death hides all three
effects and enemy deletion/floor removal owns cleanup. Cached source frames are
bounded by the loaded species animations and retained for the process lifetime.

Current deterministic fixtures: `ELITE-ECONOMY-00` has a Floor 1 FORTIFIED
Werewolf in Combat Room 8; `ELITE-ECONOMY-21` has a SWIFT Skeleton in a three-enemy Combat Room 8;
`ELITE-ECONOMY-02` has no Floor 1 Elite. These use
normal production generation with no injected Elite. Runtime application keeps
HP x1.4 / normal movement x1.25; damage, armor, attack cooldown, pounce windup
and pounce speed are unchanged. Coin rewards retain section 13 exactly.

Additional repeatable probes (use isolated save profiles as for the shared gate):

```text
godot --headless --path . res://tests/elite_economy_probe.tscn
godot --path . --max-fps 60 res://tests/elite_gameplay_probe.tscn
godot --path . --max-fps 60 res://tests/elite_combat_probe.tscn
godot --headless --path . --max-fps 30 res://tests/elite_combat_probe.tscn -- --narrow-only
godot --headless --path . --max-fps 144 res://tests/elite_combat_probe.tscn -- --narrow-only
godot --path . --max-fps 30 res://tests/elite_visual_preview.tscn -- --capture-elite=30
godot --path . --max-fps 144 res://tests/elite_visual_preview.tscn -- --capture-elite=144
```

`elite_economy_probe` compares normal-only, independently reconstructed Commit 7
selection, and current production selection over 30 fixed seeds at each of
1,2,3,4,5,6,7,9,10,12,20. It simulates complete-clear Combat Room available
rewards only, excluding bosses/chests/spending/survival; it is not earned income.
`elite_gameplay_probe` uses real input, AI and contacts in a real production
Floor 1 room with starting Pyrois. The harness shortcuts corridor navigation;
it neither buffs hero stats nor injects/damages the Elite. Its separate descent
fixture completes the boss through the damage API, then uses real E interaction,
perk selection and Floor 2 initialization; that fixture is not a claimed bot
boss victory. `elite_combat_probe` records normal and both modifiers across all
five species and eight starting heroes using a simple open-arena bot. Wins,
losses and 15-second censored observations are measurements, not player skill
or proof of balance. Yugi uses his actual press/release mouse contract.

For the graphical benchmark, first save the historical visual script under the
ignored evidence directory using read-only Git:

```powershell
New-Item -ItemType Directory -Force .godot/elite_commit8
git show 2291457:Scene/Enemies/Elite/EliteVisual.gd | Set-Content -Encoding utf8 .godot/elite_commit8/elite_visual_v7.gd
godot --path . --max-fps 60 --disable-vsync res://tests/elite_visual_benchmark.tscn -- --benchmark-fps=60
```

Repeat at 30/144 FPS. The same process compares normal presentation, the exact
historical component and the current component at 15/150 controlled actors and
in a production Floor 7 dungeon. AI is frozen to isolate rendering. Report wall
frame mean/P95, node/static-memory counts, cache growth and hidden processing.
Warm shared caches are retained in all modes. Capped wall frame times include
scheduler/render waits; maintaining the cap is not proof of zero GPU overhead,
and this is not a full AI/gameplay benchmark or a leak proof from one sample.

Evidence belongs in ignored `.godot/elite_commit8/`; no personal executable path,
player save, screenshot, generated cache or local log belongs in Git. See
`ELITE_COMMIT8_VERIFICATION.md` for actual outcomes and limitations. Old replay
outcomes across versions remain unverified: changed Elite selections and pickup
values/counts may alter playback. Wallet/save/replay formats are unchanged.
