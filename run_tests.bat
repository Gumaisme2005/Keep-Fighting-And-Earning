@echo off
setlocal EnableDelayedExpansion
cd /d "%~dp0"

title Keep Fighting And Earning - Automated Test Suite

if not exist "!GODOT_BIN!" (
    for %%I in (godot.exe godot4.exe) do (
        if not "%%~$PATH:I"=="" set "GODOT_BIN=%%~$PATH:I"
    )
)
if not exist "!GODOT_BIN!" (
    echo [ERROR] Godot executable not found. Set GODOT_BIN or add godot.exe to PATH.
    pause
    exit /b 1
)

echo ==================================================================
echo   KEEP FIGHTING AND EARNING - AUTOMATED TEST SUITE
echo   Godot: !GODOT_BIN!
echo ==================================================================

echo.
echo [Elite] Running all six Elite suites, Selection, Runtime and Reward at 30/144 FPS...
where py >nul 2>&1
if !ERRORLEVEL! EQU 0 (
    py -3 tests\run_elite_verification.py --godot "!GODOT_BIN!" --cross-fps
) else (
    python tests\run_elite_verification.py --godot "!GODOT_BIN!" --cross-fps
)
if !ERRORLEVEL! NEQ 0 (
    echo [FAILED] Elite verification failed. See .godot\elite_verification for evidence.
    exit /b !ERRORLEVEL!
)

echo.
echo [1/32] Running Unit Tests (UT-01 .. UT-13)...
"!GODOT_BIN!" --headless --path . "res://tests/test_dungeon_generator_unit.tscn"
if !ERRORLEVEL! NEQ 0 (
    echo [FAILED] Unit Tests failed.
    pause
    exit /b 1
)

echo.
echo [2/32] Running Property-Based Tests (100 Seeds x 5 Invariants)...
"!GODOT_BIN!" --headless --path . "res://tests/test_dungeon_properties.tscn"
if !ERRORLEVEL! NEQ 0 (
    echo [FAILED] Property Tests failed.
    pause
    exit /b 1
)

echo.
echo [3/32] Running Combat Regression Tests (5 hitbox directions)...
"!GODOT_BIN!" --headless --path . "res://tests/test_orc_battle.tscn"
if !ERRORLEVEL! NEQ 0 (
    echo [FAILED] Combat Regression Tests failed.
    pause
    exit /b 1
)

echo.
echo [4/32] Running directional contacts at 30 and 144 FPS...
call :orc_directional
if errorlevel 1 (
    exit /b 1
)

echo.
echo [5/32] Running Dungeon Generator Performance Benchmark...
"!GODOT_BIN!" --headless --path . "res://tests/benchmark_dungeon_generator.tscn"
if !ERRORLEVEL! NEQ 0 (
    echo [FAILED] Dungeon Benchmark failed.
    pause
    exit /b 1
)

echo.
echo [6/32] Running Skeleton King Boss Arena Tests (SK-01 .. SK-17)...
"!GODOT_BIN!" --headless --path . "res://tests/test_skeleton_king.tscn"
if !ERRORLEVEL! NEQ 0 (
    echo [FAILED] Skeleton King Tests failed.
    pause
    exit /b 1
)

echo.
echo [7/32] Running Chimera Scorpion Boss Tests (SC-01 .. SC-29)...
"!GODOT_BIN!" --headless --path . "res://tests/test_scorpion.tscn"
if !ERRORLEVEL! NEQ 0 (
    echo [FAILED] Chimera Scorpion Tests failed.
    pause
    exit /b 1
)

echo.
echo [8/32] Running Orc Warlord Boss Tests (OW-01 .. OW-27)...
"!GODOT_BIN!" --headless --path . "res://tests/test_orc_warlord.tscn"
if !ERRORLEVEL! NEQ 0 (
    echo [FAILED] Orc Warlord Tests failed.
    pause
    exit /b 1
)

