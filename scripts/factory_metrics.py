#!/usr/bin/env python3
# Ported from snackpackgames/fiber scripts/factory_metrics.py @ 895d9e0b. Adapted for Rubbley; not kept in sync (see snackpackgames/agent-factory#1).
"""Weekly metrics for the agent pipeline ("the factory"). Model-free.

Policy and how to read the report: docs/agents/factory-metrics.md

Usage:
  python3 scripts/factory_metrics.py              # print this week's report as Markdown
  python3 scripts/factory_metrics.py --file-issue # also file it as a closed issue labelled process
  python3 scripts/factory_metrics.py --days 14    # a different window

Reads GitHub through `gh api` (REST only, so it also runs in cloud sessions). Each report
embeds its numbers as JSON in an HTML comment, which the next report reads to show the
change from the week before.
"""
import concurrent.futures
import datetime as dt
import json
import os
import re
import subprocess
import sys

import human_fix
from pr_triage_rules import REPO, GatherError, GitHub

FIBER_REPO = "snackpackgames/fiber"
MERGE_BOT = "snackpack-merge[bot]"
TRIAGE_BOT = "snackpack-triage[bot]"
REPORT_TITLE = "Factory metrics"
REPORT_MARKER = "<!-- factory-metrics v1 "
TRIAGE_MARKER = re.compile(r"^<!-- pr-triage v1 sha=(\w+) verdict=([\w-]+) rule=(\w+) -->")
FIXUP_MARKER = re.compile(r"<!-- pr-fixup v1 [^>]*rule=(\w+) outcome=([\w-]+) -->")
AGENT_LABEL = "agent-authored"
QUEUE_LABELS = ("ready-for-agent", "needs-triage", "needs-info", "ready-for-human")
# GitHub bills private-repo Actions per job, rounded up to the minute, times the runner's multiplier.
RUNNER_MULTIPLIERS = {"windows": 2, "macos": 10}
# Monthly minutes shared by Rubbley and fiber (the ACTIONS_MINUTE_BUDGET repo variable). GitHub Free
# allows 2,000 a month.
DEFAULT_BUDGET_MINUTES = 2000


# --- Gathering ----------------------------------------------------------------

def _iso(moment):
	return moment.strftime("%Y-%m-%dT%H:%M:%SZ")


def parse_time(text):
	return dt.datetime.strptime(text, "%Y-%m-%dT%H:%M:%SZ").replace(tzinfo=dt.timezone.utc)


def _recently_updated(github, path, since):
	return [item for item in github.get_list(path) if parse_time(item["updated_at"]) >= since]


def _latest_triage(comments):
	for comment in reversed(comments):
		if comment["user"]["login"] == TRIAGE_BOT and (match := TRIAGE_MARKER.match(comment["body"] or "")):
			return {"sha": match.group(1), "verdict": match.group(2), "rule": match.group(3)}
	return None


def gather(github, now, days):
	"""Everything compute() needs. Raises GatherError on any API failure."""
	since = now - dt.timedelta(days=days)
	raw = {"now": _iso(now), "since": _iso(since), "days": days}
	open_prs = github.get_list(f"repos/{REPO}/pulls?state=open&base=main")
	for pr in open_prs:
		labels = [label["name"] for label in pr["labels"]]
		pr["triage"] = None
		if "merge:high-risk" in labels:
			pr["triage"] = _latest_triage(github.get_list(f"repos/{REPO}/issues/{pr['number']}/comments"))
	raw["open_prs"] = open_prs

	closed = _recently_updated(github, f"repos/{REPO}/pulls?state=closed&sort=updated&direction=desc", since)
	merged = []
	for pr in closed:
		if pr.get("merged_at") and parse_time(pr["merged_at"]) >= since:
			detail = github.get(f"repos/{REPO}/pulls/{pr['number']}")
			reviews = github.get_list(f"repos/{REPO}/pulls/{pr['number']}/reviews")
			detail["changes_requested"] = any(review["state"] == "CHANGES_REQUESTED" for review in reviews)
			merged.append(detail)
	raw["merged_prs"] = merged
	raw["closed_unmerged_prs"] = [pr for pr in closed
		if not pr.get("merged_at") and pr.get("closed_at") and parse_time(pr["closed_at"]) >= since]

	open_issues = [issue for issue in github.get_list(f"repos/{REPO}/issues?state=open")
		if "pull_request" not in issue]
	for issue in open_issues:
		issue["open_blockers"] = None
		if any(label["name"] == "ready-for-agent" for label in issue["labels"]):
			blockers = github.get(f"repos/{REPO}/issues/{issue['number']}/dependencies/blocked_by")
			issue["open_blockers"] = sum(1 for blocker in blockers if blocker["state"] == "open")
	raw["open_issues"] = open_issues
	raw["recent_issues"] = [issue for issue in
		_recently_updated(github, f"repos/{REPO}/issues?state=all&since={_iso(since)}", since)
		if "pull_request" not in issue]

	raw["comments"] = github.get_list(f"repos/{REPO}/issues/comments?since={_iso(since)}")
	gather_quality(github, raw, since)
	raw["actions"] = gather_actions(github, REPO, now - dt.timedelta(days=30))
	month_start = now.replace(day=1, hour=0, minute=0, second=0)
	try:
		raw["fiber_actions"] = gather_actions(github, FIBER_REPO, month_start)
	except GatherError:
		raw["fiber_actions"] = None  # this token can't read fiber
	raw["previous"] = previous_report(github)
	return raw


