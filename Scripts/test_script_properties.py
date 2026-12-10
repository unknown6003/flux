#!/usr/bin/env python3
"""Seeded property and edge-case tests for pure helpers in Scripts/.

Run: PYTHONDONTWRITEBYTECODE=1 python3 -B -m unittest Scripts/test_script_properties.py

Covers import_signing (input quoting, runner path validation, cleanup guards),
the Swift Testing log parsers, and probe_performance's timing helpers. Nothing
here needs macOS, Xcode, the network, or the real keychain.
"""
import contextlib
import importlib.util
import io
import math
import os
import random
import re
import statistics
import sys
import tempfile
import unittest
from pathlib import Path
from unittest import mock

sys.dont_write_bytecode = True
SCRIPTS = Path(__file__).resolve().parent
SEED = 20261210


def load(name, relative):
    for directory in (SCRIPTS, SCRIPTS / "rebuild"):
        if str(directory) not in sys.path:
            sys.path.insert(0, str(directory))
    spec = importlib.util.spec_from_file_location(name, SCRIPTS / relative)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


signing = load("flux_import_signing", "import_signing.py")
score = load("flux_menu_window_score", "rebuild/check_menu_window_score.py")
native_tests = load("flux_run_native_tests", "rebuild/run_native_tests.py")
performance = load("flux_probe_performance", "probe_performance.py")


def parse_security_line(data):
    """Parse the quoted tokens that security_input emits."""
    text = data.decode()
    assert text.endswith("\n") and "\n" not in text[:-1]
    tokens = re.findall(r'"((?:[^"\\]|\\.)*)"', text[:-1])
    assert " ".join('"%s"' % t for t in tokens) == text[:-1]
    return [re.sub(r"\\(.)", r"\1", t) for t in tokens]


class SecurityInputTests(unittest.TestCase):
    def capture(self, args):
        calls = []
        with mock.patch.object(signing, "run", lambda stage, command, data=None, **kw: calls.append((stage, command, data)) or b""):
            signing.security_input("stage", args)
        self.assertEqual(len(calls), 1)
        self.assertEqual(calls[0][1], [signing.SECURITY, "-i", "-q"])
        return parse_security_line(calls[0][2])

    def test_quoting_round_trips_random_arguments(self):
        rng = random.Random(SEED)
        alphabet = ['a', 'Z', '0', ' ', '"', "\\", "'", "$", "`", ";", "é", "💡", "-", "/", "*"]
        for _ in range(300):
            args = ["".join(rng.choice(alphabet) for _ in range(rng.randrange(0, 20))) for _ in range(rng.randrange(1, 10))]
            self.assertEqual(self.capture(args), args)

    def test_non_string_arguments_are_stringified(self):
        self.assertEqual(self.capture(["import", Path("/tmp/a b"), 5]), ["import", "/tmp/a b", "5"])

    def test_control_characters_are_refused_without_leaking_values(self):
        secret = "hunter2"
        for bad in ("\n", "\r", "\x00"):
            with mock.patch.object(signing, "run", side_effect=AssertionError("must not run")):
                with self.assertRaises(signing.SigningError) as caught:
                    signing.security_input("Import release identity", ["import", secret + bad + "x"])
            self.assertNotIn(secret, str(caught.exception))
            self.assertIn("Import release identity", str(caught.exception))

    def test_command_size_limits(self):
        with mock.patch.object(signing, "run", side_effect=AssertionError("must not run")):
            with self.assertRaises(signing.SigningError):
                signing.security_input("s", ["a"] * 33)
            with self.assertRaises(signing.SigningError):
                signing.security_input("s", ["x" * 4096])
        self.assertEqual(len(self.capture(["a"] * 32)), 32)
        self.assertEqual(len(self.capture(["x" * 4000])[0]), 4000)


