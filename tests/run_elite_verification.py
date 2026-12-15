"""Shared, fail-closed Elite gate for CI and run_tests.bat (stdlib only).

Each process gets a fresh save profile. Logs, exact commands, exit codes and
trace comparisons remain under ignored .godot/elite_verification/run-*.
"""
import argparse
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import uuid

ROOT = Path(__file__).resolve().parents[1]
ELITE = {
    'test_elite_enemy_modifier': 'ELITE MODIFIER RESULTS',
    'test_elite_selection': 'ELITE SELECTION RESULTS',
    'test_elite_enemy_red': 'ELITE RED RESULTS',
    'test_elite_enemy_runtime': 'ELITE RUNTIME RESULTS',
    'test_elite_visual': 'ELITE VISUAL RESULTS',
    'test_elite_reward': 'ELITE REWARD RESULTS',
}
REGRESSIONS = {
    'test_ada_wong': 'ADA WONG RESULTS',
    'test_ada_elite_integration': 'ADA ELITE RESULTS',
    'test_enemy_floor_balance': 'ENEMY FLOOR RESULTS',
    'test_enemy_ai_integration': '[SUMMARY] Enemy AI integration',
    'test_tactical_navigation_contract': '[SUMMARY] Tactical navigation contract',
    'test_enemy_attack_timing': 'ATTACK TIMING RESULTS',
    'test_dungeon_generator_unit': '[SUMMARY] UNIT TESTS',
    'test_issue75_acceptance': 'ACCEPTANCE RESULTS',
    'test_coins': 'TEST RESULTS',
    'test_replay_security': 'TEST RESULTS',
}
TRACE_SUITES = {'test_elite_selection', 'test_elite_enemy_runtime', 'test_elite_reward'}


def analyze(output, code, marker, windows=False):
    # Godot's Windows console may color even redirected output. Parse its text.
    output = re.sub(r'\x1b\[[0-?]*[ -/]*[@-~]', '', output)
    errors, warnings = [], []
    for line in output.splitlines():
        stripped = line.strip()
        # Known Windows startup diagnostic, also present before this feature.
        # Exact text only; never exempts script/resource errors or Linux CI.
        if windows and stripped == 'ERROR: Failed to read the root certificate store.':
            warnings.append(stripped)
        elif re.match(r'(SCRIPT ERROR:|ERROR:|\[FAIL\]|\[RUNTIME\]|FAIL[!:])', stripped):
            errors.append(stripped)
    if code != 0:
        errors.append(f'Godot exit code {code}')
    summaries = [line.strip() for line in output.splitlines() if marker in line]
    pattern = re.escape(marker) + r':\s+(\d+)\s+(?:PASSED|passed)\s*[,|]\s*(\d+)\s+(?:FAILED|failed)(?:; 0 runtime errors)?'
    matches = [re.fullmatch(pattern, line) for line in summaries]
    counts = None
    if len(matches) != 1 or matches[0] is None:
        errors.append('Missing, malformed or duplicate result summary: ' + marker)
    else:
        counts = [int(value) for value in matches[0].groups()]
        if counts[0] <= 0 or counts[1] != 0:
            errors.append('Expected positive PASS count and zero failures')
    traces = [line for line in output.splitlines() if line.startswith('[TRACE]')]
    return dict(errors=errors, warnings=warnings, counts=counts, traces=traces)


