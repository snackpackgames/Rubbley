#!/usr/bin/env python3
# Ported from snackpackgames/fiber scripts/human_fix.py @ eebaca52. Adapted for Rubbley; not kept in sync (see snackpackgames/agent-factory#1).
"""Markers that tie human fixes to the agent work they corrected. Model-free.

Format and taxonomy: docs/agents/human-fix.md

Usage (prints a comment body for `gh api repos/<repo>/issues/<pr>/comments -F body=@-`):
  python3 scripts/human_fix.py <kind> <severity> "<one-line summary>" [--via N] [--sha SHA]

The weekly report (scripts/factory_metrics.py) reads these markers back with the parse_* functions.
"""
import re
import sys

KINDS = (
	"spec-miss",
	"logic-bug",
	"feel-miss",
	"test-smell",
	"standards",
	"docs-drift",
	"rebase-drift",
)
SEVERITIES = ("nit", "would-ship-bug", "blocked-merge")
SEVERITY_WEIGHTS = {"nit": 1, "would-ship-bug": 3, "blocked-merge": 5}
# Rework caused by main moving while a PR waited: a queue cost, not an agent defect.
QUEUE_KINDS = ("rebase-drift",)
ROUTINES = ("pickup", "fixup", "wayfinding", "pr-triage", "interactive")

HUMAN_FIX = re.compile(r"<!-- human-fix v1 ([^>]*?) -->")
PROVENANCE = re.compile(r"<!-- agent-provenance v1 ([^>]*?) -->")
REGRESSION_SOURCE = re.compile(r"<!-- regression-source v1 ([^>]*?) -->")


def _fields(text):
	return dict(pair.split("=", 1) for pair in text.split() if "=" in pair)


def _pr_number(value):
	return int(value.lstrip("#")) if value and value.lstrip("#").isdigit() else None


def format_marker(kind, severity, summary, via=None, sha=None):
	"""The comment body for one human fix. Raises ValueError on an unknown kind or severity."""
	if kind not in KINDS:
		raise ValueError(f"unknown kind {kind!r}; expected one of {', '.join(KINDS)}")
	if severity not in SEVERITIES:
		raise ValueError(f"unknown severity {severity!r}; expected one of {', '.join(SEVERITIES)}")
	summary = " ".join(summary.split())
	if not summary:
		raise ValueError("summary is empty")
	fields = f"kind={kind} severity={severity}"
	if via is not None:
		fields += f" via=#{_pr_number(str(via))}"
	if sha:
		fields += f" sha={sha}"
	return f"<!-- human-fix v1 {fields} -->\n**Human fix** (`{kind}`, `{severity}`): {summary}\n"


def parse_marker(body):
	"""{kind, severity, via, sha} from a human-fix comment, or None. Unknown kinds/severities are None."""
	match = HUMAN_FIX.search(body or "")
	if not match:
		return None
	fields = _fields(match.group(1))
	if fields.get("kind") not in KINDS or fields.get("severity") not in SEVERITIES:
		return None
	return {"kind": fields["kind"], "severity": fields["severity"],
		"via": _pr_number(fields.get("via")), "sha": fields.get("sha")}


def format_provenance(routine, prompt_sha):
	if routine not in ROUTINES:
		raise ValueError(f"unknown routine {routine!r}; expected one of {', '.join(ROUTINES)}")
	return f"<!-- agent-provenance v1 routine={routine} prompt_sha={prompt_sha} -->"


def parse_provenance(body):
	"""{routine, prompt_sha} from a PR body, or None."""
	match = PROVENANCE.search(body or "")
	if not match:
		return None
	fields = _fields(match.group(1))
	if "routine" not in fields:
		return None
	return {"routine": fields["routine"], "prompt_sha": fields.get("prompt_sha")}


def parse_regression_source(body):
	"""The PR number a regression issue names as its source, or None."""
	match = REGRESSION_SOURCE.search(body or "")
	return _pr_number(_fields(match.group(1)).get("pr")) if match else None


def main(argv):
	args = list(argv)
	options = {}
	for flag in ("--via", "--sha"):
		if flag in args:
			index = args.index(flag)
			if index + 1 >= len(args):
				break
			options[flag[2:]] = args[index + 1]
			del args[index:index + 2]
	if len(args) != 3:
		print(__doc__.strip(), file=sys.stderr)
		return 2
	try:
		sys.stdout.write(format_marker(*args, **options))
	except ValueError as error:
		print(f"human_fix: {error}", file=sys.stderr)
		return 2
	return 0


if __name__ == "__main__":
	sys.exit(main(sys.argv[1:]))
