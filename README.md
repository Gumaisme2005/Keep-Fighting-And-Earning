# Keep Fighting And Earning — QA Test Suite

> **QA branch:** `qa/test-suite`  
> **Project:** Keep Fighting And Earning  
> **QA Engineer:** `Nguyễn Lê Ngọc Bảo`  
> **Role:** Manual Tester & Game Balancer  
> **Last updated:** 20 December 2026

This branch stores QA documentation for the Keep Fighting And Earning 2D roguelike/dungeon-crawler project. It contains the test suite, execution tracking, Jira defect exports, evidence, QA changelogs, and gameplay balance proposals.

---

## 1. QA Responsibilities

The QA contribution covers:

- Designing and maintaining manual test cases.
- Executing functional, boundary, negative, and UI tests.
- Identifying, reproducing, documenting, and reporting defects.
- Performing regression testing after fixes.
- Reviewing gameplay balance and proposing parameter changes.
- Maintaining test evidence, defect traceability, and QA changelogs.

## 2. Test Suite Summary

The latest test suite contains **503 test cases across 44 modules**.

| Metric | Recorded result |
|---|---:|
| Total test cases | 503 |
| Test cases marked as executed | 503 |
| Test cases marked Passed (`Đạt`) | 503 |
| Test cases marked Failed (`Không đạt`) | 0 |
| Test cases Blocked (`Bị chặn`) | 0 |
| Test cases Not Run (`Chưa chạy`) | 0 |
| Execution rate | 100% |
| Pass rate (based on recorded statuses) | 100% |
| Modules covered | 44 |

**Execution rate**

`Executed Test Cases / Total Test Cases × 100%`

**Pass rate**

`Passed Test Cases / Executed Test Cases × 100%`

The 20 December 2026 QA changelog records that all 503 test cases were completed and passed. The Excel status column also marks all 503 rows as `Đạt`.

**Execution-record limitation:** in the supplied Excel workbook, the `Kết quả thực tế` (Actual Result), `Người test` (Tester), and `Ngày test` (Test Date) columns are blank for all 503 rows. Therefore, the summary above reflects the recorded status and changelog, but the workbook does not yet contain row-by-row execution evidence in those fields. These fields should be populated before the spreadsheet is used as a fully auditable execution report.

## 3. Testing Scope

The 44 modules cover, among other areas:

- Main Menu, Character Selection, Pause Menu, Game Over.
- Movement, combat, health, armor, invincibility frames, projectiles, and bombs.
- Character-specific mechanics for Pyrois, Olaf, Miya, Charlotte, Yugi, Doraemon, Hoshimi Miyabi, Lương Thơ, and Ada Wong.
- Normal enemies, advanced enemy AI, Elite enemies, Werewolf, and boss encounters.
- Dungeon generation, rooms, room locks, traps, chests, items, inventory, equipment, perks, and enchantments.
- Shops, wandering merchants, coins, Guild Hall, NPCs, HUD, tutorial, cutscenes, replay/history, seed management, audio, and balance data.

The Excel workbook is the source of truth for the complete list of 503 test case IDs, preconditions, steps, expected results, and current statuses.

## 4. Defect Reports and Test Case Traceability

### 4.1 Inventory of Jira exports

The supplied QA archive contains **13 Jira export files**:

`SPK-1`, `SPK-2`, `SPK-3`, `SPK-4`, `SPK-5`, `SPK-7`, `SPK-8`, `SPK-9`, `SPK-10`, `SPK-11`, `SPK-12`, `SPK-13`, and `SPK-14`.

`SPK-6` is not present in the supplied archive. Consequently, this README does not invent or infer its title, defect, or test case mapping.

Of the 13 available exports, `SPK-2` is explicitly marked **Not A Bug** in Jira. The other 12 exports are issue reports of type Bug, although `SPK-3` concerns a documentation/data discrepancy that needs to be distinguished from a confirmed gameplay defect.

### 4.2 Defect-to-test-case mapping

The mapping below was checked against the 503 IDs in the supplied Excel workbook. “Direct” means the test case checks the reported behavior. “Related/partial” means the case checks an adjacent behavior but does not fully reproduce the reported defect. “Missing” means a dedicated test case should be added.

