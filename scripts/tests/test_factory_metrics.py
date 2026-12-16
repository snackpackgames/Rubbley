# Ported from snackpackgames/fiber scripts/tests/test_factory_metrics.py @ 38e3de2f. Adapted for Rubbley; not kept in sync (see snackpackgames/agent-factory#1).
"""Tests for scripts/factory_metrics.py. Run: python3 -m unittest discover -s scripts/tests"""
import os
import sys
import unittest
import unittest.mock

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
import factory_metrics as metrics  # noqa: E402
import human_fix  # noqa: E402

NOW = "2026-11-26T12:00:00Z"
SINCE = "2026-11-19T12:00:00Z"


def labels(*names):
	return [{"name": name} for name in names]


def triage_comment(rule, verdict="high-risk", created="2026-11-25T12:00:00Z", pr=1):
	return {"user": {"login": metrics.TRIAGE_BOT}, "created_at": created,
		"issue_url": f"https://api.github.com/repos/snackpackgames/Rubbley/issues/{pr}",
		"body": f"<!-- pr-triage v1 sha=abc verdict={verdict} rule={rule} -->\n**PR triage:** ..."}


def fixup_comment(outcome, pr, created="2026-11-25T13:00:00Z"):
	return {"user": {"login": "brebory"}, "created_at": created,
		"issue_url": f"https://api.github.com/repos/snackpackgames/Rubbley/issues/{pr}",
		"body": f"<!-- pr-fixup v1 from=abc to=def rule=J2 outcome={outcome} -->\n**PR fix-up:** ..."}


def merged_pr(number, created, merged, merged_by="brebory", changes_requested=False):
	return {"number": number, "created_at": created, "merged_at": merged,
		"merged_by": {"login": merged_by}, "changes_requested": changes_requested}


def issue(number, created, *names, open_blockers=None, closed=None):
	return {"number": number, "created_at": created, "closed_at": closed, "labels": labels(*names),
		"open_blockers": open_blockers}


def raw_data():
	return {
		"now": NOW, "since": SINCE, "days": 7,
		"open_prs": [
			{"number": 1, "draft": False, "created_at": "2026-11-16T12:00:00Z", "labels": labels("merge:high-risk"),
				"triage": {"sha": "abc", "verdict": "high-risk", "rule": "J2"}},
			{"number": 2, "draft": False, "created_at": "2026-11-06T12:00:00Z", "labels": labels("merge:high-risk"),
				"triage": {"sha": "abc", "verdict": "high-risk", "rule": "H1"}},
			{"number": 3, "draft": False, "created_at": "2026-11-24T12:00:00Z", "labels": labels("merge:low-risk"),
				"triage": None},
			{"number": 4, "draft": False, "created_at": "2026-11-26T11:00:00Z", "labels": [], "triage": None},
			{"number": 5, "draft": True, "created_at": "2026-11-20T12:00:00Z", "labels": [], "triage": None},
		],
		"merged_prs": [
			merged_pr(10, "2026-11-20T12:00:00Z", "2026-11-21T12:00:00Z", merged_by=metrics.MERGE_BOT),
			merged_pr(11, "2026-11-22T12:00:00Z", "2026-11-22T18:00:00Z", changes_requested=True),
			merged_pr(12, "2026-11-10T12:00:00Z", "2026-11-24T12:00:00Z"),
			merged_pr(13, "2026-11-23T12:00:00Z", "2026-11-25T12:00:00Z"),
		],
		"closed_unmerged_prs": [{"number": 20}],
		"open_issues": [
			issue(30, "2026-11-01T12:00:00Z", "ready-for-agent", open_blockers=0),
			issue(31, "2026-10-27T12:00:00Z", "ready-for-agent", open_blockers=2),
			issue(32, "2026-11-20T12:00:00Z", "needs-triage"),
			issue(33, "2026-11-25T12:00:00Z"),
			issue(34, "2026-09-01T12:00:00Z", "wayfinder:map"),
		],
		"recent_issues": [
			issue(32, "2026-11-20T12:00:00Z", "needs-triage"),
			issue(33, "2026-11-25T12:00:00Z"),
			issue(35, "2026-11-21T12:00:00Z", "bug", "regression", closed="2026-11-23T12:00:00Z"),
			issue(36, "2026-10-01T12:00:00Z", "bug", closed="2026-11-22T12:00:00Z"),
		],
		"comments": [
			triage_comment("J2", pr=1),
			triage_comment("H1", pr=2),
			triage_comment("PASS", verdict="low-risk", pr=3),
			triage_comment("H7", created="2026-11-10T12:00:00Z"),  # before the window
			{**triage_comment("H5"), "user": {"login": "someone"}},  # not the triage bot
			fixup_comment("pushed", pr=13),
			fixup_comment("gave-up", pr=1),
		],
		"previous": None,
	}