def _issue_number(comment):
	return int(comment["issue_url"].rsplit("/", 1)[1])


def is_agent_authored(pr):
	return AGENT_LABEL in _labels(pr) or human_fix.parse_provenance(pr.get("body")) is not None


def gather_quality(github, raw, since):
	"""Human-fix markers for the agent output quality section (docs/agents/human-fix.md).

	Adds to raw: each merged agent PR's `human_fixes` (every marker on it, whenever logged; None for
	PRs that aren't agent-authored), `pr_created` (creation time of each PR fixed this week), and
	`regression_sources` (regression issue number -> {pr, agent}) for regressions opened this week."""
	for pr in raw["merged_prs"]:
		pr["human_fixes"] = None
		if is_agent_authored(pr):
			pr["human_fixes"] = [marker for comment in github.get_list(f"repos/{REPO}/issues/{pr['number']}/comments")
				if (marker := human_fix.parse_marker(comment["body"]))]
	known = {pr["number"]: pr["created_at"] for pr in raw["merged_prs"]}
	raw["pr_created"] = {}
	for comment in raw["comments"]:
		if parse_time(comment["created_at"]) >= since and human_fix.parse_marker(comment["body"]):
			number = _issue_number(comment)
			if number not in known:
				known[number] = github.get(f"repos/{REPO}/pulls/{number}")["created_at"]
			raw["pr_created"][str(number)] = known[number]
	raw["regression_sources"] = {}
	for issue in raw["recent_issues"]:
		if "regression" in _labels(issue) and parse_time(issue["created_at"]) >= since:
			source = human_fix.parse_regression_source(issue.get("body"))
			agent = None
			if source is not None:
				try:
					agent = is_agent_authored(github.get(f"repos/{REPO}/pulls/{source}"))
				except GatherError:
					agent = None  # not a PR, or gone
			raw["regression_sources"][str(issue["number"])] = {"pr": source, "agent": agent}


def gather_actions(github, repo, since):
	"""Billed minutes per job for every workflow run in `repo` since `since`. GitHub's own
	billable-timing endpoint reports zero now (and Rubbley is public, so nothing is billed), so this
	applies GitHub's private-repo billing rule to each job instead."""
	# One query per day: GitHub returns at most 1,000 runs for a filtered query, and most runs here
	# are skipped @claude and playtest triggers that would otherwise crowd out the rest.
	runs, day = [], since.date()
	while day <= dt.datetime.now(dt.timezone.utc).date():
		runs += [run for run in github.get_list_key(f"repos/{repo}/actions/runs?created={day:%Y-%m-%d}", "workflow_runs")
			if run["conclusion"] != "skipped"]
		day += dt.timedelta(days=1)
	def jobs_of(run):
		return [{"workflow": run["name"], "created_at": run["created_at"], "minutes": billed_minutes(job)}
			for job in github.get_list_key(f"repos/{repo}/actions/runs/{run['id']}/jobs", "jobs")
			if job.get("started_at") and job.get("completed_at") and job.get("conclusion") != "skipped"]

	# Parallel: about a thousand small calls a month, and the job's own runtime is billed too.
	with concurrent.futures.ThreadPoolExecutor(max_workers=8) as pool:
		return [job for batch in pool.map(jobs_of, runs) for job in batch]