echo.
echo [9/32] Running Doraemon Hero Tests (49 checks: gadgets, friends, supers)...
"!GODOT_BIN!" --headless --path . "res://tests/test_doraemon.tscn"
if !ERRORLEVEL! NEQ 0 (
    echo [FAILED] Doraemon Tests failed.
    pause
    exit /b 1
)

echo.
echo [10/32] Running Yugi Atem Hero Tests (animations and combat abilities)...
"!GODOT_BIN!" --headless --path . "res://tests/test_yugi.tscn"
if !ERRORLEVEL! NEQ 0 (
    echo [FAILED] Yugi Atem Tests failed.
    pause
    exit /b 1
)

echo.
echo [11/32] Running Werewolf Functional and Integration Tests (50 checks)...
"!GODOT_BIN!" --headless --path . "res://tests/test_werewolf.tscn"
if !ERRORLEVEL! NEQ 0 (
    echo [FAILED] Werewolf Tests failed.
    pause
    exit /b 1
)

echo.
echo [12/32] Running MOBA HUD, Stacking and Equipment Tests (15 groups: drag-and-drop, polymorphic equip dict, tooltip expert, anti-shift, anti-duplicate)...
"!GODOT_BIN!" --headless --path . "res://tests/test_moba_hud_and_inventory.tscn"
if !ERRORLEVEL! NEQ 0 (
    echo [FAILED] MOBA HUD and Inventory Tests failed.
    pause
    exit /b 1
)

echo.
echo [13/32] Chay Hoshimi Miyabi Hero Tests (18 checks: combo, dash, Frost Wave, Frost Bloom, spirit)...
"!GODOT_BIN!" --headless --path . "res://tests/test_miyabi.tscn"
if !ERRORLEVEL! NEQ 0 (
    echo [THAT BAI] Miyabi Tests gap loi!
    pause
    exit /b 1
)

echo.
echo [14/32] Chay Luong Tho Hero Tests (15 checks: stance, combo, Twin Barrels, White Moon)...
"!GODOT_BIN!" --headless --path . "res://tests/test_luong_tho.tscn"
if !ERRORLEVEL! NEQ 0 (
    echo [THAT BAI] Luong Tho Tests gap loi!
    pause
    exit /b 1
)

echo.
echo [15/32] Running Projectile Obstacle Regression Tests (11 checks)...
"!GODOT_BIN!" --headless --path . "res://tests/test_projectile_obstacles.tscn"
if !ERRORLEVEL! NEQ 0 (
    echo [FAILED] Projectile Obstacle Tests failed.
    pause
    exit /b 1
)

echo.
echo [16/32] Running Perk System Tests (Step 1 & Step 2 Verification)...
"!GODOT_BIN!" --headless --path . "res://tests/test_perk_system.tscn"
if !ERRORLEVEL! NEQ 0 (
    echo [FAILED] Perk System Tests failed.
    pause
    exit /b 1
)

echo.
echo [17/32] Running Replay Security Tests (Memory protection & Frame limits)...
"!GODOT_BIN!" --headless --path . "res://tests/test_replay_security.tscn"
if !ERRORLEVEL! NEQ 0 (
    echo [FAILED] Replay Security Tests failed.
    pause
    exit /b 1
)

echo.
echo [18/32] Running Coin Drop and Pickup Tests (drops, magnet, fallen hero)...
"!GODOT_BIN!" --headless --path . "res://tests/test_coins.tscn"
if !ERRORLEVEL! NEQ 0 (
    echo [FAILED] Coin Tests failed.
    pause
    exit /b 1
)

echo.
echo [19/32] Running Guild Hall Tests (scene, walls, minimap, no T key)...
"!GODOT_BIN!" --headless --path . "res://tests/test_guild_hall.tscn"
if !ERRORLEVEL! NEQ 0 (
    echo [FAILED] Guild Hall Tests failed.
    pause
    exit /b 1
)