class ComputeTest(unittest.TestCase):
	def setUp(self):
		self.result = metrics.compute(raw_data())

	def test_merge_gate(self):
		prs = self.result["prs"]
		self.assertEqual((prs["open"], prs["drafts"], prs["high_risk"], prs["low_risk"], prs["unlabelled"]),
			(4, 1, 2, 1, 1))
		self.assertEqual(prs["high_risk_by_rule"], {"H1": 1, "J2": 1})
		self.assertEqual(prs["high_risk_age_oldest"], 20.0)

	def test_flow(self):
		flow = self.result["flow"]
		self.assertEqual((flow["merged"], flow["merged_by_agent_merge"], flow["closed_unmerged"]), (4, 1, 1))
		self.assertEqual(flow["auto_merge_rate"], 0.25)
		self.assertEqual(flow["lead_time_p50"], 2.0)
		self.assertEqual(flow["lead_time_p90"], 14.0)

	def test_rework_counts_changes_requested_and_fixups(self):
		self.assertEqual(self.result["flow"]["rework_rate"], 0.5)  # #11 changes requested, #13 fixed up

	def test_triage_counts_only_the_bots_comments_in_the_window(self):
		triage = self.result["triage"]
		self.assertEqual((triage["low_risk_verdicts"], triage["high_risk_verdicts"]), (1, 2))
		self.assertEqual(triage["high_risk_by_rule"], {"H1": 1, "J2": 1})

	def test_fixup_outcomes(self):
		self.assertEqual(self.result["fixup"], {"pushed": 1, "gave_up": 1, "needs_human": 0})

	def test_backlog(self):
		issues = self.result["issues"]
		self.assertEqual(issues["queues"]["ready-for-agent"], {"count": 2, "oldest_days": 30.0, "blocked": 1})
		self.assertEqual(issues["queues"]["needs-info"], {"count": 0, "oldest_days": None})
		self.assertEqual((issues["opened"], issues["closed"], issues["regressions_opened"]), (3, 2, 1))
		self.assertEqual(issues["unlabelled_open"], 1)
		self.assertEqual(self.result["maps"], 1)

	def test_empty_week_has_no_rates(self):
		raw = raw_data()
		raw["merged_prs"] = []
		flow = metrics.compute(raw)["flow"]
		self.assertIsNone(flow["auto_merge_rate"])
		self.assertIsNone(flow["lead_time_p50"])