def billed_minutes(job):
	seconds = (parse_time(job["completed_at"]) - parse_time(job["started_at"])).total_seconds()
	if seconds <= 0:
		return 0
	labels = " ".join(job.get("labels") or []).lower()
	multiplier = next((value for runner, value in RUNNER_MULTIPLIERS.items() if runner in labels), 1)
	return -(-int(seconds) // 60) * multiplier


def previous_report(github):
	"""The numbers embedded in the most recent earlier report, or None."""
	issues = github.get(f"repos/{REPO}/issues?state=closed&labels=process&sort=created&direction=desc&per_page=30")
	for issue in issues:
		if issue["title"].startswith(REPORT_TITLE) and (numbers := parse_embedded(issue.get("body") or "")):
			return numbers
	return None


def parse_embedded(body):
	start = body.find(REPORT_MARKER)
	if start < 0:
		return None
	end = body.find(" -->", start)
	try:
		return json.loads(body[start + len(REPORT_MARKER):end])
	except ValueError:
		return None


# --- Computing ----------------------------------------------------------------

def percentile(values, fraction):
	if not values:
		return None
	ordered = sorted(values)
	return ordered[min(len(ordered) - 1, int(fraction * len(ordered)))]


def _age_days(now, text):
	return round((now - parse_time(text)).total_seconds() / 86400, 1)


def _labels(item):
	return {label["name"] for label in item["labels"]}


def compute(raw):
	"""Pure: turns gathered data into the report's numbers."""
	now, since = parse_time(raw["now"]), parse_time(raw["since"])
	open_prs = [pr for pr in raw["open_prs"] if not pr["draft"]]
	high = [pr for pr in open_prs if "merge:high-risk" in _labels(pr)]
	rules = {}
	for pr in high:
		rule = pr["triage"]["rule"] if pr["triage"] else "no verdict"
		rules[rule] = rules.get(rule, 0) + 1
	high_ages = [_age_days(now, pr["created_at"]) for pr in high]

	merged = raw["merged_prs"]
	by_agent = [pr for pr in merged if (pr.get("merged_by") or {}).get("login") == MERGE_BOT]
	lead_times = [round((parse_time(pr["merged_at"]) - parse_time(pr["created_at"])).total_seconds() / 86400, 1)
		for pr in merged]

	week_comments = [c for c in raw["comments"] if parse_time(c["created_at"]) >= since]
	verdicts = {"low-risk": 0, "high-risk": 0}
	verdict_rules = {}
	fixups = {}
	fixed_prs = set()
	for comment in week_comments:
		body = comment["body"] or ""
		if comment["user"]["login"] == TRIAGE_BOT and (match := TRIAGE_MARKER.match(body)):
			verdicts[match.group(2)] = verdicts.get(match.group(2), 0) + 1
			if match.group(2) == "high-risk":
				verdict_rules[match.group(3)] = verdict_rules.get(match.group(3), 0) + 1
		if match := FIXUP_MARKER.search(body):
			fixups[match.group(2)] = fixups.get(match.group(2), 0) + 1
			if match.group(2) == "pushed":
				fixed_prs.add(int(comment["issue_url"].rsplit("/", 1)[1]))
	reworked = [pr for pr in merged if pr["changes_requested"] or pr["number"] in fixed_prs]

	queues = {}
	for label in QUEUE_LABELS:
		labelled = [issue for issue in raw["open_issues"] if label in _labels(issue)]
		queues[label] = {
			"count": len(labelled),
			"oldest_days": max((_age_days(now, issue["created_at"]) for issue in labelled), default=None),
		}
	ready = [issue for issue in raw["open_issues"] if issue["open_blockers"] is not None]
	queues["ready-for-agent"]["blocked"] = sum(1 for issue in ready if issue["open_blockers"] > 0)
	untyped = [issue for issue in raw["open_issues"] if not _labels(issue)]

	cost = actions_cost(raw.get("actions") or [], now, since, raw.get("fiber_actions"),
		raw.get("budget_minutes", DEFAULT_BUDGET_MINUTES))
	agent_quality = quality(raw, merged, week_comments)

	recent = raw["recent_issues"]
	opened = [issue for issue in recent if parse_time(issue["created_at"]) >= since]
	closed = [issue for issue in recent if issue.get("closed_at") and parse_time(issue["closed_at"]) >= since]
	return {
		"window": {"since": raw["since"], "now": raw["now"], "days": raw["days"]},
		"prs": {
			"open": len(open_prs),
			"drafts": len(raw["open_prs"]) - len(open_prs),
			"low_risk": sum(1 for pr in open_prs if "merge:low-risk" in _labels(pr)),
			"high_risk": len(high),
			"unlabelled": sum(1 for pr in open_prs if not _labels(pr) & {"merge:low-risk", "merge:high-risk"}),
			"high_risk_age_p50": percentile(high_ages, 0.5),
			"high_risk_age_oldest": max(high_ages, default=None),
			"high_risk_by_rule": dict(sorted(rules.items(), key=lambda item: (-item[1], item[0]))),
		},
		"flow": {
			"merged": len(merged),
			"merged_by_agent_merge": len(by_agent),
			"auto_merge_rate": round(len(by_agent) / len(merged), 2) if merged else None,
			"lead_time_p50": percentile(lead_times, 0.5),
			"lead_time_p90": percentile(lead_times, 0.9),
			"closed_unmerged": len(raw["closed_unmerged_prs"]),
			"rework_rate": round(len(reworked) / len(merged), 2) if merged else None,
		},
		"triage": {
			"low_risk_verdicts": verdicts.get("low-risk", 0),
			"high_risk_verdicts": verdicts.get("high-risk", 0),
			"high_risk_by_rule": dict(sorted(verdict_rules.items(), key=lambda item: (-item[1], item[0]))),
		},
		"fixup": {"pushed": fixups.get("pushed", 0), "gave_up": fixups.get("gave-up", 0),
			"needs_human": fixups.get("needs-human", 0)},
		"issues": {
			"opened": len(opened),
			"closed": len(closed),
			"regressions_opened": sum(1 for issue in opened if "regression" in _labels(issue)),
			"queues": queues,
			"unlabelled_open": len(untyped),
		},
		"maps": sum(1 for issue in raw["open_issues"] if "wayfinder:map" in _labels(issue)),
		"cost": cost,
		"quality": agent_quality,
	}


def _counted(items):
	counts = {}
	for item in items:
		counts[item] = counts.get(item, 0) + 1
	return dict(sorted(counts.items(), key=lambda pair: (-pair[1], pair[0])))


def quality(raw, merged, week_comments):
	"""Agent output quality: human fixes against agent-authored work. Pure."""
	agent_merged = [pr for pr in merged if pr.get("human_fixes") is not None]
	weights = human_fix.SEVERITY_WEIGHTS

	def defects(pr):
		return [fix for fix in pr["human_fixes"] if fix["kind"] not in human_fix.QUEUE_KINDS]

	load = sum(weights[fix["severity"]] for pr in agent_merged for fix in defects(pr))
	first_pass = sum(1 for pr in agent_merged if not defects(pr))
	routines = {}
	for pr in agent_merged:
		provenance = human_fix.parse_provenance(pr.get("body")) or {}
		entry = routines.setdefault(provenance.get("routine", "unknown"),
			{"merged": 0, "first_pass": 0, "fixes": 0, "fixed_prompt_shas": []})
		entry["merged"] += 1
		entry["first_pass"] += 0 if defects(pr) else 1
		entry["fixes"] += len(defects(pr))
		sha = provenance.get("prompt_sha")
		if defects(pr) and sha and sha not in entry["fixed_prompt_shas"]:
			entry["fixed_prompt_shas"].append(sha)

	week_fixes = [(comment, marker) for comment in week_comments
		if (marker := human_fix.parse_marker(comment["body"]))]
	drift_ages = []
	for comment, marker in week_fixes:
		created = (raw.get("pr_created") or {}).get(str(_issue_number(comment)))
		if marker["kind"] in human_fix.QUEUE_KINDS and created:
			drift_ages.append(_age_days(parse_time(comment["created_at"]), created))
	sources = list((raw.get("regression_sources") or {}).values())
	return {
		"agent_merged": len(agent_merged),
		"first_pass_yield": round(first_pass / len(agent_merged), 2) if agent_merged else None,
		"correction_load": round(load / len(agent_merged), 2) if agent_merged else None,
		"fixes_logged": len(week_fixes),
		"fixes_by_kind": _counted(marker["kind"] for _, marker in week_fixes),
		"fixes_by_severity": _counted(marker["severity"] for _, marker in week_fixes),
		"by_routine": dict(sorted(routines.items())),
		"escaped_defects": sum(1 for source in sources if source["agent"]),
		"regressions_without_source": sum(1 for source in sources if source["pr"] is None),
		"rebase_drift": len(drift_ages),
		"rebase_drift_age_p50": percentile(drift_ages, 0.5),
	}


def actions_cost(jobs, now, since, fiber_jobs=None, budget=DEFAULT_BUDGET_MINUTES):
	"""Rubbley's minutes as if it were private, plus fiber's month to date (None when unreadable).
	Healthy means the two together stay under the shared budget."""
	month_start = now.replace(day=1, hour=0, minute=0, second=0)
	week, last_30, month = {}, 0, 0
	for job in jobs:
		created = parse_time(job["created_at"])
		last_30 += job["minutes"]
		if created >= month_start:
			month += job["minutes"]
		if created >= since:
			week[job["workflow"]] = week.get(job["workflow"], 0) + job["minutes"]
	days_in_month = ((month_start + dt.timedelta(days=32)).replace(day=1) - month_start).days
	elapsed = max((now - month_start).total_seconds() / 86400, 1)

	def projected(minutes):
		return round(minutes / elapsed * days_in_month)

	fiber_month = None
	if fiber_jobs is not None:
		fiber_month = sum(job["minutes"] for job in fiber_jobs if parse_time(job["created_at"]) >= month_start)
	combined = None if fiber_month is None else projected(month + fiber_month)
	return {
		"week_minutes": sum(week.values()),
		"week_by_workflow": dict(sorted(week.items(), key=lambda item: (-item[1], item[0]))),
		"last_30_days_minutes": last_30,
		"month_to_date_minutes": month,
		"month_projected_minutes": projected(month),
		"fiber_month_to_date_minutes": fiber_month,
		"combined_month_projected_minutes": combined,
		"budget_minutes": budget,
		"within_budget": None if combined is None else combined <= budget,
	}


# --- Rendering ----------------------------------------------------------------

def _value(value, suffix=""):
	if value is None:
		return "n/a"
	if isinstance(value, float) and value <= 1 and suffix == "%":
		return f"{round(value * 100)}%"
	return f"{value}{suffix}"


def _change(current, previous):
	if previous is None or current is None or not isinstance(current, (int, float)):
		return ""
	delta = round(current - previous, 2)
	return "" if delta == 0 else f" ({'+' if delta > 0 else ''}{delta})"


def _row(label, current, previous, suffix=""):
	return f"| {label} | {_value(current, suffix)}{_change(current, previous)} |"


def render(metrics, previous=None):
	"""Markdown body for the report issue. previous: last report's numbers, for changes."""
	def prior(*keys):
		node = previous
		for key in keys:
			node = node.get(key) if isinstance(node, dict) else None
		return node

	prs, flow, triage, fixup, issues, maps, cost = (metrics[k] for k in
		("prs", "flow", "triage", "fixup", "issues", "maps", "cost"))
	queues = issues["queues"]
	lines = [
		f"Factory metrics for the {metrics['window']['days']} days to {metrics['window']['now'][:10]}. "
		"Changes in brackets are against the previous report. "
		"How to read this: [`docs/agents/factory-metrics.md`]"
		"(https://github.com/snackpackgames/Rubbley/blob/main/docs/agents/factory-metrics.md).",
		"",
		"## Merge gate",
		"",
		"| | |",
		"|---|---|",
		_row("Open PRs (not draft)", prs["open"], prior("prs", "open")),
		_row("`merge:high-risk`", prs["high_risk"], prior("prs", "high_risk")),
		_row("`merge:low-risk`", prs["low_risk"], prior("prs", "low_risk")),
		_row("Not yet triaged", prs["unlabelled"], prior("prs", "unlabelled")),
		_row("High-risk age, median (days)", prs["high_risk_age_p50"], prior("prs", "high_risk_age_p50")),
		_row("High-risk age, oldest (days)", prs["high_risk_age_oldest"], prior("prs", "high_risk_age_oldest")),
		"",
		"Open high-risk PRs by deciding rule: "
		+ (", ".join(f"{rule} {count}" for rule, count in prs["high_risk_by_rule"].items()) or "none"),
		"",
		"## Flow this week",
		"",
		"| | |",
		"|---|---|",
		_row("PRs merged", flow["merged"], prior("flow", "merged")),
		_row("…by `agent-merge`", flow["merged_by_agent_merge"], prior("flow", "merged_by_agent_merge")),
		_row("Auto-merge rate", flow["auto_merge_rate"], prior("flow", "auto_merge_rate"), "%"),
		_row("Lead time, median (days)", flow["lead_time_p50"], prior("flow", "lead_time_p50")),
		_row("Lead time, 90th percentile (days)", flow["lead_time_p90"], prior("flow", "lead_time_p90")),
		_row("Rework rate", flow["rework_rate"], prior("flow", "rework_rate"), "%"),
		_row("PRs closed unmerged", flow["closed_unmerged"], prior("flow", "closed_unmerged")),
		_row("Triage verdicts: low-risk / high-risk",
			f"{triage['low_risk_verdicts']} / {triage['high_risk_verdicts']}", None),
		_row("Fix-up pushes / gave up / handed to a human",
			f"{fixup['pushed']} / {fixup['gave_up']} / {fixup['needs_human']}", None),
		"",
		"High-risk verdicts this week by rule: "
		+ (", ".join(f"{rule} {count}" for rule, count in triage["high_risk_by_rule"].items()) or "none"),
		"",
		"## Backlog",
		"",
		"| | |",
		"|---|---|",
		_row("`ready-for-agent`", queues["ready-for-agent"]["count"], prior("issues", "queues", "ready-for-agent", "count")),
		_row("…of which blocked", queues["ready-for-agent"]["blocked"], prior("issues", "queues", "ready-for-agent", "blocked")),
		_row("`needs-triage`", queues["needs-triage"]["count"], prior("issues", "queues", "needs-triage", "count")),
		_row("`needs-info`", queues["needs-info"]["count"], prior("issues", "queues", "needs-info", "count")),
		_row("`ready-for-human`", queues["ready-for-human"]["count"], prior("issues", "queues", "ready-for-human", "count")),
		_row("Open issues with no labels", issues["unlabelled_open"], prior("issues", "unlabelled_open")),
		_row("Issues opened / closed this week", f"{issues['opened']} / {issues['closed']}", None),
		_row("Regressions opened this week", issues["regressions_opened"], prior("issues", "regressions_opened")),
		_row("Open wayfinder maps", maps, prior("maps")),
		"",
		"Oldest open, in days: "
		+ ", ".join(f"`{label}` {_value(queues[label]['oldest_days'])}" for label in QUEUE_LABELS),
		"",
		*render_quality(metrics.get("quality"), prior),
		"## Cost: GitHub Actions minutes (would be billed if private)",
		"",
		"Rubbley is public, so its minutes aren't billed today. These are what they would cost if it were "
		"private, estimated from each job's runtime with GitHub's billing rule for private repos: rounded up "
		"to the minute, times 2 on Windows and 10 on macOS runners. fiber is private and draws on the same "
		"monthly budget.",
		"",
		"| | |",
		"|---|---|",
		_row("Rubbley this week", cost["week_minutes"], prior("cost", "week_minutes")),
		_row("Rubbley month to date", cost["month_to_date_minutes"], None),
		_row("Rubbley month projected", cost["month_projected_minutes"], prior("cost", "month_projected_minutes")),
		_row("Rubbley last 30 days", cost["last_30_days_minutes"], prior("cost", "last_30_days_minutes")),
		_row("fiber month to date", cost.get("fiber_month_to_date_minutes"), None),
		_row(f"Rubbley + fiber month projected (budget {cost['budget_minutes']})",
			cost.get("combined_month_projected_minutes"), prior("cost", "combined_month_projected_minutes")),
		_row("Rubbley + fiber within budget", _verdict(cost.get("within_budget")), None),
		"",
		"This week by workflow: "
		+ (", ".join(f"{name} {minutes}" for name, minutes in cost["week_by_workflow"].items()) or "none"),
		"",
		"Claude usage for the `/schedule` routines and the triage model isn't visible to this report. "
		"Those run on the Claude subscription, not on Actions minutes.",
		"",
		f"{REPORT_MARKER}{json.dumps(metrics, separators=(',', ':'))} -->",
	]
	return "\n".join(lines) + "\n"


def _verdict(within):
	return None if within is None else ("yes" if within else "**no**")


def _counts(counts):
	return ", ".join(f"`{name}` {count}" for name, count in counts.items()) or "none"


def render_quality(quality, prior):
	"""Lines for the Agent output quality section. Empty when the numbers are missing."""
	if not quality:
		return []
	lines = [
		"## Agent output quality",
		"",
		"Human fixes to agent-authored work, from `human-fix` markers "
		"([`human-fix.md`](https://github.com/snackpackgames/Rubbley/blob/main/docs/agents/human-fix.md)). "
		"`rebase-drift` is queue cost, so it doesn't count against first-pass yield or correction load.",
		"",
		"| | |",
		"|---|---|",
		_row("Agent PRs merged", quality["agent_merged"], prior("quality", "agent_merged")),
		_row("First-pass yield", quality["first_pass_yield"], prior("quality", "first_pass_yield"), "%"),
		_row("Correction load (weighted fixes per agent PR)", quality["correction_load"],
			prior("quality", "correction_load")),
		_row("Human fixes logged this week", quality["fixes_logged"], prior("quality", "fixes_logged")),
		_row("Escaped defects (regressions from agent PRs)", quality["escaped_defects"],
			prior("quality", "escaped_defects")),
		_row("Regressions with no source PR recorded", quality["regressions_without_source"], None),
		_row("Rebase drift fixes", quality["rebase_drift"], prior("quality", "rebase_drift")),
		_row("Rebase drift, median PR age when fixed (days)", quality["rebase_drift_age_p50"],
			prior("quality", "rebase_drift_age_p50")),
		"",
		"Fixes this week by kind: " + _counts(quality["fixes_by_kind"]),
		"",
		"By severity: " + _counts(quality["fixes_by_severity"]),
		"",
	]
	if quality["by_routine"]:
		lines += ["| Routine | Merged | First pass | Fixes | Prompt SHAs with fixes |", "|---|---|---|---|---|"]
		lines += [f"| `{name}` | {entry['merged']} | {entry['first_pass']} | {entry['fixes']} | "
			+ (", ".join(f"`{sha}`" for sha in entry["fixed_prompt_shas"]) or "none") + " |"
			for name, entry in quality["by_routine"].items()]
		lines.append("")
	return lines


# --- CLI ----------------------------------------------------------------------

def file_issue(title, body):
	"""Files the report and closes it at once: it's a log entry, not work."""
	def call(*args):
		result = subprocess.run(["gh", "api", *args], capture_output=True, text=True, encoding="utf-8")
		if result.returncode != 0:
			raise GatherError(f"gh api {args[:2]}: {result.stderr.strip()[:200]}")
		return json.loads(result.stdout)
	issue = call(f"repos/{REPO}/issues", "-f", f"title={title}", "-f", f"body={body}", "-f", "labels[]=process")
	call("-X", "PATCH", f"repos/{REPO}/issues/{issue['number']}", "-f", "state=closed", "-f", "state_reason=completed")
	return issue["html_url"]


def budget_from_env():
	"""The ACTIONS_MINUTE_BUDGET variable, or GitHub Free's 2,000 when it's unset or not a number."""
	try:
		return int(os.environ.get("ACTIONS_MINUTE_BUDGET") or DEFAULT_BUDGET_MINUTES)
	except ValueError:
		return DEFAULT_BUDGET_MINUTES


def main(argv):
	days, file = 7, False
	args = list(argv)
	while args:
		arg = args.pop(0)
		if arg == "--days" and args:
			days = int(args.pop(0))
		elif arg == "--file-issue":
			file = True
		else:
			print(__doc__.strip(), file=sys.stderr)
			return 2
	now = dt.datetime.now(dt.timezone.utc).replace(microsecond=0)
	try:
		raw = gather(GitHub(), now, days)
		raw["budget_minutes"] = budget_from_env()
		metrics = compute(raw)
		body = render(metrics, raw["previous"])
		print(body)
		if file:
			print(file_issue(f"{REPORT_TITLE} — {now:%Y-%m-%d}", body))
	except GatherError as error:
		print(f"factory_metrics: {error}", file=sys.stderr)
		return 1
	return 0


if __name__ == "__main__":
	sys.exit(main(sys.argv[1:]))