class RunnerEnvironmentTests(unittest.TestCase):
    def environment(self, root, **overrides):
        values = {"GITHUB_ACTIONS": "true", "RUNNER_TEMP": str(root), "GITHUB_RUN_ID": "123",
                  "GITHUB_RUN_ATTEMPT": "2", "GITHUB_JOB": "native-release"}
        values.update(overrides)
        return mock.patch.dict(os.environ, values, clear=True)

    def test_valid_runner_paths(self):
        with tempfile.TemporaryDirectory() as temp, self.environment(temp), mock.patch.object(signing.sys, "platform", "darwin"):
            root, directory, owner = signing.runner_paths()
        self.assertEqual(root, Path(temp).resolve())
        self.assertEqual(directory, root / "flux-signing-123-2-native-release")
        self.assertEqual(owner, {"kind": "flux-release-signing", "version": 1, "run": "123", "attempt": "2", "job": "native-release"})

    def test_rejects_non_runner_hosts(self):
        with tempfile.TemporaryDirectory() as temp:
            with self.environment(temp), mock.patch.object(signing.sys, "platform", "linux"):
                with self.assertRaises(signing.SigningError):
                    signing.runner_paths()
            with self.environment(temp, GITHUB_ACTIONS="false"), mock.patch.object(signing.sys, "platform", "darwin"):
                with self.assertRaises(signing.SigningError):
                    signing.runner_paths()

    def test_rejects_invalid_runner_values(self):
        cases = [
            {"RUNNER_TEMP": ""}, {"RUNNER_TEMP": "relative/dir"}, {"RUNNER_TEMP": "/"}, {"RUNNER_TEMP": "/tmp\nx"},
            {"GITHUB_RUN_ID": ""}, {"GITHUB_RUN_ID": "12a"}, {"GITHUB_RUN_ID": "1 2"}, {"GITHUB_RUN_ATTEMPT": "-1"},
            {"GITHUB_JOB": ""}, {"GITHUB_JOB": "a/b"}, {"GITHUB_JOB": "../x"}, {"GITHUB_JOB": "a b"}, {"GITHUB_JOB": "job\n"},
        ]
        with tempfile.TemporaryDirectory() as temp, mock.patch.object(signing.sys, "platform", "darwin"):
            for override in cases:
                with self.subTest(override=override), self.environment(temp, **override):
                    with self.assertRaises(signing.SigningError):
                        signing.runner_paths()
            with self.environment(Path(temp) / "missing"):
                with self.assertRaises(OSError):
                    signing.runner_paths()

    def test_release_tag_detection(self):
        def check(env):
            with mock.patch.dict(os.environ, env, clear=True):
                return signing.release_tag()
        self.assertTrue(check({"GITHUB_REF": "refs/tags/v1.2.3"}))
        self.assertTrue(check({"GITHUB_REF_TYPE": "tag", "GITHUB_REF_NAME": "v9"}))
        self.assertFalse(check({}))
        self.assertFalse(check({"GITHUB_REF": "refs/heads/main"}))
        self.assertFalse(check({"GITHUB_REF": "refs/tags/release-1"}))
        self.assertFalse(check({"GITHUB_REF_TYPE": "tag", "GITHUB_REF_NAME": "release"}))
        self.assertFalse(check({"GITHUB_REF_TYPE": "branch", "GITHUB_REF_NAME": "v1"}))


