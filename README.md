# Keep Fighting And Earning

**2D Top-Down Action Roguelike | Godot Engine 4.7.2 | Software Engineering Project**

Keep Fighting And Earning is a 2D action roguelike featuring procedurally generated dungeons, real-time combat, diverse playable heroes, tactical enemies, powerful bosses, interactive merchants, and a persistent progression system.

Choose your hero, explore the dungeon, defeat enemies, collect coins, upgrade your equipment, and survive increasingly challenging floors.

**9 Heroes · 6 Enemy Types · 5 Bosses · 30 Perks · Elite Enemy System · Deterministic Replay**

[Download Game](https://github.com/Gumaisme2005/Keep-Fighting-And-Earning/releases) | [Issues](https://github.com/Gumaisme2005/Keep-Fighting-And-Earning/issues) | [Pull Requests](https://github.com/Gumaisme2005/Keep-Fighting-And-Earning/pulls) | [GitHub Actions](https://github.com/Gumaisme2005/Keep-Fighting-And-Earning/actions)

---

## Table of Contents

- [Getting Started](#getting-started)
- [Gameplay](#gameplay)
- [Key Features](#key-features)
- [Playable Heroes](#playable-heroes)
- [Enemies](#enemies)
- [Bosses](#bosses)
- [Elite Enemy System](#elite-enemy-system)
- [Controls](#controls)
- [Technical Architecture](#technical-architecture)
- [Repository Structure](#repository-structure)
- [Testing and Quality Assurance](#testing-and-quality-assurance)
- [Development Workflow](#development-workflow)
- [Team and Contributions](#team-and-contributions)
- [Documentation](#documentation)
- [Credits and Attribution](#credits-and-attribution)

---

## Getting Started

### Requirements

- Godot Engine 4.7.2
- Git
- Python 3 for development verification
- GL Compatibility renderer

### Run from Source

Clone the repository:

```bash
git clone --branch main https://github.com/Gumaisme2005/Keep-Fighting-And-Earning.git
cd Keep-Fighting-And-Earning
```

1. Open Godot Engine.
2. Import `project.godot`.
3. Wait for the initial asset import.
4. Press **F5** to launch the game.
5. Select a hero and begin your adventure.

### Download

A previously exported Windows build is available on the [Releases page](https://github.com/Gumaisme2005/Keep-Fighting-And-Earning/releases/tag/beta).

> [!NOTE]
> The published Windows executable predates the latest source updates. Run the current `main` branch to experience the latest gameplay.

---

## Gameplay

```mermaid
flowchart LR
    A[Main Menu] --> B[Guild Hall]
    B --> C[Hero Selection]
    C --> D[Prepare Equipment]
    D --> E[Enter Dungeon]
    E --> F[Combat and Exploration]
    F --> G[Collect Coins and Loot]
    G --> H[Defeat Boss]
    H --> I[Next Floor]
    I --> F
    F --> J[Game Over]
    J --> B
```

Players explore procedurally generated dungeon floors, fight enemies, collect resources, purchase upgrades, and challenge bosses.

Each run features different encounters while supporting reproducibility through a deterministic seed system.

---

## Key Features

| Feature | Description |
| --- | --- |
| Procedural Generation | Seed-based dungeon generation with combat rooms, treasure rooms, traps, corridors and obstacles. |
| Combat System | Real-time melee, ranged attacks, hero skills, armor and invulnerability frames. |
| Tactical Enemy AI | Enemy flanking, spacing, kiting, navigation and line-of-sight checks. |
| Elite Enemies | Floor-dependent upgraded enemies with distinct visual indicators and increased rewards. |
| Playable Heroes | Nine heroes with unique combat styles and abilities. |
| Boss Encounters | Five bosses featuring different attack patterns and mechanics. |
| Perk System | 30 perks across four rarity levels. |
| Economy | Persistent wallet, equipment purchases, merchant interactions and coin rewards. |
| Inventory | 16-slot backpack, nine-slot hotbar, equipment and item management. |
| Tutorial | Interactive training for movement, combat, inventory and hero skills. |
| Replay System | Seed history and recorded input playback. |
| Automated Testing | Unit, integration, regression and deterministic simulation verification on development branches. |

---

## Playable Heroes

The game features nine playable heroes, each designed around a distinctive fighting style.

| Portrait | Hero | Role | HP | Armor | Damage | Speed | Combat Style |
| :---: | --- | --- | ---: | ---: | ---: | ---: | --- |
| <img src="https://raw.githubusercontent.com/Gumaisme2005/Keep-Fighting-And-Earning/a80b5093250e99cb4d50c8d14063aa07654002c6/docs/images/hero_miya.png" width="72" alt="Miya"> | Miya | Archer | 3 | 1 | 1 | 165 | Ranged attacks and explosive area damage |
| <img src="https://raw.githubusercontent.com/Gumaisme2005/Keep-Fighting-And-Earning/a80b5093250e99cb4d50c8d14063aa07654002c6/docs/images/hero_olaf.png" width="72" alt="Olaf"> | Olaf | Berserker | 6 | 1 | 2 | 160 | Greataxe attacks and damage frenzy |
| <img src="https://raw.githubusercontent.com/Gumaisme2005/Keep-Fighting-And-Earning/a80b5093250e99cb4d50c8d14063aa07654002c6/docs/images/hero_pyrois.png" width="72" alt="Pyrois"> | Pyrois | Knight | 4 | 4 | 1 | 150 | Sword attacks, armor and charging skills |
| <img src="https://raw.githubusercontent.com/Gumaisme2005/Keep-Fighting-And-Earning/a80b5093250e99cb4d50c8d14063aa07654002c6/docs/images/hero_charlotte.png" width="72" alt="Charlotte"> | Charlotte | Assassin | 5 | 0 | 2 | 180 | Twin blades, mobility and rapid combos |
| <img src="https://raw.githubusercontent.com/Gumaisme2005/Keep-Fighting-And-Earning/a80b5093250e99cb4d50c8d14063aa07654002c6/docs/images/hero_yugi.png" width="72" alt="Yugi"> | Yugi / Atem | Summoner | 5 | 1 | 1 | 150 | Monster summons, guard and magical attacks |
| <img src="https://raw.githubusercontent.com/Gumaisme2005/Keep-Fighting-And-Earning/a80b5093250e99cb4d50c8d14063aa07654002c6/docs/images/hero_doraemon.png" width="72" alt="Doraemon"> | Doraemon | Gadget Specialist | 5 | 2 | 1 | 150 | Gadgets, companion assists and Super moves |
| <img src="https://raw.githubusercontent.com/Gumaisme2005/Keep-Fighting-And-Earning/a80b5093250e99cb4d50c8d14063aa07654002c6/docs/images/hero_miyabi.png" width="72" alt="Hoshimi Miyabi"> | Hoshimi Miyabi | Frost Swordswoman | 4 | 2 | 1 | 160 | Ice attacks, dash and freezing effects |
| <img src="https://raw.githubusercontent.com/Gumaisme2005/Keep-Fighting-And-Earning/a80b5093250e99cb4d50c8d14063aa07654002c6/docs/images/hero_luong_tho.png" width="72" alt="Luong Tho"> | Luong Tho | Gunblade Duelist | 5 | 2 | 1 | 155 | Twin gunblades and White Moon transformation |
| <img src="https://raw.githubusercontent.com/Gumaisme2005/Keep-Fighting-And-Earning/a80b5093250e99cb4d50c8d14063aa07654002c6/docs/images/hero_ada_wong.png" width="72" height="72" alt="Ada Wong"> | Ada Wong | Ranged Specialist | 4 | 2 | 1 | 168 | Ranged attacks, sweeping kicks and takedowns |

Base statistics are maintained in [`Scene/Balance/Heroes`](Scene/Balance/Heroes). Equipment, perks and temporary effects may modify these values during gameplay.

---

## Enemies

| Portrait | Enemy | Combat Behavior |
| :---: | --- | --- |
| <img src="https://raw.githubusercontent.com/Gumaisme2005/Keep-Fighting-And-Earning/a80b5093250e99cb4d50c8d14063aa07654002c6/docs/images/enemy_orc.png" width="72" alt="Orc"> | Orc | Melee combat and tactical flanking |
| <img src="https://raw.githubusercontent.com/Gumaisme2005/Keep-Fighting-And-Earning/a80b5093250e99cb4d50c8d14063aa07654002c6/docs/images/enemy_armored_orc.png" width="72" alt="Armored Orc"> | Armored Orc | Heavy armor and enrage mechanics |
| <img src="https://raw.githubusercontent.com/Gumaisme2005/Keep-Fighting-And-Earning/a80b5093250e99cb4d50c8d14063aa07654002c6/docs/images/enemy_skeleton.png" width="72" alt="Skeleton"> | Skeleton | Fast melee and group pressure |
| <img src="https://raw.githubusercontent.com/Gumaisme2005/Keep-Fighting-And-Earning/a80b5093250e99cb4d50c8d14063aa07654002c6/docs/images/enemy_skeleton_archer.png" width="72" alt="Skeleton Archer"> | Skeleton Archer | Ranged attacks, kiting and positioning |
| <img src="https://raw.githubusercontent.com/Gumaisme2005/Keep-Fighting-And-Earning/a80b5093250e99cb4d50c8d14063aa07654002c6/docs/images/enemy_vampire.png" width="72" alt="Vampire"> | Vampire | Agile movement and combat pressure |
| <img src="https://raw.githubusercontent.com/Gumaisme2005/Keep-Fighting-And-Earning/a80b5093250e99cb4d50c8d14063aa07654002c6/docs/images/enemy_werewolf.png" width="72" alt="Werewolf"> | Werewolf | Fast movement and telegraphed pounce attacks |

---

## Bosses

| Portrait | Boss | Base HP | Encounter Mechanics |
| :---: | --- | ---: | --- |
| <img src="https://raw.githubusercontent.com/Gumaisme2005/Keep-Fighting-And-Earning/a80b5093250e99cb4d50c8d14063aa07654002c6/docs/images/boss_necromancer.png" width="72" alt="Necromancer"> | Necromancer | 45 | Dark magic, summons and poison attacks |
| <img src="https://raw.githubusercontent.com/Gumaisme2005/Keep-Fighting-And-Earning/a80b5093250e99cb4d50c8d14063aa07654002c6/docs/images/boss_orc_rider.png" width="72" alt="Orc Rider"> | Orc Rider | 50 | Heavy cleaves, charges and spinning attacks |
| <img src="https://raw.githubusercontent.com/Gumaisme2005/Keep-Fighting-And-Earning/a80b5093250e99cb4d50c8d14063aa07654002c6/docs/images/boss_skeleton_king.png" width="72" alt="Skeleton King"> | Skeleton King | 60 | Soul crystals, lasers, summons and enrage phases |
| <img src="https://raw.githubusercontent.com/Gumaisme2005/Keep-Fighting-And-Earning/a80b5093250e99cb4d50c8d14063aa07654002c6/docs/images/boss_scorpion.png" width="72" alt="Chimera Scorpion"> | Chimera Scorpion | 50 | Four forms with distinct attack patterns |
| <img src="https://raw.githubusercontent.com/Gumaisme2005/Keep-Fighting-And-Earning/a80b5093250e99cb4d50c8d14063aa07654002c6/docs/images/boss_orc_warlord.png" width="72" alt="Orc Warlord"> | Gorzak the Orc Warlord | 55 | Heavy axe attacks, War Cry and summoned soldiers |

Skeleton King appears on milestone floors divisible by three. Other floor bosses are selected through deterministic seed-based logic.

---

## Elite Enemy System

Eligible standard enemies may become Elite enemies starting from Floor 1.

| Elite Type | Attribute Modifier | Visual Indicator |
| --- | --- | --- |
| **FORTIFIED** | Maximum HP ×1.40 | Amber shield badge, ground ring and outline |
| **SWIFT** | Movement speed ×1.25 | Cyan lightning badge, ground ring and outline |

Both Elite types award **1.50×** the normal floor-scaled coin reward.

| Floor | Elite Probability per Eligible Combat Room |
| --- | ---: |
| 1–2 | 5% |
| 3–4 | 10% |
| 5–6 | 15% |
| 7–9 | 20% |
| 10+ | 25% |

Elite selection is deterministic. Bosses, Armored Orcs and summoned enemies are excluded.

Implementation: [Pull Request #116](https://github.com/Gumaisme2005/Keep-Fighting-And-Earning/pull/116)

---

## Controls

| Input | Action |
| --- | --- |
| W / A / S / D | Movement |
| Left Mouse Button | Primary attack |
| Right Mouse Button | Secondary attack or skill |
| Q | Special skill |
| Shift | Hero-specific dash or guard |
| E | Interact |
| 1–9 | Hotbar slots |
| B / I / Tab | Inventory |
| G | Drop item |
| M | Minimap |
| N | Toggle audio |
| Esc | Pause |

Certain heroes have additional controls explained in the in-game tutorial and Controls & Mechanics screen.

---

## Technical Architecture

### Technology Stack

| Component | Technology |
| --- | --- |
| Game Engine | Godot 4.7.2 |
| Programming Language | GDScript |
| Renderer | GL Compatibility |
| Game Data | Godot Custom Resources (.tres) |
| Verification | Godot Headless and Python 3 |
| Version Control | Git and GitHub |
| Project Management | GitHub Issues and Projects |
| Continuous Integration | GitHub Actions on development |

### System Architecture

```mermaid
flowchart TD
    A[Main Menu and Guild Hall] --> B[GameManager]
    B --> C[Dungeon Generator]
    C --> D[Room and Spawn Management]
    D --> E[Combat System]
    F[Balance Resources] --> E
    E --> G[Enemies and Bosses]
    E --> H[Player System]
    E --> I[Loot and Rewards]
    I --> J[Inventory and Perks]
    J --> K[Persistent Wallet]
    H --> L[HUD and User Interface]
    B --> M[Seed and Replay System]
```

The project separates game state, combat, enemy behavior, procedural generation, balancing, inventory, progression and user interface into dedicated modules.

Key implementation files:

- [GameManager.gd](Scene/GameManager.gd)
- [BalanceConfig.gd](Scene/BalanceConfig.gd)
- [BasePlayer.gd](Scene/Character/BasePlayer.gd)
- [BaseEnemy.gd](Scene/Enemies/BaseEnemy.gd)
- [EliteEnemyModifier.gd](Scene/Enemies/EliteEnemyModifier.gd)
- [DungeonSpawner.gd](Scene/Map/DungeonSpawner.gd)
- [PerkDatabase.gd](Scene/Perks/PerkDatabase.gd)

---

## Repository Structure

```text
Keep-Fighting-And-Earning/
├── Assets/
├── Menu/
├── Scene/
│   ├── Balance/
│   ├── Character/
│   ├── Cutscene/
│   ├── Enemies/
│   ├── Items/
│   ├── Map/
│   ├── Perks/
│   ├── Projectiles/
│   ├── Tutorial/
│   ├── UI/
│   ├── AudioManager.gd
│   ├── BalanceConfig.gd
│   └── GameManager.gd
├── CHANGELOG.md
├── export_presets.cfg
├── project.godot
└── world.tscn
```

The full [development branch](https://github.com/Gumaisme2005/Keep-Fighting-And-Earning/tree/development) additionally contains automated tests, CI workflows, benchmarks, technical documentation and development tools.

The `main` branch is reserved for runtime delivery.

---

## Testing and Quality Assurance

The project adopts several verification methods:

- Unit testing
- Property-based testing
- Integration testing
- Regression testing
- Gameplay and balance verification
- Deterministic simulation checks
- Performance benchmarking
- Manual playtesting

### Running Tests

Tests are maintained on the development branch.

```bash
git switch development
```

On Windows:

```bat
run_tests.bat
```

Individual headless tests:

```bash
godot --headless --path . res://tests/test_dungeon_generator_unit.tscn
godot --headless --path . res://tests/test_skeleton_king.tscn
```

### Verification Evidence

| Verification Area | Evidence |
| --- | --- |
| Development CI | [Successful GitHub Actions run](https://github.com/Gumaisme2005/Keep-Fighting-And-Earning/actions/runs/50231798491) |
| Elite Enemy System | [PR #116](https://github.com/Gumaisme2005/Keep-Fighting-And-Earning/pull/116) |
| Enemy Combat Regression | [PR #104](https://github.com/Gumaisme2005/Keep-Fighting-And-Earning/pull/104) |
| UI Regression | [PR #123](https://github.com/Gumaisme2005/Keep-Fighting-And-Earning/pull/123) |
| Skeleton King Verification | [PR #125](https://github.com/Gumaisme2005/Keep-Fighting-And-Earning/pull/125) |
| Main Release Synchronization | [PR #127](https://github.com/Gumaisme2005/Keep-Fighting-And-Earning/pull/127) |

### Gameplay Integration

Dedicated gameplay integration tests were developed in [PR #126](https://github.com/Gumaisme2005/Keep-Fighting-And-Earning/pull/126).

| Test Suite | 30 FPS | 144 FPS |
| --- | ---: | ---: |
| Smoke Integration | 18/18 | 18/18 |
| Gameplay Entry Flow | 22/22 | 22/22 |
| Run Lifecycle and Retry | 62/62 | 62/62 |
| **Total** | **102/102** | **102/102** |

[Verification Report](https://github.com/Gumaisme2005/Keep-Fighting-And-Earning/blob/4e14bcc3df5ca02a2a48e455a8f983e80cd54896/docs/GAMEPLAY_INTEGRATION_VERIFICATION.md) | [Successful CI Run](https://github.com/Gumaisme2005/Keep-Fighting-And-Earning/actions/runs/50243650491)

> [!NOTE]
> The results above represent the linked verification snapshots. PR #126 was closed without merging as of 24 December 2026. Its verification results are separate from the test coverage integrated into main.

---

## Development Workflow

```mermaid
flowchart LR
    A[GitHub Issue] --> B[Feature or Fix Branch]
    B --> C[Implementation]
    C --> D[Testing]
    D --> E[Pull Request]
    E --> F[Code Review]
    F --> G[Development]
    G --> H[Release Integration]
    H --> I[Main]
```

The team uses GitHub Issues, feature branches, Pull Requests, code reviews and automated verification to organize collaborative development.

| Resource | Link |
| --- | --- |
| Project Management | [GitHub Projects](https://github.com/Gumaisme2005/Keep-Fighting-And-Earning/projects) |
| Requirements and Bug Reports | [GitHub Issues](https://github.com/Gumaisme2005/Keep-Fighting-And-Earning/issues?q=is%3Aissue) |
| Implementation and Reviews | [Pull Requests](https://github.com/Gumaisme2005/Keep-Fighting-And-Earning/pulls?q=is%3Apr) |
| Continuous Integration | [GitHub Actions](https://github.com/Gumaisme2005/Keep-Fighting-And-Earning/actions) |
| Contribution History | [Contributors](https://github.com/Gumaisme2005/Keep-Fighting-And-Earning/graphs/contributors) |

---

## Team and Contributions

| Member | GitHub | Primary Contributions |
| --- | --- | --- |
| Nguyen Quang Anh | [Gumaisme2005](https://github.com/Gumaisme2005) | Core architecture, dungeon generation, data-driven balance, inventory, perks and performance optimization |
| Bui Quang Chien | [Bravee9](https://github.com/Bravee9) | Automated testing, replay security, regression testing, hero balance, audio and documentation |
| 23001833-cmd | [23001833-cmd](https://github.com/23001833-cmd) | Tactical enemy AI, combat room variants, game balance, tutorial, Elite Enemy System and gameplay integration testing |
| Pham Duong Hoang | [23001880-max](https://github.com/23001880-max) | Hero implementations, Guild Hall, merchants, wallet, bosses, cutscenes and release integration |
| bao222cld | [bao222cld](https://github.com/bao222cld) | Manual QA, gameplay defect reporting, balance feedback, bug reproduction and changelog maintenance |

### Representative Contributions

| Member | Evidence |
| --- | --- |
| Gumaisme2005 | [Architecture #69](https://github.com/Gumaisme2005/Keep-Fighting-And-Earning/pull/69), [Perks #58](https://github.com/Gumaisme2005/Keep-Fighting-And-Earning/pull/58), [UI #123](https://github.com/Gumaisme2005/Keep-Fighting-And-Earning/pull/123) |
| Bravee9 | [Regression fixes #98](https://github.com/Gumaisme2005/Keep-Fighting-And-Earning/pull/98), [Balance #107](https://github.com/Gumaisme2005/Keep-Fighting-And-Earning/pull/107), [Hero and audio #115](https://github.com/Gumaisme2005/Keep-Fighting-And-Earning/pull/115) |
| 23001833-cmd | [Tactical AI #71](https://github.com/Gumaisme2005/Keep-Fighting-And-Earning/pull/71), [Balance #76](https://github.com/Gumaisme2005/Keep-Fighting-And-Earning/pull/76), [Tutorial #108](https://github.com/Gumaisme2005/Keep-Fighting-And-Earning/pull/108), [Elite #116](https://github.com/Gumaisme2005/Keep-Fighting-And-Earning/pull/116), [Integration QA #126](https://github.com/Gumaisme2005/Keep-Fighting-And-Earning/pull/126) |
| 23001880-max | [Guild Hall and merchants #79](https://github.com/Gumaisme2005/Keep-Fighting-And-Earning/pull/79), [Bosses #117](https://github.com/Gumaisme2005/Keep-Fighting-And-Earning/pull/117), [Skeleton King #125](https://github.com/Gumaisme2005/Keep-Fighting-And-Earning/pull/125), [Release #127](https://github.com/Gumaisme2005/Keep-Fighting-And-Earning/pull/127) |
| bao222cld | [Balance #75](https://github.com/Gumaisme2005/Keep-Fighting-And-Earning/issues/75), [Orc combat #89](https://github.com/Gumaisme2005/Keep-Fighting-And-Earning/issues/89), [Ada balance #114](https://github.com/Gumaisme2005/Keep-Fighting-And-Earning/issues/114), [Boss crash #119](https://github.com/Gumaisme2005/Keep-Fighting-And-Earning/issues/119) |

These links represent selected contributions and are not exhaustive contribution counts.

---

## Documentation

- [CHANGELOG](CHANGELOG.md)
- [Game Design Document](https://github.com/Gumaisme2005/Keep-Fighting-And-Earning/blob/development/docs/GAME_DESIGN_DOCUMENT.md)
- [Technical Documentation](https://github.com/Gumaisme2005/Keep-Fighting-And-Earning/tree/development/docs)
- [Test Suites](https://github.com/Gumaisme2005/Keep-Fighting-And-Earning/tree/development/tests)
- [Manual QA Records](https://github.com/Gumaisme2005/Keep-Fighting-And-Earning/tree/development/Test)
- [Development Branch](https://github.com/Gumaisme2005/Keep-Fighting-And-Earning/tree/development)
- [Release History](https://github.com/Gumaisme2005/Keep-Fighting-And-Earning/releases)

---

## Credits and Attribution

This project was developed for educational and non-commercial purposes.

Third-party characters, sprites, sounds, music and fonts remain the property of their respective creators and rights holders. Individual asset license terms apply.

- [Yugi Audio Credits](Assets/Audio/Yugi/CREDITS_yugi_audio.txt)
- [Soundtrack Credits](Assets/Audio/CREDITS_soundtrack.txt)

Character portraits use the original project documentation assets from the verified development snapshot.

---

**Keep Fighting And Earning — Software Engineering Team Project**
