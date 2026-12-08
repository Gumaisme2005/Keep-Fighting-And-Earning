"""The same parser is used on real processes in CI and the Windows runner."""
import unittest
from unittest.mock import patch
import subprocess
from contextlib import contextmanager
from contextlib import redirect_stdout
import io
import uuid
from pathlib import Path

from run_elite_verification import ROOT, ELITE, analyze, main, run_process

MARKER = 'ELITE RUNTIME RESULTS'
GOOD = MARKER + ': 655 PASSED, 0 FAILED\n'


@contextmanager
def profile_folder():
    # Default directory permissions also work with restricted Windows tokens.
    root = ROOT / '.godot' / 'elite_verification' / ('parser-' + uuid.uuid4().hex)
    root.mkdir(parents=True)
    yield root


class EliteRunnerTests(unittest.TestCase):
    def test_valid(self):
        self.assertEqual(analyze(GOOD, 0, MARKER)['errors'], [])

    def test_failed_process_even_with_good_summary(self):
        self.assertTrue(analyze(GOOD, 7, MARKER)['errors'])

    def test_missing_or_invalid_or_duplicate_summary(self):
        for output in ['', 'Engine started', GOOD + GOOD, GOOD.replace('655', '0'),
                       GOOD.replace('0 FAILED', '1 FAILED'), GOOD.replace('RESULTS:', 'RESULTS')]:
            with self.subTest(output=output):
                self.assertTrue(analyze(output, 0, MARKER)['errors'])

    def test_errors_with_success_exit_and_summary(self):
        for error in ['SCRIPT ERROR: Parse Error: bad script', 'ERROR: Failed loading resource',
                      '  [FAIL] bad HP', '\t[RUNTIME] use after free', 'ERROR: cert not recognized']:
            with self.subTest(error=error):
                self.assertTrue(analyze(error + '\n' + GOOD, 0, MARKER)['errors'])

    def test_windows_certificate_exception_is_exact_and_platform_specific(self):
        output = 'ERROR: Failed to read the root certificate store.\n' + GOOD
        self.assertTrue(analyze(output, 0, MARKER)['errors'])
        result = analyze(output, 0, MARKER, windows=True)
        self.assertFalse(result['errors'])
        self.assertEqual(len(result['warnings']), 1)
        self.assertTrue(analyze(output.replace('store.', 'store. script failed'), 0, MARKER, windows=True)['errors'])

    def test_trace_extraction(self):
        result = analyze('[TRACE] stable\n' + GOOD, 0, MARKER)
        self.assertEqual(result['traces'], ['[TRACE] stable'])

    def test_ansi_cannot_hide_errors_or_summary(self):
        self.assertFalse(analyze('\x1b[32m' + GOOD + '\x1b[0m', 0, MARKER)['errors'])
        self.assertTrue(analyze('\x1b[31mERROR: Failed loading resource\x1b[0m\n' + GOOD, 0, MARKER)['errors'])

    def test_runtime_summary(self):
        marker = '[SUMMARY] Enemy AI integration'
        self.assertFalse(analyze(marker + ': 48 passed, 0 failed; 0 runtime errors', 0, marker)['errors'])
        self.assertTrue(analyze(marker + ': 48 passed, 0 failed; 1 runtime errors', 0, marker)['errors'])

    def test_process_timeout_and_isolated_profiles(self):
        with profile_folder() as folder:
            root = Path(folder)
            with patch('run_elite_verification.subprocess.run', side_effect=subprocess.TimeoutExpired(['godot'], 1, output=b'partial')) as run:
                output, code = run_process(['godot'], root / 'profile', root / 'log', 1)
            self.assertEqual(code, 124)
            self.assertIn('[FAIL] Process timeout', output)
            self.assertTrue(root.joinpath('log').is_file())
            for key in ['APPDATA', 'LOCALAPPDATA', 'XDG_DATA_HOME', 'XDG_CONFIG_HOME', 'XDG_CACHE_HOME']:
                self.assertTrue(Path(run.call_args.kwargs['env'][key]).is_relative_to(root))

    def test_launch_failure(self):
        with profile_folder() as folder:
            root = Path(folder)
            with patch('run_elite_verification.subprocess.run', side_effect=FileNotFoundError('missing')):
                output, code = run_process(['missing'], root / 'profile', root / 'log', 1)
            self.assertEqual(code, 127)
            self.assertTrue(analyze(output, code, MARKER)['errors'])

    def run_gate(self, mode):
        def fake_process(command, profile, log, timeout):
            suite = Path(command[-1]).stem
            output = ELITE[suite] + ': 1 PASSED, 0 FAILED\n'
            if mode != 'missing_trace':
                value = command[command.index('--max-fps') + 1] if mode == 'mismatch' and '--max-fps' in command else 'stable'
                output += '[TRACE] ' + suite + ' ' + value + '\n'
            return output, 23 if mode == 'exit23' and suite == 'test_elite_enemy_modifier' else 0
        with profile_folder() as root, patch('run_elite_verification.ROOT', root), \
             patch('sys.argv', ['runner', '--godot', 'fake-godot', '--cross-fps']), \
             patch('run_elite_verification.run_process', side_effect=fake_process) as run, \
             redirect_stdout(io.StringIO()):
            code = main()
        self.assertEqual(run.call_count, 9)  # All six suites, three at both FPS.
        commands = [call.args[0] for call in run.call_args_list]
        self.assertEqual({Path(command[-1]).stem for command in commands}, set(ELITE))
        self.assertEqual(set(ELITE), {'test_elite_enemy_modifier', 'test_elite_selection',
                                    'test_elite_enemy_red', 'test_elite_enemy_runtime',
                                    'test_elite_visual', 'test_elite_reward'})
        for suite in ['test_elite_selection', 'test_elite_enemy_runtime', 'test_elite_reward']:
            self.assertEqual([command[command.index('--max-fps') + 1] for command in commands
                              if Path(command[-1]).stem == suite], ['30', '144'])
        self.assertEqual(sum('--script' in command for command in commands), 1)
        self.assertEqual(len({call.args[1] for call in run.call_args_list}), 9)
        return code

    def test_gate_runs_all_suites_and_preserves_failed_exit_code(self):
        self.assertEqual(self.run_gate('exit23'), 23)

    def test_gate_rejects_missing_or_mismatched_traces(self):
        self.assertEqual(self.run_gate('missing_trace'), 1)
        self.assertEqual(self.run_gate('mismatch'), 1)

    def test_gate_accepts_matching_nonempty_traces(self):
        self.assertEqual(self.run_gate('matching'), 0)


if __name__ == '__main__':
    unittest.main()
