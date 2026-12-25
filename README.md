<h1 align="center">Keep Fighting And Earning</h1>

<p align="center">
  <strong>2D Top-Down Action Roguelike</strong><br>
  Software Engineering Team Project
</p>

<p align="center">
  <img src="https://img.shields.io/badge/Godot-4.7.2-478CBF?logo=godotengine&logoColor=white" alt="Godot">
  <img src="https://img.shields.io/badge/Language-GDScript-478CBF" alt="GDScript">
  <img src="https://img.shields.io/badge/Platform-Windows-0078D4" alt="Windows">
  <img src="https://img.shields.io/github/v/release/Gumaisme2005/Keep-Fighting-And-Earning?color=success" alt="Release">
  <img src="https://img.shields.io/badge/Project-Educational-orange" alt="Educational Project">
</p>

<p align="center">
  <a href="https://github.com/Gumaisme2005/Keep-Fighting-And-Earning/releases/latest"><strong>Download Game</strong></a> ·
  <a href="https://github.com/Gumaisme2005/Keep-Fighting-And-Earning/issues">Issues</a> ·
  <a href="https://github.com/Gumaisme2005/Keep-Fighting-And-Earning/pulls">Pull Requests</a> ·
  <a href="https://github.com/Gumaisme2005/Keep-Fighting-And-Earning/actions">GitHub Actions</a>
</p>

---

## Overview

**Keep Fighting And Earning** is a 2D top-down action roguelike developed using Godot Engine as a collaborative Software Engineering project.

The game combines procedurally generated dungeons, real-time combat, tactical enemy behavior, unique playable heroes, challenging boss encounters, equipment management, and persistent progression.

Choose your hero, explore the dungeon, defeat enemies, collect rewards, upgrade your equipment, and survive increasingly challenging floors.

| Playable Heroes | Enemy Types | Bosses | Perks |
| :---: | :---: | :---: | :---: |
| 9 | 6 | 5 | 30 |

Beyond gameplay development, the project emphasizes modular architecture, version control, collaborative development, automated testing, regression verification, and release management.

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

### Download and Play

The published Windows release is **v1.1.0**.