| Jira ID | Reported issue | Matching test case(s) in the 503-case suite | Traceability assessment |
|---|---|---|---|
| `SPK-1` | Orc cannot attack the player when the player is below the Orc within 35 px. | `TC-EN-02` | **Related/partial.** `TC-EN-02` checks Orc melee damage, but does not explicitly test the below-the-Orc position or the 35 px boundary. The older changelog refers to `TC-EN-01`, but in the current workbook `TC-EN-01` is the Orc basic-stats case. |
| `SPK-2` | Hotbar is clipped after resizing the game window. | `TC-SY-03` | The Jira export is marked **Not A Bug**. Keep it in the history, but exclude it from confirmed defect counts. |
| `SPK-3` | Pyrois in-game stats do not match the README. | `TC-PY-01` | **Direct documentation/data check.** The Jira report originally expected HP 5, while the current test case expects HP 4, Armor 4, Speed 150, and Damage 1. This suggests the expected value or README was revised. Reconcile the README and the approved game balance data; do not count this as a current gameplay failure solely from the old report. |
| `SPK-4` | Orc Rider stops chasing/attacking when Miya stands in a specific corner, allowing a risk-free kill. | `TC-BS-07`, `TC-BS-08`, `TC-BS-09` | **Direct/related.** These cover Orc Rider behavior, dash, and hammer-spin attacks. The corner/pathfinding exploit should be retained as a separate regression scenario because the existing cases do not explicitly name that corner position. |
| `SPK-5` | Miya's arrow appears from her feet instead of the bow. | `TC-MI-02` | **Direct/partial.** `TC-MI-02` checks shooting toward the mouse, but its expected result does not explicitly assert that the projectile originates at the bow. Add a muzzle/spawn-origin assertion. |
| `SPK-7` | Doraemon's basic attack passes through wooden crates. | `TC-MI-05`, `TC-MP-08`, `TC-MV-05` | **Related only; no dedicated Doraemon test.** These cover projectile-wall collision, crate/decoration placement, and wall collision, but do not verify Doraemon's attack against a wooden crate. Add a dedicated Doraemon obstacle-collision case. |
| `SPK-8` | Player at the edge of a spike row takes no damage while the spikes are active. | `TC-SP-02`; supporting cases `TC-SP-01`, `TC-SP-06` | **Direct/related.** `TC-SP-02` checks damage while standing on the trap; `TC-SP-01` checks the warning phase; `TC-SP-06` helps rule out invincibility frames. Add an explicit edge-position variation. |
| `SPK-9` | Orc Rider cannot damage the player standing directly below the boss. | `TC-BS-07`, `TC-BS-08`, `TC-BS-09` | **Direct/related.** The three cases cover boss behavior and attacks, but should explicitly verify damage-hitbox coverage when the player stands below the boss and inside the visible warning area. |
| `SPK-10` | Enemies remain inactive while the player enters and moves around the combat-room perimeter. | `TC-RM-01`, `TC-RM-03`, `TC-RM-05` | **Direct/related.** These cover room locking, inability to leave a locked room, and enemy activation. Add an explicit perimeter/activation-boundary scenario. |
| `SPK-11` | Controls & Mechanics modal overflows the screen and clips the Close button. | No dedicated matching test case. | **Missing.** The suite needs a responsive-layout test for the Controls & Mechanics modal, text wrapping, and Close-button visibility at supported resolutions. |
| `SPK-12` | Enemy deals damage before the attack animation becomes visible. | `TC-EN-01`, `TC-EN-02`, `TC-EN-05`, `TC-EN-11` | **Related; `TC-EN-02` is the closest direct case.** The other cases cover enemy stats, post-armor-break rage damage, and multiple-enemy attacks. Add a test that checks attack-animation timing against the actual damage frame. |
| `SPK-13` | Ada Wong's bullets spawn below the character instead of at the pistol muzzle. | `TC-ADA-02` (partial); Jira export also names automated tests `AW-08` and `AW-09`. | **Partial; no exact manual case.** `TC-ADA-02` checks firing direction, speed, and range, but does not explicitly check the muzzle spawn position. Add a dedicated projectile-origin assertion. |
| `SPK-14` | Ada Wong's character sprite is oversized in the Guild Hall selection area. | `TC-ADA-01` (partial); Jira export references `tests/test_hall_select.gd`. | **Partial; no exact manual case.** `TC-ADA-01` verifies that Ada appears in the character-selection list, not that the Guild Hall preview scale and alignment match the other characters. Add a visual-scale/layout case. |