def run_process(command, profile, log, timeout):
    env = os.environ.copy()
    for key in ('APPDATA', 'LOCALAPPDATA', 'XDG_DATA_HOME', 'XDG_CONFIG_HOME', 'XDG_CACHE_HOME'):
        folder = profile / key.lower()
        folder.mkdir(parents=True, exist_ok=True)
        env[key] = str(folder)
    try:
        result = subprocess.run(command, cwd=ROOT, env=env, stdout=subprocess.PIPE,
                                stderr=subprocess.STDOUT, timeout=timeout)
        output = result.stdout.decode('utf-8', errors='replace')
        code = result.returncode
    except subprocess.TimeoutExpired as exc:
        output = (exc.stdout or b'').decode('utf-8', errors='replace') + '\n[FAIL] Process timeout\n'
        code = 124
    except OSError as exc:
        output, code = '[FAIL] Cannot execute Godot: ' + str(exc), 127
    log.write_text(output, encoding='utf-8')
    return output, code


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--godot', default=os.environ.get('GODOT_BIN', 'godot'))
    parser.add_argument('--cross-fps', action='store_true')
    parser.add_argument('--import-project', action='store_true')
    parser.add_argument('--regressions', action='store_true')
    parser.add_argument('--timeout', type=int, default=300)
    args = parser.parse_args()
    if args.timeout <= 0:
        parser.error('--timeout must be positive')
    executable = shutil.which(args.godot) or args.godot
    base = ROOT / '.godot' / 'elite_verification'
    base.mkdir(parents=True, exist_ok=True)
    work = base / ('run-' + uuid.uuid4().hex)
    work.mkdir()
    results = []
    comparisons = []
    print('Elite evidence: ' + str(work), flush=True)
    if args.import_project:
        command = [executable, '--headless', '--editor', '--path', str(ROOT), '--import', '--quit']
        output, code = run_process(command, work / 'profiles' / 'import', work / 'import.log', args.timeout)
        diagnostics = analyze(output, code, '__IMPORT_HAS_NO_SUITE_SUMMARY__', os.name == 'nt')
        errors = [error for error in diagnostics['errors'] if not error.startswith('Missing, malformed')]
        results.append(dict(suite='import', command=command, exit_code=code, errors=errors,
                            warnings=diagnostics['warnings'], counts=None))
        if errors:
            (work / 'results.json').write_text(json.dumps(dict(results=results), indent=2), encoding='utf-8')
            print('Import failed: ' + str(errors), flush=True)
            return code if code > 0 else 1
    suites = dict(ELITE)
    if args.regressions:
        suites.update(REGRESSIONS)
    for suite, marker in suites.items():
        fps_values = [30, 144] if args.cross_fps and suite in TRACE_SUITES else [None]
        suite_results = []
        for fps in fps_values:
            label = suite + ('_' + str(fps) if fps else '')
            command = [executable, '--headless', '--path', str(ROOT)]
            if fps:
                command += ['--max-fps', str(fps)]
            if suite == 'test_elite_enemy_modifier':
                command += ['--script', 'res://tests/' + suite + '.gd']
            else:
                command += ['res://tests/' + suite + '.tscn']
            output, code = run_process(command, work / 'profiles' / label, work / (label + '.log'), args.timeout)
            evidence = analyze(output, code, marker, os.name == 'nt')
            if suite in TRACE_SUITES and not evidence['traces']:
                evidence['errors'].append('Missing nonempty deterministic trace')
            result = dict(suite=suite, fps=fps, command=command, exit_code=code, **evidence)
            results.append(result)
            suite_results.append(result)
            print(f'{label}: counts={evidence["counts"]} exit={code} errors={evidence["errors"]}', flush=True)
        if len(suite_results) == 2:
            equal = bool(suite_results[0]['traces']) and suite_results[0]['traces'] == suite_results[1]['traces']
            comparisons.append(dict(suite=suite, matching_nonempty_traces=equal))
            print(f'{suite}: 30/144 trace match={equal}', flush=True)
    (work / 'results.json').write_text(json.dumps(dict(results=results, comparisons=comparisons), indent=2), encoding='utf-8')
    failures = [result for result in results if result['errors']]
    # Preserve a failed process code; log/summary/trace failures with exit 0 use 1.
    if failures:
        code = failures[0]['exit_code']
        return code if 0 < code < 256 else 1
    return int(any(not comparison['matching_nonempty_traces'] for comparison in comparisons))


if __name__ == '__main__':
    raise SystemExit(main())