class RenderTest(unittest.TestCase):
	def test_report_embeds_its_numbers(self):
		result = metrics.compute(raw_data())
		self.assertEqual(metrics.parse_embedded(metrics.render(result)), result)

	def test_changes_against_previous_report(self):
		result = metrics.compute(raw_data())
		previous = metrics.compute(raw_data())
		previous["prs"]["high_risk"] = 5
		body = metrics.render(result, previous)
		self.assertIn("| `merge:high-risk` | 2 (-3) |", body)
		self.assertIn("| Open PRs (not draft) | 4 |", body)  # unchanged: no bracket

	def test_missing_values_render_as_na(self):
		raw = raw_data()
		raw["fiber_actions"] = None
		body = metrics.render(metrics.compute(raw))
		self.assertIn("| fiber month to date | n/a |", body)
		self.assertIn("| Rubbley + fiber within budget | n/a |", body)

	def test_every_section_renders_from_fixture_data(self):
		raw = quality_raw()
		raw["actions"] = [{"workflow": "CI", "created_at": "2026-11-25T12:00:00Z", "minutes": 6}]
		raw["fiber_actions"] = [{"workflow": "CI", "created_at": "2026-11-20T12:00:00Z", "minutes": 40}]
		result = metrics.compute(raw)
		body = metrics.render(result, metrics.compute(raw_data()))
		for heading in ("## Merge gate", "## Flow this week", "## Backlog", "## Agent output quality",
				"## Cost: GitHub Actions minutes (would be billed if private)"):
			self.assertIn(heading, body)
		self.assertIn("| Open wayfinder maps | 1 |", body)
		self.assertIn("| fiber month to date | 40 |", body)
		self.assertIn("| Rubbley + fiber within budget | yes |", body)
		self.assertNotIn("fiber-ideas", body)
		self.assertIn("snackpackgames/Rubbley/blob/main/docs/agents/factory-metrics.md", body)
		self.assertEqual(metrics.parse_embedded(body), result)

	def test_rates_render_as_percentages(self):
		self.assertIn("| Auto-merge rate | 25% |", metrics.render(metrics.compute(raw_data())))

	def test_malformed_embedded_numbers_are_ignored(self):
		self.assertIsNone(metrics.parse_embedded(metrics.REPORT_MARKER + "{not json -->"))
		self.assertIsNone(metrics.parse_embedded("no marker here"))


class CostTest(unittest.TestCase):
	def job(self, seconds, labels=("ubuntu-latest",)):
		return {"started_at": "2026-11-25T12:00:00Z",
			"completed_at": metrics._iso(metrics.parse_time("2026-11-25T12:00:00Z") + metrics.dt.timedelta(seconds=seconds)),
			"labels": list(labels)}

	def test_jobs_round_up_to_the_minute(self):
		self.assertEqual(metrics.billed_minutes(self.job(61)), 2)
		self.assertEqual(metrics.billed_minutes(self.job(60)), 1)
		self.assertEqual(metrics.billed_minutes(self.job(1)), 1)
		self.assertEqual(metrics.billed_minutes(self.job(0)), 0)

	def test_runner_multipliers(self):
		self.assertEqual(metrics.billed_minutes(self.job(90, ["windows-latest"])), 4)
		self.assertEqual(metrics.billed_minutes(self.job(30, ["macos-14"])), 10)

	def test_windows(self):
		jobs = [
			{"workflow": "CI", "created_at": "2026-11-25T12:00:00Z", "minutes": 6},
			{"workflow": "pr-triage", "created_at": "2026-11-24T12:00:00Z", "minutes": 4},
			{"workflow": "CI", "created_at": "2026-11-10T12:00:00Z", "minutes": 5},  # this month, before the week
			{"workflow": "CI", "created_at": "2026-10-30T12:00:00Z", "minutes": 7},  # last month
		]
		cost = metrics.actions_cost(jobs, metrics.parse_time(NOW), metrics.parse_time(SINCE))
		self.assertEqual(cost["week_minutes"], 10)
		self.assertEqual(cost["week_by_workflow"], {"CI": 6, "pr-triage": 4})
		self.assertEqual(cost["month_to_date_minutes"], 15)
		self.assertEqual(cost["last_30_days_minutes"], 22)
		self.assertEqual(cost["month_projected_minutes"], round(15 / 25.5 * 30))

	def test_cost_section_renders(self):
		raw = raw_data()
		raw["actions"] = [{"workflow": "CI", "created_at": "2026-11-25T12:00:00Z", "minutes": 6}]
		body = metrics.render(metrics.compute(raw))
		self.assertIn("| Rubbley this week | 6 |", body)
		self.assertIn("This week by workflow: CI 6", body)
		self.assertIn("(budget 2000)", body)

	def test_fiber_counts_toward_the_shared_budget(self):
		jobs = [{"workflow": "CI", "created_at": "2026-11-25T12:00:00Z", "minutes": 100}]
		fiber = [
			{"workflow": "CI", "created_at": "2026-11-20T12:00:00Z", "minutes": 500},
			{"workflow": "CI", "created_at": "2026-10-31T12:00:00Z", "minutes": 999},  # last month
		]
		now, since = metrics.parse_time(NOW), metrics.parse_time(SINCE)
		cost = metrics.actions_cost(jobs, now, since, fiber, budget=700)
		self.assertEqual(cost["fiber_month_to_date_minutes"], 500)
		self.assertEqual(cost["combined_month_projected_minutes"], round(600 / 25.5 * 30))
		self.assertFalse(cost["within_budget"])
		self.assertTrue(metrics.actions_cost(jobs, now, since, fiber, budget=706)["within_budget"])

	def test_unreadable_fiber_has_no_combined_total(self):
		cost = metrics.actions_cost([], metrics.parse_time(NOW), metrics.parse_time(SINCE), None)
		self.assertIsNone(cost["fiber_month_to_date_minutes"])
		self.assertIsNone(cost["combined_month_projected_minutes"])
		self.assertIsNone(cost["within_budget"])

	def test_budget_comes_from_the_repo_variable(self):
		for value, expected in (("3000", 3000), ("", 2000), ("lots", 2000), (None, 2000)):
			with self.subTest(value=value):
				env = {} if value is None else {"ACTIONS_MINUTE_BUDGET": value}
				with unittest.mock.patch.dict(metrics.os.environ, env, clear=True):
					self.assertEqual(metrics.budget_from_env(), expected)