echo.
echo [20/32] Running Guild Hall Character Select Tests (panel, start, ESC, hall_selecting)...
"!GODOT_BIN!" --headless --path . "res://tests/test_hall_select.tscn"
if !ERRORLEVEL! NEQ 0 (
    echo [FAILED] Character Select Tests failed.
    pause
    exit /b 1
)

echo.
echo [21/32] Running Rune Sword Portal Tests (hall to floor 1, replay buffer)...
"!GODOT_BIN!" --headless --path . "res://tests/test_rune_portal.tscn"
if !ERRORLEVEL! NEQ 0 (
    echo [FAILED] Rune Portal Tests failed.
    pause
    exit /b 1
)

echo.
echo [22/32] Running Blacksmith Shop Tests (buy, sell, equip, stock reset per run)...
"!GODOT_BIN!" --headless --path . "res://tests/test_shop.tscn"
if !ERRORLEVEL! NEQ 0 (
    echo [FAILED] Blacksmith Shop Tests failed.
    pause
    exit /b 1
)

echo.
echo [23/32] Running Mage Perk Shop Tests...
"!GODOT_BIN!" --headless --path . "res://tests/test_mage_shop.tscn"
if !ERRORLEVEL! NEQ 0 (
    echo [FAILED] Mage Shop Tests failed.
    pause
    exit /b 1
)

echo.
echo [24/32] Running Alchemist Potion Shop Tests...
"!GODOT_BIN!" --headless --path . "res://tests/test_potion_shop.tscn"
if !ERRORLEVEL! NEQ 0 (
    echo [FAILED] Potion Shop Tests failed.
    pause
    exit /b 1
)

echo.
echo [25/32] Running Persistent Wallet Tests (save, backup, replay safety)...
"!GODOT_BIN!" --headless --path . "res://tests/test_wallet.tscn"
if !ERRORLEVEL! NEQ 0 (
    echo [FAILED] Persistent Wallet Tests failed.
    pause
    exit /b 1
)

echo.
echo [26/32] Running Wandering Merchant Tests (Joanna / Eleonore shops on floors 3, 6, 9...)...
"!GODOT_BIN!" --headless --path . "res://tests/test_wandering_merchant.tscn"
if !ERRORLEVEL! NEQ 0 (
    echo [FAILED] Wandering Merchant Tests failed.
    pause
    exit /b 1
)

echo.
echo [27/32] Running Main Menu Modal Layout Tests (Controls, Lore, Seeds fit the window - SPK-11)...
"!GODOT_BIN!" --headless --path . "res://tests/test_main_menu_modals.tscn"
if !ERRORLEVEL! NEQ 0 (
    echo [FAILED] Main Menu Modal Layout Tests failed.
    pause
    exit /b 1
)

echo.
echo [28/32] Running Yugi Audio Tests (summon, voice and Q card sounds from the MUGEN Yami Yugi)...
"!GODOT_BIN!" --headless --path . "res://tests/test_yugi_audio.tscn"
if !ERRORLEVEL! NEQ 0 (
    echo [FAILED] Yugi Audio Tests failed.
    pause
    exit /b 1
)

echo.
echo [29/32] Running Miyabi and Luong Tho Sound Effect Tests (synthesised frost / gunblade sounds)...
"!GODOT_BIN!" --headless --path . "res://tests/test_hero_sfx.tscn"
if !ERRORLEVEL! NEQ 0 (
    echo [FAILED] Miyabi and Luong Tho Sound Effect Tests failed.
    pause
    exit /b 1
)

