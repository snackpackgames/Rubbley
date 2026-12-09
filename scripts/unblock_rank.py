#!/usr/bin/env python3
# Ported from snackpackgames/fiber scripts/unblock_rank.py @ 8b02a6b5. Adapted for Rubbley; not kept in sync (see snackpackgames/agent-factory#1).
"""Rank work by how much other work it unblocks. Used by the pickup and fix-up routines to pick work.

Usage:
  python3 scripts/unblock_rank.py issues   # takeable ready-for-agent issues, best first
  python3 scripts/unblock_rank.py prs      # open PRs against main, best first

Prints one line per item: "<number> unblocks=<n> created=<YYYY-MM-DD> <title>".

"Unblocks" counts every open issue downstream of the item through GitHub's native
"blocked by" edges, following chains: if A blocks B and B blocks C, finishing A unblocks 2.
For a PR, it's the sum over the issues the PR closes (Closes/Fixes/Resolves #N).
Ties go to the oldest. An issue is takeable when it has no open blocker, no assignee, and no
open PR that closes it.
"""
import sys

from pr_triage_rules import CLOSING_LINK, REPO, GatherError, GitHub


class Graph:
	"""Open "blocks" edges, fetched lazily and cached."""

	def __init__(self, github):
		self.github = github
		self.blocking = {}

	def blocks(self, number):
		if number not in self.blocking:
			edges = self.github.get(f"repos/{REPO}/issues/{number}/dependencies/blocking")
			self.blocking[number] = [edge["number"] for edge in edges if edge["state"] == "open"]
		return self.blocking[number]

	def downstream(self, numbers):
		"""Every open issue reachable from these through "blocks" edges, excluding the start."""
		seen, stack = set(), list(numbers)
		while stack:
			for blocked in self.blocks(stack.pop()):
				if blocked not in seen:
					seen.add(blocked)
					stack.append(blocked)
		return seen - set(numbers)


def closed_by(pr):
	return sorted({int(number) for number in CLOSING_LINK.findall(pr.get("body") or "")})


def rank(items, score):
	"""items: dicts with number and created_at. Highest score first, then oldest."""
	return sorted(items, key=lambda item: (-score(item), item["created_at"], item["number"]))


def takeable_issues(github, graph):
	issues = [issue for issue in github.get_list(f"repos/{REPO}/issues?state=open&labels=ready-for-agent")
		if "pull_request" not in issue]
	claimed = {number for pr in github.get_list(f"repos/{REPO}/pulls?state=open") for number in closed_by(pr)}
	takeable = []
	for issue in issues:
		if issue["assignees"] or issue["number"] in claimed:
			continue
		blockers = github.get(f"repos/{REPO}/issues/{issue['number']}/dependencies/blocked_by")
		if any(blocker["state"] == "open" for blocker in blockers):
			continue
		takeable.append(issue)
	return takeable


def main(argv):
	if argv not in (["issues"], ["prs"]):
		print(__doc__.strip(), file=sys.stderr)
		return 2
	github = GitHub()
	graph = Graph(github)
	try:
		if argv == ["issues"]:
			items = takeable_issues(github, graph)
			counts = {item["number"]: len(graph.downstream([item["number"]])) for item in items}
		else:
			items = github.get_list(f"repos/{REPO}/pulls?state=open&base=main")
			counts = {item["number"]: len(graph.downstream(closed_by(item))) for item in items}
	except GatherError as error:
		print(f"unblock_rank: {error}", file=sys.stderr)
		return 1
	for item in rank(items, lambda item: counts[item["number"]]):
		print(f"{item['number']} unblocks={counts[item['number']]} created={item['created_at'][:10]} {item['title']}")
	return 0


if __name__ == "__main__":
	sys.exit(main(sys.argv[1:]))