class LatestTriageTest(unittest.TestCase):
	def test_takes_the_bots_most_recent_marker(self):
		comments = [triage_comment("H1"), {"user": {"login": "brebory"}, "body": "thanks"}, triage_comment("J2"),
			{**triage_comment("H7"), "user": {"login": "someone"}}]
		self.assertEqual(metrics._latest_triage(comments)["rule"], "J2")

	def test_no_marker(self):
		self.assertIsNone(metrics._latest_triage([{"user": {"login": "brebory"}, "body": None}]))


class PreviousReportTest(unittest.TestCase):
	def test_finds_the_latest_report_with_numbers(self):
		embedded = metrics.render(metrics.compute(raw_data()))

		class Fake:
			def get(self, path):
				return [{"title": "Backlog grooming report — 2026-11-20", "body": "x"},
					{"title": "Factory metrics — 2026-11-19", "body": embedded}]

		self.assertEqual(metrics.previous_report(Fake())["prs"]["open"], 4)


def fix_comment(kind, severity, pr, created="2026-11-25T14:00:00Z"):
	return {"user": {"login": "brebory"}, "created_at": created,
		"issue_url": f"https://api.github.com/repos/snackpackgames/Rubbley/issues/{pr}",
		"body": human_fix.format_marker(kind, severity, "fixed something")}


def quality_raw():
	raw = raw_data()
	provenance = human_fix.format_provenance("pickup", "aaa111")
	# 10: pickup, one would-ship-bug fix. 11: pickup, clean. 12: interactive, only rebase drift.
	# 13: not agent work.
	raw["merged_prs"][0].update(body=provenance, human_fixes=[
		{"kind": "logic-bug", "severity": "would-ship-bug", "via": None, "sha": None}])
	raw["merged_prs"][1].update(body=provenance, human_fixes=[])
	raw["merged_prs"][2].update(body=human_fix.format_provenance("interactive", "bbb222"), human_fixes=[
		{"kind": "rebase-drift", "severity": "blocked-merge", "via": None, "sha": None}])
	raw["comments"] += [
		fix_comment("logic-bug", "would-ship-bug", pr=10),
		fix_comment("rebase-drift", "blocked-merge", pr=12),
		fix_comment("test-smell", "nit", pr=5, created="2026-11-01T12:00:00Z"),  # before the window
	]
	raw["pr_created"] = {"10": "2026-11-20T12:00:00Z", "12": "2026-11-10T12:00:00Z"}
	raw["regression_sources"] = {"35": {"pr": 10, "agent": True}, "37": {"pr": None, "agent": None}}
	return raw


