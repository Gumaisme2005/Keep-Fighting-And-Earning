# Elite Enemy System — Specification (Commit 1)

Status: **Accepted contract for implementation.** This document defines the MVP
behaviour that Commits 2–3 must implement. Commit 1 adds only this specification
and the RED acceptance tests; no production code is changed.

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
  the `boss` group, is not the Armored Orc, and is not already elite.
- **Elite assignment**: a room-level record containing the selected spawn index
  and the selected modifier.

## 3. Spawn eligibility

Elite conversion is evaluated only for Combat Rooms. It is **one roll per room**,
not one roll per enemy:

| Floor | Elite spawn chance |
|---|---:|
| 1–2 | 0% |
| 3–4 | 10% |
| 5–6 | 15% |
| 7+ | 20% |

Rules:

1. Floors 1 and 2 never contain elites.
2. Floors 3 and 4 use 10%, floors 5 and 6 use 15%, and floor 7 and above use
   20%.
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
- **Non-enemy nodes**.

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
valid strings. Non-Combat room types, floors 1-2, and empty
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
`gen.enemy_scenes[enemy_idx]` is not the Armored Orc scene. That filtered list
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
| A - Spawn eligibility | Floor chance table, floors 1-2 never elite, one room-level roll, Combat-only, Boss-room exclusion, automatic generation wiring. |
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
API. Commit 5 verifies the existing gameplay contract; it adds no Elite rewards.

- `DungeonGenerator.spawn_entities()` and direct `DungeonSpawner.spawn_entities()`
  calls are repeat-safe for an initialized floor. They reuse `entities_ready` as
  a guard; repeated wrapper calls do not re-emit `entities_initialized`.
- `generate_dungeon()` resets readiness and rebuilds the plans. It is a layout /
  planning operation, not a live-entity teardown API. `next_level()` remains the
  supported live floor transition: remove old entities, regenerate, defer spawn.
- Selection tests use 10,000 fixed room identities **per floor** for floors
  1, 2, 3, 4, 5, 6, 7 and 12, with seed `ELITE-DISTRIBUTION-V1`. Expected counts
  use the independent specification probabilities. Zero-probability tiers must
  select exactly zero; other counts must be within six binomial standard
  deviations, `6 * sqrt(N * p * (1 - p))`. Modifier weights use the same six-sigma
  rule around 50% of selected rooms. The fixed corpus and conservative bands
  avoid flaky sampling while detecting materially incorrect probabilities.
- Stable selection traces include the counts and a SHA-256 digest of selected
  room/index/modifier tuples. Runtime traces cover initialized stats, floor
  transitions, room clearing and unchanged rewards; no timestamps or instance IDs.

The same stdlib Python gate runs locally and in CI:

```text
python tests/run_elite_verification.py --godot <executable> --cross-fps
python tests/run_elite_verification.py --godot <executable> --cross-fps --import-project --regressions
python -m unittest discover -s tests -p test_elite_runner.py -v
```

`run_tests.bat` invokes this gate before its existing suites. Set `GODOT_BIN` or
put Godot on PATH; no machine-specific path is required. The gate runs all configured
Elite suites even if one fails. Selection and Runtime run at 30 and 144 FPS with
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