class SigningFilesystemTests(unittest.TestCase):
    OWNER = {"kind": "flux-release-signing", "version": 1, "run": "1", "attempt": "1", "job": "j"}

    def make_run_directory(self, root, owner=None):
        directory = Path(root) / "flux-signing-1-1-j"
        directory.mkdir(mode=0o700)
        (directory / signing.MARKER).write_text(__import__("json").dumps(owner or self.OWNER))
        return directory

    def test_check_owned_rejects_links_and_wrong_types(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            regular = root / "file"
            regular.write_text("x")
            link = root / "link"
            link.symlink_to(regular)
            signing.check_owned(regular)
            signing.check_owned(root, directory=True)
            with self.assertRaises(signing.SigningError):
                signing.check_owned(link)
            with self.assertRaises(signing.SigningError):
                signing.check_owned(root)
            with self.assertRaises(signing.SigningError):
                signing.check_owned(regular, directory=True)

    def test_clean_removes_only_the_owned_run_directory(self):
        lock = ".fl" + signing.hashlib.sha1(signing.KEYCHAIN.encode()).hexdigest()[:8].upper()
        with tempfile.TemporaryDirectory() as temp:
            directory = self.make_run_directory(temp)
            (directory / signing.ARCHIVE).write_bytes(b"secret archive")
            (directory / lock).write_text("")
            signing.clean(directory, self.OWNER)
            self.assertFalse(directory.exists())
            signing.clean(directory, self.OWNER)  # already gone: no error

    def test_clean_refuses_another_run_and_unknown_files(self):
        with tempfile.TemporaryDirectory() as temp:
            directory = self.make_run_directory(temp)
            with self.assertRaises(signing.SigningError):
                signing.clean(directory, {**self.OWNER, "run": "2"})
            self.assertTrue(directory.exists(), "another run's directory must survive")
            (directory / "surprise.txt").write_text("keep me")
            with self.assertRaises(signing.SigningError):
                signing.clean(directory, self.OWNER)
            self.assertTrue((directory / "surprise.txt").exists())

    def test_clean_refuses_symlinked_directory(self):
        with tempfile.TemporaryDirectory() as temp:
            real = self.make_run_directory(temp)
            link = Path(temp) / "link"
            link.symlink_to(real)
            with self.assertRaises(signing.SigningError):
                signing.clean(link, self.OWNER)
            self.assertTrue(real.exists())

    def test_export_identity_appends_inside_runner_temp_only(self):
        with tempfile.TemporaryDirectory() as temp, tempfile.TemporaryDirectory() as outside:
            root = Path(temp).resolve()
            env_file = root / "github_env"
            env_file.write_text("EXISTING=1\n")
            with mock.patch.dict(os.environ, {"GITHUB_ENV": str(env_file)}):
                signing.export_identity(root, "ABCDEF", root / "release.keychain-db")
            self.assertEqual(env_file.read_text(), "EXISTING=1\nCODESIGN_IDENTITY=ABCDEF\nCODESIGN_KEYCHAIN=%s\n" % (root / "release.keychain-db"))
            stray = Path(outside) / "env"
            stray.write_text("")
            link = root / "link"
            link.symlink_to(env_file)
            for bad in ("", "relative", str(stray), str(link), str(root / "missing"), str(env_file) + "\nX"):
                with self.subTest(value=bad), mock.patch.dict(os.environ, {"GITHUB_ENV": bad}):
                    with self.assertRaises((signing.SigningError, OSError)):
                        signing.export_identity(root, "ABCDEF", root / "k")
            self.assertEqual(stray.read_text(), "")

    def test_import_identity_validates_secrets_before_touching_the_keychain(self):
        secret = "pw-123"
        with tempfile.TemporaryDirectory() as temp, mock.patch.object(signing.sys, "platform", "darwin"), \
                mock.patch.dict(os.environ, {"GITHUB_ACTIONS": "true", "RUNNER_TEMP": temp, "GITHUB_RUN_ID": "1",
                                             "GITHUB_RUN_ATTEMPT": "1", "GITHUB_JOB": "j"}, clear=True), \
                mock.patch.object(signing, "run", side_effect=AssertionError("must not run")):
            for encoded, password in [("QUJD", secret + "\n"), ("!!!not base64!!!", secret), ("", secret), ("   \n", secret),
                                      (signing.base64.b64encode(b"x" * 1_048_577).decode(), secret)]:
                with self.subTest(encoded=encoded[:12], password=password):
                    with self.assertRaises(signing.SigningError) as caught:
                        signing.import_identity(encoded, password)
                    self.assertNotIn(secret, str(caught.exception))
            self.assertEqual(os.listdir(temp), [], "no run directory may be created on invalid input")


class SwiftTestingLogTests(unittest.TestCase):
    def summary_line(self, count, result="passed", issues=0, suites=None):
        noun = "test" if count == 1 else "tests"
        scope = " in %d suites" % suites if suites else ""
        tail = " with %d issue%s" % (issues, "" if issues == 1 else "s") if issues else ""
        return "Test run with %d %s%s %s after 0.123 seconds%s." % (count, noun, scope, result, tail)

    def test_summary_parses_random_summary_lines(self):
        rng = random.Random(SEED)
        for _ in range(200):
            count, issues = rng.randrange(1, 5000), rng.randrange(0, 20)
            result = "failed" if issues else rng.choice(["passed", "failed"])
            suites = rng.choice([None, rng.randrange(1, 40)])
            log = "noise\n" + self.summary_line(count, result, issues, suites) + "\ntrailer"
            self.assertEqual(score.summary(log, "Suite"), (count, result, issues))

    def test_summary_needs_exactly_one_completed_run(self):
        for log in ("", "Test run with 0 tests passed after 1 seconds.", "no summary",
                    self.summary_line(3) + "\n" + self.summary_line(4)):
            with self.assertRaises(RuntimeError):
                score.summary(log, "Suite")

    def test_passing_enforces_minimum_result_and_issue_rules(self):
        with tempfile.TemporaryDirectory() as temp:
            directory = Path(temp)

            def write(text):
                (directory / "S").mkdir(exist_ok=True)
                (directory / "S/Suite.log").write_text(text)

            def passing(minimum):
                with contextlib.redirect_stdout(io.StringIO()):
                    score.passing(directory, "Suite", minimum)

            write(self.summary_line(10))
            passing(10)
            with self.assertRaises(RuntimeError):
                passing(11)
            write(self.summary_line(10, "failed", 1))
            with self.assertRaises(RuntimeError):
                passing(1)
            write(self.summary_line(10) + "\nTest foo() recorded an issue at x")
            with self.assertRaises(RuntimeError):
                passing(1)
            write(self.summary_line(10) + "\nTest foo() failed after 0.1 seconds")
            with self.assertRaises(RuntimeError):
                passing(1)

    def test_read_log_rejects_crashes_and_ambiguous_logs(self):
        crashes = ["error: no such module 'X'", "Fatal error: boom", "fatal error: boom", "Segmentation fault", "Abort trap: 6",
                   "process crashed", "signal 11", "Test runner unexpectedly exited"]
        with tempfile.TemporaryDirectory() as temp:
            directory = Path(temp)
            (directory / "Suite.log").write_text("all fine\nwarning: unused variable\n")
            self.assertIn("all fine", score.read_log(directory, "Suite"))
            for crash in crashes:
                with self.subTest(crash=crash):
                    (directory / "Suite.log").write_text("ok\n" + crash + "\nmore")
                    with self.assertRaises(RuntimeError):
                        score.read_log(directory, "Suite")
            (directory / "Suite.log").write_text("fine")
            (directory / "nested").mkdir()
            (directory / "nested/Suite.log").write_text("fine")
            with self.assertRaises(RuntimeError):
                score.read_log(directory, "Suite")
            with self.assertRaises(RuntimeError):
                score.read_log(directory, "Missing")

    def test_completed_count_uses_last_passing_run_and_ignores_failures(self):
        rng = random.Random(SEED)
        for _ in range(100):
            a, b = rng.randrange(1, 999), rng.randrange(1, 999)
            text = "Test run with %d tests passed after 1.0 seconds.\nTest run with %d tests in 3 suites passed after 2.0 seconds." % (a, b)
            self.assertEqual(native_tests.completed_count(text), b)
        self.assertEqual(native_tests.completed_count("Test run with 1 test passed after 0.1 seconds."), 1)
        for text in ("", "Test run with 5 tests failed after 1.0 seconds with 1 issue.", "Test run with 0 tests passed after 1 seconds."):
            with self.assertRaises(RuntimeError):
                native_tests.completed_count(text)


class PerformanceHelperTests(unittest.TestCase):
    def test_cpu_seconds_round_trips_ps_formats(self):
        rng = random.Random(SEED)
        for _ in range(300):
            days, hours, minutes = rng.randrange(0, 40), rng.randrange(0, 24), rng.randrange(0, 60)
            seconds = rng.randrange(0, 60) + rng.choice([0, 0.25, 0.5, 0.75])
            expected = days * 86_400 + hours * 3600 + minutes * 60 + seconds
            short = "%d:%05.2f" % (days * 24 * 60 + hours * 60 + minutes, seconds)
            self.assertTrue(math.isclose(performance.cpu_seconds(short), days * 86_400 + hours * 3600 + minutes * 60 + seconds))
            clock = "%02d:%02d:%02d" % (hours, minutes, int(seconds))
            full = ("%d-" % days if days else "") + clock
            self.assertEqual(performance.cpu_seconds(full), days * 86_400 + hours * 3600 + minutes * 60 + int(seconds))
            self.assertGreaterEqual(expected, 0)

    def test_cpu_seconds_rejects_malformed_values(self):
        for bad in ("", "5", "1:2:3:4", "a:b", "1-"):
            with self.subTest(value=bad):
                with self.assertRaises(ValueError):
                    performance.cpu_seconds(bad)

    def test_process_interval_checks_identity_and_ordering(self):
        rng = random.Random(SEED)
        for _ in range(100):
            cpu, wall = rng.random() * 100, rng.random() * 50 + 0.1
            used = rng.random() * wall
            before = {"started": "Mon Jan 1 00:00:00 2026", "cpu_seconds": cpu, "at": 10.0}
            after = {"started": before["started"], "cpu_seconds": cpu + used, "at": 10.0 + wall}
            result = performance.process_interval(before, after)
            self.assertTrue(math.isclose(result["cpu_percent_one_core"], used / wall * 100))
            self.assertTrue(math.isclose(result["elapsed_seconds"], wall))
            with self.assertRaises(RuntimeError):
                performance.process_interval(before, {**after, "started": "Tue Jan 2 00:00:00 2026"})
            with self.assertRaises(RuntimeError):
                performance.process_interval(before, {**after, "cpu_seconds": cpu - 0.001})
            with self.assertRaises(RuntimeError):
                performance.process_interval(before, {**after, "at": before["at"]})

    def test_summarize_matches_reference_statistics(self):
        rng = random.Random(SEED)
        for _ in range(100):
            rounds = [{"case": {"milliseconds": [rng.random() * 50 for _ in range(rng.randrange(1, 12))],
                                "icons_publications": rng.randrange(3), "read_attempts": 1, "ignored": 9}}
                      for _ in range(rng.randrange(1, 5))]
            out = performance.summarize({"candidate": rounds})["candidate"]["case"]
            flat = sorted(v for r in rounds for v in r["case"]["milliseconds"])
            self.assertEqual(out["samples"], len(flat))
            self.assertEqual(out["median_ms"], statistics.median(flat))
            self.assertEqual(out["max_ms"], flat[-1])
            self.assertEqual(out["p95_ms"], flat[math.ceil(len(flat) * 0.95) - 1])
            self.assertLessEqual(out["median_ms"], out["p95_ms"])
            self.assertLessEqual(out["p95_ms"], out["max_ms"])
            self.assertEqual(len(out["total_ms_per_round"]), len(rounds))
            for counts in out["counts_per_round"]:
                self.assertEqual(set(counts), {"icons_publications", "read_attempts"})
        self.assertEqual(performance.summarize({"empty": []}), {"empty": {}})

    def test_validate_reports_each_regression_once_and_sorted(self):
        def sample(**changes):
            base = {"denied_refresh": {"icons_publications": 0, "trust_publications": 0, "error_publications": 0, "busy_publications": 4, "calls": 2},
                    "denied_calendar_refresh": {"publications": 0}, "clock_miss_burst": {"read_attempts": 1}}
            for key, value in changes.items():
                base[key] = {**base[key], **value}
            return base

        self.assertEqual(performance.validate([sample()]), [])
        self.assertEqual(performance.validate([]), [])
        self.assertEqual(len(performance.validate([sample(denied_refresh={"icons_publications": 1})])), 1)
        self.assertEqual(len(performance.validate([sample(denied_refresh={"busy_publications": 3})])), 1)
        self.assertEqual(len(performance.validate([sample(denied_calendar_refresh={"publications": 2})])), 1)
        self.assertEqual(len(performance.validate([sample(clock_miss_burst={"read_attempts": 2})])), 1)
        worst = performance.validate([sample(denied_refresh={"trust_publications": 1}), sample(denied_refresh={"trust_publications": 3}),
                                      sample(clock_miss_burst={"read_attempts": 0}, denied_calendar_refresh={"publications": 1})])
        self.assertEqual(worst, sorted(set(worst)))
        self.assertEqual(len(worst), 3)


if __name__ == "__main__":
    unittest.main()