class QualityTest(unittest.TestCase):
	def setUp(self):
		self.quality = metrics.compute(quality_raw())["quality"]

	def test_yield_and_load_ignore_rebase_drift(self):
		self.assertEqual(self.quality["agent_merged"], 3)
		self.assertEqual(self.quality["first_pass_yield"], 0.67)  # 11 and 12 count as first pass
		self.assertEqual(self.quality["correction_load"], 1.0)  # one would-ship-bug (3) over 3 PRs

	def test_week_fixes_by_kind_and_severity(self):
		self.assertEqual(self.quality["fixes_logged"], 2)
		self.assertEqual(self.quality["fixes_by_kind"], {"logic-bug": 1, "rebase-drift": 1})
		self.assertEqual(self.quality["fixes_by_severity"], {"blocked-merge": 1, "would-ship-bug": 1})

	def test_by_routine_lists_prompt_shas_that_needed_fixes(self):
		self.assertEqual(self.quality["by_routine"], {
			"interactive": {"merged": 1, "first_pass": 1, "fixes": 0, "fixed_prompt_shas": []},
			"pickup": {"merged": 2, "first_pass": 1, "fixes": 1, "fixed_prompt_shas": ["aaa111"]},
		})

	def test_escapes_and_drift(self):
		self.assertEqual((self.quality["escaped_defects"], self.quality["regressions_without_source"]), (1, 1))
		self.assertEqual((self.quality["rebase_drift"], self.quality["rebase_drift_age_p50"]), (1, 15.1))

	def test_no_agent_prs_has_no_rates(self):
		quality = metrics.compute(raw_data())["quality"]
		self.assertEqual(quality["agent_merged"], 0)
		self.assertIsNone(quality["first_pass_yield"])

	def test_rendered_and_embedded(self):
		result = metrics.compute(quality_raw())
		body = metrics.render(result)
		self.assertIn("## Agent output quality", body)
		self.assertIn("| `pickup` | 2 | 1 | 1 | `aaa111` |", body)
		self.assertEqual(metrics.parse_embedded(body), result)

	def test_old_report_without_quality_still_renders(self):
		result = metrics.compute(raw_data())
		del result["quality"]
		self.assertNotIn("Agent output quality", metrics.render(result))


class GatherQualityTest(unittest.TestCase):
	def test_reads_markers_sources_and_creation_times(self):
		agent_pr = {"number": 10, "created_at": "2026-11-20T12:00:00Z", "labels": labels("agent-authored"), "body": ""}
		human_pr = {"number": 11, "created_at": "2026-11-20T12:00:00Z", "labels": [], "body": "plain"}

		class Fake:
			def get_list(self, path):
				assert path.endswith("/issues/10/comments"), path
				return [{"body": "hello"}, {"body": human_fix.format_marker("test-smell", "nit", "x")}]

			def get(self, path):
				if path.endswith("/pulls/77"):
					return {"created_at": "2026-11-01T12:00:00Z", "labels": labels("agent-authored"), "body": ""}
				raise metrics.GatherError("missing")

		raw = {"merged_prs": [agent_pr, human_pr], "comments": [fix_comment("rebase-drift", "nit", pr=77)],
			"recent_issues": [
				{"number": 40, "created_at": "2026-11-24T12:00:00Z", "labels": labels("regression"),
					"body": "<!-- regression-source v1 pr=#77 -->"},
				{"number": 41, "created_at": "2026-11-24T12:00:00Z", "labels": labels("regression"),
					"body": "<!-- regression-source v1 pr=#99 -->"},
			]}
		metrics.gather_quality(Fake(), raw, metrics.parse_time(SINCE))
		self.assertEqual([fix["kind"] for fix in agent_pr["human_fixes"]], ["test-smell"])
		self.assertIsNone(human_pr["human_fixes"])
		self.assertEqual(raw["pr_created"], {"77": "2026-11-01T12:00:00Z"})
		self.assertEqual(raw["regression_sources"], {"40": {"pr": 77, "agent": True}, "41": {"pr": 99, "agent": None}})


if __name__ == "__main__":
	unittest.main()
