# Ported from snackpackgames/fiber scripts/tests/test_human_fix.py @ eebaca52. Adapted for Rubbley; not kept in sync (see snackpackgames/agent-factory#1).
"""Tests for scripts/human_fix.py. Run: python3 -m unittest discover -s scripts/tests"""
import os
import sys
import unittest

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
import human_fix  # noqa: E402


class HumanFixMarkerTest(unittest.TestCase):
	def test_round_trip(self):
		body = human_fix.format_marker("test-smell", "nit", "Array counter where an int works.")
		self.assertEqual(human_fix.parse_marker(body),
			{"kind": "test-smell", "severity": "nit", "via": None, "sha": None})

	def test_optional_fields_round_trip(self):
		body = human_fix.format_marker("logic-bug", "would-ship-bug", "x", via="#1550", sha="abc123")
		self.assertIn("via=#1550 sha=abc123", body)
		parsed = human_fix.parse_marker(body)
		self.assertEqual((parsed["via"], parsed["sha"]), (1550, "abc123"))

	def test_summary_is_one_line(self):
		body = human_fix.format_marker("standards", "nit", "first\n  second")
		self.assertTrue(body.endswith("first second\n"))

	def test_rejects_unknown_values(self):
		with self.assertRaises(ValueError):
			human_fix.format_marker("typo", "nit", "x")
		with self.assertRaises(ValueError):
			human_fix.format_marker("logic-bug", "huge", "x")
		with self.assertRaises(ValueError):
			human_fix.format_marker("logic-bug", "nit", "  ")

	def test_parse_ignores_other_comments_and_unknown_values(self):
		self.assertIsNone(human_fix.parse_marker("<!-- pr-fixup v1 rule=J2 outcome=pushed -->"))
		self.assertIsNone(human_fix.parse_marker(None))
		self.assertIsNone(human_fix.parse_marker("<!-- human-fix v1 kind=typo severity=nit -->"))

	def test_feel_miss_replaces_multiplayer_gap(self):
		body = human_fix.format_marker("feel-miss", "would-ship-bug", "Repel felt sluggish against the prototype.")
		self.assertEqual(human_fix.parse_marker(body)["kind"], "feel-miss")
		with self.assertRaises(ValueError):
			human_fix.format_marker("multiplayer-gap", "nit", "x")

	def test_every_severity_has_a_weight(self):
		self.assertEqual(set(human_fix.SEVERITY_WEIGHTS), set(human_fix.SEVERITIES))


class ProvenanceTest(unittest.TestCase):
	def test_round_trip_inside_a_pr_body(self):
		body = "## Summary\n...\n\n" + human_fix.format_provenance("pickup", "d9b316d6") + "\n"
		self.assertEqual(human_fix.parse_provenance(body), {"routine": "pickup", "prompt_sha": "d9b316d6"})

	def test_unknown_routine_rejected(self):
		with self.assertRaises(ValueError):
			human_fix.format_provenance("nightly", "abc")

	def test_missing(self):
		self.assertIsNone(human_fix.parse_provenance("no marker here"))


class RegressionSourceTest(unittest.TestCase):
	def test_reads_pr_number(self):
		body = "Broke X.\n\n<!-- regression-source v1 pr=#1454 -->\nIntroduced by #1454\n"
		self.assertEqual(human_fix.parse_regression_source(body), 1454)

	def test_missing(self):
		self.assertIsNone(human_fix.parse_regression_source("Introduced by #1454"))


class CliTest(unittest.TestCase):
	def test_prints_marker(self):
		import io
		from contextlib import redirect_stdout
		out = io.StringIO()
		with redirect_stdout(out):
			code = human_fix.main(["rebase-drift", "blocked-merge", "Adapted to a renamed helper.", "--via", "1409"])
		self.assertEqual(code, 0)
		self.assertEqual(human_fix.parse_marker(out.getvalue())["via"], 1409)

	def test_bad_kind_exits_2(self):
		import io
		from contextlib import redirect_stderr
		with redirect_stderr(io.StringIO()):
			self.assertEqual(human_fix.main(["oops", "nit", "x"]), 2)


if __name__ == "__main__":
	unittest.main()