1. Visit the [latest GitHub Release](https://github.com/Gumaisme2005/Keep-Fighting-And-Earning/releases/latest).
2. Download `Keep.Fighting.And.Earning.exe` from the Assets section.
3. Run the executable on Windows (64-bit).
4. Select your hero and begin your adventure.

Godot Engine is not required to play the exported Windows executable.

For previous versions, release notes, and downloadable builds, see the [Release History](https://github.com/Gumaisme2005/Keep-Fighting-And-Earning/releases).

### Run from Source

#### Requirements

- Godot Engine 4.7.2
- Git
- Graphics hardware supporting the GL Compatibility renderer

#### Installation

Clone the repository:

```bash
git clone --branch main https://github.com/Gumaisme2005/Keep-Fighting-And-Earning.git
cd Keep-Fighting-And-Earning
```

Launch the project:

1. Open Godot Engine.
2. Import the `project.godot` file.
3. Wait for the initial asset import to complete.
4. Press **F5** to launch the game.

> [!NOTE]
> The `main` branch contains the runtime source code intended for project delivery. Automated tests, benchmarks, CI workflows, and extended technical documentation are maintained on the `development` branch.

---

## Gameplay

### Core Gameplay Loop

```mermaid
flowchart TD
    A[Main Menu] --> B[Guild Hall]
    B --> C[Hero Selection]
    C --> D[Equipment Preparation]
    D --> E[Enter Dungeon]
    E --> F[Combat and Exploration]
    F --> G[Collect Coins and Loot]
    G --> H[Defeat Boss]
    H --> I[Next Floor]
    I --> F
    F --> J[Game Over]
    J --> B
```

Players explore procedurally generated dungeon floors, fight enemies, collect resources, purchase upgrades, and challenge powerful bosses.

The seed-based generation system supports reproducible dungeon layouts and encounters, while the progression system encourages players to experiment with different heroes, equipment, and perks.

---

## Key Features

| Feature | Description |
| --- | --- |
| Procedural Dungeon Generation | Seed-based dungeon layouts with combat rooms, treasure rooms, traps, corridors, and obstacles. |
| Real-Time Combat | Melee and ranged attacks, hero abilities, armor, and invulnerability frames. |
| Tactical Enemy AI | Enemy flanking, spacing, kiting, navigation, and line-of-sight checks. |
| Elite Enemy System | Floor-dependent enemy modifiers with distinctive visual indicators and increased rewards. |
| Playable Heroes | Nine heroes with unique abilities and combat styles. |
| Boss Encounters | Five bosses featuring different attack patterns and encounter mechanics. |
| Perk System | 30 perks distributed across four rarity levels. |
| Economy and Progression | Persistent wallet, coin rewards, merchant interactions, and equipment purchases. |
| Inventory System | 16-slot backpack, nine-slot hotbar, and equipment management. |
| Interactive Tutorial | Guided training for movement, combat, inventory, and hero abilities. |
| Deterministic Replay | Seed history and recorded input playback. |
| Audio and Settings | Context-dependent background music and configurable audio settings. |

---

## Playable Heroes

The game features nine playable heroes, each offering a distinctive combat style and set of abilities.

| Portrait | Hero | Role | HP | Armor | Damage | Speed | Combat Style |
| :---: | --- | --- | ---: | ---: | ---: | ---: | --- |
| <img src="https://raw.githubusercontent.com/Gumaisme2005/Keep-Fighting-And-Earning/a80b5093250e99cb4d50c8d14063aa07654002c6/docs/images/hero_miya.png" width="72" alt="Miya"> | Miya | Archer | 3 | 1 | 1 | 165 | Ranged attacks and explosive area damage |
| <img src="https://raw.githubusercontent.com/Gumaisme2005/Keep-Fighting-And-Earning/a80b5093250e99cb4d50c8d14063aa07654002c6/docs/images/hero_olaf.png" width="72" alt="Olaf"> | Olaf | Berserker | 6 | 1 | 2 | 160 | Greataxe attacks and damage frenzy |
| <img src="https://raw.githubusercontent.com/Gumaisme2005/Keep-Fighting-And-Earning/a80b5093250e99cb4d50c8d14063aa07654002c6/docs/images/hero_pyrois.png" width="72" alt="Pyrois"> | Pyrois | Knight | 4 | 4 | 1 | 150 | Sword attacks, armor, and charging skills |
| <img src="https://raw.githubusercontent.com/Gumaisme2005/Keep-Fighting-And-Earning/a80b5093250e99cb4d50c8d14063aa07654002c6/docs/images/hero_charlotte.png" width="72" alt="Charlotte"> | Charlotte | Assassin | 5 | 0 | 2 | 180 | Twin blades, mobility, and rapid combos |
| <img src="https://raw.githubusercontent.com/Gumaisme2005/Keep-Fighting-And-Earning/a80b5093250e99cb4d50c8d14063aa07654002c6/docs/images/hero_yugi.png" width="72" alt="Yugi"> | Yugi / Atem | Summoner | 5 | 1 | 1 | 150 | Monster summons, guard, and magical attacks |
| <img src="https://raw.githubusercontent.com/Gumaisme2005/Keep-Fighting-And-Earning/a80b5093250e99cb4d50c8d14063aa07654002c6/docs/images/hero_doraemon.png" width="72" alt="Doraemon"> | Doraemon | Gadget Specialist | 5 | 2 | 1 | 150 | Gadgets, companion assists, and Super moves |
| <img src="https://raw.githubusercontent.com/Gumaisme2005/Keep-Fighting-And-Earning/a80b5093250e99cb4d50c8d14063aa07654002c6/docs/images/hero_miyabi.png" width="72" alt="Hoshimi Miyabi"> | Hoshimi Miyabi | Frost Swordswoman | 4 | 2 | 1 | 160 | Ice attacks, dash, and freezing effects |
| <img src="https://raw.githubusercontent.com/Gumaisme2005/Keep-Fighting-And-Earning/a80b5093250e99cb4d50c8d14063aa07654002c6/docs/images/hero_luong_tho.png" width="72" alt="Luong Tho"> | Luong Tho | Gunblade Duelist | 5 | 2 | 1 | 155 | Twin gunblades and White Moon transformation |
| <img src="https://raw.githubusercontent.com/Gumaisme2005/Keep-Fighting-And-Earning/a80b5093250e99cb4d50c8d14063aa07654002c6/docs/images/hero_ada_wong.png" width="72" alt="Ada Wong"> | Ada Wong | Ranged Specialist | 4 | 2 | 1 | 168 | Ranged attacks, sweeping kicks, and takedowns |

Base statistics are maintained in [`Scene/Balance/Heroes`](Scene/Balance/Heroes).

Equipment, perks, and temporary effects may modify these statistics during gameplay.

---

## Enemies

Enemies feature different combat behaviors, encouraging players to adapt their positioning, movement, and attack strategies.

| Portrait | Enemy | Combat Behavior |
| :---: | --- | --- |
| <img src="https://raw.githubusercontent.com/Gumaisme2005/Keep-Fighting-And-Earning/a80b5093250e99cb4d50c8d14063aa07654002c6/docs/images/enemy_orc.png" width="72" alt="Orc"> | Orc | Melee combat and tactical flanking |
| <img src="https://raw.githubusercontent.com/Gumaisme2005/Keep-Fighting-And-Earning/a80b5093250e99cb4d50c8d14063aa07654002c6/docs/images/enemy_armored_orc.png" width="72" alt="Armored Orc"> | Armored Orc | Heavy armor and enrage mechanics |
| <img src="https://raw.githubusercontent.com/Gumaisme2005/Keep-Fighting-And-Earning/a80b5093250e99cb4d50c8d14063aa07654002c6/docs/images/enemy_skeleton.png" width="72" alt="Skeleton"> | Skeleton | Fast melee attacks and group pressure |
| <img src="https://raw.githubusercontent.com/Gumaisme2005/Keep-Fighting-And-Earning/a80b5093250e99cb4d50c8d14063aa07654002c6/docs/images/enemy_skeleton_archer.png" width="72" alt="Skeleton Archer"> | Skeleton Archer | Ranged attacks, kiting, and positioning |
| <img src="https://raw.githubusercontent.com/Gumaisme2005/Keep-Fighting-And-Earning/a80b5093250e99cb4d50c8d14063aa07654002c6/docs/images/enemy_vampire.png" width="72" alt="Vampire"> | Vampire | Agile movement and combat pressure |
| <img src="https://raw.githubusercontent.com/Gumaisme2005/Keep-Fighting-And-Earning/a80b5093250e99cb4d50c8d14063aa07654002c6/docs/images/enemy_werewolf.png" width="72" alt="Werewolf"> | Werewolf | Fast movement and telegraphed pounce attacks |

---

## Bosses

Boss encounters introduce specialized attack patterns and mechanics that challenge player positioning, timing, and resource management.

| Portrait | Boss | Base HP | Encounter Mechanics |
| :---: | --- | ---: | --- |
| <img src="https://raw.githubusercontent.com/Gumaisme2005/Keep-Fighting-And-Earning/a80b5093250e99cb4d50c8d14063aa07654002c6/docs/images/boss_necromancer.png" width="72" alt="Necromancer"> | Necromancer | 45 | Dark magic, summons, and poison attacks |
| <img src="https://raw.githubusercontent.com/Gumaisme2005/Keep-Fighting-And-Earning/a80b5093250e99cb4d50c8d14063aa07654002c6/docs/images/boss_orc_rider.png" width="72" alt="Orc Rider"> | Orc Rider | 50 | Heavy cleaves, charges, and spinning attacks |
| <img src="https://raw.githubusercontent.com/Gumaisme2005/Keep-Fighting-And-Earning/a80b5093250e99cb4d50c8d14063aa07654002c6/docs/images/boss_skeleton_king.png" width="72" alt="Skeleton King"> | Skeleton King | 60 | Soul crystals, lasers, summons, and enrage phases |
| <img src="https://raw.githubusercontent.com/Gumaisme2005/Keep-Fighting-And-Earning/a80b5093250e99cb4d50c8d14063aa07654002c6/docs/images/boss_scorpion.png" width="72" alt="Chimera Scorpion"> | Chimera Scorpion | 50 | Four forms with distinctive attack patterns |
| <img src="https://raw.githubusercontent.com/Gumaisme2005/Keep-Fighting-And-Earning/a80b5093250e99cb4d50c8d14063aa07654002c6/docs/images/boss_orc_warlord.png" width="72" alt="Orc Warlord"> | Gorzak the Orc Warlord | 55 | Heavy axe attacks, War Cry, and summoned soldiers |

Skeleton King appears on milestone floors divisible by three. Other floor bosses are selected through deterministic seed-based logic.

---

## Elite Enemy System

Eligible standard enemies may become Elite enemies starting from Floor 1.

The system introduces additional combat difficulty through attribute modifiers while providing increased rewards and distinctive visual indicators.

### Elite Modifiers

| Modifier | Attribute Effect | Visual Indicator |
| --- | --- | --- |
| **FORTIFIED** | Maximum HP ×1.40 | Amber shield badge, ground ring, and outline |
| **SWIFT** | Movement speed ×1.25 | Cyan lightning badge, ground ring, and outline |

Both Elite types award **1.50×** the normal floor-scaled coin reward.

### Elite Spawn Probability

| Dungeon Floor | Probability per Eligible Combat Room |
| --- | ---: |
| 1–2 | 5% |
| 3–4 | 10% |
| 5–6 | 15% |
| 7–9 | 20% |
| 10+ | 25% |

Elite selection follows deterministic seed-based logic.

Bosses, Armored Orcs, and summoned enemies are excluded from Elite eligibility.

Implementation and verification: [Elite Enemy System — PR #116](https://github.com/Gumaisme2005/Keep-Fighting-And-Earning/pull/116).

---

## Controls

| Input | Action |
| --- | --- |
| `W` / `A` / `S` / `D` | Movement |
| Left Mouse Button | Primary attack |
| Right Mouse Button | Secondary attack or skill |
| `Q` | Special skill |
| `Shift` | Hero-specific dash or guard |
| `E` | Interact |
| `1`–`9` | Hotbar slots |
| `B` / `I` / `Tab` | Inventory |
| `G` | Drop item |
| `M` | Minimap |
| `N` | Toggle audio |
| `Esc` | Pause |

Additional hero-specific controls are explained in the interactive tutorial and the in-game Controls & Mechanics screen.

---

## Technical Architecture

### Technology Stack

| Component | Technology |
| --- | --- |
| Game Engine | Godot Engine 4.7.2 |
| Programming Language | GDScript |
| Rendering | GL Compatibility |
| Game Data | Godot Custom Resources (`.tres`) |
| Automated Verification | Godot Headless and Python 3 |
| Version Control | Git and GitHub |
| Project Management | GitHub Issues and Projects |
| Continuous Integration | GitHub Actions |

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

The architecture separates game state management, combat, procedural generation, enemy behavior, balancing, inventory, progression, and user interface into dedicated modules.

### Core Components

| Component | Responsibility |
| --- | --- |
| [GameManager.gd](Scene/GameManager.gd) | Game state, runtime coordination, and reward management |
| [BalanceConfig.gd](Scene/BalanceConfig.gd) | Centralized gameplay balance configuration |
| [BasePlayer.gd](Scene/Character/BasePlayer.gd) | Shared player behavior and combat functionality |
| [BaseEnemy.gd](Scene/Enemies/BaseEnemy.gd) | Shared enemy behavior and combat logic |
| [EliteEnemyModifier.gd](Scene/Enemies/EliteEnemyModifier.gd) | Elite modifiers and reward configuration |
| [DungeonSpawner.gd](Scene/Map/DungeonSpawner.gd) | Dungeon spawning and room management |
| [PerkDatabase.gd](Scene/Perks/PerkDatabase.gd) | Perk definitions and configuration |

### Design Principles

- Modular and reusable gameplay components.
- Shared base classes for player and enemy behavior.
- Data-driven balance configuration using Godot Resources.
- Separation of gameplay logic and visual presentation.
- Seed-based generation and deterministic verification.
- Automated regression testing to support maintainability.

---

## Repository Structure

The following structure represents the main runtime components of the project.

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
├── README.md
├── export_presets.cfg
├── project.godot
└── world.tscn
```

### Branch Responsibilities

| Branch | Purpose |
| --- | --- |
| `main` | Runtime source code and project delivery |
| `development` | Feature integration, automated testing, benchmarks, and technical documentation |
| `feat/*` and `feature/*` | Feature implementation |
| `fix/*` | Bug fixes and regression prevention |
| `docs/*` | Documentation improvements |
| `qa/*` | Quality assurance and verification |

Extended development resources are available on the [`development` branch](https://github.com/Gumaisme2005/Keep-Fighting-And-Earning/tree/development).

---

## Testing and Quality Assurance

The project uses automated and manual verification to improve gameplay reliability, maintainability, and regression prevention.

### Testing Strategy

| Testing Method | Purpose |
| --- | --- |
| Unit Testing | Verify individual components and functions |
| Property-Based Testing | Validate system properties across generated scenarios |
| Integration Testing | Verify interactions between gameplay components |
| Regression Testing | Prevent previously resolved defects from recurring |
| Deterministic Verification | Check reproducibility across equivalent simulation conditions |
| Performance Benchmarking | Evaluate runtime performance |
| Manual Playtesting | Identify gameplay, balance, and user interface issues |

### Running Automated Tests

Automated test suites and verification tools are maintained on the `development` branch.

#### Requirements

- Godot Engine 4.7.2
- Python 3
- Windows command-line environment for the batch test runner

Switch to the development branch:

```bash
git fetch origin
git switch development
```

Run the Windows test runner:

```bat
run_tests.bat
```

Individual headless test examples:

```bash
godot --headless --path . res://tests/test_dungeon_generator_unit.tscn
```

```bash
godot --headless --path . res://tests/test_skeleton_king.tscn
```

### Continuous Integration

GitHub Actions is used to automate development verification and regression testing.

The CI workflow provides reproducible verification of development changes and helps identify regressions before release integration.

- [GitHub Actions](https://github.com/Gumaisme2005/Keep-Fighting-And-Earning/actions)
- [CI Workflow](https://github.com/Gumaisme2005/Keep-Fighting-And-Earning/blob/development/.github/workflows/ci.yml)
- [Automated Test Suites](https://github.com/Gumaisme2005/Keep-Fighting-And-Earning/tree/development/tests)

### Verification Evidence

| Verification Area | Evidence |
| --- | --- |
| Automated Development CI | [Successful CI Run](https://github.com/Gumaisme2005/Keep-Fighting-And-Earning/actions/runs/50231798491) |
| Elite Enemy System | [PR #116](https://github.com/Gumaisme2005/Keep-Fighting-And-Earning/pull/116) |
| Enemy Combat Regression | [PR #104](https://github.com/Gumaisme2005/Keep-Fighting-And-Earning/pull/104) |
| User Interface Regression | [PR #123](https://github.com/Gumaisme2005/Keep-Fighting-And-Earning/pull/123) |
| Skeleton King Verification | [PR #125](https://github.com/Gumaisme2005/Keep-Fighting-And-Earning/pull/125) |
| Main Release Integration | [PR #127](https://github.com/Gumaisme2005/Keep-Fighting-And-Earning/pull/127) |

> [!NOTE]
> The verification links refer to specific development and release-integration snapshots. Automated test suites and CI workflows are maintained separately from the runtime delivery branch. Development CI results should not be interpreted as a separate CI run on the current `main` branch.

---

## Development Workflow

The team follows a collaborative development workflow based on Git branches, GitHub Issues, Pull Requests, code reviews, and automated verification.

```mermaid
flowchart TD
    A[Requirement or Bug Report] --> B[GitHub Issue]
    B --> C[Feature or Fix Branch]
    C --> D[Implementation]
    D --> E[Testing]
    E --> F[Pull Request]
    F --> G[Review and Verification]
    G --> H{Changes Required?}
    H -->|Yes| D
    H -->|No| I[Development]
    I --> J[Release Integration]
    J --> K[Main]
    K --> L[Release]
```

### Project Management and Collaboration

| Resource | Purpose |
| --- | --- |
| [GitHub Projects](https://github.com/Gumaisme2005/Keep-Fighting-And-Earning/projects) | Task organization and progress tracking |
| [GitHub Issues](https://github.com/Gumaisme2005/Keep-Fighting-And-Earning/issues) | Requirements, defect reporting, and task discussion |
| [Pull Requests](https://github.com/Gumaisme2005/Keep-Fighting-And-Earning/pulls) | Implementation, technical discussion, review, and integration |
| [GitHub Actions](https://github.com/Gumaisme2005/Keep-Fighting-And-Earning/actions) | Automated testing and verification |
| [Commit History](https://github.com/Gumaisme2005/Keep-Fighting-And-Earning/commits/main/) | Source code development history |
| [Contributors](https://github.com/Gumaisme2005/Keep-Fighting-And-Earning/graphs/contributors) | Repository contribution history |
| [Releases](https://github.com/Gumaisme2005/Keep-Fighting-And-Earning/releases) | Versioned product delivery |

### Code Review and Collaboration

Technical discussions and code reviews are used to identify defects, evaluate implementation decisions, and improve software quality.

Representative examples include:

| Discussion | Focus |
| --- | --- |
| [PR #68](https://github.com/Gumaisme2005/Keep-Fighting-And-Earning/pull/68) | Runtime behavior, object lifecycle, and regression concerns |
| [PR #69](https://github.com/Gumaisme2005/Keep-Fighting-And-Earning/pull/69) | Architecture, Godot API usage, and technical feedback |
| [PR #101](https://github.com/Gumaisme2005/Keep-Fighting-And-Earning/pull/101) | Automated test integration and CI verification |
| [PR #104](https://github.com/Gumaisme2005/Keep-Fighting-And-Earning/pull/104) | Enemy combat regression testing |
| [PR #108](https://github.com/Gumaisme2005/Keep-Fighting-And-Earning/pull/108) | Tutorial behavior and implementation review |

These discussions provide traceable evidence of technical collaboration beyond individual code contributions.

---

## Team and Contributions

The project was developed collaboratively by five team members, with responsibilities covering gameplay development, system architecture, testing, quality assurance, documentation, and release management.

| Team Member | GitHub | Primary Responsibilities |
| --- | --- | --- |
| Nguyen Quang Anh | [@Gumaisme2005](https://github.com/Gumaisme2005) | Core architecture, dungeon generation, data-driven balance, inventory, perks, and performance optimization |
| Bui Quang Chien | [@Bravee9](https://github.com/Bravee9) | Automated testing, replay security, regression testing, hero balance, audio, and documentation |
| Vu Xuan Bac | [@23001833-cmd](https://github.com/23001833-cmd) | Tactical enemy AI, combat room variants, game balance, tutorial, Elite Enemy System, and technical code review |
| Pham Duong Hoang | [@23001880-max](https://github.com/23001880-max) | Hero implementations, Guild Hall, merchants, wallet, bosses, cutscenes, and release integration |
| Nguyen Le Ngoc Bao | [@bao222cld](https://github.com/bao222cld) | Manual QA, gameplay defect reporting, balance feedback, bug reproduction, and changelog maintenance |

### Representative Contributions

| Team Member | Selected Contribution Evidence |
| --- | --- |
| Nguyen Quang Anh | [Architecture #69](https://github.com/Gumaisme2005/Keep-Fighting-And-Earning/pull/69) · [Perks #58](https://github.com/Gumaisme2005/Keep-Fighting-And-Earning/pull/58) · [UI #123](https://github.com/Gumaisme2005/Keep-Fighting-And-Earning/pull/123) |
| Bui Quang Chien | [Regression Fixes #98](https://github.com/Gumaisme2005/Keep-Fighting-And-Earning/pull/98) · [Balance #107](https://github.com/Gumaisme2005/Keep-Fighting-And-Earning/pull/107) · [Hero and Audio #115](https://github.com/Gumaisme2005/Keep-Fighting-And-Earning/pull/115) |
| Vu Xuan Bac | [Tactical AI #71](https://github.com/Gumaisme2005/Keep-Fighting-And-Earning/pull/71) · [Balance #76](https://github.com/Gumaisme2005/Keep-Fighting-And-Earning/pull/76) · [Tutorial #108](https://github.com/Gumaisme2005/Keep-Fighting-And-Earning/pull/108) · [Elite System #116](https://github.com/Gumaisme2005/Keep-Fighting-And-Earning/pull/116) |
| Pham Duong Hoang | [Guild Hall and Merchants #79](https://github.com/Gumaisme2005/Keep-Fighting-And-Earning/pull/79) · [Bosses #117](https://github.com/Gumaisme2005/Keep-Fighting-And-Earning/pull/117) · [Skeleton King #125](https://github.com/Gumaisme2005/Keep-Fighting-And-Earning/pull/125) · [Release Integration #127](https://github.com/Gumaisme2005/Keep-Fighting-And-Earning/pull/127) |
| Nguyen Le Ngoc Bao | [Balance #75](https://github.com/Gumaisme2005/Keep-Fighting-And-Earning/issues/75) · [Orc Combat #89](https://github.com/Gumaisme2005/Keep-Fighting-And-Earning/issues/89) · [Ada Balance #114](https://github.com/Gumaisme2005/Keep-Fighting-And-Earning/issues/114) · [Boss Crash #119](https://github.com/Gumaisme2005/Keep-Fighting-And-Earning/issues/119) |

These references represent selected contributions rather than exhaustive contribution records.

Individual contributions can also be examined through commit history, Issues, Pull Requests, technical discussions, code reviews, and verification records.

### Contribution History

- [Repository Contributors](https://github.com/Gumaisme2005/Keep-Fighting-And-Earning/graphs/contributors)
- [Main Branch Commit History](https://github.com/Gumaisme2005/Keep-Fighting-And-Earning/commits/main/)
- [Development Branch Commit History](https://github.com/Gumaisme2005/Keep-Fighting-And-Earning/commits/development/)
- [Issue History](https://github.com/Gumaisme2005/Keep-Fighting-And-Earning/issues?q=is%3Aissue)
- [Pull Request History](https://github.com/Gumaisme2005/Keep-Fighting-And-Earning/pulls?q=is%3Apr)

---

## Documentation

| Document | Description |
| --- | --- |
| [Changelog](CHANGELOG.md) | Project changes, improvements, and bug fixes |
| [Game Design Document](https://github.com/Gumaisme2005/Keep-Fighting-And-Earning/blob/development/docs/GAME_DESIGN_DOCUMENT.md) | Game design, mechanics, and system specifications |
| [Technical Documentation](https://github.com/Gumaisme2005/Keep-Fighting-And-Earning/tree/development/docs) | Extended technical and development documentation |
| [Automated Test Suites](https://github.com/Gumaisme2005/Keep-Fighting-And-Earning/tree/development/tests) | Automated tests and verification tools |
| [Manual QA Records](https://github.com/Gumaisme2005/Keep-Fighting-And-Earning/tree/development/Test) | Manual testing and quality assurance records |
| [Development Branch](https://github.com/Gumaisme2005/Keep-Fighting-And-Earning/tree/development) | Development source and engineering resources |
| [Release History](https://github.com/Gumaisme2005/Keep-Fighting-And-Earning/releases) | Published versions, release notes, and downloadable builds |

---

## Credits and Attribution

This project was developed for educational and non-commercial purposes.

Third-party characters, sprites, sounds, music, and fonts remain the property of their respective creators and rights holders. Individual asset license terms apply.

### Asset Credits

- [Yugi Audio Credits](Assets/Audio/Yugi/CREDITS_yugi_audio.txt)
- [Soundtrack Credits](Assets/Audio/CREDITS_soundtrack.txt)

Character portraits are referenced from a fixed project documentation snapshot to preserve consistent presentation.

---

<p align="center">
  <strong>Keep Fighting And Earning</strong><br>
  Software Engineering Team Project<br><br>
  <a href="https://github.com/Gumaisme2005/Keep-Fighting-And-Earning/releases/latest">Download Game</a> ·
  <a href="https://github.com/Gumaisme2005/Keep-Fighting-And-Earning">View Repository</a>
</p>