### 4.3 Important interpretation

The Jira reports are historical defect records. Their `To Do` status does not by itself prove that the same defect still fails in the latest build. Conversely, a test case marked `Đạt` in the current spreadsheet does not prove that a historical defect was fixed unless the retest build, actual result, tester, and date are recorded.

The latest workbook marks all 503 cases as `Đạt`, while the supplied Jira exports still show several reports as `To Do`. Treat these as two separate records until each relevant Jira issue has a documented retest and verification result.

### 4.4 Recommended test cases to close coverage gaps

The following are proposed additions, not existing IDs:

| Proposed ID | Scenario to add | Related Jira issue |
|---|---|---|
| `TC-EN-13` | Orc melee attack works when the player is above, below, left, or right of the Orc at the intended range, including the 35 px boundary. | `SPK-1` |
| `TC-DR-37` | Doraemon's basic attack is blocked by wooden crates and other intended solid obstacles. | `SPK-7` |
| `TC-SP-08` | Player standing at each edge of an active spike row receives the expected damage, unless valid I-frames are active. | `SPK-8` |
| `TC-BS-13` | Orc Rider's chase/pathfinding works when the player stands in the previously reported corner. | `SPK-4` |
| `TC-BS-14` | Orc Rider attack hitboxes damage the player at valid positions inside the visible warning area, including directly below the boss. | `SPK-9` |
| `TC-RM-08` | Combat room activates and locks correctly when the player enters and follows the room perimeter. | `SPK-10` |
| `TC-UI-16` | Controls & Mechanics modal fits supported resolutions, wraps long text, and keeps the Close button accessible. | `SPK-11` |
| `TC-EN-14` | Enemy damage is applied at the intended attack impact frame, not before the attack animation becomes visible. | `SPK-12` |
| `TC-ADA-18` | Ada Wong's bullet spawns at the pistol muzzle when aiming left/right and while moving. | `SPK-13` |
| `TC-ADA-19` | Ada Wong's Guild Hall preview has consistent scale, feet alignment, and spacing relative to the other characters. | `SPK-14` |
| `TC-MI-11` | Miya's arrow originates at the bow/muzzle while aiming in different directions. | `SPK-5` |

The proposed IDs should be checked against the team's naming convention before being added to the spreadsheet.

## 5. Test Case Documentation

The main test case workbook contains the full test design and execution status. The CSV file is provided for machine-readable use.

Each test case includes:

- Test Case ID.
- Module and function.
- Test title.
- Preconditions.
- Test steps and test data.
- Expected result.
- Test type and priority.
- Actual result, status, tester, execution date, and notes.

The Excel and CSV versions should be kept synchronized.

## 6. Regression Testing

After a developer reports a fix:

1. Reproduce the original defect on the affected build, where possible.
2. Verify the fix using the original test case and the dedicated scenario.
3. Run related regression cases listed in the traceability table.
4. Record the build/commit, actual result, tester, date, and evidence.
5. Update the Jira issue only after the retest result is known.

A Jira issue should not be treated as verified merely because a fix was announced or merged.

## 7. Game Balance Analysis

The QA branch includes four documented balance proposals:

- Balance v1.0 — General Gameplay Balance.
- Balance v1.1 — Character, Perk, and Enchant Balance.
- Balance v1.2 — Ada Wong Balance.
- Balance v1.3 — Gorzak Boss Balance.

Each proposal records the observed issue, proposed parameter changes, rationale, expected gameplay impact, and implementation status. A proposal must be distinguished from a change that has actually been implemented and verified.

## 8. QA Deliverables

- 503 test cases across 44 modules.
- Test execution status and test case spreadsheet/CSV.
- Jira defect exports and supporting evidence.
- Defect-to-test-case traceability.
- Regression-testing records.
- Four gameplay balance proposals.
- QA changelog and documentation.

## 9. QA Contribution

`bao222cld` contributed to the project through test design, manual and exploratory testing, defect reporting, test evidence collection, regression planning, gameplay balance analysis, and QA documentation.

These activities help the development team identify defects, improve gameplay quality, and maintain a traceable quality-assurance process.

---

**Maintained by:** `bao222cld`  
**Project:** Keep Fighting And Earning  
**Branch:** `qa/test-suite`
