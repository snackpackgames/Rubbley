#!/usr/bin/env python3
# Ported from snackpackgames/fiber scripts/pr_triage_rules.py @ 8b02a6b5. Adapted for Rubbley; not kept in sync (see snackpackgames/agent-factory#1).
"""Shared GitHub client for the agent pipeline's scripts.

So far this holds only the `gh api` client and the closing-link pattern, which
scripts/unblock_rank.py imports. The deterministic PR triage rules H1-H12 and HF
join it in phase 4 of docs/plans/2026-12-08-afk-pipeline-port-plan.md.

Reads GitHub through `gh api` (REST only, so it works in cloud sessions).
"""
import json
import os
import re
import subprocess
import time

REPO = os.environ.get("GITHUB_REPOSITORY", "snackpackgames/Rubbley")
CLOSING_LINK = re.compile(
	r"\b(?:close[sd]?|fix(?:e[sd])?|resolve[sd]?)\s*:?\s+(?:snackpackgames/Rubbley)?#(\d+)", re.I)


class GatherError(Exception):
	pass


class GitHub:
	"""Thin `gh api` wrapper. Tests substitute a fake with the same two methods."""

	def __init__(self, sleep=time.sleep):
		self.sleep = sleep

	def _gh(self, path, *args):
		"""Runs `gh api`, retrying once: a proxied call now and then returns a truncated response."""
		for attempt in (1, 2):
			result = subprocess.run(["gh", "api", *args, path], capture_output=True, text=True, encoding="utf-8")
			if result.returncode == 0:
				return result.stdout
			if attempt == 1:
				self.sleep(2)
		raise GatherError(f"gh api {path}: {result.stderr.strip()[:200]}")

	def get(self, path):
		return json.loads(self._gh(path))

	def get_list(self, path):
		"""Every item of a list endpoint, following GitHub's Link headers. A page with fewer than 100
		items isn't necessarily the last one: the issues endpoint returns short pages mid-list."""
		separator = "&" if "?" in path else "?"
		output = self._gh(f"{path}{separator}per_page=100", "--paginate", "--jq", ".[]")
		return [json.loads(line) for line in output.splitlines() if line.strip()]

	def get_list_key(self, path, key):
		"""Like get_list, for endpoints that wrap their list in an object (e.g. {"jobs": [...]})."""
		separator = "&" if "?" in path else "?"
		output = self._gh(f"{path}{separator}per_page=100", "--paginate", "--jq", f".{key}[]")
		return [json.loads(line) for line in output.splitlines() if line.strip()]