echo.
echo [30/32] Running Enemy Attack Animation and Hitbox Sync Tests (Issue #105)...
"!GODOT_BIN!" --headless --path . "res://tests/test_enemy_attack_timing.tscn"
if !ERRORLEVEL! NEQ 0 (
    echo [FAILED] Enemy Attack Timing Tests failed.
    pause
    exit /b 1
)

echo.
echo [31/32] Running Ada Wong Hero Tests (17 checks: pistol, 180-deg kick, neck-clamp takedown)...
"!GODOT_BIN!" --headless --path . "res://tests/test_ada_wong.tscn"
if !ERRORLEVEL! NEQ 0 (
    echo [FAILED] Ada Wong Tests failed.
    pause
    exit /b 1
)

echo.
echo [32/32] Running Pause and Game Over Seed Layout Tests (Issue #121)...
"!GODOT_BIN!" --headless --path . "res://tests/test_pause_gameover_seed_layout.tscn"
if !ERRORLEVEL! NEQ 0 (
    echo [FAILED] Pause and Game Over Seed Layout Tests failed.
    pause
    exit /b 1
)

echo.
echo [Ada/Elite] Running real-enemy compatibility tests...
"!GODOT_BIN!" --headless --path . "res://tests/test_ada_elite_integration.tscn"
if !ERRORLEVEL! NEQ 0 (
    echo [FAILED] Ada/Elite compatibility tests failed.
    exit /b !ERRORLEVEL!
)

echo.
echo ==================================================================
echo   [SUCCESS] ALL TEST SUITES PASSED 100%%
echo ==================================================================
pause
exit /b 0

:orc_directional
set "ORC_DIRECTIONAL_FPS=30/144"
set "ORC_DIRECTIONAL_LOG_DIR="
set "ORC_DIRECTIONAL_OWNED_DIR="
set "ORC_DIRECTIONAL_REASON=Cannot create a fresh temporary log directory."
if not defined TEMP goto :orc_directional_failed
for %%D in ("!TEMP!\orc-directional-!RANDOM!-!RANDOM!") do set "ORC_DIRECTIONAL_LOG_DIR=%%~fD"
if exist "!ORC_DIRECTIONAL_LOG_DIR!" goto :orc_directional_failed
mkdir "!ORC_DIRECTIONAL_LOG_DIR!"
if not !ERRORLEVEL! EQU 0 goto :orc_directional_failed
set "ORC_DIRECTIONAL_OWNED_DIR=!ORC_DIRECTIONAL_LOG_DIR!"
for %%F in (30 144) do (
    set "ORC_DIRECTIONAL_FPS=%%F"
    set "ORC_DIRECTIONAL_REASON=Godot process or log redirection failed."
    "!GODOT_BIN!" --headless --path . --max-fps %%F "res://tests/test_orc_directional_attack.tscn" > "!ORC_DIRECTIONAL_LOG_DIR!\%%F.log" 2>&1
    if errorlevel 1 goto :orc_directional_failed
    if not !ERRORLEVEL! EQU 0 goto :orc_directional_failed
    set "ORC_DIRECTIONAL_REASON=Missing or unreadable log."
    if not exist "!ORC_DIRECTIONAL_LOG_DIR!\%%F.log" goto :orc_directional_failed
    type "!ORC_DIRECTIONAL_LOG_DIR!\%%F.log" >nul
    if not !ERRORLEVEL! EQU 0 goto :orc_directional_failed
    rem The character class below contains a literal space and a literal TAB.
    rem FINDSTR has no alternation or POSIX whitespace classes; escape brackets.
    rem /B anchors every pattern without caret escaping under delayed expansion.
    set "ORC_DIRECTIONAL_REASON=Error-marker verification failed to execute or read the log."
    findstr /B /R /C:"[ 	]*SCRIPT ERROR:" /C:"[ 	]*ERROR:" /C:"[ 	]*\[FAIL\]" /C:"[ 	]*\[RUNTIME\]" "!ORC_DIRECTIONAL_LOG_DIR!\%%F.log" >nul
    if errorlevel 2 goto :orc_directional_failed
    if !ERRORLEVEL! EQU 0 (
        set "ORC_DIRECTIONAL_REASON=Runtime/script error or failed assertion detected."
        goto :orc_directional_failed
    )
    if not !ERRORLEVEL! EQU 1 goto :orc_directional_failed
    set "ORC_DIRECTIONAL_REASON=Completion-marker verification failed to execute or read the log."
    findstr /R /X /C:"ORC DIRECTIONAL RESULTS: [1-9][0-9]* PASSED, 0 FAILED" "!ORC_DIRECTIONAL_LOG_DIR!\%%F.log"
    if errorlevel 2 goto :orc_directional_failed
    if errorlevel 1 (
        set "ORC_DIRECTIONAL_REASON=Missing success completion marker with a positive PASS count and zero failures."
        goto :orc_directional_failed
    )
    if not !ERRORLEVEL! EQU 0 goto :orc_directional_failed
    set "ORC_DIRECTIONAL_REASON=Trace extraction failed to execute, read the log or write the trace."
    findstr /L /B /C:"[TRACE]" "!ORC_DIRECTIONAL_LOG_DIR!\%%F.log" > "!ORC_DIRECTIONAL_LOG_DIR!\%%F.trace"
    if errorlevel 2 goto :orc_directional_failed
    if errorlevel 1 (
        set "ORC_DIRECTIONAL_REASON=Missing determinism trace."
        goto :orc_directional_failed
    )
    if not !ERRORLEVEL! EQU 0 goto :orc_directional_failed
    set "ORC_DIRECTIONAL_REASON=Missing or empty determinism trace."
    if not exist "!ORC_DIRECTIONAL_LOG_DIR!\%%F.trace" goto :orc_directional_failed
    for %%T in ("!ORC_DIRECTIONAL_LOG_DIR!\%%F.trace") do if %%~zT EQU 0 goto :orc_directional_failed
)
set "ORC_DIRECTIONAL_FPS=30/144"
set "ORC_DIRECTIONAL_REASON=Trace comparison failed to execute or read both traces."
fc /B "!ORC_DIRECTIONAL_LOG_DIR!\30.trace" "!ORC_DIRECTIONAL_LOG_DIR!\144.trace"
if errorlevel 2 goto :orc_directional_failed
if errorlevel 1 (
    set "ORC_DIRECTIONAL_REASON=Nonempty 30/144 FPS determinism traces differ."
    goto :orc_directional_failed
)
if not !ERRORLEVEL! EQU 0 goto :orc_directional_failed
set "ORC_DIRECTIONAL_REASON=Temporary directory validation or cleanup failed."
rem Validate the absolute owned path and its TEMP parent before recursive deletion.
powershell -NoProfile -Command "$ErrorActionPreference='Stop'; $dir=[IO.Path]::GetFullPath($env:ORC_DIRECTIONAL_LOG_DIR); $tempRoot=[IO.Path]::GetFullPath($env:TEMP).TrimEnd('\'); if ($dir -ne $env:ORC_DIRECTIONAL_OWNED_DIR -or [IO.Path]::GetDirectoryName($dir) -ne $tempRoot -or [IO.Path]::GetFileName($dir) -notmatch '^orc-directional-[0-9]+-[0-9]+$') { throw 'Unsafe cleanup path' }; Remove-Item -LiteralPath $dir -Recurse -Force; if (Test-Path -LiteralPath $dir) { throw 'Cleanup incomplete' }"
if not !ERRORLEVEL! EQU 0 goto :orc_directional_failed
echo [PASS] Orc directional 30/144 FPS: matching nonempty traces; temporary logs removed.
exit /b 0

:orc_directional_failed
echo [FAILED] Orc directional !ORC_DIRECTIONAL_FPS! FPS: !ORC_DIRECTIONAL_REASON!
if defined ORC_DIRECTIONAL_LOG_DIR (
    echo Logs retained, when available: !ORC_DIRECTIONAL_LOG_DIR!
    for %%F in (30 144) do (
        echo --- %%F FPS log: !ORC_DIRECTIONAL_LOG_DIR!\%%F.log ---
        if exist "!ORC_DIRECTIONAL_LOG_DIR!\%%F.log" (
            type "!ORC_DIRECTIONAL_LOG_DIR!\%%F.log"
        ) else (
            echo [FAILED] Log missing or not created.
        )
    )
) else (
    echo [FAILED] No log path available: TEMP is not defined.
)
pause
exit /b 1
